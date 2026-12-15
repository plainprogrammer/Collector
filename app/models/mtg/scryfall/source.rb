# Catalog source for Magic: The Gathering backed by Scryfall bulk data
# (implements the contract documented in app/models/catalog/sources.rb).
class MTG::Scryfall::Source
  ALLOWED_HOSTS = %w[scryfall.com cards.scryfall.io svgs.scryfall.io].freeze
  LANGUAGES = %w[en es fr de it pt ja ko ru zhs zht he la grc ar sa ph qya].freeze
  LANGUAGES_ENV = "WYRMS_HOARD_MTG_LANGUAGES"
  KEEP_DOWNLOADS = 2
  # A partial file this old belongs to a killed download: a live one is far younger (a job that never reports ends at its
  # 6-hour lock). Each download writes its own partial file, so a killed one leaves an orphan for `prune` to remove
  # (spec 089 decision 1, which supersedes spec 002 FR-3's "a partial file").
  STALE_PARTIAL_AFTER = 1.day

  def self.entry_extension_model = MTG::Printing
  def self.identity_extension_model = MTG::Card
  def self.alternate_names(entries) = MTG::Printing.face_names(entries)

  # Spec 011 AC-3.11: extra lines for `catalog:status[mtg]`.
  def self.status_lines = [ MTG::Art.status_line ]

  # Spec 015 FR-2: the name the admin catalog page gives this catalog, and what it can start besides the refresh.
  def self.title = "Magic: The Gathering"
  def self.operations(collectible_type) = [ MTG::Art::Operation.new(collectible_type) ]

  # Issue #84: the plain words the admin catalog page gives this catalog's own failures (Catalog::FailureReason). A
  # build fails with a decoder error only when ImageMagick is missing: a single image that can't be decoded is
  # counted as a failed image, not a failed build (MTG::Art::Build).
  def self.failure_reasons
    { "MTG::Art::Decoder::Error" => "ImageMagick isn't installed, and the art index needs it to read card images. " \
                                    "Install it on the server (the magick or convert command), then build again." }
  end

  # Spec 018 FR-1: this catalog's lines in every page's footer. First the notice Wizards of the Coast's Fan Content
  # Policy asks for, word for word with the app as its title; then where the data comes from.
  def self.content_notice
    [ Catalog::ContentNotice::Line.new(
        text: "Wyrm's Hoard is unofficial Fan Content permitted under the Fan Content Policy. Not approved/endorsed by Wizards. " \
          "Portions of the materials used are property of Wizards of the Coast. ©Wizards of the Coast LLC.",
        links: { "Fan Content Policy" => "https://company.wizards.com/en/legal/fancontentpolicy" }),
      Catalog::ContentNotice::Line.new(text: "Card data and images provided by Scryfall.", links: { "Scryfall" => "https://scryfall.com" }) ]
  end

  # Spec 015 FR-2: a callable the refresh sets; called with (done, total) bytes of the download, then of the file read.
  attr_writer :progress

  def initialize(client: MTG::Scryfall::Client.new, env: ENV)
    @client = client
    @env = env
    @bulk_files = {}
  end

  # Whether an already-applied bulk file is worth applying again (Catalog::Refresh asks once, before the skip; a manual
  # refresh applies anyway). Two reasons, either alone is enough:
  #
  # - Spec 011 AC-2.3: an instance upgrading to artwork ids applies its current file once more, art matching on or off, so
  #   every printing gets its artwork id. About 760 printings legitimately have none, so "any without" isn't the test.
  # - Spec 058 decision 3: an instance upgrading to mana values does the same, so its cards fill on the next refresh even
  #   when Scryfall has published no new file. A few cards may have no value, so the test is that none has one.
  #
  # Both are false on an empty catalog (it applies anyway) and once one row has the value, so an up-to-date catalog skips as
  # before. At most four `exists?` queries, and only when a scheduled run's version was already applied.
  #
  # @return [Boolean]
  def reapply? = artwork_ids_missing? || mana_values_missing?

  # Spec 011 AC-3.1: art matching queues its build after a refresh (Catalog::Refresh calls this hook).
  def after_refresh(run) = MTG::Art.after_refresh(run)

  def languages
    requested = @env.fetch(LANGUAGES_ENV, "").split(",").map { |code| code.strip.downcase }.compact_blank
    invalid = requested - LANGUAGES
    if invalid.any?
      raise Catalog::Sources::ConfigurationError,
        "#{LANGUAGES_ENV} has unsupported language code(s): #{invalid.join(", ")} (supported: #{LANGUAGES.join(", ")})"
    end
    (requested | [ "en" ]).sort
  end

  # English only needs Scryfall's much smaller default_cards file.
  def current_version(languages:)
    type = languages == [ "en" ] ? "default_cards" : "all_cards"
    file = @client.get_json("/bulk-data").fetch("data").find { |entry| entry["type"] == type }
    raise Catalog::Sources::TransientError, "Scryfall bulk-data lists no #{type} file" unless file

    File.basename(file.fetch("jsonl_download_uri"), ".jsonl.gz").tap { |version| @bulk_files[version] = file }
  end

  def download(version, dir:)
    file = @bulk_files.fetch(version)
    expected = Integer(file.fetch("compressed_size"))
    path = dir.join("#{version}.jsonl.gz")
    dir.mkpath
    if path.exist? && path.size == expected
      @progress&.call(expected, expected)
    else
      fetch(file.fetch("jsonl_download_uri"), path, expected)
    end
    prune(dir)
    path
  end

  def each_set
    url = "/sets"
    while url
      page = @client.get_json(url)
      page.fetch("data").each { |set| yield MTG::Scryfall::Mapper.set_record(set) }
      url = page["has_more"] ? page.fetch("next_page") : nil
    end
  end

  def each_entry(path, languages:)
    allowed = languages.to_set
    size = File.size(path)
    File.open(path, "rb") do |file|
      Zlib::GzipReader.wrap(file) do |gzip|
        gzip.each_line do |line|
          @progress&.call(file.pos, size) # compressed bytes read so far: the reader takes the file in blocks
          record = entry_or_malformed(line, allowed)
          yield record if record
        end
      end
    end
  end

  private
    def artwork_ids_missing? = MTG::Printing.exists? && !MTG::Printing.where.not(illustration_id: nil).exists?

    def mana_values_missing? = MTG::Card.exists? && !MTG::Card.where.not(mana_value: nil).exists?

    # Each call writes its own partial file, so two downloads of one version (the catalog refresh and a price refresh share
    # the directory) never share one; the verified file is renamed into place, which replaces any earlier copy atomically.
    # A failed download deletes its own partial file: an orphan of up to 408 MB would otherwise wait for a later
    # successful download to prune it.
    def fetch(url, path, expected)
      partial = Pathname("#{path}.#{SecureRandom.hex(4)}.part")
      File.open(partial, "wb") do |io|
        @client.download(url, to: io) { |received| @progress&.call(received, expected) }
      end
      return partial.rename(path) if partial.size == expected

      actual = partial.size
      partial.delete
      raise Catalog::Sources::IntegrityError, "#{path.basename}: downloaded #{actual} bytes, Scryfall published #{expected}"
    rescue StandardError
      FileUtils.rm_f(partial) if partial
      raise
    end

    # Keeps the newest KEEP_DOWNLOADS files and drops stale partial files. A concurrent download may rename or delete a
    # file between the listing and its use, so each file is judged, and removed, tolerating that (spec 089 decision 1).
    def prune(dir)
      aged = ->(paths) { paths.filter_map { |path| [ path.mtime, path ] rescue nil } } # a file may vanish between glob and stat
      aged.call(dir.glob("*.jsonl.gz")).sort_by(&:first).reverse.drop(KEEP_DOWNLOADS).each { |_mtime, path| FileUtils.rm_f(path) }
      aged.call(dir.glob("*.part")).select { |mtime, _path| mtime < STALE_PARTIAL_AFTER.ago }.each { |_mtime, path| FileUtils.rm_f(path) }
    rescue Errno::ENOENT
      nil # the directory itself was removed under us
    end

    # The first check, before any strip or parse: `String#strip` raises Encoding::CompatibilityError on a line that isn't
    # valid UTF-8 (ArgumentError when the bad byte comes first), and nothing rescued the first, so one bad byte would stop
    # every refresh instead of counting one malformed line (issue #411). MTG::Scryfall::PriceQuotes makes the same check for the same file.
    def entry_or_malformed(line, allowed)
      return Catalog::Sources::Malformed.new(external_key: nil, error: "the line is not valid UTF-8") unless line.valid_encoding?
      return if line.strip.empty?

      card = JSON.parse(line)
      return unless allowed.include?(card["lang"]) && MTG::Scryfall::Mapper.paper?(card)

      MTG::Scryfall::Mapper.entry_record(card)
    rescue JSON::ParserError, KeyError, ArgumentError, TypeError, NoMethodError => error
      Catalog::Sources::Malformed.new(external_key: card.is_a?(Hash) ? card["id"] : nil, error: "#{error.class}: #{error.message}")
    end
end

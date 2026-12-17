require "rails_helper"

RSpec.describe MTG::Scryfall::Source, type: :model do
  subject(:source) { described_class.new(env:, client: MTG::Scryfall::Client.new(sleeper: ->(_) { })) }

  let(:env) { {} }
  let(:dir) { Pathname(Dir.mktmpdir) }

  after { FileUtils.rm_rf(dir) }

  it "declares its extension models and hosts", :aggregate_failures do
    expect(described_class.entry_extension_model).to eq(MTG::Printing)
    expect(described_class.identity_extension_model).to eq(MTG::Card)
    expect(described_class::ALLOWED_HOSTS).to include("cards.scryfall.io")
  end

  # Spec 018 FR-1: the Fan Content Policy's wording with "Wyrm's Hoard" as the title, and the attribution, each with its link.
  it "supplies the unofficial-content notice and the source attribution for the footer", :aggregate_failures do
    notice, attribution = described_class.content_notice

    expect(notice.text).to eq("Wyrm's Hoard is unofficial Fan Content permitted under the Fan Content Policy. Not approved/endorsed by Wizards. " \
      "Portions of the materials used are property of Wizards of the Coast. ©Wizards of the Coast LLC.")
    expect(notice.links).to eq("Fan Content Policy" => "https://company.wizards.com/en/legal/fancontentpolicy")
    expect(attribution.text).to eq("Card data and images provided by Scryfall.")
    expect(attribution.links).to eq("Scryfall" => "https://scryfall.com")
    expect(described_class.content_notice.size).to eq(2)
    expect(described_class.content_notice.flat_map(&:parts).filter_map(&:last))
      .to eq([ "https://company.wizards.com/en/legal/fancontentpolicy", "https://scryfall.com" ])
  end

  describe "#reapply?" do
    it "asks once for a catalog whose printings have no artwork ids yet (spec 011 AC-2.3)", :aggregate_failures do
      expect(source.reapply?).to be(false) # an empty catalog applies anyway
      printing = create(:mtg_printing)
      expect(source.reapply?).to be(true)
      printing.update!(illustration_id: "art-1")
      expect(source.reapply?).to be(false)
    end

    it "asks once for a catalog whose cards have no mana value yet, when artwork ids are all there (spec 058 AC-3.4)", :aggregate_failures do
      create(:mtg_printing, illustration_id: "art-1")
      card = create(:mtg_card)
      expect(source.reapply?).to be(true)
      card.update!(mana_value: 0.0) # zero is a value
      expect(source.reapply?).to be(false)
    end

    it "does not ask while some card has a mana value, though others lack one, as a few cards legitimately have none", :aggregate_failures do
      create(:mtg_printing, illustration_id: "art-1")
      create(:mtg_card, mana_value: 2.0)
      create(:mtg_card)

      expect(source.reapply?).to be(false)
    end

    it "asks for either reason alone", :aggregate_failures do
      create(:mtg_card, mana_value: 1.0) # mana values present, artwork ids missing
      printing = create(:mtg_printing)
      expect(source.reapply?).to be(true)
      printing.update!(illustration_id: "art-1")
      expect(source.reapply?).to be(false)
    end
  end

  describe "#languages" do
    it "defaults to English" do
      expect(source.languages).to eq([ "en" ])
    end

    context "when WYRMS_HOARD_MTG_LANGUAGES is set" do
      let(:env) { { "WYRMS_HOARD_MTG_LANGUAGES" => " JA, de " } }

      it "adds the configured languages, lower-cased and sorted" do
        expect(source.languages).to eq(%w[de en ja])
      end
    end

    context "when a code is not a Scryfall language" do
      let(:env) { { "WYRMS_HOARD_MTG_LANGUAGES" => "ja,xx" } }

      it "raises a configuration error naming the code" do
        expect { source.languages }.to raise_error(Catalog::Sources::ConfigurationError, /xx/)
      end
    end
  end

  describe "#current_version and #download" do
    it "uses default_cards for English only and names the version after the file", :aggregate_failures do
      stub_scryfall(cards: [ scryfall_card ], type: "default_cards", stamp: "20260929090555")

      version = source.current_version(languages: [ "en" ])
      path = source.download(version, dir:)

      expect(version).to eq("default-cards-20260929090555")
      expect(path).to eq(dir.join("default-cards-20260929090555.jsonl.gz"))
      expect(path).to exist
    end

    it "uses all_cards when other languages are configured" do
      stub_scryfall(cards: [], type: "all_cards", stamp: "20260929091807")

      expect(source.current_version(languages: %w[en ja])).to eq("all-cards-20260929091807")
    end

    it "discards a download whose size differs from the published size", :aggregate_failures do
      stub_scryfall(cards: [ scryfall_card ], size: 1)
      version = source.current_version(languages: [ "en" ])

      expect { source.download(version, dir:) }.to raise_error(Catalog::Sources::IntegrityError, /published 1/)
      expect(dir.children).to be_empty
    end

    it "reuses a verified file and keeps only the two newest downloads", :aggregate_failures do
      %w[a b c].each_with_index do |name, index|
        dir.join("#{name}.jsonl.gz").write("x")
        FileUtils.touch(dir.join("#{name}.jsonl.gz"), mtime: Time.now - (10 - index))
      end
      stub_scryfall(cards: [ scryfall_card ])
      version = source.current_version(languages: [ "en" ])

      2.times { source.download(version, dir:) }

      expect(WebMock).to have_requested(:get, /data\.scryfall\.io/).once
      expect(dir.children.map { |path| path.basename.to_s }).to contain_exactly("c.jsonl.gz", "#{version}.jsonl.gz")
    end

    it "deletes a partial file left by a killed download once it is a day old, and keeps a fresh one (spec 089 AC-4.8)", :aggregate_failures do
      old = dir.join("default-cards-1.jsonl.gz.dead.part")
      fresh = dir.join("default-cards-1.jsonl.gz.live.part")
      fixed = dir.join("default-cards-0.jsonl.gz.part") # a fixed-name partial file from an earlier build
      [ old, fresh, fixed ].each { |path| path.write("x") }
      FileUtils.touch(old, mtime: Time.now - 2.days)
      FileUtils.touch(fixed, mtime: Time.now - 2.days)
      stub_scryfall(cards: [ scryfall_card ])
      version = source.current_version(languages: [ "en" ])

      source.download(version, dir:)

      expect(dir.children.map { |path| path.basename.to_s }).to contain_exactly("#{version}.jsonl.gz", fresh.basename.to_s)
    end

    it "writes each download to a partial file of its own, so a second download of the version, started inside the first, is harmless (spec 089 AC-4.8)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one scenario
      cards = [ scryfall_card ]
      stub_scryfall(cards:)
      version = source.current_version(languages: [ "en" ])
      body = gzip_jsonl(cards)
      url = "https://data.scryfall.io/default-cards/#{version}.jsonl.gz"
      other = described_class.new(client: MTG::Scryfall::Client.new, env: {})
      other.current_version(languages: [ "en" ])
      calls = 0
      partials_while_nested = nil
      stub_request(:get, url).to_return do |_request|
        calls += 1
        if calls == 1
          partials_while_nested = dir.glob("*.part").size # the first download's own partial file is open
          other.download(version, dir:)
        end
        { body:, headers: { "Content-Type" => "application/gzip" } }
      end

      path = source.download(version, dir:)

      expect(partials_while_nested).to eq(1)
      expect(path.size).to eq(body.bytesize)
      expect(dir.glob("*.part")).to be_empty
    end
  end

  describe "#each_entry" do
    it "yields records for configured paper languages and Malformed for bad lines", :aggregate_failures do
      path = dir.join("f.jsonl.gz")
      path.binwrite(gzip_jsonl([
        scryfall_card("id" => "en-1"),
        scryfall_card("id" => "ja-1", "lang" => "ja", "printed_name" => "稲妻"),
        scryfall_card("id" => "de-1", "lang" => "de"),
        scryfall_card("id" => "arena-1", "digital" => true, "games" => [ "arena" ]),
        scryfall_card("id" => "bad-1").except("collector_number"),
        "{not json"
      ]))

      yielded = []
      source.each_entry(path, languages: %w[en ja]) { |record| yielded << record }

      expect(yielded.grep(Catalog::Sources::EntryRecord).map(&:external_key)).to eq(%w[en-1 ja-1])
      expect(yielded.grep(Catalog::Sources::Malformed).map(&:external_key)).to eq([ "bad-1", nil ])
    end

    # Issue #411: String#strip raises Encoding::CompatibilityError on such a line, which no rescue caught, so one bad byte
    # stopped the whole refresh instead of counting one malformed line.
    it "yields a Malformed for a line that is not valid UTF-8, and goes on with the next line (#411)", :aggregate_failures do
      path = dir.join("f.jsonl.gz")
      Zlib::GzipWriter.open(path.to_s) do |gzip|
        gzip.write("{\"id\":\"bad\",\"name\":\"\xFF\"}\n".b)
        gzip.write("#{JSON.generate(scryfall_card("id" => "good"))}\n".b)
      end

      yielded = []
      source.each_entry(path, languages: %w[en]) { |record| yielded << record }

      expect(yielded.map(&:class)).to eq([ Catalog::Sources::Malformed, Catalog::Sources::EntryRecord ])
      expect([ yielded.first.external_key, yielded.first.error ]).to eq([ nil, "the line is not valid UTF-8" ])
      expect(yielded.last.external_key).to eq("good")
    end
  end

  describe "progress (spec 015 FR-2)" do
    let(:reports) { [] }

    before { source.progress = ->(done, total) { reports << [ done, total ] } }

    it "reports bytes received of the published size while downloading (AC-2.5)", :aggregate_failures do
      stub_scryfall(cards: [ scryfall_card ])
      version = source.current_version(languages: [ "en" ])

      size = source.download(version, dir:).size

      expect(reports.last).to eq([ size, size ])
      expect(reports.map(&:first)).to eq(reports.map(&:first).sort)
    end

    it "reports the whole size at once for a file it already has" do
      stub_scryfall(cards: [ scryfall_card ])
      version = source.current_version(languages: [ "en" ])
      size = source.download(version, dir:).size
      reports.clear

      source.download(version, dir:)

      expect(reports).to eq([ [ size, size ] ])
    end

    it "reports compressed bytes read of the file's size for every line, kept or not (AC-2.6)", :aggregate_failures do
      path = dir.join("f.jsonl.gz")
      path.binwrite(gzip_jsonl([ scryfall_card("id" => "en-1"), scryfall_card("id" => "de-1", "lang" => "de"), "{not json" ]))

      source.each_entry(path, languages: [ "en" ]) { |_record| nil }

      expect(reports.size).to eq(3)
      expect(reports).to all(eq([ path.size, path.size ])) # a small file is read in one block
    end

    it "reads without a progress callable, as before" do
      path = dir.join("f.jsonl.gz")
      path.binwrite(gzip_jsonl([ scryfall_card("id" => "en-1") ]))
      source.progress = nil

      expect { |block| source.each_entry(path, languages: [ "en" ], &block) }.to yield_control.once
    end
  end

  describe ".title and .operations (spec 015 FR-2)" do
    it "names the catalog and offers the art index as its one extra operation", :aggregate_failures do
      expect(described_class.title).to eq("Magic: The Gathering")
      expect(described_class.operations("mtg").map(&:key)).to eq([ "art_index" ])
    end
  end

  describe "#each_set" do
    it "yields a record per set" do
      stub_scryfall(cards: [], sets: [ scryfall_set, scryfall_set("code" => "neo", "name" => "Kamigawa") ])

      expect(source.enum_for(:each_set).map(&:code)).to eq(%w[m10 neo])
    end
  end

  describe "#after_refresh and .status_lines (spec 011 AC-3.1, AC-3.11)" do
    it "hands an applied run to art matching, and reports its status", :aggregate_failures, :art_matching do
      run = build(:catalog_refresh_run, collectible_type: "mtg", status: "applied", source_version: "default-cards-1")
      expect { source.after_refresh(run) }.to have_enqueued_job(MTG::Art::BuildJob)
      expect(described_class.status_lines).to eq([ MTG::Art.status_line ])
    end
  end
end

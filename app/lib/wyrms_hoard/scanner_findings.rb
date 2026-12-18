module WyrmsHoard
  # Scores card scanner runs for spec 007's findings (AC-6.2–AC-6.6) with spec 005's definitions (research.md
  # §3 and §5): every rate overall, per era, foil and frame treatment, with its sample size. A record is one
  # card's ground truth (ground_truth.json's fields) merged with what a run read and ranked.
  module ScannerFindings
    # A hit count out of a sample size, so no rate is shown without it (spec 007 AC-6.2).
    Rate = Data.define(:hits, :total) do
      # The hits as a percentage to one decimal, or nil for an empty sample.
      def percent = total.zero? ? nil : (100.0 * hits / total).round(1)
      # The rate as "hits/total (percent%)", or "(n/a)" for an empty sample.
      def to_s = "#{hits}/#{total} (#{percent.nil? ? "n/a" : "#{percent}%"})"
    end
    GROUPINGS = {
      "overall" => ->(_) { "all" },
      "era" => ->(record) { record["era"] },
      "foil" => ->(record) { record["foil"] ? "foil" : "non-foil" },
      "frame treatment" => ->(record) { record["borderless_or_showcase"] ? "borderless/showcase" : "regular" }
    }.freeze
    SET_LINE_ERAS = [ "M15–ONE", "MOM+" ].freeze
    LOOKUP_STATUSES = { one: "one", several: "ambiguous", none: "none", unread: "none" }.freeze
    M15_RELEASE = Date.new(2014, 7, 18)
    MOM_RELEASE = Date.new(2023, 4, 21)

    module_function

    # The rate of a hit overall and per era, foil and frame treatment (GROUPINGS), each group with its sample size.
    #
    # @param records [Array<Hash>] the scored records
    # @yieldparam record [Hash] one record
    # @yieldreturn [Boolean] whether the record is a hit
    # @return [Hash{String => Hash{String => Rate}}] grouping label => group value => rate
    def breakdown(records, &hit)
      GROUPINGS.to_h do |label, key|
        [ label, records.group_by(&key).sort_by(&:first).to_h { |value, rows| [ value, Rate.new(hits: rows.count(&hit), total: rows.size) ] } ]
      end
    end

    # One Markdown table with a column per source ({ "Phase 0" => records, … }) and a row per group.
    def comparison(title, sources, &hit)
      columns = sources.transform_values { breakdown(it, &hit) }
      groups = columns.values.flat_map { |rates| rates.flat_map { |label, values| values.keys.map { [ label, it ] } } }.uniq
      rows = groups.map { |label, value| "| #{label} | #{value} | #{columns.values.map { it.dig(label, value) || "—" }.join(" | ")} |" }
      [ "| #{title} | Group | #{columns.keys.join(" | ")} |", "|---|---|#{"---|" * columns.size}", *rows ].join("\n")
    end

    # The value at a percentile, by the nearest rank over the sorted values.
    #
    # @param values [Array<Numeric>]
    # @param percent [Numeric] 0 to 100
    # @return [Numeric, nil] nil for no values
    def percentile(values, percent)
      return nil if values.empty?

      sorted = values.sort
      sorted[((percent / 100.0) * (sorted.size - 1)).round]
    end

    # Whether the card's name strip was read as the name it should be, compared as the catalog's name index compares
    # (`Catalog::NameKey`), so case and punctuation don't count against it.
    #
    # @param record [Hash] a scored record
    # @param against [String] the record key holding the expected name: the name bar's text or the catalog name
    # @return [Boolean]
    def name_read?(record, against: "name_bar") = Catalog::NameKey.call(record["name_text"]) == Catalog::NameKey.call(record[against])

    # Whether the lookup found exactly one printing and it is the card's real one.
    #
    # @param record [Hash] a scored record
    # @return [Boolean]
    def printing_identified?(record)
      record.dig("lookup", "status") == "one" && record.dig("lookup", "external_keys") == [ record["external_key"] ]
    end

    # Whether the card's name is among the first +count+ of a ranking the record holds.
    #
    # @param record [Hash] a scored record
    # @param ranking [String] the record key of the ranking, such as `final_candidates`
    # @param count [Integer] how many places count
    # @return [Boolean]
    def in_top?(record, ranking, count) = Array(record[ranking]).first(count).include?(record["name"])

    # Phase 0's committed fixtures as records: its OCR text, its lookup and its name-only ranking.
    def phase0(truth, ocr_results, name_matches)
      matches = name_matches.fetch("matches").to_h { [ it["file"], it ] }
      ocr_results.fetch("results").filter_map do |result|
        truth[result["file"]]&.merge(result.slice("file", "name_text", "collector_text", "lookup"),
          "name_candidates" => matches.dig(result["file"], "candidates").to_a.map { it["card_name"] })
      end
    end

    # Any run's text read again through MTG::Reading: the parsed line, the lookup, both rankings and the time
    # the lookup took on this machine.
    def rescore(truth, results)
      results.filter_map do |result|
        next unless truth.key?(result["file"])

        started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        reading = MTG::Reading.new(name_text: result["name_text"].to_s, collector_text: result["collector_text"].to_s).resolve
        lookup_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round(2)
        truth[result["file"]].merge(result.slice("file", "name_text", "collector_text", "ms", "user_agent", "captured_at", "outline", "detect_ms", "warp_ms"),
          "parsed" => reading.collector_line.to_h.to_h { |key, value| [ key.to_s, value.is_a?(Symbol) ? value.to_s : value ] },
          "lookup" => { "status" => LOOKUP_STATUSES.fetch(reading.collector_status), "external_keys" => reading.collector_entries.map(&:external_key) },
          "lookup_ms" => lookup_ms, "name_candidates" => identity_names(reading.name_candidates.map(&:identity_id)),
          "final_candidates" => reading.candidates.map { it.entry.name })
      end
    end

    # One line of the rates spec 009's tuning compares (AC-6.2–AC-6.4, AC-6.6), each with its sample size.
    def headline(records)
      set_line = records.select { SET_LINE_ERAS.include?(it["era"]) }
      foils, plain = set_line.partition { it["foil"] }
      found = records.select { it.key?("outline") }
      [ "right card first #{rate(records) { in_top?(it, "final_candidates", 1) }}", "top 3 #{rate(records) { in_top?(it, "final_candidates", 3) }}",
        "exact printing #{rate(set_line) { printing_identified?(it) }} (foils #{rate(foils) { printing_identified?(it) }}, " \
        "non-foils #{rate(plain) { printing_identified?(it) }})", "name read #{rate(records) { name_read?(it) }}",
        ("outline found #{rate(found) { it["outline"] == "found" }}" if found.any?) ].compact.join("; ")
    end

    # The hits among some records as a {Rate}.
    #
    # @param rows [Array<Hash>]
    # @yieldreturn [Boolean] whether a row is a hit
    # @return [Rate]
    def rate(rows, &) = Rate.new(hits: rows.count(&), total: rows.size)

    # [gained, lost]: files whose raw name strip read the name in one run and not in the other (AC-6.4).
    def name_read_changes(before, after)
      was = before.to_h { [ it["file"], name_read?(it) ] }
      now = after.to_h { [ it["file"], name_read?(it) ] }
      [ now.select { |file, read| read && !was[file] }.keys, now.select { |file, read| !read && was[file] }.keys ]
    end

    # Spec 009 AC-6.5: the separator read between set code and language, tallied by the card's real finish.
    def foil_markers(results, truth)
      known = Catalog::Set.where(collectible_type: "mtg").pluck(:code).to_set(&:upcase)
      results.filter_map do |result|
        next unless (record = truth[result["file"]])

        line = MTG::CollectorLine.set_line(result["collector_text"].to_s.unicode_normalize(:nfkc).upcase, known)
        [ record["foil"] ? "foil" : "non-foil", line ? line[:marker].to_s.presence || "(none)" : "(no set line)" ]
      end.tally
    end

    # Spec 009 AC-9.1: the live sitting's cards that an earlier corpus already used, by card name.
    def overlaps(fresh, earlier)
      fresh.flat_map do |card|
        earlier.flat_map do |label, photos|
          photos.select { it["name"] == card["name"] }.map do |old|
            "#{card["file"]} #{card["name"]} is #{label} #{old["file"]} (#{old["external_key"] == card["external_key"] ? "the same printing" : "another printing"})"
          end
        end
      end
    end

    # The names of catalog identities, in the order of the ids given.
    #
    # @param ids [Array<Integer>] `catalog_identity_id` values
    # @return [Array<String>]
    # @raise [KeyError] for an id that has no identity
    def identity_names(ids)
      names = Catalog::Identity.where(id: ids).pluck(:id, :name).to_h
      ids.map { names.fetch(it) }
    end

    # Ground truth for a manifest the committed ground_truth.json doesn't cover (a tuning run, AC-6.1), built
    # as spec 005 built it. The manifest has no quoted or comma-bearing values, so a split is enough.
    def ground_truth(manifest_text)
      header, *lines = manifest_text.lines.map(&:strip).reject(&:empty?)
      keys = header.split(",").map(&:strip)
      lines.map { keys.zip(it.split(",", -1).map(&:strip)).to_h }.each_with_object({ "photos" => [], "errors" => [] }) do |row, truth|
        entries = Catalog::Entry.where(collectible_type: "mtg").includes(:set)
          .printed_as(set_code: row["set"], number: row["number"], language: "en").to_a
        next truth["errors"] << row.merge("problem" => entries.empty? ? "none" : "ambiguous") unless entries.one?

        truth["photos"] << truth_record(row, entries.first)
      end
    end

    # One manifest row and its catalog entry as a ground-truth record, shaped like `ground_truth.json`'s photos.
    #
    # @param row [Hash] the manifest row
    # @param entry [Catalog::Entry] the printing the row names
    # @return [Hash]
    def truth_record(row, entry)
      printing = MTG::Printing.find_by!(catalog_entry_id: entry.id)
      { "file" => row["file"], "name" => entry.name, "name_bar" => printing.faces.first.fetch("name"), "set_code" => entry.set.code,
        "collector_number" => entry.number, "external_key" => entry.external_key,
        "era" => row["era"].presence || era_for(entry.released_on || entry.set.released_on), "foil" => row["foil"].to_s.casecmp?("yes"),
        "finish" => row["finish"].presence || (row["foil"].to_s.casecmp?("yes") ? "foil" : "nonfoil"),
        "borderless_or_showcase" => printing.border_color == "borderless" || printing.variant_tags.include?("showcase") }
    end

    # The era a printing falls in, by its release date: before Magic 2015, up to March of the Machine, or later.
    #
    # @param released_on [Date]
    # @return [String] "pre-M15", "M15–ONE" or "MOM+"
    def era_for(released_on)
      if released_on < M15_RELEASE then "pre-M15"
      elsif released_on < MOM_RELEASE then "M15–ONE"
      else "MOM+"
      end
    end
  end
end

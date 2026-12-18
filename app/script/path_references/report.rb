# The report of a run (spec 097 decision 1, the Contracts, AC-3.7 and AC-3.8): counts per kind and per folder, the
# exempt documents' references that would have been moved, the stale `KEPT` entries and the section "outside the sweep".
# It only prints what `Check` found; the findings and the exit status are the `Result`'s, so the report and the exit
# status can't disagree.
#
# Why it is what it is:
# * The counts are per kind and per folder because the maintainer reads the move's damage by area (decision 1); the
#   folders are the swept ones, so a count outside them can't hide in a total.
# * The exempt documents' would-be-moved references are listed, not only counted (Gate A ruling 1, AC-3.7), so the
#   maintainer can rule on the frame those documents are written in afterwards.
# * "Outside the sweep" is its own section with a count per file, `.claude/rules/` and `.claude/skills/` first, and is
#   usable alone (Gate A ruling 2, AC-3.8): agents act on those files, and the coordinator takes the list to the
#   maintainer. The order is `Result#outside_sweep`'s, so the counts and the list come from one array.
# * A stale `KEPT` entry is always named: it is the one finding that points at the script's own list, not a document.
return if defined?(PathReferences::Report)

module PathReferences
  # Formats a {Result} as text.
  class Report
    # Each kind of verdict, in the order the report prints them, with the words it prints.
    KINDS = {
      ok: "ok", pinned: "pinned", pattern: "pattern", history: "history", exempt: "exempt", kept: "kept", moved: "moved",
      moved_with_line: "moved, with a line", gone: "gone", ambiguous: "ambiguous"
    }.freeze

    # The findings `--list` prints in full: what stops the script, in the order it prints them, with their headings.
    LISTED = { moved: "Moved", moved_with_line: "Moved, with a line", gone: "Gone", ambiguous: "Ambiguous" }.freeze

    # @param result [Result]
    def initialize(result)
      @result = result
    end

    # @param list [Boolean] whether to print every finding after the counts: the references that stop the script, the
    #   exempt documents' would-be-moved references and the references outside the sweep, each as `file:line`
    # @return [String] the report, ending in a newline
    def to_s(list: false)
      sections = [ "Path references (spec 097)", by_kind, by_folder, stale, exempt_summary, outside_summary ]
      sections += [ findings_lists, exempt_list, outside_list ] if list
      "#{sections.compact.join("\n\n")}\n"
    end

    private

    def counts = @counts ||= @result.counts

    def by_kind
      rows = KINDS.map { |kind, name| [ name, counts[kind] ] } + [ [ "stale KEPT entries", counts[:stale_kept] ] ]
      width = rows.map { it.first.length }.max
      [ "By kind (swept documents)", *rows.map { |name, count| "  #{name.ljust(width)}  #{count}" } ].join("\n")
    end

    def by_folder
      rows = SWEPT.map do |folder|
        tally = @result.findings.select { in_folder?(it.reference.file, folder) }.map(&:verdict).tally
        [ folder, KINDS.filter_map { |kind, name| "#{name} #{tally[kind]}" if tally[kind] }.join(", ").then { it.empty? ? "no references" : it } ]
      end
      width = rows.map { it.first.length }.max
      [ "By folder", *rows.map { |folder, text| "  #{folder.ljust(width)}  #{text}" } ].join("\n")
    end

    def in_folder?(file, folder) = folder.end_with?("/") ? file.start_with?(folder) : file == folder

    def stale
      return if @result.stale_kept.empty?

      [ "Stale KEPT entries (an entry whose count doesn't match, or that matches nothing, or names a token that was never a finding)",
        *@result.stale_kept.map { "  #{it.file}: #{it.token} (count #{it.count}, context #{it.context.inspect}): #{it.reason}" } ].join("\n")
    end

    def exempt_summary
      count = @result.would_be_moved.size
      "Exempt documents: #{count} #{count == 1 ? 'reference' : 'references'} would have been moved (--list prints them)"
    end

    # The two folders that carry the agent's own instructions are always named, with a 0 when the move left nothing
    # to fix there, so a clean result can be read off the report (AC-3.8).
    FIRST_FOLDERS = %w[app/.claude/rules/ app/.claude/skills/].freeze

    def outside_summary
      per_file = @result.outside_sweep.map { it.reference.file }.tally
      zero_lines = FIRST_FOLDERS.reject { |folder| per_file.keys.any? { it.start_with?(folder) } }
      return "Outside the sweep (reported, never changed): nothing the move broke\n#{zero_lines.map { "  0  #{it}" }.join("\n")}" if per_file.empty?

      width = per_file.values.map { it.to_s.length }.max
      [ "Outside the sweep (reported, never changed): #{@result.outside_sweep.size} references in #{per_file.size} files",
        *zero_lines.map { "  #{'0'.rjust(width)}  #{it}" },
        *per_file.map { |file, count| "  #{count.to_s.rjust(width)}  #{file}" } ].join("\n")
    end

    def findings_lists
      LISTED.filter_map do |verdict, heading|
        found = @result.findings.select { it.verdict == verdict }
        next if found.empty?

        [ "#{heading} (#{found.size})", *found.map { "  #{line_for(it)}" } ].join("\n")
      end.join("\n\n").then { it.empty? ? nil : it }
    end

    def exempt_list
      return if @result.would_be_moved.empty?

      [ "Exempt documents' references that would have been moved (#{@result.would_be_moved.size})",
        *@result.would_be_moved.map { "  #{line_for(it)}" } ].join("\n")
    end

    def outside_list
      return if @result.outside_sweep.empty?

      [ "Outside the sweep: references (#{@result.outside_sweep.size})",
        *@result.outside_sweep.map { "  #{line_for(it, verdict: true)}" } ].join("\n")
    end

    # `file:line: token -> place`; with `verdict: true`, `file:line: verdict: token -> place`.
    def line_for(finding, verdict: false)
      reference = finding.reference
      kind = verdict ? "#{finding.verdict}: " : ""
      "#{reference.file}:#{reference.line}: #{kind}#{reference.token}#{" -> #{finding.place}" if finding.place}"
    end
  end
end

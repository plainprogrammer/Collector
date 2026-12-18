# Finds, and fixes, the path references that #480's move of the Rails app into app/ broke in the documents (spec 097,
# issue #482). A one-time tool, not a bin/ci step (decision 6): its rule is tied to one commit, the move's, and as a
# permanent check it would fail an unrelated pull request each time a file named in a frozen spec is deleted. Run as
# `ruby script/path_references/check.rb [--list] [--rewrite [--only PREFIX] [--form link|path|address]]` from app/.
# Standard library only, like script/old_name/check.rb, whose layout this follows; the rule's parts are in this folder:
# the tokenizer (decision 2), the layout and the verdicts (decisions 3 and 4), the report and the rewrite (decision 5).
return if defined?(PathReferences::Check)

require "open3"
require "optparse"
require "pathname"
require_relative "tokenizer"
require_relative "layout"
require_relative "verdict"
require_relative "report"
require_relative "rewrite"

module PathReferences
  # One path found in a document (decision 2). Every path is repository-relative.
  #
  # `form` is `:link`, `:path` or `:address`; `token` is the exact text a rewrite replaces and `column` its 0-based
  # offset in the line; `rev` is the revision split off a pointer (`0123abc^`, `v0.2.1`, `HEAD`, `origin/main`) or, for
  # an address, the ref after `blob/` or `tree/`, else nil; `path` is the path part, `suffix` a `:N` or `:N-M` and
  # `fragment` a `#...`, each nil when absent.
  Reference = Data.define(:file, :line, :column, :form, :token, :rev, :path, :suffix, :fragment)

  # The verdict on one reference (decision 4). `verdict` is `:ok`, `:pinned`, `:pattern`, `:exempt`, `:kept`,
  # `:history`, `:moved`, `:moved_with_line`, `:gone` or `:ambiguous`; `place` is the current place of a moved
  # reference, else nil (a repository-relative path with no trailing slash).
  Finding = Data.define(:reference, :verdict, :place)

  # What a run found: the findings of the swept documents, the `KEPT` entries that no longer hold, and, for the
  # report, the references of the documents outside the sweep and the exempt documents' references that would have
  # been `:moved`.
  Result = Data.define(:findings, :stale_kept, :outside_sweep, :would_be_moved)

  # (Reopened so the constants below belong to `Result`: inside the `Data.define` block they would land on the module.)
  class Result
    # Every verdict that a finding can have.
    VERDICTS = %i[ok pinned pattern exempt kept history moved moved_with_line gone ambiguous].freeze

    # The verdicts that stop the script (the Contracts of spec 097): the move broke the reference and a hand ruling is
    # owed.
    BROKEN = %i[moved moved_with_line gone ambiguous].freeze

    # @return [Hash{Symbol => Integer}] the number of findings per verdict (every verdict is a key, 0 when none), plus
    #   `:stale_kept`, the number of `KEPT` entries that no longer hold
    def counts = VERDICTS.to_h { [ it, 0 ] }.merge(findings.map(&:verdict).tally).merge(stale_kept: stale_kept.size)

    # @return [Integer] 0, or 1 when any of `:moved`, `:moved_with_line`, `:gone`, `:ambiguous` or a stale `KEPT` entry
    #   is above 0 (the Contracts of spec 097)
    def exit_status = counts.values_at(*BROKEN, :stale_kept).any?(&:positive?) ? 1 : 0
  end

  # A document the sweep leaves alone, with why (decision 1).
  Exemption = Data.define(:path, :reason)

  # A hand ruling to leave one reference as it is (decision 6): the file, a piece of the line's text, the token, how
  # many occurrences it covers and why.
  Kept = Data.define(:file, :context, :token, :count, :reason)

  # What is swept, and so rewritten where the move broke a reference (decision 1): the folders and the two root documents.
  # Every other tracked `.md` file is only reported, under "outside the sweep".
  SWEPT = %w[app/docs/specs/ app/docs/adr/ app/docs/architecture/ app/.claude/memory/ docs/roadmap.md docs/north-star.md].freeze

  # The documents the sweep leaves alone (decision 1, Gate A ruling 1): counted and reported, never changed. A path ending
  # in `/` is a folder. #480 wrote or rewrote the first two for the new layout, and their bare names of root files are
  # written in the repository's frame on purpose; the third holds the rule's own examples, which a rewrite would corrupt.
  EXEMPT = [
    Exemption.new(path: "app/docs/specs/095-move-app-into-app/",
      reason: "written for the new layout by #480 (decision 1)"),
    Exemption.new(path: "app/docs/specs/096-thin-root/",
      reason: "written by #481 after the move, in the new layout: its bare names of root files (`.githooks`, `docs/repository-layout.md`) " \
              "were never broken by the move, and its plan says paths are relative to app/ (decision 1, ruled with #481's landing)"),
    Exemption.new(path: "app/docs/architecture/release-and-deploy.md",
      reason: "written for the new layout by #480; the tool can't make it consistent, since app.yml, a root file #480 created, " \
              "is history by decision 4 and would stay bare beside a rewritten ../orca.yaml (decision 1, Gate A ruling 1)"),
    Exemption.new(path: "app/docs/specs/097-path-references/",
      reason: "holds the rule's own examples (ci.yml:136, orca.yaml), which a rewrite would corrupt (decision 1)")
  ].freeze

  # The hand rulings (decision 6): a reference left as it is, on purpose. Filled in once the first report has been read.
  KEPT = [
    # The specs index's rows for 092 and 095 were written by #480 after the move: they name the old workflow on purpose
    # ("where it names `ci.yml`: 095 (... `app.yml`)") and the root's files in the repository's frame ("the repository
    # root's `.github/`"), the same reason that puts spec 095's folder on EXEMPT.
    Kept.new(file: "app/docs/specs/README.md", context: "Where it names `ci.yml`", token: "ci.yml", count: 2,
      reason: "the 001 and 012 rows say what 095 changes where those specs name the old workflow (written after the move)"),
    Kept.new(file: "app/docs/specs/README.md", context: "where they name `ci.yml`", token: "ci.yml", count: 1,
      reason: "the 095 row says what it supersedes in specs 001 and 012, which name the old workflow (written after the move)"),
    *%w[.github/ .githooks/ orca.yaml .worktreeinclude].flat_map do |token|
      [ "the repository root's `.github/`", "also the root's `.github/`" ].map do |context|
        Kept.new(file: "app/docs/specs/README.md", context:, token:, count: 1,
          reason: "the 092 and 095 rows name the root's files in the repository's frame; the sentence says \"root\" (written after the move)")
      end
    end,
    # Line numbers of the old workflow that a verification file cites for a commit, or quotes as a stale citation (decision
    # 4.7): `app.yml`'s lines are not the old file's, no line number is written here that nobody checked, and each of these
    # is a statement about the state at a commit, true for that commit. `7707a54` and `e8f04ba2` are the commits they name.
    Kept.new(file: "app/docs/specs/031-upgrade-from-previous-release/verification.md", context: "for example `ci.yml:136-138`",
      token: "ci.yml:136-138", count: 1, reason: "an example of the area doc's line citations, in a sentence about what was not checked then"),
    Kept.new(file: "app/docs/specs/031-upgrade-from-previous-release/verification.md", context: "`ci.yml:137` (`timeout-minutes: 12`)",
      token: "ci.yml:137", count: 1, reason: "the line the author looked at at commit 7707a54, written as a record"),
    Kept.new(file: "app/docs/specs/084-version-and-licence-in-app/verification.md", context: "Digest artifact retention",
      token: "ci.yml:206", count: 1, reason: "a quoted citation the sentence says was already out of date"),
    Kept.new(file: "app/docs/specs/084-version-and-licence-in-app/verification.md", context: "are correct at `e8f04ba2`",
      token: "ci.yml:160-163", count: 1, reason: "correct at commit e8f04ba2, which the sentence names"),
    Kept.new(file: "app/docs/specs/084-version-and-licence-in-app/verification.md", context: "are correct at `e8f04ba2`",
      token: "ci.yml:202-205", count: 1, reason: "correct at commit e8f04ba2, which the sentence names"),
    # A verification file's RSpec output quotes the workflow's name as the example group printed it; the record stays.
    Kept.new(file: "app/docs/specs/014-active-storage-vips/verification.md", context: "  .github/workflows/ci.yml",
      token: ".github/workflows/ci.yml", count: 1,
      reason: "the example group's printed name inside a recorded RSpec output block")
  ].freeze

  # Reads the swept documents and gives a verdict on each reference in them.
  #
  # Reading is the one place the script opens files, and it opens a tracked `.md` file only: every other path is learned
  # from Git's lists, and a path under `.kamal/`, `deploy/` or `storage/` or a `.env*` file or `config/master.key` is
  # skipped before the reader is called, tracked or not (AC-1.12, spec 095's off-limits list).
  class Check
    # Folders that are never read, wherever they sit in the tree (AC-1.12).
    UNREADABLE_FOLDERS = %w[.kamal deploy storage].freeze

    # The documents the report puts first among those outside the sweep: agents act on them (Gate A ruling 2).
    OUTSIDE_FIRST = %w[app/.claude/rules/ app/.claude/skills/].freeze

    # The verdicts a document on the exempt list takes instead: what had not been decided before step 4 (decision 4), so
    # never `ok`, `pinned`, `pattern` or `ambiguous`.
    EXEMPTABLE = %i[history moved moved_with_line gone].freeze

    # The verdicts a `KEPT` entry may cover (decision 4.5): what steps 3, 6 and 7 would have called a finding.
    KEEPABLE = %i[moved moved_with_line gone ambiguous].freeze

    # @return [String] the repository's root
    attr_reader :repository_root

    # @return [#call] reads the text of the file at an absolute path
    attr_reader :reader

    # @param repository_root [String] the repository's root (the folder above app/)
    # @param reader [#call] reads the text of the file at an absolute path; the examples watch it
    # @param exempt [Array<Exemption>]
    # @param kept [Array<Kept>]
    def initialize(repository_root, reader: File.method(:read), exempt: EXEMPT, kept: KEPT)
      @repository_root = repository_root
      @reader = reader
      @exempt = exempt
      @kept = kept
    end

    # The layout of the repository: the tree before the move and the tree now.
    #
    # @return [Layout]
    # @raise [NoMoveCommit] when `.git-blame-ignore-revs` or the commit it names is missing
    def layout = @layout ||= Layout.new(@repository_root, Layout.move_sha(@repository_root, @reader))

    # @return [Array<String>] the tracked `.md` files that may be read (not a symbolic link, whose target is read once),
    #   repository-relative, in Git's order
    def markdown_files = layout.tracked_files.select { it.end_with?(".md") && !unreadable?(it) && !layout.symlinks.include?(it) }

    # @return [Array<String>] the files of {#markdown_files} that are swept (decision 1)
    def swept_files = markdown_files.select { swept?(it) }

    # Reads every tracked `.md` file once and judges its references: the swept documents into `findings` (exempt and
    # kept rulings applied), the others into `outside_sweep` (only what the move broke).
    #
    # Opens each file through the reader and nothing else; run it twice and it gives the same answer.
    #
    # @return [Result]
    # @raise [NoMoveCommit] when the move commit can't be found
    def call
      findings = []
      would_be_moved = []
      outside_sweep = []
      lines = {}
      markdown_files.each do |file|
        text = read(file) or next
        judged = references(file, text).map { verdict.call(it) }
        if swept?(file)
          lines[file] = text.lines
          judged.each { |finding| findings << exempt(finding, would_be_moved) }
        else
          outside_sweep.concat(judged.select { Result::BROKEN.include?(it.verdict) })
        end
      end
      stale = apply_kept(findings, lines)
      Result.new(findings:, stale_kept: stale, outside_sweep: outside_first(outside_sweep), would_be_moved:)
    end

    private

    def verdict = @verdict ||= Verdict.new(layout)

    # The text of a tracked file, or nil when it is deleted from this checkout (nothing to judge).
    def read(file)
      @reader.call(File.join(@repository_root, file))
    rescue Errno::ENOENT
      nil
    end

    def references(file, text)
      Tokenizer.call(file, text, top_level: layout.top_level, renamed_basenames: layout.renamed_basenames)
    end

    def swept?(file) = SWEPT.any? { it.end_with?("/") ? file.start_with?(it) : file == it }

    # A path under a folder that is never read, a `.env*` file or the master key (AC-1.12).
    def unreadable?(path)
      *folders, name = path.split("/")
      folders.intersect?(UNREADABLE_FOLDERS) || name.start_with?(".env") || path == "config/master.key" || path.end_with?("/config/master.key")
    end

    # Decision 4.4: a document on the list takes `:exempt` for what the earlier steps hadn't decided; what it would have
    # been, when that is `:moved`, is kept for the report (AC-1.15, AC-3.7).
    def exempt(finding, would_be_moved)
      return finding unless EXEMPTABLE.include?(finding.verdict) && exempt?(finding.reference.file)

      would_be_moved << finding if %i[moved moved_with_line].include?(finding.verdict)
      Finding.new(reference: finding.reference, verdict: :exempt, place: nil)
    end

    def exempt?(file) = @exempt.any? { it.path.end_with?("/") ? file.start_with?(it.path) : file == it.path }

    # Decision 4.5 and 6: an entry covers the references of its file, on the lines that hold its context, whose text is
    # its token; it applies only if their number is its count and every one is a verdict a hand ruling can keep. An entry
    # that doesn't hold is stale and changes nothing. Relabels `findings` in place and returns the stale entries.
    def apply_kept(findings, lines)
      @kept.reject do |entry|
        indexes = findings.each_index.select { matches?(findings[it], entry, lines) }
        holds = indexes.size == entry.count && indexes.all? { KEEPABLE.include?(findings[it].verdict) }
        indexes.each { findings[it] = Finding.new(reference: findings[it].reference, verdict: :kept, place: nil) } if holds
        holds
      end
    end

    def matches?(finding, entry, lines)
      reference = finding.reference
      reference.file == entry.file && reference.token == entry.token && lines.fetch(entry.file)[reference.line - 1].include?(entry.context)
    end

    # Rules and skills first, then Git's order (a stable sort).
    def outside_first(findings)
      findings.each_with_index.sort_by { |finding, index| [ OUTSIDE_FIRST.any? { finding.reference.file.start_with?(it) } ? 0 : 1, index ] }.map(&:first)
    end
  end

  # The call is wrong (a flag, a prefix or a form); the message says how.
  class UsageError < StandardError; end

  # The forms `--form` takes (decision 2).
  FORMS = %w[link path address].freeze

  # The command line: `ruby script/path_references/check.rb [--list] [--rewrite [--only PREFIX]... [--form FORM]]`.
  #
  # Prints the report, or with `--rewrite` the number of references changed, and gives the exit status of the Contracts:
  # 0 when nothing the move broke is left, 1 when any of `moved`, `moved, with a line`, `gone`, `ambiguous` or a stale
  # `KEPT` entry is above 0, and 2 for a call that can't be run (an unknown flag, a prefix that matches no swept file, a
  # form other than `link`, `path` or `address`, or no move commit). A rewrite that ran gives 0.
  #
  # @param argv [Array<String>] the flags
  # @param out [IO] where the report goes
  # @param root [String, nil] the repository's root; nil asks Git (`git rev-parse --show-toplevel`)
  # @param exempt [Array<Exemption>]
  # @param kept [Array<Kept>]
  # @param err [IO] where a message about an invalid call goes (so a report sent to a file stays a report)
  # @return [Integer] the exit status
  def self.main(argv, out: $stdout, root: nil, exempt: EXEMPT, kept: KEPT, err: $stderr)
    options = parse_options(argv)
    check = Check.new(root || repository_root, exempt:, kept:)
    if options[:rewrite]
      check_prefixes(check, options[:only])
      changed = Rewrite.new(check).call(only: options[:only], form: options[:form])
      out.puts "Changed #{changed} #{changed == 1 ? 'reference' : 'references'}."
      return 0
    end

    result = check.call
    out.print Report.new(result).to_s(list: options[:list])
    result.exit_status
  rescue UsageError, OptionParser::ParseError, NoMoveCommit, GitFailed => error
    err.puts "path_references: #{error.message}"
    2
  end

  # @api private
  def self.parse_options(argv)
    options = { list: false, rewrite: false, only: [], form: nil }
    parser = OptionParser.new
    parser.require_exact = true
    parser.on("--list") { options[:list] = true }
    parser.on("--rewrite") { options[:rewrite] = true }
    parser.on("--only PREFIX") { options[:only] << it }
    parser.on("--form FORM") do |form|
      raise UsageError, "--form takes #{FORMS.join(', ')} (got #{form.inspect})" unless FORMS.include?(form)

      options[:form] = form.to_sym
    end
    stray = parser.parse(argv)
    raise UsageError, "unexpected argument #{stray.first.inspect}" unless stray.empty?
    raise UsageError, "--only and --form limit a --rewrite" if !options[:rewrite] && (options[:only].any? || options[:form])
    raise UsageError, "--rewrite changes files and prints a count; --list belongs to a report run" if options[:rewrite] && options[:list]

    options
  end

  # A prefix that matches no swept file is an invalid call, not a silent rewrite of nothing.
  # @api private
  def self.check_prefixes(check, prefixes)
    swept = check.swept_files
    prefixes.each do |prefix|
      raise UsageError, "--only #{prefix}: no swept document starts with it" if swept.none? { it.start_with?(prefix) }
    end
  end

  # The repository's root from the folder the script runs in, with the variables of an enclosing hook cleared.
  # @api private
  def self.repository_root
    out, err, status = Open3.capture3(Layout::GIT_ENV, "git", "rev-parse", "--show-toplevel")
    raise UsageError, "not inside a Git repository: #{err.strip}" unless status.success?

    out.strip
  end

  private_class_method :parse_options, :check_prefixes, :repository_root
end

exit PathReferences.main(ARGV) if $PROGRAM_NAME == __FILE__

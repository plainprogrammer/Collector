# Finds, and fixes, the path references that #480's move of the Rails app into app/ broke in the documents (spec 097,
# issue #482). A one-time tool, not a bin/ci step (decision 6): its rule is tied to one commit, the move's, and as a
# permanent check it would fail an unrelated pull request each time a file named in a frozen spec is deleted. Run as
# `ruby script/path_references/check.rb [--list] [--rewrite [--only PREFIX] [--form link|path|address]]` from app/.
# Standard library only, like script/old_name/check.rb, whose layout this follows; the rule's parts are in this folder:
# the tokenizer (decision 2), the layout and the verdicts (decisions 3 and 4), the report and the rewrite (decision 5).
return if defined?(PathReferences::Check)

require "open3"
require "pathname"
require_relative "tokenizer"
require_relative "layout"
require_relative "verdict"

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
  Result = Data.define(:findings, :stale_kept, :outside_sweep, :would_be_moved) do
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

  # The documents the sweep leaves alone (decision 1). Filled in with the check.
  EXEMPT = [].freeze

  # The hand rulings (decision 6). Filled in once the first report has been read.
  KEPT = [].freeze

  # Reads the swept documents and gives a verdict on each reference in them.
  class Check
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

    # @return [Result]
    def call = raise(NotImplementedError, "PathReferences::Check#call")
  end

  # Fixes the `:moved` references a check found, by column, and writes the files (decision 5).
  class Rewrite
    # @param check [Check]
    def initialize(check)
      @check = check
    end

    # @param only [Array<String>] repository-relative path prefixes the rewrite is limited to (all when empty)
    # @param form [Symbol, nil] `:link`, `:path` or `:address` to limit it to one form
    # @return [Integer] the number of tokens changed
    def call(only: [], form: nil) = raise(NotImplementedError, "PathReferences::Rewrite#call")
  end

  # The command line.
  #
  # @param argv [Array<String>] the flags
  # @param out [IO] where the report goes
  # @param root [String, nil] the repository's root; nil asks Git (`git rev-parse --show-toplevel`)
  # @param exempt [Array<Exemption>]
  # @param kept [Array<Kept>]
  # @return [Integer] the exit status
  def self.main(argv, out: $stdout, root: nil, exempt: EXEMPT, kept: KEPT) = raise(NotImplementedError, "PathReferences.main")
end

exit PathReferences.main(ARGV) if $PROGRAM_NAME == __FILE__

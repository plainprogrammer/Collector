# The verdict on one reference (spec 097 decision 4), the first rule that applies deciding: pinned, pattern, ok (or
# ambiguous), then the reading of the reference as it was before the move: moved, gone or history. The exempt and kept
# rulings (steps 4 and 5) are applied by `Check`, which knows the document list and the hand rulings, never here.
#
# Why each rule is what it is:
# * Pinned first (4.1): a path after `<rev>:` or on a branch address whose ref isn't `main` is right for its revision and
#   wrong to "fix"; every retirement pointer is one. The tokenizer split the revision off; here it only decides.
# * Pattern second (4.2): a token for many paths is neither right nor wrong.
# * A reference is ok when it resolves now (4.3), in its frame (decision 3): a link from the folder of its document, a
#   bare path from `app/` in an app document and from the repository root in a root document, an address from the root.
#   "Exists" is Git's tracked list, never the disk.
# * One exception, in a root document: a bare path that resolves at the root now, while the same path also existed before
#   the move and is tracked under `app/`, is ambiguous (`README.md` once #481 adds a root one): the old meaning was the
#   app's file, so it is a finding for a hand ruling, not a pass.
# * Otherwise the reference is read as it was before the move (4.6): the same text in the old layout, where an app
#   document sat at its path without `app/` and a root document sat where it is, and a bare `ci.yml` is the renamed
#   file's old path. P0 that never existed is history (already wrong before the move, left); P0 that existed with no
#   current place is gone (a finding); otherwise it is moved, and the current place is where to point it.
# * A moved reference with a line suffix on a file the move renamed is moved_with_line (4.7): `app.yml`'s line numbers
#   aren't the old file's, so the script never rewrites a line number; a person decides it.
return if defined?(PathReferences::Verdict)

require "pathname"

module PathReferences
  # Judges one {Reference} against a {Layout}.
  class Verdict
    # @param layout [Layout]
    def initialize(layout)
      @layout = layout
    end

    # @param reference [Reference]
    # @return [Finding] with verdict `:pinned`, `:pattern`, `:ok`, `:ambiguous`, `:history`, `:gone`, `:moved` or
    #   `:moved_with_line`. `place` is set for the moved ones: the repository-relative current place of the path, with no
    #   trailing slash (the reference keeps its own)
    def call(reference)
      return finding(reference, :pinned) if pinned?(reference)
      return finding(reference, :pattern) if Tokenizer.pattern?(reference.token)

      now = path_now(reference)
      return finding(reference, ambiguous?(reference) ? :ambiguous : :ok) if now && @layout.tracked?(now)

      read_before_the_move(reference)
    end

    private

    def finding(reference, verdict, place = nil) = Finding.new(reference:, verdict:, place:)

    # Decision 4.1: a revision in front of a path, or an address whose ref isn't the branch `main`.
    def pinned?(reference) = !reference.rev.nil? && !(reference.form == :address && reference.rev == "main")

    def app_document?(file) = file.start_with?("app/")

    # Where the reference points now (decision 3): a link from the folder of its document, a bare path from `app/` in an
    # app document and from the repository root in a root document, an address from the root. Nil when it leaves the
    # repository.
    def path_now(reference)
      case reference.form
      when :link then link_path(File.dirname(reference.file), reference.path)
      when :path then clean(app_document?(reference.file) ? File.join("app", reference.path) : reference.path)
      else clean(reference.path)
      end
    end

    # Where the same text pointed before the move (decision 4.6): an app document sat at its path without `app/`, a root
    # document sat where it is, a bare path started at the old root, and a bare `ci.yml` is the renamed file's old path.
    def path_before(reference)
      case reference.form
      when :link then link_path(File.dirname(reference.file.delete_prefix("app/")), reference.path)
      when :path then clean(@layout.renamed_basenames.fetch(reference.path, reference.path))
      else clean(reference.path)
      end
    end

    # A link resolves from its document's folder; one with a leading `/` from the repository's root.
    def link_path(folder, path) = clean(path.start_with?("/") ? path : File.join(folder, path))

    # The cleaned repository-relative path, or nil when it leaves the repository.
    def clean(path)
      cleaned = Pathname.new(path.delete_prefix("/")).cleanpath.to_s
      cleaned unless cleaned == ".." || cleaned.start_with?("../")
    end

    # Decision 4.3's exception: a bare path in a root document that resolves at the root and, as it existed before the move,
    # is tracked under `app/` too.
    def ambiguous?(reference)
      reference.form == :path && !app_document?(reference.file) &&
        @layout.existed_before?(reference.path) && @layout.tracked?("app/#{reference.path.chomp('/')}")
    end

    # Decisions 4.6 and 4.7: the same text in the layout before the move.
    def read_before_the_move(reference)
      old = path_before(reference)
      return finding(reference, :history) unless old && @layout.existed_before?(old)

      place = @layout.current_place(old)
      return finding(reference, :gone) unless place

      renamed = reference.suffix && Layout::RENAMES.key?(old)
      finding(reference, renamed ? :moved_with_line : :moved, place)
    end
  end
end

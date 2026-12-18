# Finds the path references in one document's text (spec 097 decision 2). One function, `Tokenizer.call`, with its own
# examples in spec/script/path_references/tokenizer_spec.rb; it reads text only and knows nothing of the repository, so
# the verdict rules (verdict.rb) and the rewrite can't disagree about what a reference is.
#
# Why each rule is what it is:
# * Three forms only (decision 2): a Markdown link target, a path in a code span or a fenced block, and a GitHub
#   `blob`/`tree` address. A path in plain prose isn't extracted, because the sentence around it can't be told from a
#   path without a prose parser; the verification records a search for what that misses (Gate A ruling 5).
# * A link target is a reference whatever its first segment is, because it resolves from the document's folder
#   (decision 3). A path in code is a reference only when its first segment is a top-level name of the tree before the
#   move, read from Git by the caller and never written down here, so `models/lot.rb` or `lot.rb` (not paths of the
#   repository) are left alone. A bare name with no slash counts only for a file (a name with a dot or a capital:
#   `orca.yaml`, `Gemfile`), because a bare `bin` or `docs` in a code span names a folder as a word, not a path.
# * A token that starts with `/` is not a reference: a `.dockerignore` line, a route, a container path.
# * A revision prefix (`0123abc^:`, `v0.2.1:`, `HEAD:`, `origin/main:`) is split off before the top-level test, so the
#   path after it is judged as a path, and the verdict can pin it (decision 4.1).
# * A token with `*`, `<`, `{`, `$`, `NNN`, `…` or `...` stands for many paths. The tokenizer keeps one whose first
#   segment is a top-level name, so the verdict can count it as `pattern`, and `Tokenizer.pattern?` is the test.
# * Columns are character offsets (the rewrite replaces by column, so a pinned and a moved token on one line stay
#   apart, decision 5).
return if defined?(PathReferences::Tokenizer)

require "set"

module PathReferences
  # Splits a document's text into `Reference`s.
  module Tokenizer
    GITHUB = "https://github.com/plainprogrammer/wyrmshoard"

    # A `blob` or `tree` address of this repository (decision 2.3): the ref is one segment, the path follows it, and an
    # optional `#fragment` ends it. An issue, a pull request or an address under the old repository name doesn't match.
    ADDRESS = %r{#{Regexp.escape(GITHUB)}/(?:blob|tree)/(?<ref>[^/\s)\]>`'"#?]+)/(?<path>[^\s)\]>`'"#?]+)(?<fragment>\#[^\s)\]>`'"]*)?}

    # A revision, then a colon, in front of a path (decision 4.1): a 7 to 40 digit hexadecimal SHA, a release tag, `HEAD`
    # or `origin/<branch>`, with an optional `^` for the parent.
    REVISION = %r{\A(?<rev>(?:\h{7,40}|v\d[\w.-]*|HEAD|origin/[^\s:^]+)\^?):(?<rest>.+)\z}

    # A `:N` or `:N-M` line suffix at the end of a token.
    LINE_SUFFIX = /(?<suffix>:\d+(?:-\d+)?)\z/

    # What stands for many paths (decision 2).
    PATTERN = /[*<{$…]|NNN|\.\.\./

    # A scheme at the start of a link target (decision 2.1), not read as one when digits follow (`ci.yml:136`).
    SCHEME = /\A[A-Za-z][A-Za-z0-9+.-]*:(?!\d)/

    # A fence line, which opens or closes a code block.
    FENCE = /\A\s*(?:```|~~~)/

    # One token of code: no whitespace, quotes, parentheses, brackets or backticks (decision 2.2).
    CODE_TOKEN = /[^\s"'()\[\]`]+/

    # The references of one document, in line then column order.
    #
    # @param file [String] the document's repository-relative path, carried on each reference
    # @param text [String] its contents
    # @param top_level [Set<String>] the first-level names of the tree before the move
    # @param renamed_basenames [Hash{String => String}] a bare basename the move renamed, to the file's old path
    #   (`"ci.yml" => ".github/workflows/ci.yml"`)
    # @return [Array<Reference>] links, paths in code and GitHub addresses; a revision prefix is split into `rev`
    def self.call(file, text, top_level:, renamed_basenames:)
      fenced = false
      text.each_line.with_index(1).flat_map do |raw, number|
        line = raw.chomp
        if line.match?(FENCE)
          fenced = !fenced
          next []
        end
        line_references(file, number, line, fenced, top_level, renamed_basenames)
      end
    end

    # @param token [String] a token as written, with its revision and line suffix
    # @return [Boolean] whether it stands for many paths (`*`, `<`, `{`, `$`, `NNN`, `…`, `...`)
    def self.pattern?(token) = token.match?(PATTERN)

    # @api private
    def self.line_references(file, number, line, fenced, top_level, renamed)
      addresses = line.to_enum(:scan, ADDRESS).map { Regexp.last_match }
      taken = addresses.map { it.begin(0)...it.end(0) }
      spans = fenced ? [ 0...line.length ] : code_spans(line)
      found = addresses.map { address_reference(file, number, it) }
      found += link_references(file, number, line, spans) unless fenced
      found += spans.flat_map { code_references(file, number, line, it, taken, top_level, renamed) }
      found.sort_by(&:column)
    end

    # The character ranges of the inline code spans of a line, except a span that is a link's whole label,
    # `[`docs/roadmap.md`](target)`: the label is display text for the link, which is the reference, and rewriting it would
    # show a path nobody wrote on purpose (found by the rewrite of spec 097's T11).
    # @api private
    def self.code_spans(line)
      line.to_enum(:scan, /(?<!`)(`+)(?!`)(.+?)(?<!`)\1(?!`)/).filter_map do
        match = Regexp.last_match
        label = match.begin(0).positive? && line[match.begin(0) - 1] == "[" && line[match.end(0), 2] == "]("
        match.begin(2)...match.end(2) unless label
      end
    end

    # @api private
    def self.address_reference(file, number, match)
      path = match[:path]
      fragment = match[:fragment]
      path = path.sub(/[.,;]+\z/, "") if fragment.nil?
      end_column = match.begin(:path) + path.length + fragment.to_s.length
      token = match.string[match.begin(0)...end_column]
      Reference.new(file:, line: number, column: match.begin(0), form: :address, token:, rev: match[:ref], path:, suffix: nil, fragment:)
    end

    # Link targets outside a code span: `](target`, up to a space or a closing parenthesis.
    # @api private
    def self.link_references(file, number, line, spans)
      line.to_enum(:scan, /\]\(([^)\s]*)/).filter_map do
        match = Regexp.last_match
        target = match[1]
        next if spans.any? { it.cover?(match.begin(0)) }
        next if target.empty? || target.start_with?("#") || target.match?(SCHEME) || target.start_with?(GITHUB)

        path, hash, fragment = target.partition("#")
        Reference.new(file:, line: number, column: match.begin(1), form: :link, token: target, rev: nil, path:, suffix: nil,
          fragment: hash.empty? ? nil : "#{hash}#{fragment}")
      end
    end

    # The tokens of one code span (or one fenced line) that are paths of the repository.
    # @api private
    def self.code_references(file, number, line, span, taken, top_level, renamed)
      body = line[span]
      body.to_enum(:scan, CODE_TOKEN).filter_map do
        match = Regexp.last_match
        column = span.begin + match.begin(0)
        next if taken.any? { it.cover?(column) }

        code_reference(file, number, column, match[0].sub(/[.,;]+\z/, ""), top_level, renamed)
      end
    end

    # One token cut into its revision, path and line suffix, or nil when it isn't a path of the repository.
    # @api private
    def self.code_reference(file, number, column, token, top_level, renamed)
      return if token.empty? || token.start_with?("/")

      rest = token
      suffix = rest[LINE_SUFFIX, :suffix]
      rest = rest.delete_suffix(suffix) if suffix
      revision = REVISION.match(rest)
      rest = revision[:rest] if revision
      return unless repository_path?(rest, top_level, renamed)

      Reference.new(file:, line: number, column:, form: :path, token:, rev: revision && revision[:rev], path: rest, suffix:, fragment: nil)
    end

    # Whether a code token names a path: its first segment is a top-level name (a file, when it has no slash), or it is
    # the bare basename of a file the move renamed.
    # @api private
    def self.repository_path?(path, top_level, renamed)
      first, rest = path.split("/", 2)
      return false if first.nil? || first.empty?
      return true if renamed.key?(path)
      return false unless top_level.include?(first)

      !rest.nil? || first.include?(".") || first.match?(/\A[A-Z]/)
    end

    private_class_method :line_references, :code_spans, :address_reference, :link_references, :code_references, :code_reference,
      :repository_path?
  end
end

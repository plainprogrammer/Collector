# Fixes the `:moved` references a check found (spec 097 decision 5): the text of the token and nothing else on its line.
# It takes its references from `Check#call`, the same findings the report prints, so the rule and the rewrite can't
# disagree about what is moved or where it moved to.
#
# Why each rule is what it is:
# * Tokens are replaced by their column, highest column first on a line: one line can hold the same path twice, once
#   after `git show <sha>^:` (pinned, right for its revision) and once as a live link, and a replacement by text would
#   change both (AC-2.4). Replacing the right-most first keeps the columns of the tokens still to do true.
# * Only `:moved` is rewritten. Pinned, history, pattern, exempt, kept and moved-with-a-line references are findings or
#   counts, never edits: `ci.yml:136` names a line of a file that has since changed, and a line number nobody checked is
#   worse than none (decision 4.7).
# * Every new token is written in its document's own frame (decisions 3 and 5): a link relative to the document, a bare
#   path from `app/` in an app document (so a root file or folder takes `../`) and from the repository root in a root
#   document (so a moved path takes `app/`), a branch address from the root. The bare basename of the renamed workflow
#   stays a name (`app.yml`), so no folder is added.
# * A second run changes nothing (AC-2.2): a rewritten token resolves, so it is `ok` the next time.
return if defined?(PathReferences::Rewrite)

require "pathname"

module PathReferences
  # Fixes the `:moved` references a check found, by column, and writes the files (decision 5).
  class Rewrite
    # @param check [Check]
    def initialize(check)
      @check = check
    end

    # Rewrites every `:moved` reference of the swept documents that the filters allow.
    #
    # Reads each file through the check's reader and writes it back only when a token changed; the files outside the
    # sweep and the exempt documents have no `:moved` finding, so they are never written. Raises when a file changed
    # since the check read it (the text at a column is no longer the token), writing nothing for that file.
    #
    # @param only [Array<String>] repository-relative path prefixes the rewrite is limited to (all when empty)
    # @param form [Symbol, nil] `:link`, `:path` or `:address` to limit it to one form
    # @return [Integer] the number of tokens changed
    def call(only: [], form: nil)
      moved = @check.call.findings.select do |finding|
        finding.verdict == :moved && (form.nil? || finding.reference.form == form) &&
          (only.empty? || only.any? { finding.reference.file.start_with?(it) })
      end
      moved.group_by { it.reference.file }.sum { |file, findings| rewrite_file(file, findings) }
    end

    private

    # Writes one file with its moved tokens replaced; returns how many.
    def rewrite_file(file, findings)
      path = File.join(@check.repository_root, file)
      lines = @check.reader.call(path).lines
      findings.group_by { it.reference.line }.each do |number, on_line|
        line = lines.fetch(number - 1).dup
        on_line.sort_by { -it.reference.column }.each { replace_token(line, it, file) }
        lines[number - 1] = line
      end
      File.write(path, lines.join)
      findings.size
    end

    def replace_token(line, finding, file)
      reference = finding.reference
      current = line[reference.column, reference.token.length]
      raise "#{file}:#{reference.line}: expected #{reference.token.inspect} at column #{reference.column}, found #{current.inspect}; the file changed since the check" unless current == reference.token

      line[reference.column, reference.token.length] = new_token(reference, finding.place)
    end

    # The token rebuilt from its parts (revision, suffix and fragment as they were) with the path at its current place,
    # written in the frame of the document that holds it.
    def new_token(reference, place)
      slash = reference.path.end_with?("/") ? "/" : ""
      case reference.form
      when :link then "#{link_path(reference, place)}#{slash}#{reference.fragment}"
      when :address then "#{address_prefix(reference)}#{place}#{slash}#{reference.fragment}"
      else "#{path_in_frame(reference, place)}#{slash}#{reference.suffix}"
      end
    end

    # A link resolves from the folder of its document; one with a leading `/` from the repository's root.
    def link_path(reference, place)
      return "/#{place}" if reference.path.start_with?("/")

      Pathname.new(place).relative_path_from(Pathname.new(File.dirname(reference.file))).to_s
    end

    # What stands in front of the path in an address: `https://github.com/.../blob/main/`.
    def address_prefix(reference) = reference.token.delete_suffix(reference.fragment.to_s).delete_suffix(reference.path)

    # A bare path in the document's own frame (decision 5).
    def path_in_frame(reference, place)
      return File.basename(place) if renamed_basename?(reference.path)
      return place unless reference.file.start_with?("app/")

      place.start_with?("app/") ? place.delete_prefix("app/") : "../#{place}"
    end

    # The bare basename of a file the move renamed (`ci.yml`): a name, so the new token is a name too.
    def renamed_basename?(path) = Layout::RENAMES.keys.any? { File.basename(it) == path }
  end
end

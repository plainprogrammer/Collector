# Fails when the application's old name, Collector, appears in the code, the configuration or the agent's instructions
# outside a written exclusion (spec 092 decisions 9 to 11, FR-9, issue #438). It matches the old name's forms, never the
# word: "a collector" is the person, collector_number the card's collector line, collector-export the export's
# identifier, and those stay (decision 10). Run as `ruby script/old_name/check.rb` from app/ (the bin/ci checks step, so a
# documentation-only push runs it too, and the site's workflow, which covers a change of site/ alone): it judges the
# app's files, then the files outside the app that have no exclusion: the root's (the workflows, the Git hooks,
# orca.yaml, .worktreeinclude, and the root's AGENTS.md and CLAUDE.md, which a session started at the root takes as its
# instructions; spec 095 decision 11, spec 096 decision 8) and every tracked file of site/ (spec 100, #515).
# Development tooling: under script/, outside the image.
return if defined?(OldName)

require "open3"
require "pathname"

module OldName
  # What the check reads in the app (decision 11): code and configuration, and the documents an agent takes its
  # instructions from. Paths are relative to the app's directory.
  DIRECTORIES = %w[app/ bin/ config/ db/ lib/ public/ script/ spec/ .claude/hooks/ .claude/rules/ .claude/skills/].freeze
  FILES = %w[.dockerignore .rubocop.yml .yardopts Dockerfile compose.yaml Gemfile Gemfile.lock
    Rakefile config.ru CLAUDE.md .claude/CLAUDE.md].freeze
  # What the second pass reads at the repository's root: what the move left there (spec 095 decision 11), the root's
  # agent instructions, AGENTS.md and CLAUDE.md (spec 096 decision 8), and everything tracked under the site's folder,
  # its pages and its instructions alike (spec 100: the site is what the project says publicly, and it has no history
  # document that may name the old name; the site's workflow, `site.yml`, runs the check for a change of `site/` alone,
  # because `app.yml` doesn't start for it). The pass has no exclusion. Paths are relative to the repository's root.
  ROOT_DIRECTORIES = %w[.github/ .githooks/ site/].freeze
  ROOT_FILES = %w[orca.yaml .worktreeinclude AGENTS.md CLAUDE.md].freeze

  # One form of the old name (decision 9), named in a failure.
  Form = Data.define(:name, :pattern)
  # A place the old name must stay, with why (decision 11). A nil pattern excludes the whole path.
  Exclusion = Data.define(:path, :pattern, :reason)
  # One hit: where, and which form.
  Finding = Data.define(:path, :line, :form) do
    # @return [String] "path:line: form", or "path: form" for a path or a stale exclusion
    def to_s = line ? "#{path}:#{line}: #{form}" : "#{path}: #{form}"
  end

  # The capitalised name, unless a card's label follows (decision 10) or it is Rails' MimeResponds::Collector. The first
  # alternative lets `\ACollector/` in a pattern count, since `A` is a word character.
  CAPITALISED = /(?:(?<=\\A)|(?<![A-Za-z0-9_]))(?<!MimeResponds::)Collector(?![A-Za-z0-9_])(?!\s+(?:numbers?|lines?|strip)\b)/

  FORMS = [
    Form.new("the capitalised name", CAPITALISED),
    Form.new("an environment variable", /COLLECTOR_/),
    Form.new("a rake task or an image tag", %r{(?<![A-Za-z0-9_./:-])collector:[a-z]}),
    Form.new("the rake namespace", /namespace :collector\b/),
    Form.new("a container or a service", /(?:--name|service:) collector\b/),
    Form.new("the volume", /collector_storage/),
    Form.new("the session cookie", /_collector_session/),
    Form.new("the rake file or its spec", /collector(?:\.rake|_rake)/),
    Form.new("a hyphenated name", /(?<![A-Za-z0-9_])collector-(?:backup|restore|ghcr-cleanup|dev|mark|wordmark|design-system|smoke|measure|db)/),
    Form.new("the image", %r{plainprogrammer/collector}),
    Form.new("the package", %r{packages/container/collector\b}),
    Form.new("a checkout", /collector\.git\b/),
    Form.new("a directory", %r{(?:/collector(?=/|["'\s)\]\}]|\z)|(?<![A-Za-z0-9_./-])collector/)})
  ].freeze

  EXCLUSIONS = [
    Exclusion.new(path: "db/migrate/", pattern: nil, reason: "released migrations are never edited (ADR 0032 decision 7)"),
    Exclusion.new(path: "spec/migrations/set_account_currency_from_the_instance_spec.rb", pattern: /COLLECTOR_CURRENCY/,
      reason: "the released currency migration's spec sets the setting that migration reads (ADR 0032 decision 7)"),
    Exclusion.new(path: "script/upgrade/harness.rb", pattern: %r{ghcr\.io/plainprogrammer/collector|collector-backup},
      reason: "the upgrade proof pulls 0.3.0 and earlier from the old package and reads the backup prefix they print (decision 13)"),
    Exclusion.new(path: "spec/script/upgrade/harness_spec.rb", pattern: %r{ghcr\.io/plainprogrammer/collector|collector-backup},
      reason: "the examples of that rule (decision 13)"),
    Exclusion.new(path: "spec/support/upgrade_fakes.rb", pattern: %r{ghcr\.io/plainprogrammer/collector|collector-backup},
      reason: "the fake of a release of 0.3.0 or earlier (decision 13)"),
    Exclusion.new(path: "lib/wyrms_hoard/backup/create.rb", pattern: /collector-backup/,
      reason: "the sweep removes the partial files an interrupted backup of 0.3.0 left (decision 12)"),
    Exclusion.new(path: "lib/wyrms_hoard/backup/restore.rb", pattern: /collector-restore/,
      reason: "the restore removes what a stopped restore of 0.3.0 left (decision 12)"),
    Exclusion.new(path: "spec/lib/wyrms_hoard/backup/create_spec.rb", pattern: /collector-backup/,
      reason: "the sweep's examples of an old leftover (decision 12)"),
    Exclusion.new(path: "spec/lib/wyrms_hoard/backup/restore_spec.rb", pattern: /collector-(?:backup|restore)/,
      reason: "the examples that an old backup restores and an old temporary is removed (decision 12)"),
    Exclusion.new(path: "spec/factories/accounts.rb", pattern: /"Collector #\{n\}"/, reason: "a person's name (decision 10)"),
    Exclusion.new(path: "spec/migrations/backfill_households_spec.rb", pattern: /"Collector #\{i\}"/, reason: "a person's name (decision 10)"),
    Exclusion.new(path: "spec/system/card_page_spec.rb", pattern: /Collector Showcase/, reason: "a card set's name (decision 10)"),
    Exclusion.new(path: "spec/tasks/wyrms_hoard_rake_spec.rb", pattern: /collector:user/,
      reason: "the example that proves the old command is gone (AC-3.4)"),
    Exclusion.new(path: "spec/old_settings_spec.rb", pattern: /COLLECTOR_/, reason: "the examples that prove an old setting has no effect (AC-3.2)"),
    Exclusion.new(path: "script/old_name/check.rb", pattern: nil, reason: "the check names the forms it looks for"),
    Exclusion.new(path: "spec/script/old_name/check_spec.rb", pattern: nil, reason: "its examples inject the forms")
  ].freeze

  # Whether the check reads a path at all (decision 11).
  #
  # @param path [String] a path relative to the directory the lists are relative to
  # @param directories [Array<String>] the folders read (the app's by default; `ROOT_DIRECTORIES` for the root)
  # @param loose_files [Array<String>] the single files read (the app's by default; `ROOT_FILES` for the root)
  # @return [Boolean]
  def self.read?(path, directories = DIRECTORIES, loose_files = FILES) = loose_files.include?(path) || directories.any? { path.start_with?(it) }

  # Both passes of the check, kept apart: the app's files with the written exclusions, then the files of the root and of
  # `site/` with none (nothing there may name the old name). A stale exclusion of the first pass is a finding.
  #
  # @param app_root [Pathname, String] the app's directory (where the check is run from)
  # @param repository_root [Pathname, String] the repository's root
  # @param exclusions [Array<Exclusion>] the app pass's exclusions
  # @return [Hash{Symbol => Array<Finding>}] `:app` and `:root` (the root's and the site's files), each empty when clean
  def self.check_passes(app_root, repository_root, exclusions: EXCLUSIONS)
    {
      app: Check.new(app_root, exclusions:).call,
      root: Check.new(repository_root, directories: ROOT_DIRECTORIES, loose_files: ROOT_FILES, exclusions: []).call
    }
  end

  # Both passes of the check as one list.
  #
  # @param app_root [Pathname, String] the app's directory (where the check is run from)
  # @param repository_root [Pathname, String] the repository's root
  # @param exclusions [Array<Exclusion>] the app pass's exclusions
  # @return [Array<Finding>] every finding of both passes, empty when the old name is nowhere
  def self.check_all(app_root, repository_root, exclusions: EXCLUSIONS) = check_passes(app_root, repository_root, exclusions:).values.flatten

  # What to tell the author of a failure. An exclusion can only be added for an app file, so a root or site file's
  # finding must not be sent to `EXCLUSIONS` (spec 100 AC-1.7).
  #
  # @param passes [Hash{Symbol => Array<Finding>}] what {check_passes} returned
  # @return [String] one or two sentences
  def self.advice(passes)
    sentence = +"Use the new name (spec 092 decision 2)"
    sentence << ", or, where the old one must stay, add an exclusion with its reason in script/old_name/check.rb" if passes[:app].any?
    sentence << "."
    sentence << " A file of the root or of site/ has no exclusion: ask the maintainer where the old name must stay (spec 100)." if passes[:root].any?
    sentence
  end

  # The forms in one file's text, line by line.
  #
  # @param path [String] the file's path, for the findings
  # @param text [String] its contents
  # @return [Array<Finding>]
  def self.judge_text(path, text)
    text.each_line.with_index(1).flat_map do |line, number|
      FORMS.filter_map { |form| Finding.new(path:, line: number, form: form.name) if form.pattern.match?(line) }
    end
  end

  # The forms in a path itself (AC-7.4).
  #
  # @param path [String]
  # @return [Array<Finding>]
  def self.judge_path(path) = FORMS.filter_map { |form| Finding.new(path:, line: nil, form: "#{form.name} in the path") if form.pattern.match?(path) }

  # Judges the tracked files the check reads.
  class Check
    # @param root [Pathname, String] the directory the paths are relative to (the app's, or the repository's root)
    # @param files [Array<String>, nil] the paths to judge; nil asks git for the tracked files the check reads
    # @param exclusions [Array<Exclusion>]
    # @param directories [Array<String>] the folders read when `files` is nil
    # @param loose_files [Array<String>] the single files read when `files` is nil
    def initialize(root, files: nil, exclusions: EXCLUSIONS, directories: DIRECTORIES, loose_files: FILES)
      @root = Pathname(root)
      @files = files || tracked.select { OldName.read?(it, directories, loose_files) }
      @exclusions = exclusions
    end

    # Every finding outside the exclusions, and every stale exclusion (AC-7.5).
    #
    # @return [Array<Finding>]
    def call
      used = Hash.new(false)
      found = @files.flat_map do |path|
        whole = @exclusions.find { it.pattern.nil? && path.start_with?(it.path) }
        next (used[whole] = true) && [] if whole

        hits = OldName.judge_path(path) + text_findings(path)
        hits.reject do |hit|
          excused = @exclusions.find { it.pattern && it.path == path && hit.line && covers?(it, line_at(path, hit.line), hit.form) }
          used[excused] = true if excused
        end
      end
      found + @exclusions.reject { used[it] }.map { Finding.new(path: it.path, line: nil, form: "a stale exclusion: #{it.path}") }
    end

    private

    def tracked
      out, status = Open3.capture2("git", "ls-files", "-z", chdir: @root.to_s)
      raise "git ls-files failed" unless status.success?

      out.split("\0")
    end

    def text_findings(path)
      bytes = @root.join(path).binread
      return [] if bytes.byteslice(0, 8000).include?("\0") # a binary file is judged by its path only

      OldName.judge_text(path, bytes.force_encoding(Encoding::UTF_8).scrub)
    end

    # Read as UTF-8 and scrubbed, as text_findings reads, so a non-ASCII line doesn't raise under an ASCII locale (LC_ALL=C).
    def line_at(path, number) = @root.join(path).binread.force_encoding(Encoding::UTF_8).scrub.lines[number - 1].to_s

    # An exclusion excuses a form on a line only when the form is gone once the exclusion's own text is taken out of the line,
    # so a second form beside an excluded one still fails (decision 11).
    def covers?(exclusion, line, form_name)
      return false unless line.match?(exclusion.pattern)

      form = FORMS.find { it.name == form_name }
      form.nil? || !form.pattern.match?(line.gsub(exclusion.pattern, ""))
    end
  end
end

if $PROGRAM_NAME == __FILE__
  repository_root, status = Open3.capture2("git", "rev-parse", "--show-toplevel")
  abort "git rev-parse --show-toplevel failed" unless status.success?
  passes = OldName.check_passes(Dir.pwd, repository_root.strip)
  found = passes.values.flatten
  if found.empty?
    puts "The old name appears nowhere outside its exclusions (spec 092)."
  else
    warn found.map(&:to_s)
    warn "\n#{found.size} found. #{OldName.advice(passes)}"
    exit 1
  end
end

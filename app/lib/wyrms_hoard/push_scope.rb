require "open3"
require "shellwords"

require File.expand_path("repository_layout", __dir__)

module WyrmsHoard
  # What the pre-push hook runs (spec 035 decision 3, spec 095 decision 11): `bin/ci checks` for a documentation-only
  # branch pushed with a plain push form, the full `bin/ci` otherwise, and nothing for a branch that changed no path the
  # app's CI reads. Anything it can't determine runs the full `bin/ci` (FR-4). Development tooling, required by path from
  # `.claude/hooks/pre_push_ci.rb`; not autoloaded and not in the image.
  #
  # It knows two layouts and classifies by the pushed checkout's, from {RepositoryLayout.of_checkout}: in the old layout
  # the app fills the repository, every path triggers (the old workflow has no path filter) and the unprefixed code
  # directories and exclusions apply; in the new layout the app is in `app/`, a branch triggers the app's CI only
  # through {APP_TRIGGERS}, and the `app/`-prefixed code directories and exclusions apply. The hook is correct before
  # and after the move, which is why both stay.
  #
  # @see file:release-and-deploy.md
  module PushScope
    # Code directories of the old layout (the app at the repository root); a Markdown file under one is not documentation.
    CODE_DIRS = %w[app/ bin/ config/ db/ lib/ script/ spec/ vendor/].freeze
    # Folders of the old layout whose documents change behaviour (the export format's, the hooks).
    EXCLUDED_DIRS = %w[docs/export-format/ .claude/hooks/].freeze
    # Files of the old layout that change behaviour (the Claude Code settings).
    EXCLUDED_FILES = %w[.claude/settings.json .claude/settings.local.json].freeze

    # {CODE_DIRS} in the new layout, where the app is in `app/` and its own `app/` is `app/app/`.
    NEW_CODE_DIRS = CODE_DIRS.map { "app/#{it}" }.freeze
    # {EXCLUDED_DIRS} in the new layout.
    NEW_EXCLUDED_DIRS = EXCLUDED_DIRS.map { "app/#{it}" }.freeze
    # {EXCLUDED_FILES} in the new layout.
    NEW_EXCLUDED_FILES = EXCLUDED_FILES.map { "app/#{it}" }.freeze

    # The paths that start the app's CI in the new layout, in GitHub's `paths` syntax: the same list as the app
    # workflow's `pull_request` and `push` filters (a guard compares them, spec 095 AC-4.8), so a branch that changed
    # none of them runs no `bin/ci` here either. A `dir/**` entry is a folder and everything in it, dotfiles included.
    # It holds every root file an app spec or a `bin/ci checks` step reads, so a root-only change that breaks one shows
    # red on its own pull request: the root workflow (`root.yml`), the root `.claude/settings.json`, `.dockerignore`, and
    # the root `AGENTS.md` and `CLAUDE.md` that the old-name check reads (spec 096 decision 5, spec 095 decision 7).
    # `site/**` is read by that check too and is not here on purpose: the site's workflow (`site.yml`) runs the check
    # for a change of the site alone (spec 100 decision 2). `README.md` and `NOTICE` are read by nothing and are not
    # here. The order matches the workflow's two `paths` lists.
    APP_TRIGGERS = %w[
      app/** .ruby-version LICENSE .gitignore .dockerignore AGENTS.md CLAUDE.md orca.yaml .worktreeinclude .githooks/**
      .claude/settings.json .github/dependabot.yml .github/workflows/app.yml .github/workflows/serial.yml
      .github/workflows/advisory-audit.yml .github/workflows/ghcr-cleanup.yml .github/workflows/root.yml
      docs/north-star.md docs/roadmap.md
    ].freeze

    # Variables an enclosing git hook may set; they would point git at another repository.
    GIT_ENV = { "GIT_DIR" => nil, "GIT_WORK_TREE" => nil, "GIT_INDEX_FILE" => nil, "GIT_COMMON_DIR" => nil }.freeze
    PUSH = /(^|[;&|\s])git(\s+-C\s+(?:"[^"]*"|'[^']*'|\S+))?\s+push/
    LEADING_CD = /\A\s*cd\s+(?:"([^"]*)"|'([^']*)'|([^\s;&|"']+))/
    GIT_C = /git\s+-C\s+(?:"([^"]*)"|'([^']*)'|([^\s"']+))\s+push/
    UPSTREAM = %w[-u --set-upstream].freeze
    # Characters bash would expand, glob or redirect on, so the words it runs aren't the words parsed (FR-4).
    SHELL_METACHARACTERS = /[$`{}*?\[\]~<>]/

    # The changed paths can't be determined: the hook runs the full bin/ci.
    class Unknown < StandardError; end

    # How a push command was read: whether it +accepted+ as one of the plain push forms, the directory a leading `cd`
    # or `git -C` names (+cd+, +git_c+) and the +reason+ it was accepted or refused.
    Parsed = Data.define(:accepted, :cd, :git_c, :reason)

    # Whether a changed path is documentation. Old layout (`layout: ""`): anything under `docs/` and a Markdown file
    # outside the code directories, except the export format's documents and the hook and settings files, which change
    # behaviour. New layout (`"app/"`): the same with `app/` in front of the code directories and the exclusions, and
    # `docs/` at the root counts as well as `app/docs/`.
    #
    # @param path [String] a path relative to the repository root
    # @param layout [String] the layout's prefix from {RepositoryLayout}: `"app/"` (the default) or `""`, asked for
    #   explicitly because the old layout is the exception
    # @return [Boolean]
    def self.documentation?(path, layout: "app/")
      if layout.empty?
        return false if path.start_with?(*EXCLUDED_DIRS) || EXCLUDED_FILES.include?(path)

        path.start_with?("docs/") || (path.end_with?(".md") && !path.start_with?(*CODE_DIRS))
      else
        return false if path.start_with?(*NEW_EXCLUDED_DIRS) || NEW_EXCLUDED_FILES.include?(path)

        path.start_with?("docs/", "app/docs/") || (path.end_with?(".md") && !path.start_with?(*NEW_CODE_DIRS))
      end
    end

    # Whether a branch changed documentation and nothing else. An empty list is not documentation-only.
    #
    # @param paths [Array<String>] the changed paths
    # @param layout [String] see {documentation?}
    # @return [Boolean]
    def self.documentation_only?(paths, layout: "app/") = paths.any? && paths.all? { |path| documentation?(path, layout:) }

    # Whether any changed path starts the app's CI: in the old layout every path does (its workflow has no path
    # filter), in the new layout a path that matches {APP_TRIGGERS} the way GitHub matches `paths`.
    #
    # @param paths [Array<String>] the changed paths
    # @param layout [String] see {documentation?}
    # @return [Boolean] false for an empty list
    def self.triggers_app?(paths, layout: "app/")
      return paths.any? if layout.empty?

      patterns = APP_TRIGGERS.map { it.end_with?("/**") ? "#{it}/*" : it }
      flags = File::FNM_PATHNAME | File::FNM_DOTMATCH
      paths.any? { |path| patterns.any? { |pattern| File.fnmatch?(pattern, path, flags) } }
    end

    # Whether a shell command contains a `git push`, so the hook knows to act on it.
    #
    # @param command [String]
    # @return [Boolean]
    def self.push?(command) = PUSH.match?(command)

    # Whether a command is one of decision 3's push forms. cd and git_c are filled for every command, so a refused
    # push still runs the full bin/ci in the checkout it names.
    def self.parse(command, current_branch:)
      cd = command[LEADING_CD, 1] || command[LEADING_CD, 2] || command[LEADING_CD, 3]
      git_c = command[GIT_C, 1] || command[GIT_C, 2] || command[GIT_C, 3]
      reason = refusal(command, current_branch)
      Parsed.new(accepted: reason.nil?, cd:, git_c:, reason: reason || "accepted push form")
    end

    def self.refusal(command, current_branch)
      return "a newline in the command" if command.include?("\n")
      return "a carriage return in the command" if command.include?("\r")
      return "`||` in the command" if command.include?("||")
      return "`;` in the command" if command.include?(";")
      return "more than one git push in the command" if command.scan(PUSH).size > 1
      return "a background `&` in the command" if command.gsub(/&&|>&\d/, "").include?("&")

      rest = command.strip.sub(/\s*\|\s*(?:tail|head)\s+-\d+\z/, "").sub(/\s*2>&1\z/, "")
      return "a pipe other than `| tail -N` or `| head -N`" if rest.include?("|")

      metacharacter = rest[SHELL_METACHARACTERS]
      return "shell metacharacter #{metacharacter == '`' ? '`` ` ``' : "`#{metacharacter}`"} in the command" if metacharacter

      rest = rest.sub(/\A\s*cd\s+(?:"[^"]*"|'[^']*'|[^\s;&|"']+)\s*&&\s*/, "")
      return "a push chained after something other than `cd <dir> &&`" if rest.include?("&&")

      words = Shellwords.split(rest)
      return "not a plain `git push` command" unless words.shift == "git"

      words.shift(2) if words.first == "-C"
      return "not a plain `git push` command" unless words.shift == "push"

      push_arguments_refusal(words, current_branch)
    rescue ArgumentError => error
      "the command can't be split into words (#{error.message})"
    end
    private_class_method :refusal

    def self.push_arguments_refusal(words, current_branch)
      upstream = words.first if UPSTREAM.include?(words.first)
      words = words.drop(1) if upstream
      option = words.find { |word| word.start_with?("-") }
      return "option #{option} pushes more than the current branch" if option
      return "#{upstream} without a remote and the current branch" if upstream && words.size != 2
      return nil if words.size <= 1
      return "several refspecs (#{words.drop(1).join(' ')})" if words.size > 2

      ref = words.last
      return "refspec #{ref} names a destination" if ref.include?(":")
      return nil if ref == "HEAD" || ref == current_branch

      "ref #{ref} is not the current branch"
    end
    private_class_method :push_arguments_refusal

    # Runs git in a directory with the hook-set `GIT_*` variables cleared, so it reads the repository the directory is in.
    #
    # @param directory [String]
    # @param args [Array<String>] the git arguments
    # @return [String] standard output, as UTF-8
    # @raise [Unknown] when git fails or can't be run
    def self.git!(directory, *args)
      out, err, status = Open3.capture3(GIT_ENV, "git", *args, chdir: directory)
      raise Unknown, "git #{args.join(' ')} failed: #{err.strip}" unless status.success?

      out.force_encoding(Encoding::UTF_8)
    rescue SystemCallError => error
      raise Unknown, "git #{args.join(' ')} failed: #{error.message}"
    end

    # The checked-out branch's name.
    #
    # @param directory [String]
    # @return [String, nil] the branch, or nil when HEAD is detached
    def self.current_branch(directory)
      out, _err, status = Open3.capture3(GIT_ENV, "git", "symbolic-ref", "-q", "--short", "HEAD", chdir: directory)
      status.success? ? out.strip : nil
    end

    # Every path the branch changes since it left origin/main, both names of a rename (decision 3).
    def self.changed_paths(directory)
      git!(directory, "rev-parse", "--is-inside-work-tree")
      raise Unknown, "HEAD is detached" if current_branch(directory).nil?

      begin
        git!(directory, "rev-parse", "--verify", "--quiet", "refs/remotes/origin/main^{commit}")
      rescue Unknown
        raise Unknown, "there is no origin/main"
      end
      base = begin
        git!(directory, "merge-base", "HEAD", "origin/main").strip
      rescue Unknown => error
        raise Unknown, "there is no merge base with origin/main (#{error.message})"
      end
      git!(directory, "diff", "-z", "--no-renames", "--name-only", base, "HEAD").split("\0")
    end

    # What the hook runs for a push: the arguments of `bin/ci` and why. `["checks"]` for an accepted push form and a
    # documentation-only branch, `[]` (the full gate) for any other branch and for anything it can't determine (a
    # refused push form, an unknown layout or changed paths, no changed path, an error), and nil arguments when the
    # layout is the new one and the branch changed no path of {APP_TRIGGERS}: nothing runs, and the reason says so.
    #
    # @param command [String] the push command
    # @param directory [String] the checkout the push runs in; its layout is {RepositoryLayout.of_checkout}'s
    # @param current_branch [String, nil]
    # @param classifier [#documentation_only?] takes the paths and `layout:`; a seam for the specs
    # @return [Array(Array<String>, String), Array(nil, String)] the `bin/ci` arguments, or nil to run nothing, and why
    def self.decide(command, directory:, current_branch:, classifier: PushScope)
      parsed = parse(command, current_branch:)
      return [ [], "push form not eligible for the fast path: #{parsed.reason}" ] unless parsed.accepted

      layout = begin
        RepositoryLayout.of_checkout(directory)
      rescue RepositoryLayout::Unknown => error
        return [ [], "layout unknown: #{error.message}" ]
      end
      paths = begin
        changed_paths(directory)
      rescue Unknown => error
        return [ [], "changed paths unknown: #{error.message}" ]
      end
      return [ [], "no changed path found" ] if paths.empty?

      count = paths.uniq.size
      files = "#{count} #{count == 1 ? 'file' : 'files'}"
      return [ nil, "no path the app's CI reads changed (#{files}): running nothing" ] unless triggers_app?(paths, layout:)

      if classifier.documentation_only?(paths, layout:)
        [ [ "checks" ], "documentation-only branch (#{files}): skipping RSpec" ]
      else
        [ [], "branch is not documentation-only (#{files} changed)" ]
      end
    rescue StandardError => error
      [ [], "error while classifying the branch (#{error.class}: #{error.message})" ]
    end
  end
end

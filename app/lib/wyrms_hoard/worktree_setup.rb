require "fileutils"
require "open3"

module WyrmsHoard
  # Worktree-aware parts of bin/setup (spec 003): detect the checkout kind, copy
  # the gitignored files listed in .worktreeinclude from the main checkout, enable
  # the versioned git hooks, and serialize concurrent setups. Stdlib only.
  #
  # `root` is the Rails app's folder, which is `app/` of the repository (spec 095 decision 9, ADR 0034) or, in the old
  # layout, the repository root itself. `.worktreeinclude` lives at the repository root and its entries are relative to
  # it (as Orca and Claude Code read it), so the files are found and copied by repository-relative path; the lock and
  # `bin/setup` stay in the app.
  class WorktreeSetup
    INCLUDE_LIST = ".worktreeinclude"
    # Missing from the main checkout without a warning: Rails regenerates it. Named as the new layout has it; an
    # old-layout checkout's entry (`tmp/local_secret.txt`) is read as this one.
    REGENERATED_IF_MISSING = %w[app/tmp/local_secret.txt].freeze
    MASTER_KEY = "app/config/master.key".freeze
    NOT_GIT = "Not a git checkout; skipping file copy and worktree hooks.".freeze
    # Relative, so each worktree runs the hooks versioned with the code it checks out.
    HOOKS_PATH = ".githooks"
    LOCK_FILE = "tmp/setup.lock"
    CHECKOUT_LABELS = { main: "main checkout", linked: "linked worktree", none: "non-git directory" }.freeze

    attr_reader :root

    def initialize(root:, env: ENV, git: "git")
      @root = root
      @env = env
      @git = git
    end

    # What kind of checkout the root is, from git's own directories: the main checkout, a linked worktree, or no git
    # checkout at all. Memoized.
    #
    # @return [Symbol] `:main`, `:linked` or `:none`
    def checkout_kind
      @checkout_kind ||= begin
        git_dir, common_dir = git_output("rev-parse", "--path-format=absolute", "--git-dir", "--git-common-dir")&.lines(chomp: true)
        if common_dir.nil? then :none
        elsif git_dir == common_dir then :main
        else :linked
        end
      end
    end

    # The checkout kind in words, for setup's messages.
    #
    # @return [String]
    def checkout_label
      CHECKOUT_LABELS.fetch(checkout_kind)
    end

    # The repository's top-level folder, where `.worktreeinclude` is and the paths it lists start. Memoized.
    #
    # @return [String, nil] `git rev-parse --show-toplevel` from `root`: `root` itself in the old layout, its parent
    #   in the new one; nil outside Git
    def repository_root
      return @repository_root if defined?(@repository_root)

      @repository_root = git_output("rev-parse", "--show-toplevel")&.strip
    end

    # The main checkout's repository root, the source of the files a linked worktree copies.
    #
    # @return [String, nil] the repository root in the main checkout (not its `app/`); nil in a non-git directory and
    #   when the repository is bare, where there is nothing to copy
    def main_checkout
      return repository_root if checkout_kind == :main
      return unless checkout_kind == :linked

      # The first porcelain entry is the main worktree; a bare repository has no files to copy.
      first = git_output("worktree", "list", "--porcelain").to_s.split("\n\n").first.to_s.lines(chomp: true)
      return if first.include?("bare")

      first.find { |line| line.start_with?("worktree ") }&.delete_prefix("worktree ")
    end

    # The paths listed in `.worktreeinclude`, without blank lines and comments.
    #
    # @return [Array<String>] paths relative to the repository root; empty when the file is missing
    def included_paths
      list = File.join(repository_root || root, INCLUDE_LIST)
      return [] unless File.file?(list)

      File.readlines(list, chomp: true).map(&:strip).reject { |line| line.empty? || line.start_with?("#") }
    end

    # Copies each listed file the worktree lacks from the main checkout (mode 0600, never over an existing file) and
    # collects what to tell the developer: copies made, files missing in the main checkout too, and a note when
    # Orca's root differs from git's. Safe to run again.
    #
    # @return [Array<String>] the messages to print
    def copy_included_files
      return [ NOT_GIT ] if checkout_kind == :none

      messages = []
      source = main_checkout
      if checkout_kind == :linked
        messages << orca_root_notice(source)
        messages << "!! main checkout not found (bare repository?); skipping file copy." if source.nil?
      end

      included_paths.each do |path|
        destination = File.join(repository_root, path)
        next if File.exist?(destination)

        origin = source && File.join(source, path)
        if checkout_kind == :linked && origin && File.file?(origin)
          copy_secret(origin, destination)
          messages << "Copied #{path} from #{source}"
        elsif !REGENERATED_IF_MISSING.include?(in_new_layout(path))
          messages << missing_warning(path)
        end
      end
      messages.compact
    end

    # Plain `git config` writes the shared repository config, so this applies to
    # every worktree. A different custom hooks path is never replaced; the note
    # for it says that automatic worktree setup and the `deploy/` guard (the
    # root's pre-commit and pre-push hooks, which live in `.githooks/` and run
    # only under that path) were not enabled (spec 096 decision 8).
    def enable_worktree_hooks
      return [] if checkout_kind == :none

      current = git_output("config", "--get", "core.hooksPath").to_s.strip
      return [] if current == HOOKS_PATH
      unless current.empty?
        return [ "Note: core.hooksPath is already #{current}; automatic worktree setup and the deploy/ guard were not enabled." ]
      end

      active = active_default_hooks
      unless git_output("config", "core.hooksPath", HOOKS_PATH)
        return [ "!! could not enable automatic setup for new worktrees (git config core.hooksPath #{HOOKS_PATH} failed)." ]
      end

      messages = []
      messages << "Note: these hooks in .git/hooks stop running now: #{active.join(', ')}" if active.any?
      messages << "Enabled automatic setup for new worktrees (core.hooksPath=#{HOOKS_PATH})."
    end

    # Serializes setup runs in this worktree: a second run waits for the first.
    def with_lock
      path = File.join(root, LOCK_FILE)
      FileUtils.mkdir_p(File.dirname(path))
      File.open(path, File::RDWR | File::CREAT, 0o644) do |lock|
        lock.flock(File::LOCK_EX)
        yield
      end
    end

    private

    def active_default_hooks
      common = git_output("rev-parse", "--path-format=absolute", "--git-common-dir").to_s.strip
      return [] if common.empty?

      Dir.glob(File.join(common, "hooks", "*"))
        .select { |f| File.file?(f) && File.executable?(f) && !f.end_with?(".sample") }
        .map { |f| File.basename(f) }.sort
    end

    def git_output(*args)
      out, status = Open3.capture2(git_env, @git, *args, chdir: root, err: File::NULL)
      out if status.success?
    rescue SystemCallError
      nil
    end

    # git reads its GIT_* variables from the injected env only (an enclosing
    # hook's GIT_DIR must not redirect it); with the default ENV this is a no-op.
    def git_env
      ENV.keys.grep(/\AGIT_/).to_h { |key| [ key, nil ] }
        .merge(@env.to_h.select { |key, _| key.start_with?("GIT_") })
    end

    def copy_secret(origin, destination)
      FileUtils.mkdir_p(File.dirname(destination))
      partial = "#{destination}.#{Process.pid}.partial"
      File.open(partial, File::WRONLY | File::CREAT | File::EXCL, 0o600) { |f| f.write(File.binread(origin)) }
      File.chmod(0o600, partial)
      File.rename(partial, destination)
    ensure
      FileUtils.rm_f(partial) if partial
    end

    def missing_warning(path)
      hint = in_new_layout(path) == MASTER_KEY ? " or set RAILS_MASTER_KEY" : ""
      "!! #{path} is missing. Credentials are unavailable until you copy it into #{repository_root}/#{path}#{hint}."
    end

    # An entry of `.worktreeinclude` as the new layout names it, so the two constants above serve both layouts: in the
    # old one the repository root is the app and its entries have no `app/` in front.
    def in_new_layout(path)
      repository_root == root ? "app/#{path}" : path
    end

    def orca_root_notice(source)
      orca_root = @env["ORCA_ROOT_PATH"]
      return if orca_root.nil? || orca_root.empty? || source.nil?
      return if canonical(orca_root) == canonical(source)

      "Note: ORCA_ROOT_PATH (#{orca_root}) differs from git's main checkout (#{source}); using git's."
    end

    def canonical(path)
      File.realpath(path)
    rescue SystemCallError
      File.expand_path(path)
    end
  end
end

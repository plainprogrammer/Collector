# What the repository's tree held before the move and what it tracks now (spec 097 decisions 3 and 4). Both come from Git's
# lists (`git ls-tree` of the move commit's parent, `git ls-files`), never from the disk and never from a written list,
# so a verdict can't depend on which ignored files one checkout holds (decision 3), and the script opens no file it has
# no business with (AC-1.12).
#
# Why each rule is what it is:
# * "Exists" means tracked: a file, or a folder that holds one. An ignored file such as `config/master.key` was never
#   tracked, so a reference to it is history (decision 3).
# * The move commit is read from the root `.git-blame-ignore-revs`, its first line that is not a comment (Contracts), and
#   a checkout without the file, or whose history lacks the commit (a shallow clone), stops the script with a message:
#   with no parent tree there is no "before" to read the references by.
# * The current place of a path that existed before the move is `app/` plus the path when that is tracked, else the path
#   at the root, else the one rename #480 made (`ci.yml` to `app.yml`), tracked now (decision 4.6).
# * Every Git call clears `GIT_DIR`, `GIT_WORK_TREE` and `GIT_INDEX_FILE`, as `GitSandbox` does: run under a hook, the
#   script must read the repository it was pointed at and not the hook's.
return if defined?(PathReferences::Layout)

require "open3"
require "set"

module PathReferences
  # The script can't find the move commit (decision 6, Contracts); the message says what to do.
  class NoMoveCommit < StandardError; end

  # A Git command the script runs failed (an unreadable index, a repository that moved under it): an invalid state to
  # report with status 2, not a backtrace.
  class GitFailed < StandardError; end

  # The tree before the move and the tree now.
  class Layout
    # What #480 renamed besides moving it: the old path to the current one (decision 4.6).
    RENAMES = { ".github/workflows/ci.yml" => ".github/workflows/app.yml" }.freeze

    # The file the move commit is named in, at the repository's root.
    BLAME_IGNORE_FILE = ".git-blame-ignore-revs"

    # Variables of an enclosing hook that would point Git at another repository.
    GIT_ENV = { "GIT_DIR" => nil, "GIT_WORK_TREE" => nil, "GIT_INDEX_FILE" => nil }.freeze

    # The move commit's SHA, from the repository's `.git-blame-ignore-revs`.
    #
    # @param repository_root [String] the repository's root
    # @param reader [#call] reads the text of the file at an absolute path (the script's reader, so a spec can watch it)
    # @return [String] the SHA of the move commit
    # @raise [NoMoveCommit] when the file is missing or names no commit, or the history lacks the commit or its parent
    def self.move_sha(repository_root, reader)
      path = File.join(repository_root, BLAME_IGNORE_FILE)
      text = begin
        reader.call(path)
      rescue Errno::ENOENT
        raise NoMoveCommit, "#{BLAME_IGNORE_FILE} is missing at the repository's root (#{repository_root}): the script reads the move commit from it"
      end
      sha = text.each_line.map(&:strip).reject { it.empty? || it.start_with?("#") }.first.to_s.split.first.to_s
      raise NoMoveCommit, "#{BLAME_IGNORE_FILE} names no commit (a line that is not a comment is the move's SHA)" unless sha.match?(/\A\h{7,40}\z/)

      %W[#{sha}^{commit} #{sha}^].each do |revision|
        _out, _err, status = Open3.capture3(GIT_ENV, "git", "rev-parse", "--verify", "--quiet", revision, chdir: repository_root)
        next if status.success?

        raise NoMoveCommit, "the move commit #{sha} (named in #{BLAME_IGNORE_FILE}) or its parent is not in this checkout's history; " \
          "fetch the full history (a shallow clone can't read the tree before the move)"
      end
      sha
    end

    # @param repository_root [String] the repository's root
    # @param move_sha [String] the move commit, from {.move_sha}
    def initialize(repository_root, move_sha)
      @root = repository_root
      @move_sha = move_sha
    end

    # @return [Set<String>] the first-level names (files and folders) of the tree before the move, which the tokenizer
    #   reads for the first segment of a path in code (decision 2.2)
    def top_level
      @top_level ||= git("ls-tree", "--name-only", "-z", "#{@move_sha}^").split("\0").to_set
    end

    # @return [Hash{String => String}] a bare basename the move renamed, to the file's old path (`"ci.yml" => ".github/workflows/ci.yml"`)
    def renamed_basenames = RENAMES.keys.to_h { [ File.basename(it), it ] }

    # @return [Array<String>] every path Git tracks now, repository-relative, in Git's order (the list of tracked paths is
    #   how the script learns which documents exist; it opens none of them here)
    def tracked_files = @tracked_files ||= git("ls-files", "-z").split("\0")

    # @return [Set<String>] the tracked paths that are symbolic links (Git mode 120000): a link to a document has
    #   the same text as its target, so the script reads the target and not the link, once (the root's `CLAUDE.md`
    #   is a link to `AGENTS.md`, spec 096)
    def symlinks
      @symlinks ||= git("ls-files", "-s", "-z").split("\0").filter_map { |entry| entry.split("\t", 2).last if entry.start_with?("120000 ") }.to_set
    end

    # @param path [String] a repository-relative path, with or without a trailing slash
    # @return [Boolean] whether Git tracks it now: a file, or a folder that holds one
    def tracked?(path) = member?(current_paths, path)

    # @param path [String] a repository-relative path, with or without a trailing slash
    # @return [Boolean] whether the tree before the move held it, as a file or a folder
    def existed_before?(path) = member?(old_paths, path)

    # @param old_path [String] a path the tree before the move held
    # @return [String, nil] where it is now: `app/` plus the path if tracked, else the path if tracked, else the rename
    #   #480 made if its new name is tracked; nil when it has no place now (a file deleted after the move)
    def current_place(old_path)
      path = old_path.chomp("/")
      [ "app/#{path}", path, RENAMES[path] ].compact.find { tracked?(it) }
    end

    private

    # The tracked files and every folder that holds one; the root is always there.
    def current_paths = @current_paths ||= with_folders(tracked_files)

    # The files of the tree before the move and their folders.
    def old_paths = @old_paths ||= with_folders(git("ls-tree", "-r", "--name-only", "-z", "#{@move_sha}^").split("\0"))

    def with_folders(files)
      paths = Set["."]
      files.each do |file|
        paths << file
        folders = file.split("/")[0...-1]
        folders.each_index { |i| paths << folders[0..i].join("/") }
      end
      paths
    end

    def member?(paths, path) = paths.include?(path.chomp("/").then { it.empty? ? "." : it })

    # The output of a Git command run in the repository, with no hook's variables.
    def git(*args)
      out, err, status = Open3.capture3(GIT_ENV, "git", *args, chdir: @root)
      raise GitFailed, "git #{args.join(' ')} failed: #{err.strip}" unless status.success?

      out
    end
  end
end

require "open3"

module WyrmsHoard
  # Which of the repository's two layouts a commit or a checkout has (spec 095 decision 11, ADR 0034): the Rails app in
  # `app/`, or at the repository's root as it was until the move. Every guard that compares a branch with its merge
  # base, or reads a path that moved, asks here first so it compares app-relative paths. Development tooling, required
  # by path from `bin/ci`'s scripts and the pre-push hook; not autoloaded and not in the image. Standard library only,
  # because the hook loads it outside Rails.
  #
  # The layout is told by `Gemfile` (a commit) and by `bin/ci` as well (a checkout, which may be a sparse one), never by
  # a folder's name alone: a root `app/` folder is Rails' own `app/` in the old layout.
  #
  # @see file:release-and-deploy.md
  module RepositoryLayout
    # The layout can't be told: neither `app/Gemfile` nor `Gemfile` is there. A caller that must not guess (the hook)
    # runs the full gate; it never treats this as either layout.
    Unknown = Class.new(StandardError)

    # Variables an enclosing git hook may set; they would point git at another repository.
    GIT_ENV = { "GIT_DIR" => nil, "GIT_WORK_TREE" => nil, "GIT_INDEX_FILE" => nil, "GIT_COMMON_DIR" => nil }.freeze

    # The layout of a commit: `app/` when it holds `app/Gemfile`, an empty string when it holds `Gemfile` at its root.
    # `app/Gemfile` is asked first, so a commit with both (a half-moved tree) is the new layout.
    #
    # @param repo [String] a directory inside the repository (any folder of it)
    # @param ref [String] a commit, branch or other revision `git cat-file` resolves
    # @return [String] `"app/"` or `""`, the prefix of an app-relative path
    # @raise [Unknown] when the commit holds neither file, or git can't be run (the ref is named)
    # @example
    #   WyrmsHoard::RepositoryLayout.of(Dir.pwd, "origin/main") # => "app/"
    def self.of(repo, ref)
      { "app/" => "app/Gemfile", "" => "Gemfile" }.each do |prefix, file|
        return prefix if object?(repo, "#{ref}:#{file}")
      end
      raise Unknown, "#{ref} in #{repo} holds neither app/Gemfile nor Gemfile"
    end

    # The layout of a working tree: `app/` when `app/Gemfile` or `app/bin/ci` is a file in it, an empty string when
    # `Gemfile` or `bin/ci` is. Reads the files, not git, so it answers for a checkout whose index is in another state.
    #
    # @param dir [String] the checkout's root directory (the folder that holds `.git`)
    # @return [String] `"app/"` or `""`
    # @raise [Unknown] when none of the four files is there (the directory is named)
    def self.of_checkout(dir)
      { "app/" => %w[app/Gemfile app/bin/ci], "" => %w[Gemfile bin/ci] }.each do |prefix, files|
        return prefix if files.any? { |file| File.file?(File.join(dir, file)) }
      end
      raise Unknown, "#{dir} holds neither app/Gemfile, app/bin/ci, Gemfile nor bin/ci"
    end

    # @api private
    def self.object?(repo, spec)
      _out, _err, status = Open3.capture3(GIT_ENV, "git", "-C", repo.to_s, "cat-file", "-e", spec)
      status.success?
    rescue SystemCallError => error
      raise Unknown, "git can't be run for #{repo}: #{error.message}"
    end
    private_class_method :object?
  end
end

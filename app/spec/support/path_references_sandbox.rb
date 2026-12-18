# Builds a throwaway repository that has a "move" commit, for the path-reference script's examples (spec 097): the old
# layout is committed, then everything but a few root paths is moved under +app/+, as #480 did.
module PathReferencesSandbox
  include GitSandbox

  # What stays at the repository's root when the sandbox's move commit runs (the root documents, +orca.yaml+, the
  # workflows), as in the real move (spec 095 decision 11).
  DEFAULT_STAY = %w[docs/north-star.md docs/roadmap.md orca.yaml .github/].freeze

  # Builds a repository with the old layout committed, the move committed, and a later commit that adds and removes
  # files.
  #
  # The move commit moves every tracked file into +app/+ except the paths that start with an entry of +stay+. It never
  # is empty: a filler file, +app-filler.txt+, is always part of the old layout. The root +.git-blame-ignore-revs+
  # names the move commit, as the real repository's does, and is written with the later commit.
  #
  # @param dir [String] an existing, empty directory to make the repository in
  # @param before [Hash{String => String}] the old layout: path to text
  # @param stay [Array<String>] path prefixes the move leaves at the root
  # @param after_files [Hash{String => String}] repository-relative paths written after the move (an +app.yml+, a new
  #   root +README.md+); they may replace a moved file
  # @param remove [Array<String>] repository-relative paths deleted after the move
  # @return [String] +dir+
  def build_move_sandbox(dir, before:, stay: DEFAULT_STAY, after_files: {}, remove: [])
    write_sandbox_files(dir, before.merge("app-filler.txt" => "filler\n"))
    git!(dir, "init", "-q", "-b", "main")
    git!(dir, "add", ".")
    git!(dir, "commit", "-q", "-m", "before the move")
    move_into_app(dir, stay)
    git!(dir, "commit", "-q", "-m", "the move")
    sha = git!(dir, "rev-parse", "HEAD").strip
    write_sandbox_files(dir, after_files.merge(".git-blame-ignore-revs" => "# the move into app/\n#{sha}\n"))
    remove.each { |path| git!(dir, "rm", "-q", "--", path) }
    git!(dir, "add", ".")
    git!(dir, "commit", "-q", "-m", "after the move")
    dir
  end

  private

  def write_sandbox_files(dir, files)
    files.each do |path, text|
      FileUtils.mkdir_p(File.dirname(File.join(dir, path)))
      File.write(File.join(dir, path), text)
    end
  end

  def move_into_app(dir, stay)
    git!(dir, "ls-files", "-z").split("\0").each do |path|
      next if stay.any? { path.start_with?(it) }

      FileUtils.mkdir_p(File.dirname(File.join(dir, "app", path)))
      git!(dir, "mv", path, File.join("app", path))
    end
  end
end

# The repository's root directory for specs that read a file outside the Rails app (the workflows, the Git hooks,
# `orca.yaml`, the root `.gitignore`): `Rails.root` while the app fills the repository, its parent once it is in
# `app/` (spec 095 decision 11, ADR 0034). One helper, so a guard spec that reads a moved file names the path it looked
# for and doesn't fail with a bare `ENOENT`.
module RepositoryRoot
  # The repository root: the parent of `Rails.root` when that parent holds `.git` and `Rails.root` does not, else
  # `Rails.root`. Works in both layouts, and in a worktree, where `.git` is a file.
  #
  # @return [Pathname]
  def self.dir
    root = Rails.root
    root.parent.join(".git").exist? && !root.join(".git").exist? ? root.parent : root
  end

  # A file or folder under the repository root that must exist.
  #
  # @param parts [Array<String>] path segments below the root
  # @return [Pathname] the absolute path
  # @raise [RuntimeError] naming the absolute path when it is missing ("expected /x/y in the repository root")
  def self.path(*parts)
    path = dir.join(*parts)
    raise "expected #{path} in the repository root" unless path.exist?

    path
  end
end

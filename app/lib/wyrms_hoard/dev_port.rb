require "zlib"

module WyrmsHoard
  # Dev server port per checkout (spec 003, FR-5): 3000 in the main checkout, a
  # stable 3001–3999 port in a linked worktree, PORT always wins. Stdlib only:
  # loaded by config/puma.rb and bin/setup before the app boots.
  module DevPort
    DEFAULT = 3000
    WORKTREE_RANGE = (3001..3999)

    module_function

    # The port the dev server listens on for this checkout: PORT when set, 3000 outside development and in the main
    # checkout, and a stable per-worktree port in a linked worktree (a linked worktree's `.git` is a file). The `.git`
    # is looked for in `root` and in its parent, because the app is in `app/` of the repository (spec 095 decision 9,
    # ADR 0034); the port is hashed from the repository root's path, so a worktree keeps the port it had before the
    # move. The search stops at the parent, so a checkout that merely sits inside some other repository is not taken
    # for a worktree of it.
    #
    # @param root [String] the Rails app's folder: the checkout's root directory in the old layout, its `app/` in the
    #   new one
    # @param env [Hash, #[]] the environment to read PORT and RAILS_ENV from
    # @return [Integer] the port
    # @raise [ArgumentError] when PORT is set to something that isn't an integer
    def resolve(root:, env: ENV)
      return Integer(env["PORT"]) if env["PORT"] && !env["PORT"].empty?
      return DEFAULT unless env.fetch("RAILS_ENV", "development") == "development"
      # A linked worktree's .git is a file pointing at the shared git dir.
      repository = [ root, File.dirname(root) ].find { |dir| File.exist?(File.join(dir, ".git")) }
      return DEFAULT unless repository && File.file?(File.join(repository, ".git"))

      for_worktree(File.realpath(repository))
    end

    # The port for one worktree, from a checksum of its path, so it is the same on every start and spread over
    # WORKTREE_RANGE. Two worktrees can still collide; PORT is the way out.
    #
    # @param path [String] the worktree's real path
    # @return [Integer] a port in WORKTREE_RANGE
    def for_worktree(path)
      WORKTREE_RANGE.first + (Zlib.crc32(path) % WORKTREE_RANGE.size)
    end
  end
end

module Collector
  # Gives workers 2..W copies of worker 1's prepared test databases, so the schema is loaded once (spec 093
  # decision 4). Development tooling, required by path; not autoloaded.
  module CiWorkerDatabases
    # Copies `storage/test.sqlite3` and `storage/test_prices.sqlite3` under root to each worker's names, removing a
    # target's stale `-wal` and `-shm` first. Worker 1's files must be closed.
    #
    # @param workers [Integer] W
    # @param root [String, Pathname] the checkout's root
    # @return [Array<String>] the paths written, empty for W = 1
    def self.copy(workers:, root:) = raise(NotImplementedError)
  end
end

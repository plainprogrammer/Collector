require "fileutils"
require "pathname"

module WyrmsHoard
  # Gives workers 2..W copies of worker 1's prepared test databases, so the schema is loaded once (spec 093
  # decision 4). Development tooling, required by path; not autoloaded.
  module CiWorkerDatabases
    # Copies `storage/test.sqlite3` and `storage/test_prices.sqlite3` under root to each worker's names
    # (`testK.sqlite3`, `testK_prices.sqlite3`), removing a target's stale `-wal` and `-shm` first: a killed earlier
    # run leaves them, and SQLite would replay them over the fresh copy. Worker 1's files must be closed.
    #
    # @param workers [Integer] W
    # @param root [String, Pathname] the checkout's root
    # @return [Array<String>] the paths written, empty for W = 1
    def self.copy(workers:, root:)
      storage = Pathname(root).join("storage")
      sources = { "test.sqlite3" => "test%d.sqlite3", "test_prices.sqlite3" => "test%d_prices.sqlite3" }
      (2..workers).flat_map do |k|
        sources.map do |source, target_format|
          target = storage.join(format(target_format, k))
          FileUtils.rm_f([ "#{target}-wal", "#{target}-shm" ])
          FileUtils.cp(storage.join(source), target)
          target.to_s
        end
      end
    end
  end
end

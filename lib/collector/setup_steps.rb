module Collector
  # The database and clean-up commands bin/setup runs; `--ci` drops the database ones and keeps tmp/cache (spec 093
  # decision 8). Required by path from bin/setup; not autoloaded.
  module SetupSteps
    # @param argv [Array<String>] bin/setup's arguments
    # @return [Array<String>] commands to run in order; none with `--ci`
    def self.database_commands(argv) = raise(NotImplementedError)

    # @param argv [Array<String>] bin/setup's arguments
    # @return [Array<String>] commands to run in order; with `--ci`, none clears tmp/cache
    def self.clear_commands(argv) = raise(NotImplementedError)
  end
end

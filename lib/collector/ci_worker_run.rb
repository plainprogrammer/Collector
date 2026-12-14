module Collector
  # Runs one RSpec process per worker group and reports them as spec 093 decision 5 says: a line as each ends, each
  # worker's output as one block in worker order, and a one-process replay for each worker that didn't pass.
  # Development tooling, required by path; not autoloaded.
  class CiWorkerRun
    # @param groups [Array<Array<String>>] the files of workers 1..W, in order
    # @param seed [Integer] the seed every worker runs with
    # @param out [IO] where the lines, blocks and replays go
    # @param command [Array<String>] the RSpec command, before `--seed`
    # @param env [Hash{String => String}] extra environment for every worker
    def initialize(groups:, seed:, out: $stdout, command: %w[bin/rspec], env: {})
      @groups, @seed, @out, @command, @env = groups, seed, out, command, env
    end

    # Runs the workers to the end, or until an interrupt or termination signal, and stops every one before returning.
    #
    # @return [Boolean] true only if every worker exited 0
    def call = raise(NotImplementedError)
  end
end

require "shellwords"

module WyrmsHoard
  # One of M groups of spec files, formed by parallel_tests from the committed run-time log, or by file size without
  # one (spec 035 decision 6). The same files on every machine, whatever its core count. Development tooling, required
  # by path; not autoloaded and not in the image.
  #
  # @see file:release-and-deploy.md
  class CiShard
    RUNTIME_LOG = "spec/support/runtime_log.txt"

    attr_reader :index, :total

    def initialize(index:, total:, log: RUNTIME_LOG)
      @index, @total, @log = index, total, log
    end

    # How the files are spread over the shards: by recorded run time when the run-time log exists, by file size when
    # it doesn't, so a missing log still gives every machine the same split.
    #
    # @return [Symbol] `:runtime` or `:filesize`
    def grouping = File.file?(@log) ? :runtime : :filesize

    # The spec files of this shard. Loads parallel_tests, so it is only for the CI runner.
    #
    # @return [Array<String>] the spec files this shard runs, as paths under `spec`
    def files
      require "parallel_tests"
      require "parallel_tests/rspec/runner"
      options = grouping == :runtime ? { group_by: :runtime, runtime_log: @log, allowed_missing_percent: 100 } : { group_by: :filesize }
      ParallelTests::RSpec::Runner.tests_in_groups([ "spec" ], total, options).fetch(index - 1)
    end

    # The command that reruns a shard's files in the same order, to reproduce a failed GitHub shard locally.
    #
    # @param files [Array<String>] the shard's spec files
    # @param seed [Integer, String] the RSpec seed of the run to replay
    # @return [String] a shell command line, with the file names shell-escaped
    def self.replay_command(files:, seed:) = "CI=true bin/rspec --seed #{seed} --profile 10 #{files.shelljoin}"
  end
end

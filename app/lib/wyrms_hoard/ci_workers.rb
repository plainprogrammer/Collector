require "etc"

module WyrmsHoard
  # How many RSpec workers bin/ci runs and which spec files each one gets (spec 093 decisions 3 and 5). Development
  # tooling, required by path; not autoloaded and not in the image.
  module CiWorkers
    # An override that isn't a whole number in `RANGE`.
    Invalid = Class.new(ArgumentError)

    # W and where it came from: `:default` or `:PARALLEL_TEST_PROCESSORS`.
    Count = Data.define(:workers, :source)

    # The override's accepted values (spec 093 decision 3).
    RANGE = (1..16)

    # The default's ceiling: more slices added overhead without a reliably shorter run (spec 093 decision 3).
    CAP = 4

    # Chooses W from the environment and the processors available (spec 093 decision 3).
    #
    # An empty override counts as unset, as `PARALLEL_TEST_PROCESSORS= bin/ci` clears it in a shell.
    #
    # @param env [Hash{String => String}] the environment, read for PARALLEL_TEST_PROCESSORS
    # @param processors [Integer] processors available to the process (see {.available_processors})
    # @return [Count] W and its source
    # @raise [Invalid] for an override that isn't a whole number in `RANGE`
    def self.count(env:, processors:)
      override = env["PARALLEL_TEST_PROCESSORS"]
      return Count.new(workers: (processors / 2).clamp(1, CAP), source: :default) if override.nil? || override.empty?

      # Strict digits only: Integer() would accept " 3", "0x10" and "1_0".
      workers = override.match?(/\A\d+\z/) ? override.to_i : nil
      unless workers && RANGE.cover?(workers)
        raise Invalid, "PARALLEL_TEST_PROCESSORS must be a whole number from #{RANGE.min} to #{RANGE.max}, got #{override.inspect}"
      end

      Count.new(workers: workers, source: :PARALLEL_TEST_PROCESSORS)
    end

    # The processors this process may use: the logical count, lowered to the cgroup's CPU quota when one is set, so a
    # 2-vCPU container on a large host counts 2 (spec 093 decision 3).
    #
    # @param nprocessors [Integer] the logical processor count
    # @param cgroup_cpu_max [String] path of the cgroup v2 `cpu.max` file, absent outside Linux
    # @return [Integer] at least 1
    def self.available_processors(nprocessors: Etc.nprocessors, cgroup_cpu_max: "/sys/fs/cgroup/cpu.max")
      quota, period = File.read(cgroup_cpu_max).split
      return [ nprocessors, 1 ].max unless quota&.match?(/\A\d+\z/) && period&.match?(/\A\d+\z/) && period.to_i.positive?

      [ [ (quota.to_f / period.to_i).ceil, nprocessors ].min, 1 ].max
    rescue SystemCallError
      [ nprocessors, 1 ].max
    end

    # The files `bin/ci fast` runs: every given spec file not under spec/system/ (spec 093 decision 2).
    #
    # @param files [Array<String>] spec file paths relative to the root
    # @return [Array<String>] the same order, system specs removed
    def self.fast_files(files) = files.reject { it.start_with?("spec/system/") }

    # Spreads files over workers by run time from the log, or by file size without it, through parallel_tests'
    # grouping as {WyrmsHoard::CiShard} uses it (spec 093 decision 5). Loads parallel_tests on first call.
    #
    # @param files [Array<String>] spec file paths
    # @param workers [Integer] W
    # @param log [String] the run-time log's path
    # @return [Array<Array<String>>] at most W groups, none empty, holding every file once
    def self.groups(files, workers:, log: "spec/support/runtime_log.txt")
      require "parallel_tests"
      require "parallel_tests/rspec/runner"
      options = File.file?(log) ? { group_by: :runtime, runtime_log: log, allowed_missing_percent: 100 } : { group_by: :filesize }
      ParallelTests::RSpec::Runner.tests_in_groups(files, workers, options).reject(&:empty?)
    end
  end
end

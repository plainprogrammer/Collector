require "etc"

module Collector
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
    # @param env [Hash{String => String}] the environment, read for PARALLEL_TEST_PROCESSORS
    # @param processors [Integer] processors available to the process (see {.available_processors})
    # @return [Count] W and its source
    # @raise [Invalid] for an override that isn't a whole number in `RANGE`
    def self.count(env:, processors:) = raise(NotImplementedError)

    # The processors this process may use: the logical count, lowered to the cgroup's CPU quota when one is set, so a
    # 2-vCPU container on a large host counts 2 (spec 093 decision 3).
    #
    # @param nprocessors [Integer] the logical processor count
    # @param cgroup_cpu_max [String] path of the cgroup v2 `cpu.max` file, absent outside Linux
    # @return [Integer] at least 1
    def self.available_processors(nprocessors: Etc.nprocessors, cgroup_cpu_max: "/sys/fs/cgroup/cpu.max") = raise(NotImplementedError)

    # The files `bin/ci fast` runs: every given spec file not under spec/system/ (spec 093 decision 2).
    #
    # @param files [Array<String>] spec file paths relative to the root
    # @return [Array<String>] the same order, system specs removed
    def self.fast_files(files) = raise(NotImplementedError)

    # Spreads files over workers by run time from the log, or by file size without it, through parallel_tests'
    # grouping as {Collector::CiShard} uses it (spec 093 decision 5). Loads parallel_tests on first call.
    #
    # @param files [Array<String>] spec file paths
    # @param workers [Integer] W
    # @param log [String] the run-time log's path
    # @return [Array<Array<String>>] at most W groups, none empty, holding every file once
    def self.groups(files, workers:, log: "spec/support/runtime_log.txt") = raise(NotImplementedError)
  end
end

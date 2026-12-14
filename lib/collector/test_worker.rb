module Collector
  # The test worker's name suffix, from TEST_ENV_NUMBER (spec 093 decision 4). Required by path from
  # config/environments/test.rb and spec support; not autoloaded.
  module TestWorker
    # TEST_ENV_NUMBER is neither empty nor a whole number from 2 to 16.
    Invalid = Class.new(ArgumentError)

    # @param env [Hash{String => String}] the environment
    # @return [String] "" for worker 1, "2".."16" for worker K
    # @raise [Invalid] naming TEST_ENV_NUMBER for any other value
    def self.suffix(env = ENV) = raise(NotImplementedError)
  end
end

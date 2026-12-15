module WyrmsHoard
  # The test worker's name suffix, from TEST_ENV_NUMBER (spec 093 decision 4). Required by path from
  # config/environments/test.rb and spec support; not autoloaded. config/database.yml and config/storage.yml
  # interpolate TEST_ENV_NUMBER directly, so test.rb calls {.suffix} at boot to stop on a value they would
  # otherwise turn into a stray file name.
  module TestWorker
    # TEST_ENV_NUMBER is neither empty nor a whole number from 2 to 16.
    Invalid = Class.new(ArgumentError)

    # Worker 1 sets TEST_ENV_NUMBER to "" (or leaves it unset) and keeps today's names; worker K sets "K".
    #
    # @param env [Hash{String => String}] the environment
    # @return [String] "" for worker 1, "2".."16" for worker K
    # @raise [Invalid] naming TEST_ENV_NUMBER for any other value
    def self.suffix(env = ENV)
      value = env["TEST_ENV_NUMBER"].to_s
      return "" if value.empty?
      return value if value.match?(/\A([2-9]|1[0-6])\z/)

      raise Invalid, "TEST_ENV_NUMBER must be empty or a whole number from 2 to 16, not #{value.inspect}"
    end
  end
end

module Collector
  # The per-checkout lock bin/ci holds while it prepares the worker databases and runs RSpec, so two runs never share
  # one checkout's test databases (spec 093 decision 4). Development tooling, required by path; not autoloaded.
  class CiLock
    # Another live process holds the lock; the message names its process id and group.
    Held = Class.new(StandardError)

    # Takes the lock without waiting. The operating system releases it when the process exits, so a killed holder
    # never blocks a later run.
    #
    # @param path [String] the lock file, created if missing
    # @param group [Symbol, String] the bin/ci group, written beside the process id
    # @return [CiLock] the held lock
    # @raise [Held] naming the holder's process id and group
    def self.acquire!(path:, group:) = raise(NotImplementedError)

    # Releases the lock early; exiting releases it too.
    #
    # @return [void]
    def release = raise(NotImplementedError)
  end
end

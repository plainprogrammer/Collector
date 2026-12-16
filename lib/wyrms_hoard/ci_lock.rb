module WyrmsHoard
  # The per-checkout lock bin/ci holds while it prepares the worker databases and runs RSpec, so two runs never share
  # one checkout's test databases (spec 093 decision 4). Development tooling, required by path; not autoloaded.
  #
  # The lock is an exclusive `flock` on a file the process keeps open for its whole life, so the operating system
  # frees it when the holder, and every child it shared the lock with ({#share_with_children}), has died, however they
  # died; there is no stale lock to clean up.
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
    def self.acquire!(path:, group:)
      # Not truncated on open: a refused caller must leave the holder's line readable.
      file = File.open(path, File::RDWR | File::CREAT, 0o644)
      unless file.flock(File::LOCK_EX | File::LOCK_NB)
        holder = file.read.to_s.strip
        file.close
        pid, held_group = holder.split(" ", 2)
        ended = " (it has ended; its RSpec step is still stopping)" if pid && !running?(pid.to_i)
        raise Held, "Another bin/ci run holds #{path}: process #{pid || "unknown"}, group #{held_group || "unknown"}#{ended}"
      end

      file.truncate(0)
      file.rewind
      file.write("#{Process.pid} #{group}\n")
      file.flush
      new(file)
    end

    # @api private
    def self.running?(pid)
      Process.kill(0, pid)
      true
    rescue Errno::ESRCH
      false
    rescue Errno::EPERM
      true
    end
    private_class_method :running?

    # @api private
    def initialize(file)
      @file = file
    end

    # Lets the processes started from now on hold the lock too, so it stays held until the last of them ends, not only
    # until this one does: killing bin/ci alone would otherwise free the lock while its workers still use the
    # databases. Call it after any step that may start a daemon, which would hold the lock for good. A child keeps it
    # from its own children with `close_others: true`.
    #
    # @return [void]
    def share_with_children
      @file.close_on_exec = false
    end

    # Releases the lock early; exiting releases it too.
    #
    # @return [void]
    def release
      return if @file.closed?

      @file.flock(File::LOCK_UN)
      @file.close
    end
  end
end

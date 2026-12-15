require "fileutils"
require "shellwords"

module WyrmsHoard
  # Runs one RSpec process per worker group and reports them as spec 093 decision 5 says: a line as each ends, each
  # worker's output as one block in worker order, and a one-process replay for each worker that didn't pass.
  # Development tooling, required by path; not autoloaded.
  #
  # Each worker runs in its own process group, so a signal to the group reaches its children (a browser, a server)
  # and no worker process outlives {#call}. Output goes to `tmp/ci_worker_K.log` under the working directory and is
  # printed only after the workers end, so no two workers' lines interleave.
  class CiWorkerRun
    # How long a worker gets to exit after TERM before its group is killed (seconds).
    GRACE = 5

    # @param groups [Array<Array<String>>] the files of workers 1..W, in order
    # @param seed [Integer] the seed every worker runs with
    # @param out [IO] where the lines, blocks and replays go
    # @param command [Array<String>] the RSpec command, before `--seed`
    # @param env [Hash{String => String}] extra environment for every worker
    # @raise [ArgumentError] for an empty group: RSpec given no files runs the whole suite
    def initialize(groups:, seed:, out: $stdout, command: %w[bin/rspec], env: {})
      raise ArgumentError, "worker #{groups.index(&:empty?) + 1} has no files; RSpec would run the whole suite" if groups.any?(&:empty?)

      @groups, @seed, @out, @command, @env = groups, seed, out, command, env
    end

    # Runs the workers to the end, or until an interrupt or termination signal, and stops every one before returning.
    # Worker K gets `TEST_ENV_NUMBER` `""` for K = 1 and `"K"` otherwise, whatever the parent's
    # `PARALLEL_TEST_FIRST_IS_1` says (spec 093 decision 4).
    #
    # @return [Boolean] true only if every worker exited 0
    def call
      FileUtils.mkdir_p("tmp")
      @interrupted = false
      previous = %w[INT TERM].to_h { |sig| [ sig, Signal.trap(sig) { @interrupted = true } ] }
      @results = {}
      @starts = {}
      @pids = {}
      begin
        @groups.each_index { |i| spawn_worker(i + 1) }
        wait_for_workers
      ensure
        stop_unfinished
        previous.each { |sig, handler| Signal.trap(sig, handler) }
      end
      report
      !@interrupted && @results.values.all? { |_, status| status&.success? }
    end

    private

    def log_path(number) = "tmp/ci_worker_#{number}.log"

    def spawn_worker(number)
      env = @env.merge("TEST_ENV_NUMBER" => number == 1 ? "" : number.to_s)
      args = @command + [ "--seed", @seed.to_s, "--profile", "10", *@groups[number - 1] ]
      @starts[number] = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      @pids[number] = Process.spawn(env, *args, in: File::NULL, out: log_path(number), err: [ :child, :out ], pgroup: true)
    end

    # Polls rather than blocking in wait, so a trapped signal is noticed within a tick.
    def wait_for_workers
      until @interrupted || @pids.empty?
        @pids.dup.each do |number, pid|
          _, status = Process.wait2(pid, Process::WNOHANG)
          next unless status

          @pids.delete(number)
          finish(number, status)
        end
        sleep 0.05
      end
    end

    def finish(number, status)
      seconds = Process.clock_gettime(Process::CLOCK_MONOTONIC) - @starts[number]
      @results[number] = [ seconds, status ]
      examples, failures = counts(number)
      @out.puts "Worker #{number}: #{describe(status)} — #{examples} examples, #{failures} failures, #{format('%.1f', seconds)} s"
      @out.flush
    end

    def describe(status)
      return "killed by #{Signal.signame(status.termsig)}" if status.signaled?

      status.success? ? "passed" : "failed"
    end

    def counts(number)
      text = File.read(log_path(number), encoding: "UTF-8").scrub
      match = text.match(/^(\d+) examples?, (\d+) failures?/)
      match ? [ match[1], match[2] ] : [ 0, 0 ]
    end

    # Signals each unfinished worker's whole process group, waits, then kills what is left.
    def stop_unfinished
      return if @pids.empty?

      signal_groups("TERM")
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + GRACE
      reap_until(deadline)
      signal_groups("KILL")
      reap_until(Process.clock_gettime(Process::CLOCK_MONOTONIC) + GRACE)
    end

    def signal_groups(signal)
      @pids.each_value do |pid|
        Process.kill(signal, -pid)
      rescue Errno::ESRCH, Errno::EPERM
        nil
      end
    end

    def reap_until(deadline)
      while @pids.any? && Process.clock_gettime(Process::CLOCK_MONOTONIC) < deadline
        @pids.dup.each do |number, pid|
          _, status = Process.wait2(pid, Process::WNOHANG)
          next unless status

          @pids.delete(number)
          @results[number] = [ Process.clock_gettime(Process::CLOCK_MONOTONIC) - @starts[number], status ]
        end
        sleep 0.05
      end
    end

    def report
      @groups.each_index do |i|
        number = i + 1
        @out.puts "--- Worker #{number} (#{@groups[i].size} files) ---"
        @out.puts File.exist?(log_path(number)) ? File.read(log_path(number), encoding: "UTF-8").scrub : ""
      end
      failed = @groups.each_index.map { |i| i + 1 }.reject { |n| @results[n] && @results[n][1].success? }
      return if failed.empty?

      @out.puts "Failed workers:"
      failed.each do |number|
        files = Shellwords.join(@groups[number - 1])
        @out.puts "Worker #{number}: CI=true bin/rspec --seed #{@seed} --profile 10 #{files}".rstrip
      end
      @out.flush
    end
  end
end

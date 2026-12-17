# Implementation Plan: RSpec Runs in Parallel Workers, Locally and in Each GitHub Shard

**Goal:** `bin/ci` runs RSpec in W isolated workers locally and in each GitHub shard, adds `bin/ci fast` and `bin/ci rspec serial` with a weekly serial workflow, shortens shard setup, and measures the result.
**Spec:** docs/specs/093-parallel-local-ci/spec.md
**Decisions:** none new; spec 093 decisions 1–8 (spec 035 superseded in part)
**Created:** 2026-12-14

## Global Constraints

- Ruby 4.0.10 (`.ruby-version`), Rails 8.1.4; run Ruby through the session's mise Ruby, never macOS's 2.6.
- `bin/ci` (`config/ci.rb`) is the single CI definition; the hook and the workflows name groups, never commands (spec 035 decision 4).
- CI tooling under `lib/collector/` is required by path, not autoloaded, with a YARD summary on every public class, module and method (`.claude/rules/code-documentation.md`; the comment ratchet fails otherwise). New CI-only files are added to `.dockerignore` beside `lib/collector/ci_shard.rb`.
- Worker 1 keeps today's names (`storage/test.sqlite3`, `tmp/storage`, …); worker K > 1 adds K (spec decision 4).
- `parallel_tests` is used only for grouping (`ParallelTests::RSpec::Runner.tests_in_groups`), never its CLI (spec decision 5).
- Every RSpec command `bin/ci` runs keeps `--profile 10` (spec 035 decision 8).
- No Python in the repository; scripts are Ruby or Bash.
- No change to `bin/rspec`, or to `bin/setup` without `--ci` (FR-3, FR-5).
- Tests before code: every task starts from a failing example (`.claude/CLAUDE.md` hard gates). Specs tag their type and use `:aggregate_failures` for several expectations (`.claude/rules/testing.md`).
- Suite command: `bin/ci`. Expected: every step passes; the RSpec step prints W and its source, one line per worker as it ends, one block per worker, and `✅ Continuous Integration passed`.

## Review Focus

1. **Worker 1's names must not move.** `bin/rspec`, `bin/ci rspec serial` and `script/ci/record_runtime_log` rely on today's paths. Pinned in T4: test case "worker 1 keeps today's names".
2. **No worker outlives the step.** An interrupt (the hook's 900 s timeout) must stop every worker and still print replays. Pinned in T5: test case "an interrupt stops every worker and prints replays".
3. **A dead holder never blocks the next run.** The lock must free itself when its process dies. Pinned in T3: test case "a lock whose holder died is taken over".
4. **Copied databases are whole.** A stale `-wal` or `-shm` beside a copied worker database would corrupt it. Pinned in T7: test case "stale WAL and SHM files of a worker are removed".
5. **A shard's workers run exactly the shard's files.** Pinned in T2: test case "a shard's worker groups hold exactly the shard's files".

## Wave 0: Contracts and Stubs

### Task T0: Contracts and stubs

**Implements:** FR-1, FR-2, FR-5
**Files:**
- Create: `lib/collector/ci_workers.rb`, `lib/collector/ci_lock.rb`, `lib/collector/ci_worker_run.rb`, `lib/collector/ci_worker_databases.rb`, `lib/collector/test_worker.rb`, `lib/collector/setup_steps.rb`
- Create: `spec/lib/collector/ci_workers_spec.rb`, `spec/lib/collector/ci_lock_spec.rb`, `spec/lib/collector/ci_worker_run_spec.rb`, `spec/lib/collector/ci_worker_databases_spec.rb`, `spec/lib/collector/test_worker_spec.rb`, `spec/lib/collector/setup_steps_spec.rb`
- Modify: `spec/lib/collector/ci_groups_spec.rb` (new forms, failing)

**Interfaces:**
- Consumes: nothing.
- Produces:
  - `Collector::CiGroups.parse(argv) -> CiGroups::Selection` with `Selection = Data.define(:group, :index, :total)`; `group` is one of `:all, :checks, :rspec, :serial, :fast`.
  - `Collector::CiWorkers::Invalid < ArgumentError`
  - `Collector::CiWorkers.count(env:, processors:) -> CiWorkers::Count` with `Count = Data.define(:workers, :source)`; `source` is `:default` or `:PARALLEL_TEST_PROCESSORS`.
  - `Collector::CiWorkers.available_processors(nprocessors: Etc.nprocessors, cgroup_cpu_max: "/sys/fs/cgroup/cpu.max") -> Integer`
  - `Collector::CiWorkers.fast_files(files) -> Array<String>`
  - `Collector::CiWorkers.groups(files, workers:, log: Collector::CiShard::RUNTIME_LOG) -> Array<Array<String>>`
  - `Collector::CiLock.acquire!(path:, group:) -> Collector::CiLock` (raises `CiLock::Held` naming the holder's pid and group); `#release -> void`
  - `Collector::CiWorkerDatabases.copy(workers:, root:) -> Array<String>` (paths written)
  - `Collector::CiWorkerRun.new(groups:, seed:, out: $stdout, command: %w[bin/rspec], env: {}).call -> Boolean`
  - `Collector::TestWorker.suffix(env = ENV) -> String` (`""` or `"2"`–`"16"`; raises `TestWorker::Invalid`)
  - `Collector::SetupSteps.database_commands(argv) -> Array<String>`; `Collector::SetupSteps.clear_commands(argv) -> Array<String>`

**Test cases:**
- `parse accepts the new forms` — Given `["rspec", "serial"]` and `["fast"]`, when parsed, then the groups are `:serial` and `:fast` (fails until T1).
- `count's default rule` — Given no override and 1, 2, 7, 8, 32 processors, when counted, then 1, 1, 3, 4, 4 with source `:default` (fails until T2).
- `suffix of worker 1` — Given `TEST_ENV_NUMBER` unset or empty, when suffixed, then `""` (fails until T4).
- One failing example per other stub, each raising `NotImplementedError` from the stub.

**Depends on:** nothing
**Wave:** 0

```ruby
# lib/collector/ci_workers.rb
require "etc"

module Collector
  # How many RSpec workers bin/ci runs and which files each gets (spec 093 decisions 3 and 5).
  # Development tooling, required by path; not autoloaded and not in the image.
  module CiWorkers
    Invalid = Class.new(ArgumentError)
    Count = Data.define(:workers, :source)
    RANGE = (1..16)
    CAP = 4

    # @param env [Hash] the environment, read for PARALLEL_TEST_PROCESSORS
    # @param processors [Integer] processors available to the process
    # @return [Count] W and where it came from
    # @raise [Invalid] for an override that isn't a whole number in RANGE
    def self.count(env:, processors:) = raise(NotImplementedError)

    # @return [Integer] the logical processor count, lowered to the cgroup's CPU quota when one is set
    def self.available_processors(nprocessors: Etc.nprocessors, cgroup_cpu_max: "/sys/fs/cgroup/cpu.max") = raise(NotImplementedError)

    # @return [Array<String>] the files not under spec/system/
    def self.fast_files(files) = raise(NotImplementedError)

    # @return [Array<Array<String>>] non-empty groups, by run time from the log or by file size without it
    def self.groups(files, workers:, log: "spec/support/runtime_log.txt") = raise(NotImplementedError)
  end
end

# lib/collector/ci_lock.rb
module Collector
  # The per-checkout lock bin/ci holds while it prepares worker databases and runs RSpec (spec 093 decision 4).
  class CiLock
    Held = Class.new(StandardError)

    # @return [CiLock] the held lock
    # @raise [Held] naming the holder's process id and group
    def self.acquire!(path:, group:) = raise(NotImplementedError)

    # Releases the lock; the operating system also releases it when the process exits.
    def release = raise(NotImplementedError)
  end
end

# lib/collector/ci_worker_databases.rb
module Collector
  # Copies worker 1's prepared test databases to workers 2..W (spec 093 decision 4).
  module CiWorkerDatabases
    # @return [Array<String>] the paths written
    def self.copy(workers:, root:) = raise(NotImplementedError)
  end
end

# lib/collector/ci_worker_run.rb
module Collector
  # Runs one bin/rspec per worker group, prints lines, blocks and replays (spec 093 decision 5).
  class CiWorkerRun
    def initialize(groups:, seed:, out: $stdout, command: %w[bin/rspec], env: {})
      @groups, @seed, @out, @command, @env = groups, seed, out, command, env
    end

    # @return [Boolean] true only if every worker exited 0
    def call = raise(NotImplementedError)
  end
end

# lib/collector/test_worker.rb
module Collector
  # The test worker's name suffix from TEST_ENV_NUMBER (spec 093 decision 4). Read by the test environment's config.
  module TestWorker
    Invalid = Class.new(ArgumentError)

    # @return [String] "" for worker 1, "2".."16" for worker K
    # @raise [Invalid] naming TEST_ENV_NUMBER for any other value
    def self.suffix(env = ENV) = raise(NotImplementedError)
  end
end

# lib/collector/setup_steps.rb
module Collector
  # The database and clean-up commands bin/setup runs, with and without --ci (spec 093 decision 8).
  module SetupSteps
    # @return [Array<String>] commands to run, none with --ci
    def self.database_commands(argv) = raise(NotImplementedError)

    # @return [Array<String>] commands to run; with --ci, tmp/cache is kept
    def self.clear_commands(argv) = raise(NotImplementedError)
  end
end
```

Run `bin/rspec spec/lib/collector/` and confirm the new examples FAIL. Commit: `test(093): add contract tests`.

## Wave 1: Building Blocks

### Task T1: New `bin/ci` forms

**Files:**
- Modify: `lib/collector/ci_groups.rb`, `spec/lib/collector/ci_groups_spec.rb`

**Interfaces:**
- Consumes: `Collector::CiGroups.parse(argv)` (T0).
- Produces: `Selection` groups `:all, :checks, :rspec, :serial, :fast`; `CiGroups::FORMS` lists `bin/ci rspec serial` and `bin/ci fast`.

**Test cases:**
- `accepts rspec serial` — Given `["rspec", "serial"]`, when parsed, then `Selection(:serial, nil, nil)`.
- `accepts fast` — Given `["fast"]`, when parsed, then `Selection(:fast, nil, nil)`.
- `refuses mixed forms` — Given `rspec serial 1/4`, `fast 1/4`, `serial`, `rspec 5/4`, when parsed, then `Unknown` whose message names every accepted form including `bin/ci rspec serial` and `bin/ci fast`.
- `keeps the old forms` — Given `[]`, `checks`, `rspec`, `rspec 2/4`, when parsed, then the same selections as before.

**Implements:** FR-1 | **Satisfies:** AC-3.2
**Depends on:** Wave 0
**Wave:** 1

### Task T2: Worker count and groups

**Files:**
- Modify: `lib/collector/ci_workers.rb`, `spec/lib/collector/ci_workers_spec.rb`

**Interfaces:**
- Consumes: `Collector::CiShard::RUNTIME_LOG`, `ParallelTests::RSpec::Runner.tests_in_groups(tests, num_groups, options)` (as `CiShard` calls it, `allowed_missing_percent: 100`).
- Produces: T0's `CiWorkers` signatures, implemented.

**Test cases:**
- `default rule` — Given no override and 1, 2, 7, 8, 32 processors, when counted, then 1, 1, 3, 4, 4, source `:default`.
- `override` — Given `PARALLEL_TEST_PROCESSORS` `"3"`, `"16"`, when counted, then 3 and 16, source `:PARALLEL_TEST_PROCESSORS`.
- `invalid override` — Given `"0"`, `"17"`, `"-1"`, `"two"`, `" 3"`, when counted, then `Invalid` whose message names `PARALLEL_TEST_PROCESSORS` and `1 to 16`.
- `cgroup quota` — Given 32 processors and a `cpu.max` file reading `200000 100000`, when counted for availability, then 2; given `max 100000` or no file, then 32.
- `fast files` — Given the real `Dir["spec/**/*_spec.rb"]`, when filtered, then no path starts with `spec/system/` and every other path is kept.
- `every file once` — Given the real spec files and 1–4 workers, with the log and with a missing log, when grouped, then every file appears in exactly one group and no group is empty.
- `a shard's worker groups hold exactly the shard's files` — Given `CiShard.new(index: 2, total: 4).files` and 4 workers, when grouped, then the groups' union sorted equals the shard's files sorted, with no duplicates.
- `more workers than files` — Given 2 files and 4 workers, when grouped, then 2 groups.

**Implements:** FR-2 | **Satisfies:** AC-1.3, AC-1.5 (the rule), AC-2.1 (the file rule), AC-4.1 (grouping)
**Depends on:** Wave 0
**Wave:** 1

### Task T3: The checkout lock

**Files:**
- Modify: `lib/collector/ci_lock.rb`, `spec/lib/collector/ci_lock_spec.rb`

**Interfaces:**
- Consumes: nothing.
- Produces: `CiLock.acquire!(path:, group:)` taking an exclusive non-blocking `flock` on `path`, writing `"<pid> <group>\n"`, keeping the file open for the process's life; `#release` unlocks and closes. `Held#message` is `"Another bin/ci run holds <path>: process <pid>, group <group>"`.

**Test cases:**
- `acquires a free lock` — Given no holder, when acquired, then the file holds this pid and group.
- `refuses a held lock` — Given a child process holding the lock for group `rspec`, when acquired with group `fast`, then `Held` naming the child's pid and `rspec`.
- `a lock whose holder died is taken over` — Given a child that acquired the lock and was killed with `KILL`, when acquired, then it succeeds.
- `release frees it` — Given a held lock released, when acquired again in another process, then it succeeds.

**Implements:** FR-2 | **Satisfies:** AC-1.12
**Depends on:** Wave 0
**Wave:** 1

### Task T4: Per-worker state

**Files:**
- Modify: `lib/collector/test_worker.rb`, `spec/lib/collector/test_worker_spec.rb`, `config/database.yml`, `config/storage.yml`, `config/environments/test.rb`, `spec/support/system.rb`, `spec/system/collection_export_spec.rb`, `spec/models/mtg/art/decoder_spec.rb`, `spec/system/art_fingerprint_spec.rb`, `spec/models/prices_record_spec.rb`, `spec/config/prices_database_spec.rb`, `spec/models/mtg/art_spec.rb`
- Create: `spec/config/test_worker_names_spec.rb`

**Interfaces:**
- Consumes: `Collector::TestWorker.suffix(env)` (T0).
- Produces: decision 4's names: `database.yml` test entries `storage/test<%= ENV["TEST_ENV_NUMBER"] %>.sqlite3` and `storage/test<%= ENV["TEST_ENV_NUMBER"] %>_prices.sqlite3`; `storage.yml` test root `tmp/storage<%= ENV["TEST_ENV_NUMBER"] %>`; `test.rb` requires `lib/collector/test_worker` first, calls `suffix` (stopping boot on `Invalid`), and sets `config.x.catalog_download_dir` to `tmp/catalog<suffix>` and `config.paths["log"]` to `log/test<suffix>.log`; `DOWNLOADS = Rails.root.join("tmp/downloads#{Collector::TestWorker.suffix}")`.

**Test cases:**
- `worker 1 keeps today's names` — Given `TEST_ENV_NUMBER` empty, when `bin/rails runner` prints the primary and prices database paths, the Active Storage root, the catalog dir and the log path with `RAILS_ENV=test`, then they are `storage/test.sqlite3`, `storage/test_prices.sqlite3`, `tmp/storage`, `tmp/catalog`, `log/test.log`.
- `worker 3's names` — Given `TEST_ENV_NUMBER=3`, when the same runner runs, then `storage/test3.sqlite3`, `storage/test3_prices.sqlite3`, `tmp/storage3`, `tmp/catalog3`, `log/test3.log`.
- `suffix rule` — Given `""`, nil, `"2"`, `"16"`, when suffixed, then `""`, `""`, `"2"`, `"16"`; given `"1"`, `"0"`, `"17"`, `"x"`, then `Invalid` naming `TEST_ENV_NUMBER`.
- `boot stops on a bad number` — Given `TEST_ENV_NUMBER=1`, when `bin/rails runner 1` runs with `RAILS_ENV=test`, then it exits non-zero and its output names `TEST_ENV_NUMBER`.
- `path assertions follow the worker` — Given the three path specs run with `TEST_ENV_NUMBER=2`, when run, then they pass (each asserts the path with `Collector::TestWorker.suffix`).
- `scratch images in a temp dir` — Given `decoder_spec.rb` and `art_fingerprint_spec.rb`, when read, then neither names `tmp/decoder-spec` or `tmp/art-agreement-spec`.

**Implements:** FR-2 | **Satisfies:** AC-1.6, AC-1.13 (the boot half)
**Depends on:** Wave 0
**Wave:** 1

### Task T5: The worker runner

**Files:**
- Modify: `lib/collector/ci_worker_run.rb`, `spec/lib/collector/ci_worker_run_spec.rb`
- Create: `script/ci/parallel_rspec`

**Interfaces:**
- Consumes: T0's `CiWorkerRun` signature.
- Produces: `CiWorkerRun#call` spawns, per group K (1-based), `command + ["--seed", seed, "--profile", "10", *files]` with `env.merge("TEST_ENV_NUMBER" => K == 1 ? "" : K.to_s)`, stdout and stderr to `tmp/ci_worker_K.log`, each in its own process group; prints `Worker K: passed|failed|killed by SIGNAL — N examples, F failures, T s` as each ends; then each log whole in worker order under `--- Worker K (N files) ---`; then `Failed workers:` and `Worker K: CI=true bin/rspec --seed S --profile 10 <files>` for each worker that didn't pass. On `INT`/`TERM` it signals every worker's process group, waits, prints blocks and replays for unfinished workers, and returns false. `script/ci/parallel_rspec SEED GROUPS_JSON` builds a `CiWorkerRun` from a JSON array of file arrays and exits 0 or 1.

**Test cases:** (each runs against throwaway spec files in a temp dir, `command` pointing at the bundle's `rspec`)
- `all pass` — Given two groups that pass, when called, then true, two end lines, two blocks in worker order, no replay.
- `one fails` — Given group 2 with a failing example, when called, then false, the end line says `Worker 2: failed`, and exactly one replay naming group 2's files in order with the seed.
- `replay reproduces` — Given the failing run's replay line, when run in the temp dir, then it fails on the same example.
- `killed worker` — Given a group whose example sends itself `KILL`, when called, then false and `Worker 1: killed by KILL`, with its replay.
- `an interrupt stops every worker and prints replays` — Given two groups that sleep, when the runner receives `TERM`, then it returns false within 10 s, no worker process remains, and both replays are printed.
- `no interleaving` — Given two workers printing 200 lines each, to stdout and stderr, when called, then each block's lines are contiguous.
- `worker numbers` — Given three groups, when called, then their `TEST_ENV_NUMBER`s were `""`, `"2"`, `"3"`, even with `PARALLEL_TEST_FIRST_IS_1=true` in the parent environment.

**Implements:** FR-2 | **Satisfies:** AC-1.7, AC-1.8, AC-1.9, AC-1.10, AC-1.13 (the first-is-1 half)
**Depends on:** Wave 0
**Wave:** 1

### Task T6: `bin/setup --ci`

**Files:**
- Modify: `lib/collector/setup_steps.rb`, `spec/lib/collector/setup_steps_spec.rb`, `bin/setup`

**Interfaces:**
- Consumes: T0's `SetupSteps` signatures.
- Produces: without `--ci`, `database_commands` returns today's `["bin/rails db:prepare", ("bin/rails db:reset" with --reset), ("bin/rails db:test:prepare" when db/schema.rb exists)]` and `clear_commands` returns `["bin/rails log:clear tmp:clear"]`; with `--ci`, `database_commands` returns `[]` and `clear_commands` returns `["bin/rails log:clear tmp:sockets:clear tmp:screenshots:clear"]` (keeping `tmp/cache`). `bin/setup` runs whatever they return.

**Test cases:**
- `today's commands` — Given `["--skip-server"]`, when asked, then today's database and clean-up commands.
- `ci commands` — Given `["--skip-server", "--ci"]`, when asked, then no database command and a clean-up that doesn't name `tmp:clear` or `tmp:cache:clear`.
- `reset still works` — Given `["--reset"]`, when asked, then `db:reset` follows `db:prepare`.

**Implements:** FR-5 | **Satisfies:** AC-5.1 (the setup half)
**Depends on:** Wave 0
**Wave:** 1

### Task T7: Worker databases

**Files:**
- Modify: `lib/collector/ci_worker_databases.rb`, `spec/lib/collector/ci_worker_databases_spec.rb`
- Create: `script/ci/prepare_worker_databases`

**Interfaces:**
- Consumes: T0's `CiWorkerDatabases.copy(workers:, root:)`.
- Produces: `copy` copies `storage/test.sqlite3` and `storage/test_prices.sqlite3` under `root` to `storage/testK.sqlite3` and `storage/testK_prices.sqlite3` for K in 2..workers, removing each target's `-wal` and `-shm` first, and returns the written paths. `script/ci/prepare_worker_databases W` runs `TEST_ENV_NUMBER= bin/rails db:test:prepare` and then `copy`; it exits non-zero if either fails.

**Test cases:**
- `copies to each worker` — Given worker 1's two files in a temp root and W = 3, when copied, then `test2`, `test3` and their prices files exist with worker 1's bytes.
- `stale WAL and SHM files of a worker are removed` — Given `storage/test2.sqlite3-wal` and `-shm` left from a killed run, when copied, then neither exists and `test2.sqlite3` opens with `SQLite3::Database` and passes `PRAGMA integrity_check`.
- `W = 1 copies nothing` — Given W = 1, when copied, then `[]`.
- `no schema dumped` — Given the script run in the worktree, when it finishes, then `git diff --quiet db/schema.rb db/prices_structure.sql` succeeds.

**Implements:** FR-2 | **Satisfies:** AC-1.11
**Depends on:** Wave 0
**Wave:** 1

## Wave 2: Wiring

### Task T8: `config/ci.rb` runs the groups

**Files:**
- Modify: `config/ci.rb`, `spec/config/ci_definition_spec.rb`, `.dockerignore`

**Interfaces:**
- Consumes: `CiGroups.parse` (T1); `CiWorkers.count`, `.available_processors`, `.fast_files`, `.groups` (T2); `CiLock.acquire!` (T3); `script/ci/parallel_rspec SEED GROUPS_JSON` (T5); `bin/setup --skip-server --ci` (T6); `script/ci/prepare_worker_databases W` (T7); `CiShard` (spec 035).
- Produces: before `CI.run`: parse the group; for `:all, :rspec, :fast` (and shards) count W, catching `CiWorkers::Invalid` with `abort`; for groups that run RSpec take the lock (`tmp/ci.lock`), aborting on `CiLock::Held`; choose the seed; form the files (all, `fast_files`, or the shard's) and the groups; write them to `tmp/ci_groups.json`; print `Workers: W (source)`, the seed, each worker's file count and, for a shard, spec 035's line and replay. Steps: `Setup` runs `bin/setup --skip-server --ci`; the checks as today; `Tests: prepare worker databases` runs `script/ci/prepare_worker_databases W` (W = 1 for `:serial`); `Tests: RSpec` runs `script/ci/parallel_rspec S tmp/ci_groups.json`, or for `:serial` `bin/rspec --seed S --profile 10`. `.dockerignore` gains the new `lib/collector/ci_*.rb` files.

**Test cases:**
- `every RSpec command keeps --profile 10` — Given `config/ci.rb`, when its `bin/rspec` and `parallel_rspec` lines are read, then the `bin/rspec` line has `--profile 10` (the runner adds it, T5).
- `setup runs with --ci` — Given `config/ci.rb`, when read, then the Setup step is `bin/setup --skip-server --ci`.
- `database step before RSpec, not in checks` — Given `config/ci.rb`, when read, then the database step comes right before the RSpec step and both are skipped for `:checks`.
- `invalid override stops worker groups only` — Given `PARALLEL_TEST_PROCESSORS=0`, when `bin/ci fast` runs, then it exits non-zero before `Setup` naming `1 to 16`; when `bin/ci checks` runs, then the value is ignored (run in a temp copy with every step stubbed to `true`).
- `a held lock stops the run` — Given a process holding `tmp/ci.lock` as `rspec`, when `bin/ci fast` runs, then it exits non-zero before `Setup` naming the holder.
- Existing YARD, ratchet and licence ordering examples still pass.

**Implements:** FR-1, FR-2, FR-3 | **Satisfies:** AC-1.1, AC-1.2, AC-1.4, AC-1.5, AC-1.11, AC-1.12, AC-1.14, AC-2.1, AC-3.1, AC-4.1, AC-5.1, AC-5.2
**Depends on:** Wave 1
**Wave:** 2

### Task T9: The workflows

**Files:**
- Modify: `.github/workflows/ci.yml`, `spec/image_publishing_spec.rb`
- Create: `.github/workflows/serial.yml`, `spec/serial_workflow_spec.rb`

**Interfaces:**
- Consumes: `bin/ci rspec N/M` and `bin/ci rspec serial` (T1, T8).
- Produces: the `rspec` job sets `env: PARALLEL_TEST_PROCESSORS: 4`; its install step becomes an `actions/cache` restore of `~/apt-archives` keyed `apt-${{ runner.os }}-${{ env.ImageOS }}-${{ env.ImageVersion }}-libvips-imagemagick`, then an install that, on a hit, runs `sudo apt-get install -y --no-install-recommends ~/apt-archives/*.deb` and falls back to today's mirror install with #306's check on a miss or failure, copying the downloaded archives into `~/apt-archives`. `serial.yml`: `on: schedule: cron "0 6 * * 1"` and `workflow_dispatch`; `permissions: contents: read`; one job with `timeout-minutes: 30`, the same pinned checkout, setup-ruby and upload-artifact SHAs as `ci.yml`, the same install step, `bin/ci rspec serial`, and `screenshots-serial` on failure.

**Test cases:**
- `shards run four workers` — Given `ci.yml`, when read, then the `rspec` job's env has `PARALLEL_TEST_PROCESSORS: "4"`, 4 shards, `fail-fast: false`, and its run step is `bin/ci rspec ${{ matrix.shard }}/${{ strategy.job-total }}`.
- `install falls back to the mirror` — Given the `rspec` job's install step, when read, then it contains #306's `getent hosts` check, `apt-get update` and `libvips imagemagick` on the miss path.
- `serial workflow shape` — Given `serial.yml`, when read, then the schedule is `0 6 * * 1`, `workflow_dispatch` is present, permissions are `contents: read`, the timeout is 30, it runs `bin/ci rspec serial`, uploads `screenshots-serial` on failure, and no step names `docker`, `ghcr` or `bin/kamal`.
- `same pinned actions` — Given both workflows, when their `uses:` lines are compared, then each action in `serial.yml` has the same SHA as in `ci.yml`.
- `nothing runs fast` — Given `.github/workflows/*.yml` and `.claude/hooks/pre_push_ci.rb`, when read, then none contains `bin/ci fast`.
- The existing libvips example (spec 014 AC-2.3) still finds libvips and imagemagick in the `rspec` job.

**Implements:** FR-3, FR-4 | **Satisfies:** AC-2.3, AC-3.3, AC-4.2, AC-5.3 (shape), AC-5.4
**Depends on:** Wave 1
**Wave:** 2

## Wave 3: Measurement and Run-Time Log

### Task T10: Measure, prove and record

**Files:**
- Create: `docs/specs/093-parallel-local-ci/verification.md`
- Modify: `spec/support/runtime_log.txt`, `.github/workflows/serial.yml` (a temporary `push` trigger for the branch, added and removed in two commits), `lib/collector/ci_workers.rb` (only if AC-6.3 changes the default, with the spec's decision 3 updated)

**Interfaces:**
- Consumes: every earlier task.
- Produces: `verification.md` with the evidence below.

**Test cases:**
- `local before and after` — Given three plain `bin/ci` runs on `main` and three on the branch, each with its load average, when timed, then both medians and three `bin/ci fast` times are recorded (AC-6.1).
- `worker counts` — Given `bin/ci rspec` with W = 2, 3, 4, when timed, then the times and load averages are recorded and decision 3's default is kept or changed as it says (AC-6.3).
- `failure evidence` — Given a temporary failing example, a temporary self-killing example and a `TERM` to a running `bin/ci rspec`, when run, then their outputs are recorded and the temporary files removed (AC-1.7, AC-1.8, AC-1.10).
- `isolation evidence` — Given a `bin/ci rspec` with W = 4, when it ends, then `ls storage tmp log` and `git status --porcelain` are recorded (AC-1.6).
- `lock evidence` — Given `bin/ci rspec` running, when `bin/ci fast` starts, then its refusal is recorded (AC-1.12).
- `schema drift` — Given a temporary migration with no schema change, when `bin/ci rspec` runs, then its pending-migration failure and an unchanged `db/schema.rb` are recorded, and the migration removed (AC-5.2).
- `checks without a development database` — Given a fresh worktree, when `bin/ci checks` runs, then it passes and no `storage/development*.sqlite3` exists (AC-5.1).
- `no browser` — Given `PATH` without Firefox, when `bin/ci fast` runs, then it passes (AC-2.2).
- `weekly proof` — Given the temporary push trigger, when the workflow has run once, then its run link and duration are recorded and the trigger removed (AC-3.4).
- `GitHub before and after` — Given three green runs on `main` and three on the pull request, when measured by spec 035's metric, then all times and medians are recorded; three runs with a warm and three with no package cache recorded for the stop rule; a shard log with a cold Selenium cache shows 4 workers and no driver failure (AC-4.3, AC-5.3, AC-5.5, AC-6.2).
- `fresh log` — Given the machine's load average under 4, when `script/ci/record_runtime_log` runs as the branch's last code commit, then every `*_spec.rb` has a line and the load average is recorded (AC-5.6).

**Implements:** FR-2, FR-3, FR-4 | **Satisfies:** AC-1.1, AC-1.2, AC-1.4, AC-1.6–AC-1.8, AC-1.10–AC-1.12, AC-1.14, AC-2.2, AC-3.1, AC-3.4, AC-4.3, AC-5.1–AC-5.3, AC-5.5, AC-5.6, AC-6.1–AC-6.3
**Depends on:** Wave 2
**Wave:** 3

Pushing the branch, opening the pull request and the temporary workflow trigger are outward actions: ask the maintainer before the first push.

## Wave 4: Documents

### Task T11: Area doc and CLAUDE.md

**Files:**
- Modify: `docs/architecture/release-and-deploy.md`, `CLAUDE.md`

**Interfaces:**
- Consumes: decisions 1–8 as measured in T10.
- Produces: the documents AC-7.1 and AC-7.2 describe (`docs/specs/README.md` already carries AC-7.3's rows from the spec's approval).

**Test cases:**
- `area doc` — Given `release-and-deploy.md`, when read, then it states each of decisions 1–8 with sources, its Named constants table has W's cap, the override's range, the weekly schedule, the serial timeout and the cache's stop rule, the weekly run's triage is stated, and the two superseded invariants are gone (AC-7.1).
- `CLAUDE.md` — Given `CLAUDE.md`, when read, then Commands names `bin/ci fast`, `bin/ci rspec serial` and `PARALLEL_TEST_PROCESSORS`, says a plain `bin/rspec` beside `bin/ci` in one checkout is unsupported, and Hooks says the pre-push hook runs parallel workers (AC-7.2).
- `index` — Given `docs/specs/README.md`, when read, then spec 093's row and spec 035's Superseded by cell are present (AC-7.3).

**Implements:** All FRs (documents) | **Satisfies:** AC-7.1, AC-7.2, AC-7.3
**Depends on:** Wave 3
**Wave:** 4

## Wave 5: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 5

- Run `bin/ci` and confirm it passes with W workers.
- Check every acceptance criterion against `verification.md` or a named example, and record the Mode B review under `## Implementation review`.
- Commit: `feat(093): complete parallel RSpec workers`.

# Feature 093: RSpec Runs in Parallel Workers, Locally and in Each GitHub Shard

**Type:** architectural
**Status:** Approved by the maintainer (2026-12-14), after the challenger pass
**Version:** 1.0.0
**Created:** 2026-12-14
**Last Updated:** 2026-12-14
**Branch:** `093-parallel-local-ci`
**Issue:** [#469](https://github.com/plainprogrammer/wyrmshoard/issues/469)
**Frozen:** the current rules are in [`release-and-deploy.md`](../../architecture/release-and-deploy.md) (whole spec); see the [specs index](../README.md)
**Plan:** retired in `866668703814365e62f4001f6e024086f05c03d2`; read it with `git show 866668703814365e62f4001f6e024086f05c03d2^:docs/specs/093-parallel-local-ci/plan.md`

---

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-14 | Approved by the maintainer. Status, version, the Issue line and the open question (issue #469 opened, roadmap housekeeping line added) only; no requirement, criterion or decision changes |
| 0.2.0 | 2026-12-14 | Revised after the challenger pass. **Ruled by the maintainer:** `bin/ci` prepares no development database, so a stale `db/schema.rb` fails loudly (decision 8); concurrent runs in one checkout are refused by a lock (decision 4); `PARALLEL_TEST_PROCESSORS` is the override, validated only by groups that run workers (decision 3); a missed time target doesn't block the merge (Goals). **Contracts added:** `bin/ci` forms the worker groups and runs the workers itself through `script/ci/parallel_rspec`, using `parallel_tests` only for grouping (decision 5); the database step prepares worker 1 and copies its files (decision 4); per-worker test logs; the processor count honours a container's CPU quota; `PARALLEL_TEST_FIRST_IS_1` is ignored; `fast`'s file rule; `bin/setup --ci`; the package cache's contents, metric and real assertion; the weekly workflow's timeout, proof before merge and triage; the log is recorded last. The area doc's two invariants this changes are named under Supersedes |
| 0.1.0 | 2026-12-14 | Draft from the maintainer's rulings of 2026-12-13 and 2026-12-14 (decisions 1, 2, 7 and the GitHub scope) and the measurements below |

## Problem Statement

A full `bin/ci` on the maintainer's 8-core Mac took 12 min on 2026-12-13: RSpec ran 5,279 examples in 390 files in one process for 11 min 23 s, while every other step together took about 32 s. System specs (headless Firefox) were 397 s of the 682 s the examples summed to. That run happened at a load average of about 10, which is normal when several sessions share the machine. The pre-push hook runs the same `bin/ci` under a 900 s timeout that blocks the push when it expires (spec 035 decision 1), so the gate is now within three minutes of blocking every push. A development loop has no shorter way to run the suite, and a cloud session is slower still.

On GitHub the suite already runs as 4 shards (spec 035), but each shard runs its files in one process on a 4-vCPU runner. On `main`'s last three green runs a shard job took 227–329 s, of which RSpec was 173–247 s and everything before it about 35 s. The shards are also uneven (2 min 53 s to 4 min 7 s in one run), because the run-time log was last recorded on 2026-10-31 and lists 222 of today's 390 spec files.

## Goals

- A full local `bin/ci` takes a median under 5 min on the maintainer's machine, measured as three runs before and three after (AC-6.1).
- A development loop can run every spec but the system specs in parallel with one command, `bin/ci fast`.
- A GitHub run is at least 60 s faster by spec 035's metric (AC-6.2), from parallel workers inside each shard, a fresh run-time log and a shorter shard setup.
- The whole suite still runs in one process every week, so a test that depends on what another file left behind is still found.

**If a target is missed (ruled 2026-12-14):** the branch merges if it is faster at all by the same metric; the numbers are recorded in `verification.md` and a follow-up issue is opened for the gap.

## Non-Goals

- Making slow specs faster (`name_parity_spec.rb` 40 s, `menu_tab_bar_clearance_spec.rb` 30 s, `upgrade/harness_spec.rb` 28 s). A follow-up, measured after this spec.
- Changing GitHub's shard count. The matrix stays at 4 shards; spec 035 decision 7's stop rule isn't re-run here.
- Running only the specs that match the files a branch changed.
- Changing what the `checks` group runs.
- Retrying failed examples. A system example that fails only under parallel load is a bug in that example, fixed like any other (decision 3).

## Decisions

### 1. RSpec runs in parallel by default; the single-process run moves to a weekly schedule (ruled 2026-12-13)

A plain `bin/ci`, `bin/ci rspec` and therefore the pre-push hook run RSpec in W parallel workers (decision 3). The whole suite in one process stays available as `bin/ci rspec serial` (decision 2), and a scheduled GitHub workflow runs it once a week (decision 7). This supersedes spec 035 decision 2 ("local `bin/ci` stays serial"). Spec 035 kept the serial order before every push so that cross-file leaks were exercised; GitHub already splits the suite, so after this spec that order is exercised weekly and on demand instead.

### 2. `bin/ci`'s groups (recommended)

| Form | Runs |
|---|---|
| (none) | setup, every check, the database step, then the whole suite in W workers |
| `checks` | setup and every check; no database step, no RSpec |
| `rspec` | setup, the database step and the whole suite in W workers |
| `rspec N/M` | setup, the database step and shard N of M (spec 035 decision 6, unchanged), its files spread over W workers |
| `rspec serial` | setup, the database step for worker 1 only, and the whole suite in one process, as `bin/ci rspec` ran before this spec |
| `fast` | setup, the database step and every spec file not under `spec/system/`, in W workers; no checks |

Any other form, including `rspec serial N/M`, `fast N/M` and `serial`, fails before any step runs and names the accepted forms (spec 035 AC-1.6, extended).

- **`fast`'s files:** every `*_spec.rb` under `spec/` whose path doesn't start with `spec/system/`, grouped by run time like the full suite (decision 5). `fast` is for development loops only: the pre-push hook and GitHub never run it.
- **Eager loading:** `CI.run` sets `CI=true`, so every worker eager-loads as a shard does today (spec 035 AC-1.4), `fast` included.

### 3. Worker count (recommended; the override's rule was ruled 2026-12-14)

W is half the processors available to the process, rounded down, at least 1 and at most 4. "Available" is the smaller of the logical processor count and, on Linux, the CPU quota of the process's cgroup when one is set, so a 2-vCPU container on a 32-core host counts 2.

- **Override:** `PARALLEL_TEST_PROCESSORS`, a whole number from 1 to 16. Only groups that run workers (none, `rspec`, `rspec N/M`, `fast`) read and validate it; `checks` and `rspec serial` ignore it, so a value set globally for another project never blocks them.
- **GitHub:** the `rspec` job sets it to 4, the runner's vCPUs.
- **Contract:** the rule is a pure function of the environment and the processor count, `Collector::CiWorkers.count(env:, processors:)` in `lib/collector/`, required by path like `CiShard`, returning W and its source (`default` or `PARALLEL_TEST_PROCESSORS`) or raising for an invalid value. `bin/ci` prints W and its source before the examples run, and always passes W to the workers explicitly.
- **Why:** half the cores because the maintainer's machine is usually shared with other sessions (load average about 10 on 8 cores when measured); the cap of 4 because the spike behind spec 035 and ClientKennel's spec 016 found more slices added overhead without making wall time reliably shorter. The plan measures 2, 3 and 4 workers on the maintainer's machine once (AC-6.3); the default changes only if that measurement says so, recorded in this decision.
- **Load:** four headless Firefox instances at a load average of 10 may expose system examples that depend on timing. Such an example is fixed as a bug (Non-Goals); W isn't lowered for system specs and no example is retried.

### 4. Each worker has its own state; worker 1 keeps today's names (recommended; the lock was ruled 2026-12-14)

Worker K (1 ≤ K ≤ W) writes only its own copy of every file two processes would otherwise write. The worker number comes from `TEST_ENV_NUMBER`: empty for worker 1, `K` for worker K > 1. Worker 1 keeps today's names, so `bin/rspec`, `bin/ci rspec serial` and `script/ci/record_runtime_log` behave as before.

| State | Worker 1 | Worker K | Where the name is set |
|---|---|---|---|
| Primary test database | `storage/test.sqlite3` | `storage/testK.sqlite3` | `config/database.yml` |
| Prices test database | `storage/test_prices.sqlite3` | `storage/testK_prices.sqlite3` | `config/database.yml` |
| Active Storage's test root | `tmp/storage` | `tmp/storageK` | `config/storage.yml` |
| The catalog download directory (and the art root and index under it) | `tmp/catalog` | `tmp/catalogK` | `config/environments/test.rb` |
| The test log | `log/test.log` | `log/testK.log` | `config/environments/test.rb` |
| Firefox's download directory | `tmp/downloads` | `tmp/downloadsK` | `spec/support/system.rb` |

- **Valid numbers:** `TEST_ENV_NUMBER` is empty or a whole number from 2 to 16; any other value (`1`, `0`, `x`) stops the test environment's boot with a message naming the variable. `bin/ci` never sets `1`, and ignores `PARALLEL_TEST_FIRST_IS_1`.
- **Child processes** inherit `TEST_ENV_NUMBER`, so a `bin/rails` child with `RAILS_ENV=test` and no `DATABASE_URL` opens its own worker's database. The children that use scratch databases (`app_command`, `backup_boot_spec.rb`, `start_check_spec.rb`) need no change.
- **Scratch files** that one spec writes at fixed paths (`tmp/decoder-spec.png`, `tmp/decoder-spec.jpg`, `tmp/art-agreement-spec.png`) move into a per-example temporary directory.
- **Clean-up:** the suite's after-suite clean-up removes only its own worker's Active Storage root.
- **Path assertions:** the specs that assert today's literal paths (`spec/models/prices_record_spec.rb`, `spec/config/prices_database_spec.rb`, `spec/models/mtg/art_spec.rb`) assert the path for the worker they run in.
- **Shared on purpose:** Bootsnap's cache (`tmp/cache/bootsnap`), which is built for concurrent readers and writers, and files the suite only reads.

**The database step** runs right before the RSpec step, in every group that runs RSpec. It prepares worker 1's two test databases from `db/schema.rb` and `db/prices_structure.sql` (a purge and load, so they always match the committed schema), then copies both closed files to each worker K from 2 to W. It dumps no schema file and needs no development database. With a stale `db/schema.rb` (a migration not reflected in it), the step or the first example fails with Rails' pending-migration message (decision 8).

**The lock:** the database step and the RSpec step together hold `tmp/ci.lock`. A second `bin/ci` group that runs RSpec in the same checkout while the lock is held fails at once, before its database step, naming the holder's process id and group. The lock is released when the RSpec step ends, passing or failing, or when its holder dies. A plain `bin/rspec` takes no lock; running one beside a `bin/ci` in the same checkout is unsupported, as `script/ci/record_runtime_log` already warns, and the area doc says so.

### 5. How files are spread over workers, and what a run prints (recommended)

`bin/ci` forms the worker groups itself and runs the workers through one script, `script/ci/parallel_rspec`, which the RSpec step calls. `parallel_tests` is used only for its grouping code, as `CiShard` uses it (spec 035 decision 6).

- **Grouping:** `ParallelTests::RSpec::Runner.tests_in_groups(files, W, group_by: :runtime, runtime_log: spec/support/runtime_log.txt, allowed_missing_percent: 100)`, or by file size without the log. Inside `rspec N/M` the shard's files (spec 035 decision 6) are grouped again over W. Empty groups are dropped, so W can exceed the number of files.
- **Seed:** one seed per run (`SEED`, or a random one chosen before the run), passed to every worker as `--seed S`, printed before the examples run with W, its source and each worker's file count.
- **Running:** each worker is `bin/rspec --seed S --profile 10 <its files>` with `TEST_ENV_NUMBER` set, its stdout and stderr captured together to a file under `tmp/`.
- **While running:** when a worker ends, the script prints one line: the worker's number, passed or failed (or the signal that killed it), its example and failure counts and its time.
- **At the end:** each worker's captured output is printed whole, in worker-number order, one block per worker, so no two workers' lines interleave; each block includes that worker's 10 slowest examples (spec 035 decision 8, now per worker).
- **Failure:** the step fails if any worker exits non-zero or is killed; `bin/ci` names the failed step, as today (spec 001 FR-3). After the blocks, the script prints for each failed worker its number and a replay that runs that worker's files in the same order with the same seed in one process: `CI=true bin/rspec --seed S --profile 10 <files>`. A killed worker is named with its signal.
- **Interrupted:** on an interrupt or termination signal (the hook's timeout, Ctrl-C), the script stops the workers, prints what each had written so far as its block, prints the replay for each worker that hadn't passed, and exits non-zero.
- **Shard replays** (spec 035 AC-1.4) keep their form: the replay runs the whole shard in one process.

### 6. A fresh run-time log, recorded serially and last (recommended)

The log is re-recorded with `script/ci/record_runtime_log`, which stays a serial run as worker 1, on the maintainer's machine when its load average is under 4, as the branch's last code commit, after every spec file the branch adds exists. It is refreshed later under spec 035 decision 6's rule (shard times on GitHub differ by more than a minute, or spec files are added or removed in bulk).

### 7. The weekly single-process run (recommended; the schedule was ruled 2026-12-13)

`../.github/workflows/serial.yml` runs `bin/ci rspec serial` every Monday at 06:00 UTC and on manual dispatch, on `main`, with the same pinned action versions and the same libvips and ImageMagick install as the shards, and a 30-minute job timeout.

- It uploads failure screenshots as `screenshots-serial`.
- It gates nothing: it publishes no image, isn't a required check and has read-only `contents` permission.
- **Triage:** a failed run shows as a failed workflow run on GitHub, which notifies the maintainer. The area doc says what to do with one: replay it locally with the printed seed (`bin/ci rspec serial` with `SEED`), and open an issue for a failure that passes in the parallel run.
- **Proof before merge:** a workflow can be dispatched only once it is on the default branch, so the branch adds a temporary `push` trigger for itself, records one run, and removes the trigger before the merge (AC-3.4).

### 8. A shorter shard setup on GitHub (ruled in scope 2026-12-14; the schema rule ruled 2026-12-14)

The 35 s before RSpec starts in a shard were, on 2026-12-13: job start and checkout 4 s, Ruby and the bundle cache 9 s, the apt install of libvips and ImageMagick 9 s, `bin/setup` 9 s (6 s of it preparing the development database), and loading RSpec 4 s.

- **`bin/setup --ci`:** `bin/ci`'s setup step runs `bin/setup --skip-server --ci`. With `--ci`, `bin/setup` prepares no development or test database (decision 4's step prepares the test databases) and keeps `tmp/cache`, so the workers don't each rebuild Bootsnap's cache. Without `--ci`, `bin/setup` behaves as today, for developers, `../.githooks/post-checkout` and `../orca.yaml`.
- **Schema drift fails loudly (ruled):** because `bin/ci` no longer migrates the development database, it no longer regenerates `db/schema.rb` from a branch's migrations. A branch whose migrations aren't reflected in its committed `db/schema.rb` fails `bin/ci` locally as it fails on GitHub.
- **`checks` needs no development database:** every step of `checks` passes on a checkout with no `storage/development*.sqlite3` (AC-5.1).
- **The package cache:** the `rspec` job and the weekly workflow keep the downloaded `.deb` archives of libvips, ImageMagick and their dependencies in an `actions/cache` entry keyed by the runner image (`ImageOS`, `ImageVersion`) and the package list. On a hit they install from those archives without `apt-get update`; on a miss, or if installing from the archives fails, they install as today, with #306's resolver check, and save the archives.
- **Stop rule:** the metric is the cache restore and the install together. If the median of three runs with a warm cache isn't at least 4 s shorter than three runs without the cache, the cache is dropped and the measurement recorded.

## Users and Context

**Primary users:** the maintainer and Claude sessions working on Collector, locally on the maintainer's Mac and in cloud sessions.
**Secondary users:** contributors running `bin/ci` before a pull request.
**Usage context:** `bin/ci fast` between edits; `bin/ci` before a push (the pre-push hook runs it); GitHub on every pull request and push to `main`; the weekly serial run unattended.
**User mental model:** "`bin/ci` is the gate" (spec 001 FR-3) stays true; it gets faster. "`bin/ci fast` is the quick check that isn't the gate."

## User Stories

### Story 1: `bin/ci` runs the suite in parallel workers

**As** the maintainer
**I want** `bin/ci` and the pre-push hook to run RSpec across several workers
**So that** a push waits about a third as long, and stays well inside the hook's timeout

**Acceptance criteria:**

- [ ] **AC-1.1** Given `bin/ci` with no argument When it runs Then it runs the same steps in the same order as before this spec, with decision 4's database step right before RSpec, and the RSpec step runs every spec file exactly once across W workers
- [ ] **AC-1.2** Given `bin/ci rspec` When it runs Then it runs setup, the database step and every spec file exactly once across W workers, and none of the checks
- [ ] **AC-1.3** Given `Collector::CiWorkers.count` with no `PARALLEL_TEST_PROCESSORS` When it is called with 1, 2, 7, 8 and 32 available processors Then it returns W = 1, 1, 3, 4 and 4, with the source `default`
- [ ] **AC-1.4** Given `PARALLEL_TEST_PROCESSORS=3` When `bin/ci rspec` runs Then it runs 3 workers, and prints `3` and `PARALLEL_TEST_PROCESSORS` as its source before the examples run
- [ ] **AC-1.5** Given `PARALLEL_TEST_PROCESSORS` set to `0`, `17`, `-1` or `two` When `bin/ci`, `bin/ci rspec`, `bin/ci rspec 1/4` or `bin/ci fast` runs Then it exits non-zero before any step runs and names the accepted range, 1 to 16; and When `bin/ci checks` or `bin/ci rspec serial` runs Then the value is ignored
- [ ] **AC-1.6** Given a run with W ≥ 2 When it finishes Then each worker K wrote only decision 4's names for worker K among the state decision 4 lists, and `git status --porcelain` shows no file the run created
- [ ] **AC-1.7** Given one deliberately failing example When `bin/ci rspec` runs Then the step fails, `bin/ci` names the failed step, and the output names the failed worker and gives its replay `CI=true bin/rspec --seed S --profile 10 <files>`, and no replay for a worker that passed; running the replay runs the same files in the same order and reproduces the failure
- [ ] **AC-1.8** Given a worker killed by a signal during a run When the RSpec step ends Then the step fails and the output names the worker and the signal, and gives its replay
- [ ] **AC-1.9** Given a passing or failing run When the RSpec step finishes Then the output has one line per worker as it ends, then each worker's output as one block in worker-number order with no line from another worker inside it, each listing that worker's 10 slowest examples; no exit status depends on them
- [ ] **AC-1.10** Given the RSpec step interrupted by a termination signal When the script exits Then it exits non-zero, no worker process is left running, and each worker's output so far and each unfinished worker's replay are printed
- [ ] **AC-1.11** Given `db/schema.rb` or `db/prices_structure.sql` changed since the worker databases were last prepared When `bin/ci rspec` runs Then every worker's databases match the new schema before its first example runs, and neither schema file changed
- [ ] **AC-1.12** Given a `bin/ci rspec` holding the lock When `bin/ci fast` starts in the same checkout Then it exits non-zero before its database step and names the holder's process id and group; and Given the holder was killed When `bin/ci fast` starts Then it takes the lock and runs
- [ ] **AC-1.13** Given `TEST_ENV_NUMBER` set to `1`, `0` or `x` When the test environment boots Then it stops with a message naming `TEST_ENV_NUMBER`; and Given `PARALLEL_TEST_FIRST_IS_1=true` When `bin/ci rspec` runs Then worker 1 still uses `storage/test.sqlite3`
- [ ] **AC-1.14** Given the pre-push hook and a branch that isn't documentation-only When it runs Then it runs the plain `bin/ci` (spec 035 decision 3, unchanged), now with parallel workers

### Story 2: A fast tier for development loops

**As** the maintainer or a Claude session in a development loop
**I want** one command that runs every spec but the system specs in parallel
**So that** I see most regressions in about a minute and a half, even where Firefox isn't installed

**Acceptance criteria:**

- [ ] **AC-2.1** Given `bin/ci fast` When it runs Then it runs setup, the database step, and every `*_spec.rb` file not under `spec/system/` exactly once across W workers, and no file under `spec/system/` and no check
- [ ] **AC-2.2** Given a machine without Firefox When `bin/ci fast` runs Then no example fails for want of a browser
- [ ] **AC-2.3** Given `.claude/hooks/pre_push_ci.rb` and `../.github/workflows/` When they are read Then neither runs `bin/ci fast`

### Story 3: The single-process run stays, on demand and weekly

**As** the maintainer
**I want** the whole suite to still run in one process
**So that** a test that passes or fails only because of another file's leftovers is still found

**Acceptance criteria:**

- [ ] **AC-3.1** Given `bin/ci rspec serial` When it runs Then it runs setup, the database step for worker 1 and the whole suite in one process with worker 1's names, and prints the seed before the examples run
- [ ] **AC-3.2** Given `bin/ci rspec serial 1/4`, `bin/ci fast 1/4`, `bin/ci serial` or `bin/ci rspec 5/4` When `bin/ci` runs Then it exits non-zero before any step runs and names the accepted forms, which include `rspec serial` and `fast`
- [ ] **AC-3.3** Given `../.github/workflows/serial.yml` When it is read Then it runs on a schedule of every Monday at 06:00 UTC and on manual dispatch, has read-only `contents` permission, a 30-minute timeout and the same pinned action versions as `app.yml`, runs `bin/ci rspec serial` after installing libvips and ImageMagick, uploads `tmp/capybara` as `screenshots-serial` on failure, and has no job that builds or publishes an image
- [ ] **AC-3.4** Given the workflow with a temporary `push` trigger for this branch When it has run once Then its run and duration are recorded in `verification.md`, and the trigger is gone from the merged file

### Story 4: GitHub's shards run their files in parallel workers

**As** the maintainer
**I want** each shard to use its runner's four vCPUs
**So that** a pull request's checks finish sooner

**Acceptance criteria:**

- [ ] **AC-4.1** Given `bin/ci rspec N/M` When it runs Then it runs the same files spec 035 decision 6 assigns to shard N (spec 035 AC-1.5 and AC-2.6 still hold), the worker groups together hold exactly those files, and it prints the shard's file count, grouping, seed and one-process replay before the examples run
- [ ] **AC-4.2** Given `../.github/workflows/app.yml` When it is read Then the `rspec` job sets `PARALLEL_TEST_PROCESSORS` to `4` and still runs `bin/ci rspec N/${{ strategy.job-total }}` with `fail-fast: false` and 4 shards
- [ ] **AC-4.3** Given a pull request run with a cold Selenium driver cache When a shard's log is read Then it shows 4 workers, each worker's output as one block, and no system example failing on starting the browser driver

### Story 5: Shard setup is shorter, and the run-time log is current

**As** the maintainer
**I want** less time spent before each shard's examples start, and shards of even length
**So that** the parallel workers' saving isn't spent waiting on setup or on the longest shard

**Acceptance criteria:**

- [ ] **AC-5.1** Given a fresh checkout with no `storage/development*.sqlite3` When `bin/ci checks` runs Then every step passes and no development database is created; and Given any `bin/ci` group When its setup step runs Then it runs `bin/setup --skip-server --ci` and `tmp/cache/bootsnap` still exists afterwards
- [ ] **AC-5.2** Given a branch with a new migration and a `db/schema.rb` that doesn't reflect it When `bin/ci rspec` runs Then it fails with Rails' pending-migration message and `db/schema.rb` is unchanged
- [ ] **AC-5.3** Given the `rspec` job with a warm package cache When its install step runs Then it installs libvips and ImageMagick from the cached archives without `apt-get update`, and `vips --version` and the ImageMagick command `bin/setup` checks for both exit 0
- [ ] **AC-5.4** Given a cold package cache, or archives that fail to install When the install step runs Then it installs both packages from the mirror with #306's resolver check, and the shard goes on
- [ ] **AC-5.5** Given three runs with a warm cache and three without When the cache restore and install durations are recorded in `verification.md` Then the cache stays only if decision 8's stop rule says so
- [ ] **AC-5.6** Given the run-time log on the branch When it is compared with `find spec -name '*_spec.rb'` at the commit that recorded it Then every spec file has a line, the commit is the branch's last code commit, and the load average at recording is noted in `verification.md`

### Story 6: Measured before and after

**As** the maintainer
**I want** the time saved measured, not estimated
**So that** I can tell whether the defaults are right

**Acceptance criteria:**

- [ ] **AC-6.1** Given three runs of the plain `bin/ci` on `main` before this spec and three on this branch, on the maintainer's machine, each with its load average at start When they are recorded in `verification.md` Then both medians are recorded, with three runs of `bin/ci fast`, and the result is judged by the Goals' rule
- [ ] **AC-6.2** Given three green GitHub runs on `main` before this spec and three on this branch's pull request When each is measured from its `run_started_at` to the `ci` job's `completed_at` (spec 035 AC-2.4's metric) Then every time and both medians are recorded in `verification.md`, and the result is judged by the Goals' rule
- [ ] **AC-6.3** Given the maintainer's machine When `bin/ci rspec` is run once each with W = 2, 3 and 4 Then the three times and load averages are recorded in `verification.md` beside decision 3's default, and the default changes only as decision 3 says

### Story 7: The documents say how CI runs now

**As** a future reader or session
**I want** the current rules in the area doc and CLAUDE.md
**So that** I run the right group and know what each one covers

**Acceptance criteria:**

- [ ] **AC-7.1** Given `docs/architecture/release-and-deploy.md` When it is read Then it states decisions 1–8 (the groups, W and its override, the per-worker names, the database step and lock, grouping, output and replays, the weekly workflow and its triage, `bin/setup --ci`, schema drift, the package cache) with their named constants and sources, and no longer says that groups never depend on cores or that a shard runs in one process
- [ ] **AC-7.2** Given `CLAUDE.md` When it is read Then Commands names `bin/ci fast`, `bin/ci rspec serial` and `PARALLEL_TEST_PROCESSORS`, says a plain `bin/rspec` beside a `bin/ci` in one checkout is unsupported, and the Hooks section says the pre-push hook's RSpec runs in parallel workers
- [ ] **AC-7.3** Given `docs/specs/README.md` When it is read Then spec 093's row records what it supersedes in spec 035, and spec 035's row records spec 093 under Superseded by

## Functional Requirements

### FR-1: Groups

**Must:**
- accept exactly decision 2's forms, and validate `PARALLEL_TEST_PROCESSORS` for the groups decision 3 names, before any step runs;
- keep every step in `config/ci.rb`, so the hook and the workflows name groups, never commands (spec 035 decision 4).

**Must not:**
- run `fast` from the pre-push hook or a GitHub workflow;
- change what `checks` runs, beyond setup's `--ci`.

### FR-2: Parallel workers

**Must:**
- choose W as decision 3 says and print it with its source;
- give each worker decision 4's state, prepare its databases before its first example, and hold the lock;
- group files, run workers and print as decision 5 says.

**Must not:**
- let two workers write one file among the state decision 4 lists;
- dump a schema file during the run, or change `db/schema.rb` or `db/prices_structure.sql`;
- leave a file that `git status` shows, or a worker process running after the step ends.

### FR-3: The single-process run

**Must:**
- run the whole suite in one process with `bin/ci rspec serial`;
- run it weekly in a workflow that gates nothing.

**Must not:**
- change `bin/rspec` or `script/ci/record_runtime_log`'s behaviour for worker 1.

### FR-4: GitHub

**Must:**
- keep 4 shards, `fail-fast: false`, the aggregate `ci` job and `image` needing `ci` (spec 035 decision 5; spec 012 FR-1);
- run 4 workers per shard;
- keep the install step's #306 resolver check on a cache miss.

**Must not:**
- publish anything from the weekly workflow.

### FR-5: Setup

**Must:**
- give `bin/setup` a `--ci` option as decision 8 says, used only by `bin/ci`.

**Must not:**
- change what `bin/setup` without `--ci` does.

## Design and Contracts

### Data Model

No application data changes. Per-worker files only, named in decision 4, all under `storage/`, `tmp/` and `log/`, which git (`.gitignore`) and the image's build context (`.dockerignore`) already ignore.

### Interface Contracts

- **`bin/ci [group]`:** decision 2's forms. Exit status 0 when every step passed, non-zero otherwise; non-zero before any step for an unknown form, an invalid `PARALLEL_TEST_PROCESSORS` (groups that run workers) or a held lock (groups that run RSpec).
- **`PARALLEL_TEST_PROCESSORS`:** optional, whole number 1–16, read only by groups that run workers.
- **`TEST_ENV_NUMBER`:** empty (worker 1) or 2–16 (worker K); any other value stops the test environment's boot.
- **`Collector::CiWorkers.count(env:, processors:)`:** returns W (1–16) and its source; raises with the accepted range for an invalid override.
- **`script/ci/parallel_rspec`:** takes the seed, W and the file list (as worker groups formed by `bin/ci`); exits 0 only if every worker exited 0; prints decision 5's lines, blocks and replays.
- **`bin/setup --ci`:** no database preparation, `tmp/cache` kept; otherwise as `bin/setup`.
- **`tmp/ci.lock`:** holds the holder's process id and group; a lock whose process is gone is taken over.
- **Replay line:** `CI=true bin/rspec --seed S --profile 10 <files>`, one per failed worker, and one per shard as today.

## Non-Functional Requirements

### Performance

- Local: median of three full `bin/ci` runs under 5 min on the maintainer's machine (AC-6.1); a miss is judged by the Goals' rule.
- GitHub: median at least 60 s lower by spec 035's metric (AC-6.2); a miss is judged by the Goals' rule.
- `bin/ci fast`: no fixed target; its time is recorded in `verification.md` with AC-6.1's runs.

### Security

- Nothing new is read or written outside `storage/`, `tmp/` and `log/`; no secret is involved. The weekly workflow has read-only `contents` permission and no access to the registry.

### Reliability

- A stale or missing run-time log changes only balance, never which files run (spec 035, kept).
- An interrupted run leaves worker databases that the next run's database step replaces (AC-1.11), and no worker process (AC-1.10).
- A stale lock never blocks a later run (AC-1.12).
- A cross-file leak that parallel workers hide is found by the weekly run or `bin/ci rspec serial` (decision 1).

### Testability

- **Suite examples:** group parsing (AC-3.2), W's rule and the override's validation (AC-1.3, AC-1.5), the processor count under a cgroup quota, the worker-name rule for each entry of decision 4 and `TEST_ENV_NUMBER`'s validation (AC-1.13), that worker groups hold every file exactly once with and without the log, that `fast`'s files exclude exactly `spec/system/` (AC-2.1), that a shard's worker groups hold exactly the shard's files (AC-4.1), and the lock's acquire, refuse and take-over (AC-1.12).
- **The script's behaviour** (AC-1.7–AC-1.10) is exercised by examples that run `script/ci/parallel_rspec` against small throwaway spec files in a temporary directory, not the real suite.
- **File-shape specs** in the style of `spec/image_publishing_spec.rb`: AC-2.3, AC-3.3, AC-4.2, AC-5.4's fallback, and `bin/setup --ci` in `config/ci.rb`.
- **Evidence in `verification.md`:** AC-1.1, AC-1.2, AC-1.4, AC-1.6, AC-1.11, AC-1.14, AC-2.2, AC-3.1, AC-3.4, AC-4.3, AC-5.1–AC-5.3, AC-5.5, AC-5.6, AC-6.1–AC-6.3.
- **Checked by reading:** AC-7.1–AC-7.3.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| `PARALLEL_TEST_PROCESSORS` is not a whole number from 1 to 16 | A group that runs workers exits non-zero before any step and names the range; `checks` and `rspec serial` ignore it (AC-1.5) |
| `TEST_ENV_NUMBER` is `1`, `0` or not a number | The test environment stops at boot naming the variable (AC-1.13) |
| An unknown group form | Exits non-zero before any step and names the accepted forms (AC-3.2) |
| Another `bin/ci` group holds the lock | Exits non-zero before the database step, naming the holder (AC-1.12) |
| The lock's holder died | The lock is taken over (AC-1.12) |
| A worker's databases are missing or out of date | The database step replaces them before any example (AC-1.11) |
| `db/schema.rb` doesn't reflect the branch's migrations | `bin/ci` fails with the pending-migration message; no schema file changes (AC-5.2) |
| An example fails in one worker | The step fails, the other workers run to the end, and the failed worker's replay is printed (AC-1.7) |
| A worker is killed | The step fails and names the worker and signal (AC-1.8) |
| The RSpec step is interrupted | Workers are stopped, their output so far and replays printed, non-zero exit (AC-1.10) |
| W is greater than the number of files | Empty groups are dropped; the run passes or fails on its examples |
| A system example fails only under parallel load | It is fixed as a bug in the example; no retry (decision 3) |
| The package cache misses or its archives fail to install | The packages are installed from the mirror with the resolver check (AC-5.4) |
| The weekly run fails | A failed workflow run on GitHub; triaged as decision 7 says; nothing is blocked or published |

## Supersedes

- **Spec 035 decision 2:** "local `bin/ci` stays serial". Local `bin/ci` and the hook run parallel workers; the serial run is `bin/ci rspec serial` and weekly (decision 1).
- **Spec 035 AC-1.1 and AC-1.3, in part:** "the RSpec step runs the whole suite in one process" and "the whole suite in one process". Replaced by AC-1.1 and AC-1.2.
- **Spec 035 decision 4 and AC-1.6, in part:** the accepted forms gain `rspec serial` and `fast`, and every group's setup runs `bin/setup --skip-server --ci`.
- **Spec 035 decision 6, in part:** "then runs those files in one RSpec process". A shard's files run across W workers; its replay still runs them in one process. The area doc's statements that groups "depend only on the commit and the log, never on the machine's cores" and that "a shard runs in one process against `storage/test.sqlite3`" (`release-and-deploy.md`, Rules) change: shards still depend only on the commit and the log, while worker groups inside a run depend on W too, so a worker is replayed from its printed file list, never re-formed.
- **Spec 035 decision 8 and AC-1.9, in part:** the 10 slowest examples are listed per worker.
- **Kept:** spec 035 decisions 3, 5, 6's grouping and AC-1.5, AC-2.6; spec 001 FR-3 and FR-4; spec 012 FR-1 and AC-3.4; spec 014 AC-2.3 (each shard still has libvips, from the cache or the install).
- **Recording it:** spec 035 is frozen and not edited. `docs/specs/README.md` records the supersessions in both directions (AC-7.3), and the area doc and `CLAUDE.md` change (AC-7.1, AC-7.2).

## Documents that change

- `docs/architecture/release-and-deploy.md` (AC-7.1)
- `CLAUDE.md` (AC-7.2)
- `docs/specs/README.md` (AC-7.3)

## Open Questions

None. The issue question was ruled at approval: [#469](https://github.com/plainprogrammer/wyrmshoard/issues/469), with a roadmap housekeeping line.

## Out of Scope (Future Considerations)

- Speeding up the slowest spec files, now that the slowest file sets a floor on each worker.
- Re-measuring the shard count with 4 workers per shard (spec 035 decision 7's stop rule).
- A changed-files mode for `bin/ci fast`.
- Having the weekly serial run record the run-time log on Linux runners.

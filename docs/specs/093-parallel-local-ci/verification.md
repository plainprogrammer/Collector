# Verification: spec 093, RSpec in parallel workers

Local half, recorded 2026-12-14 on the maintainer's 8-core Mac, branch `093-parallel-local-ci` at `98a01d0c`. Every command ran through `script/worktree/with_mise`. The GitHub half is marked TODO and waits for the maintainer (no push, pull request or workflow trigger has been made).

**Conditions.** Load was high and uneven the whole time: other sessions share the machine (a `bin/ci` and a `bin/rspec` from another checkout were seen running at times). The load average (1 minute, as `uptime` printed it when the run started) is recorded with every timed run. No two of the runs below overlapped each other.

## AC-6.1: local before and after

"Before" is plain `bin/ci` (serial) on a temporary worktree of `origin/main` (`0217e5c9`; run 1 was measured earlier at `b262662b`, equivalent). "After" is plain `bin/ci` on this branch (4 workers, 5,333 examples).

| Run | Time | Load at start (1 min) | Result |
|---|---|---|---|
| Before 1 (given, `b262662b`) | 12m32.12s (752.12 s) | not recorded | green, 5279 examples |
| Before 2 (`0217e5c9`) | 10m47.78s (648.02 s) | 7.76 | green, 5283 examples |
| Before 3 (`0217e5c9`) | 11m17.39s (677.61 s) | 6.79 | green |
| Before, extra run (`0217e5c9`) | 11m39.48s (699.94 s) | 14.40 | green |
| **Before median (runs 1-3)** | **677.61 s (11m17.6s)** | | |
| After, earlier run (given) | 5m06.37s | 6.69 | failed: one timing failure in `spec/system/scanner_result_spec.rb`, fixed in `8fb43945`; not counted |
| After, earlier run (given) | 5m40.71s (340.71 s) | 8.53 | green, 5333 examples, 4 workers, seed 52273 |
| After 1 (`98a01d0c`) | 5m03.33s (303.64 s) | 9.54 | green |
| After 2 | 5m21.74s (322.01 s) | 15.79 | green |
| After 3 | 6m16s (376.12 s) | 17.68 | green |
| **After median (runs 1-3 of this session)** | **322.01 s (5m22s)** | | |
| After median, all four green runs (303.64, 322.01, 340.71, 376.12) | 331.4 s (5m31s) | | |
| `bin/ci fast` 1 | 105.15 s | 29.47 | green |
| `bin/ci fast` 2 | 104.52 s | 15.64 | green |
| `bin/ci fast` 3 | 100.51 s | 10.85 | green |
| **`bin/ci fast` median** | **104.52 s (1m45s)** | | |

(The wrapper measures wall time around the whole command; Rails prints its own figure a few seconds lower, e.g. After 1 printed 5m3.33s against 303.64 s.)

**Judged by the Goals' rule.** Target: median under 5 min. **Missed**: 5m22s (5m31s with the earlier green run). It is faster: the median fell from 11m18s to 5m22s, 52 % less, 355 s saved. The rule says the branch merges if it is faster at all, with the numbers recorded here and a follow-up issue for the gap. Reaching 5 min needs the slow specs (Non-Goals) or a lighter load; the After runs started at load 9.5 to 17.7, higher than the Before runs (6.8 to 14.4), so the comparison is conservative. TODO (maintainer): open the follow-up issue for the 22 s gap.

## AC-6.3: worker counts, `bin/ci rspec` once each

| W | Time | Load at start | Source line |
|---|---|---|---|
| 2 | 374.01 s (6m14s) | 10.21 | `Workers: 2 (PARALLEL_TEST_PROCESSORS)` |
| 3 | 370.74 s (6m11s) | 10.69 | `Workers: 3 (PARALLEL_TEST_PROCESSORS)` |
| 4 | 302.13 s (5m02s) | 19.72 | `Workers: 4 (PARALLEL_TEST_PROCESSORS)` |

W = 4 is the fastest despite the highest load at start. **Decision 3's default is kept** (`Collector::CiWorkers.count` gives 4 on this 8-core machine); the code and decision 3 are unchanged. W = 2 and 3 are within 4 s of each other, so the data does not support a lower default.

Observation for the controller: the run-time log is stale, so the workers are uneven (W = 4: worker 3 finished in 227.7 s, worker 1 in 298.3 s). Re-recording the log (AC-5.6) should help the numbers above.

## AC-1.1, AC-1.2, AC-1.4

Plain `bin/ci` (After 1) prints and runs, in order:

```
Workers: 4 (default)
Seed: 15472
✅ Setup passed in 1.78s
✅ Upgrade: released migrations unchanged passed in 0.72s
✅ Style: Ruby passed in 1.43s
✅ Docs: YARD builds without warnings passed in 10.60s
✅ Docs: new and changed public code has a comment passed in 3.08s
✅ Security: Brakeman code analysis passed in 5.00s
✅ Security: Gem audit passed in 0.40s
✅ Security: Importmap vulnerability audit passed in 0.61s
✅ Licences: dependencies are under allowed licences passed in 1.08s
✅ Tests: prepare worker databases passed in 1.48s
✅ Tests: RSpec passed in 4m37.16s
✅ Continuous Integration passed in 5m3.33s
```

The checks keep their order, the database step sits right before RSpec (AC-1.1). The four workers held 97, 102, 103 and 104 files and ran 1392 + 1407 + 1172 + 1362 = 5,333 examples, the same total as `bin/ci rspec serial` (AC-3.1), so every file ran once.

`bin/ci rspec` runs only Setup, `Tests: prepare worker databases` and `Tests: RSpec` (output of `PARALLEL_TEST_PROCESSORS=3 bin/ci rspec`, AC-1.2 and AC-1.4):

```
Workers: 3 (PARALLEL_TEST_PROCESSORS)
Worker 3: passed — 1741 examples, 0 failures, 271.7 s
Worker 1: passed — 1797 examples, 0 failures, 334.7 s
Worker 2: passed — 1795 examples, 0 failures, 367.1 s
```

## AC-1.6: each worker writes only its own names

After the W = 4 run (`PARALLEL_TEST_PROCESSORS=4 bin/ci rspec`):

```
$ ls storage
development*.sqlite3 (5 files, the checkout's own, untouched)
test.sqlite3 test2.sqlite3 test2_prices.sqlite3 test3.sqlite3 test3_prices.sqlite3 test4.sqlite3 test4_prices.sqlite3 test_prices.sqlite3
$ ls tmp
cache capybara catalog catalog2 catalog3 catalog4 ci.lock ci_groups.json ci_worker_1.log .. ci_worker_4.log
downloads downloads2 downloads3 downloads4 local_secret.txt pids setup.lock storage storage2 storage3 storage4
$ ls log
development.log test.log test2.log test2.log.0 test3.log test3.log.0 test4.log test4.log.0
$ git status --porcelain
(empty)
```

Worker 1 uses the unsuffixed names, workers 2 to 4 their number; no `test1*`; `git status --porcelain` is empty.

## AC-1.7: a failing example

A temporary `spec/tmp_t10_fail_spec.rb` with `expect(1).to eq(2)`, run with `bin/ci fast` (a non-system spec, so the fast group is enough; the same code path as `bin/ci rspec`), then removed:

```
Worker 1: passed — 938 examples, 0 failures, 73.6 s
Worker 2: passed — 1051 examples, 0 failures, 86.0 s
Worker 3: passed — 1243 examples, 0 failures, 88.2 s
Worker 4: failed — 1418 examples, 1 failures, 119.5 s
...
rspec ./spec/tmp_t10_fail_spec.rb:3 # t10 temporary failing example fails on purpose
Randomized with seed 6469
Failed workers:
Worker 4: CI=true bin/rspec --seed 6469 --profile 10 spec/admin_catalog_core_spec.rb spec/backup_boot_spec.rb ...
❌ Tests: RSpec failed in 1m59.75s
❌ Continuous Integration failed in 2m3.27s          (exit 1)
```

Only worker 4 has a replay. Running that replay (with the file recreated) ran 1418 examples with 1 failure, the same failing example, the same seed 6469, and exit 1.

## AC-1.8: a worker killed by a signal

A temporary example doing `Process.kill("KILL", Process.pid)` (`bin/ci fast`), then removed:

```
Worker 1: passed — 938 examples, 0 failures, 69.0 s
Worker 2: passed — 1051 examples, 0 failures, 83.3 s
Worker 3: passed — 1243 examples, 0 failures, 85.7 s
Worker 4: killed by KILL — 0 examples, 0 failures, 111.9 s
Failed workers:
Worker 4: CI=true bin/rspec --seed 56476 --profile 10 spec/admin_catalog_core_spec.rb ...
❌ Tests: RSpec failed in 1m52.16s                    (exit 1)
```

## AC-1.10: a TERM to a running `bin/ci rspec`

`bin/ci rspec` started in its own process group (perl `setsid`), TERM sent to the group 40 s in:

- Before: `ruby bin/ci rspec`, `ruby script/ci/parallel_rspec <seed> tmp/ci_groups.json` and four worker processes whose cwd is this checkout.
- After 12 s: no process left in the group, and no `bin/rspec` process whose cwd is this checkout (checked with `pgrep -f bin/rspec` plus `lsof` cwd).
- The output shows `--- Worker 1 (97 files) ---` to `--- Worker 4 (104 files) ---` (each block with what the worker had printed so far) and then `Failed workers:` with the replay for all four workers (none had finished).
- Exit status of `bin/ci` after the TERM to the group: `143`.

## AC-1.11: worker databases are replaced from the schema

After the `first1` run below, worker 1 to 4 databases agree, and a junk table added to worker 3's database is gone after the database step; neither schema file changed (`git status --porcelain` empty). The step is a purge and load on every run, so it needs no mtime check.

```
test:  37 migrations, max 20261113120003      test tables: 102  schema_sha: 5e57a4c7ad2d
test2: 37|20261113120003 ... test3 ... test4 ... (same)   all four: 102 tables, schema_sha 5e57a4c7ad2d
$ sqlite3 storage/test3.sqlite3 'create table t10_junk(x)'      junk added to worker 3: 1
$ script/ci/prepare_worker_databases 4                          junk after prepare: 0
```

## AC-1.12: the lock

With `bin/ci rspec` running (pid 43631, group `rspec`), `bin/ci fast` in the same checkout:

```
Another bin/ci run holds tmp/ci.lock: process 43631, group rspec
(exit 1, before any step ran)
```

Holder killed with `kill -KILL` on its group; a new `bin/ci fast` then took the lock and ran (printed `Workers: 4 (default)`, `Setup`, and went on until stopped by TERM after 30 s, exit 143).

## AC-1.13: `TEST_ENV_NUMBER` and `PARALLEL_TEST_FIRST_IS_1`

```
TEST_ENV_NUMBER=1|0|x RAILS_ENV=test bin/rails runner 'puts :booted'
lib/collector/test_worker.rb:20:in 'Collector::TestWorker.suffix': TEST_ENV_NUMBER must be empty or a whole number from 2 to 16, ...   (each of 1, 0, x)
```

`PARALLEL_TEST_FIRST_IS_1=true bin/ci rspec` (264.52 s wall, load 11.51, green, 4 workers): files newer than the run's start include `storage/test.sqlite3`, `storage/test_prices.sqlite3`, `log/test.log`, `tmp/storage`, `tmp/catalog` (worker 1) and the `...2/3/4` names; `storage/test1*` does not exist.

## AC-1.14: the pre-push hook

`.claude/hooks/pre_push_ci.rb` runs `system("bin/ci", *args, chdir: checkout)` (line 49), with no args for a branch that isn't documentation-only, so the plain `bin/ci` of AC-6.1 is what the hook runs, now in 4 workers. Not changed by this spec.

## AC-2.2: no browser

`bin/ci fast` with `firefox` and `geckodriver` absent from `PATH` (they are not on this machine's `PATH`; Selenium Manager keeps its copies in `~/.cache/selenium`), and in addition `SE_OFFLINE=true SE_CACHE_PATH=<empty directory>` so Selenium Manager could neither find nor fetch one:

```
Worker 1: passed — 734 examples, 0 failures, 68.8 s
Worker 2: passed — 1170 examples, 0 failures, 96.3 s
Worker 4: passed — 1406 examples, 0 failures, 105.7 s
Worker 3: passed — 1339 examples, 0 failures, 109.4 s
✅ Continuous Integration passed in 1m52.91s       (exit 0, 4,649 examples, no system file)
```

## AC-3.1: `bin/ci rspec serial`

Wall 624.01 s (10m24s), load at start 33.35, exit 0:

```
Seed: 3728
✅ Setup passed in 1.72s
✅ Tests: prepare worker databases passed in 1.46s
Randomized with seed 3728
5333 examples, 0 failures, 1 pending
✅ Tests: RSpec passed in 10m20.58s
```

One process (a single `Randomized with seed` and one total), seed printed before the examples, worker 1's names.

## AC-5.1: `bin/ci checks` without a development database

A temporary worktree of `98a01d0c`. The checkout's post-checkout hook had already created `storage/development*.sqlite3` (first attempt, kept as evidence in the scratch folder), so those files were deleted first (`ls storage` showed only `test.sqlite3` and `test_prices.sqlite3`), then:

```
$ bin/ci checks     (setup step: bin/setup --skip-server --ci)
✅ Setup passed in 1.87s   ✅ Upgrade ... 0.88s   ✅ Style: Ruby 1.50s   ✅ YARD 10.94s   ✅ comment ratchet 3.00s
✅ Brakeman 5.03s   ✅ Gem audit 0.36s   ✅ Importmap audit 0.78s   ✅ Licences 1.08s
✅ Continuous Integration passed in 25.44s   (exit 0)
$ ls storage/development*.sqlite3       no matches
$ ls -d tmp/cache/bootsnap              tmp/cache/bootsnap
```

(The OCR engine was copied in beforehand to avoid a download.) Worktree removed afterwards.

## AC-5.2: schema drift

A temporary migration `db/migrate/20261214200000_t10_temporary_noop.rb` (adds `accounts.t10_temporary`) with no `db/schema.rb` change, `bin/ci rspec`:

```
Worker 1: failed — 0 examples, 0 failures, 3.3 s    (workers 2 to 4 likewise)
--- Worker 1 (97 files) ---
Migrations are pending. To resolve this issue, run:

        bin/rails db:migrate

You have 1 pending migration:

db/migrate/20261214200000_t10_temporary_noop.rb
```

`shasum db/schema.rb` is identical before and after; the migration was removed and `git status --porcelain` is empty. (A first attempt with a timestamp in 2999 failed earlier, with `InvalidMigrationTimestampError`, and is not counted. Note that the failing database step does not stop `bin/ci` from running the RSpec step: Rails' `CI.run` goes on after a failed step, and the run still ends red.)

## TODO: evidence that needs GitHub (maintainer)

- **TODO AC-3.4:** temporary `push` trigger on `.github/workflows/serial.yml` for this branch, one run, its link and duration, the trigger removed in a second commit.
- **TODO AC-6.2:** three green `main` runs and three green runs of this branch's pull request, each measured from `run_started_at` to the `ci` job's `completed_at`; every time and both medians; judged by the Goals' rule (at least 60 s faster).
- **TODO AC-4.3:** a pull-request shard log with a cold Selenium driver cache showing 4 workers, one block per worker and no driver start failure.
- **TODO AC-5.3:** the `rspec` job's install step with a warm package cache: libvips and ImageMagick from the cached archives, no `apt-get update`, `vips --version` and the ImageMagick command both exit 0.
- **TODO AC-5.5:** cache restore and install durations for three warm and three cold runs, and whether decision 8's stop rule keeps the cache.
- **TODO AC-5.6:** `script/ci/record_runtime_log` as the branch's last code commit, run at a load average under 4, with the load average noted here and every `*_spec.rb` having a line (`find spec -name '*_spec.rb'` against the log). Not done here by ruling.

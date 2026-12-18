# Verification: spec 093, RSpec in parallel workers

Local half, recorded 2026-12-14 on the maintainer's 8-core Mac, branch `093-parallel-local-ci` at `98a01d0c`. Every command ran through `script/worktree/with_mise`. The GitHub half, recorded 2026-12-15 on pull request [#473](https://github.com/plainprogrammer/wyrmshoard/pull/473), is at the end.

**Conditions.** Load was high and uneven the whole time: other sessions share the machine (a `bin/ci` and a `bin/rspec` from another checkout were seen running at times). The load average (1 minute, as `uptime` printed it when the run started) is recorded with every timed run. No two of the runs below overlapped each other.

## Implementation review

SPEC-ALIGNED WITH FINDINGS

`sdd-review`, read-only, on Opus 5.5, 2026-12-16, over `git diff 4f489d1f..f8a339c3`. No critical finding, one important, ten minor. The reviewer ran the branch's own specs (194 examples) and the full suite (5,401 examples), all green, and mapped every criterion to a test or to evidence below.

- **I1, important, fixed in `ffb16978`:** workers outlived a killed `bin/ci` with its lock already free, so the next run purged the databases under them. See AC-1.10 below. **M1** (a finished worker's children could survive) is fixed by the same change.
- **M9, corrected here:** the AC-6.2 result left out the head run. See AC-6.2 below.
- **The other eight minor findings, fixed in `ce6103d6` and `a4f55134`** at the maintainer's request:
  - M2: `bin/setup` removes the workers' own logs, which had reached about 390 MB in this checkout.
  - M3: the comment in `script/ci/prepare_worker_databases` says that Rails reloads the schema every time.
  - M4: the RSpec groups run as worker 1 whatever `TEST_ENV_NUMBER` they inherit.
  - M5: an empty `SEED` counts as unset, and an invalid one stops `bin/ci` with one line.
  - M6: a package cache miss passes when apt had nothing to download.
  - M7: `README.md` describes the groups, the workers and the steps as they are.
  - M8: the area doc's `app.yml` and `config/ci.rb` line references, about 30 of which had shifted, each checked against its claim; issue #469's link.
  - M10: examples run both scripts and `config/ci.rb`'s parallel groups. Breaking `fast`, the shard's files and the worker count on purpose each failed one.
  - M2, M4, M5 and M6 had a failing example first.
- **Signed off** by the maintainer on 2026-12-16: the review, its fixes and the rulings in `progress.md`.
- **Branch coverage:** the project has no coverage tool, so it is counted by hand. The reviewer found 62 of 89 changed branches covered at `f8a339c3` (70 %). After the fixes it is 95 of 100 by the implementer's own count, not a second review. Not covered: `bin/setup`'s two command loops, a worker whose log file is missing, the lock holder owned by another user, and a runner stopped before its guard started.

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

**Judged by the Goals' rule.** Target: median under 5 min. **Missed**: 5m22s (5m31s with the earlier green run). It is faster: the median fell from 11m18s to 5m22s, 52 % less, 355 s saved. The rule says the branch merges if it is faster at all, with the numbers recorded here and a follow-up issue for the gap. Reaching 5 min needs the slow specs (Non-Goals) or a lighter load; the After runs started at load 9.5 to 17.7, higher than the Before runs (6.8 to 14.4), so the comparison is conservative.

**After the second main merge, at an ordinary load (2026-12-15).** Three more green runs of plain `bin/ci`, 5,400 or 5,401 examples, 4 workers, by Rails' own figure:

| Commit | Time | Load at start (1 min) |
|---|---|---|
| `821c29c8` | 4m14.74s (254.74 s) | 2.45 |
| `ecfcd3e2` | 4m08.59s (248.59 s) | 2.80 |
| `a875739c` | 4m08.39s (248.39 s) | not recorded (2.16 a few minutes before) |
| **Median** | **248.59 s (4m09s)** | |

The target of 5 min is **met** at this load and missed at 9.5 to 17.7. No "before" run was made at this load, so these show the target, not the saving. The 22 s gap was the load's, so a follow-up issue isn't needed for it.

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

That run signalled the whole group, which reaches the script. The implementation review found that a TERM to `bin/ci` alone, or a KILL to its group, left the workers running with the lock free (I1). After `ffb16978`, on 2026-12-16, the real `bin/ci fast` was killed both ways while its four workers ran, and every process that had been under it was polled:

```
TERM to bin/ci alone:  lock free after 0.3 s, no process left then
KILL to its group:     lock free after 0.2 s, no process left then
```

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

# GitHub half

Times come from the Actions API (`run_started_at`, jobs' and steps' `started_at` and `completed_at`), by run and attempt. Everything is on `ubuntu` runners with 4 shards.

## AC-6.2: GitHub before and after

From a run's `run_started_at` to its `ci` job's `completed_at`.

| `main` before this spec | Time |
|---|---|
| 49415648073 | 296 s |
| 49407291909 | 317 s |
| 49398098317 | 306 s |
| **Median** | **306 s** |

| Pull request run | Commit | Result | Time |
|---|---|---|---|
| 49431509080, attempt 1 | `a92ca78e` | green, cold package cache | 250 s |
| attempt 2 | | green, warm | 286 s |
| attempt 3 | | green, warm | 262 s |
| attempt 4 | | green, warm | 209 s |
| attempt 5 | | green, cold | 220 s |
| attempt 6 | | red (`scanner_measurement_spec.rb:85`, fixed in `14ab2b6a`), cold | 212 s, not counted |
| 49438281113, attempt 1 | `3d29a2b1` | green, warm | 237 s |
| attempt 2 | | red (`query_counts_spec.rb:103`, fixed in `65ac3bcf`), warm | 227 s, not counted |
| attempt 3 | | red (`menu_tab_bar_clearance_spec.rb:420`, fixed in `a6fb405b`), warm | 201 s, not counted |
| 49656480916 | `821c29c8` | green, warm | 205 s |
| 49659318733 | `ecfcd3e2` | green, warm | 208 s |
| 49665179779 | `a875739c` | green, cold (the first run with the corrected key) | 288 s |
| 49666230084 | `f8a339c3` | green, warm (the first to reuse the corrected key) | 248 s |
| 49851693398 | `8fa36af9` | green, with the run-time log of `1ffa7993` | 216 s |
| 49909257362 | `4c230a15` | green, with the run-time log of `b5c4867c` | 216 s |
| **Median of the last three green runs** (248, 216, 216) | | | **216 s** |
| Median of all twelve green runs | | | 228.5 s |

**Judged by the Goals' rule.** Target: at least 60 s faster. **Met**: 90 s faster by the last three runs (29 %), 77.5 s by all twelve (25 %). Every run was faster than `main`'s fastest (296 s).

**Shard 4 and the run-time log.** The 288 and 248 s runs both waited for shard 4, whose slowest worker took 240 and 215 s, against 134 and 151 s in the two runs before. They are the two runs with the log of `01b790e3`, whose split put both touch-floor specs and 113 s of browser examples on that shard; those run slower on GitHub than on the Mac that recorded the log, so a split that is even by the log (147 to 150 s) was not even there. With `1ffa7993`'s log the slowest shard job took 205 s and the run 216 s; with `b5c4867c`'s, which keeps that split almost whole, 201 s and 216 s. A new recording can bring this back: compare the shard times after one.

## AC-5.5: the package cache and its stop rule

Cache restore plus install, in seconds per shard (shards 1 to 4), and each run's mean. Cold runs started with no cache entry. The warm runs are those after `4c00c8d0`, which made a hit install without downloading; the two red runs count here, since the steps ran before the examples.

| Run | Shards 1, 2, 3, 4 | Mean |
|---|---|---|
| Cold: 49431509080 attempt 1 | 33, 10, 23, 9 | 18.75 |
| Cold: attempt 5 | 33, 10, 9, 9 | 15.25 |
| Cold: attempt 6 | 16, 9, 18, 24 | 16.75 |
| Cold: 49665179779 (corrected key) | 7, 6, 14, 17 | 11 |
| **Cold median (all four)** | | **16** |
| Warm: 49438281113 attempt 1 | 10, 7, 8, 7 | 8 |
| Warm: attempt 2 | 6, 6, 6, 6 | 6 |
| Warm: attempt 3 | 5, 10, 9, 19 | 10.75 |
| Warm: 49656480916 | 6, 7, 37, 14 | 16 |
| Warm: 49659318733 | 7, 7, 5, 7 | 6.5 |
| **Warm median (all five)** | | **8** |

Warm is 8 s shorter, over the rule's 4 s, so **the cache stays**. Single shards vary a lot: 49656480916's shard 3 took 35 s to install with 0 B to download. Before `4c00c8d0` a hit still fetched every package, and the warm median was 10.25 s (attempts 2 to 4).

**The key.** All of these runs but the last cold one shared the key `apt-Linux---libvips-imagemagick`, with no runner image in it: `env.ImageOS` is empty in a workflow expression. `6e3fe473` reads both variables in a shell step, without which a new runner image would have kept the old image's packages. Run 49665179779 missed, installed from the mirror and saved `apt-Linux-ubuntu26-20261129.15.1-libvips-imagemagick`.

## AC-5.3: the install with a warm cache

All eight shards of 49656480916 and 49659318733 logged `Cache restored from key`, then `Need to get 0 B/6915 kB of archives`, and ran no `apt-get update`. In the same jobs `bin/setup` ran its two checks and printed no hint for either: `magick -version` exited 0, and `ruby-vips` loaded libvips. `vips --version` itself wasn't run, because the `libvips` package installs the library without the `vips` command; loading the library is the check `bin/setup` makes.

## AC-4.3: a shard's log with a cold driver cache

Shard 2 of 49431509080, attempt 1 (<https://github.com/plainprogrammer/wyrmshoard/actions/runs/49431509080>): `Workers: 4 (PARALLEL_TEST_PROCESSORS)`, then one summary line and one output block per worker (371, 219, 449 and 444 examples, 0 failures), and no example failing on starting the browser driver.

## AC-3.4: the weekly workflow's one run

Run 49430293153 (<https://github.com/plainprogrammer/wyrmshoard/actions/runs/49430293153>), 2026-12-15 00:34:30Z to 00:47:04Z, 12m34s, 5,333 examples in one process. The temporary `push` trigger was on a throwaway branch, `093-serial-probe`, since deleted, so `serial.yml` on this branch never had it. The run was red on one example, `spec/serial_workflow_spec.rb`'s guard on the workflow's triggers, which caught the temporary trigger as it should.

## AC-5.6: the run-time log

`b5c4867c`, the branch's last code commit. It is `1ffa7993`'s serial recording (2026-12-16 16:36Z to 16:47Z, load 3.09 at the start and 4.98 at the end, 5,406 examples, 0 failures, 1 pending) with the seven spec files that the review's fixes added or changed timed on their own and merged in (21:21Z, load 2.64, 72 examples, 0 failures). Two full recordings after those fixes were thrown away, because the laptop slept during both. 403 files; against `find spec -name '*_spec.rb'` (411 files) no line is stale, and eight files have none: the `*_timing_spec.rb` files, whose examples are all `:timing` and run in no CI group (`rails_helper.rb` excludes them unless `SCANNER_TIMING` is set).

## Distillation (spec 027 D6)

`distill-feature`, state 2, on 2026-12-16, before pull request [#473](https://github.com/plainprogrammer/wyrmshoard/pull/473)'s merge:

- **Release and deploy** already held the feature's rules, written during the build and the review's fixes. It gains the rule to compare GitHub's shard times after a new run-time log, and a Distillation log row.
- **Index:** row 093 is Frozen, and its plan's retirement is owed after the merge. Spec 035's row already named what 093 supersedes. The spec carries its `**Frozen:**` line.
- **Not done:** no area doc was created and no ADR was proposed. `CLAUDE.md` describes the groups as they are and points to the area doc.

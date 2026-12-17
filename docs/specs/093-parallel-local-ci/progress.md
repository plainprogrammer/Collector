# SDD progress — spec: docs/specs/093-parallel-local-ci/
Phase: specify — started — 2026-12-14
Phase: specify — complete — 2026-12-14
Phase: plan — started — 2026-12-14
Ruling: Execution mode Parallel — Wave 1 holds six tasks with disjoint files (T2–T7) that each build one tool against Wave 0's stubs — if wrong, the tasks run one after another at the cost of time only
Phase: plan — complete — 2026-12-14
Phase: execute — started — 2026-12-14
Ruling: Wave 0 adds the six new lib/collector files to config/application.rb's autoload ignore list — they are required by path like ci_shard.rb, and Zeitwerk must not also manage them — cost if wrong: one line to revert
Ruling: Wave 1 implementers run their own task's spec files and the specs that read the files they change, not the full suite — six serial suites at once on this machine would take over an hour and the controller runs the full suite at each integration — cost if wrong: a cross-task break found at integration instead of in the worktree
Task T0: complete — commits f8efafe3..f8efafe3 — tests: 19 examples, 8 failures (the contract examples, as intended); baseline bin/ci green, 5279 examples, 12m32s
Wave 0: complete — stubs and failing contract tests committed
Wave 1: check — files disjoint: yes; deps earlier-wave: yes
Task T1: complete — commits efef2c2b..efef2c2b — tests: ci_groups_spec 16 examples, 0 failures (parse gained its YARD summary at integration)
Ruling: integrate Wave 1 tasks as they report rather than strictly in plan order — their files are disjoint, so order changes no result — cost if wrong: none beyond commit order
Task T3: complete — commits 5c582122..5c582122 — tests: ci_lock_spec 4 examples, 0 failures
Task T7: complete — commits c130db3f..c130db3f — tests: ci_worker_databases_spec 3 examples, 0 failures; no schema dumped (checked by hand)
Ruling: an empty PARALLEL_TEST_PROCESSORS counts as unset — a shell's VAR= clears it, and the spec rejects only set values — cost if wrong: one line
Task T2: complete — commits f2082d9d..f2082d9d — tests: ci_workers_spec 10 examples, 0 failures
Task T4: complete — commits ddb2bac4..ddb2bac4 — tests: 8 touched spec files, 53 examples, 0 failures as worker 1 and worker 2 (implementer); re-run here after integration
Ruling: lib/collector/setup_steps.rb ships in the image — bin/setup and its other helpers (dev_port, worktree_setup, libvips_check) are in the image, so leaving it out would break bin/setup there — cost if wrong: one small file in the image
Task T6: complete — commits 77219fc5..77219fc5 — tests: setup_steps, project_config and worktree_setup specs, 40 examples, 0 failures (implementer)
Ruling: CiWorkerRun raises on an empty group — RSpec given no files runs the whole suite (seen by the T5 implementer) — cost if wrong: none, CiWorkers.groups never yields one
Task T5: complete — commits 867d6af1..867d6af1 — tests: ci_worker_run_spec 9 examples, 0 failures
Wave 1: complete — bin/ci green, 5322 examples, 0 failures, 12m54s (serial; config/ci.rb not yet rewired)
Wave 2: check — files disjoint: yes (T8 config/ci.rb, ci_definition_spec, .dockerignore; T9 workflows, image_publishing_spec, serial_workflow_spec); deps earlier-wave: yes
Task T9: complete — commits e9c4b415..e9c4b415 — tests: serial_workflow_spec and image_publishing_spec, 46 examples, 0 failures; actions/cache pinned to v6.1.0's commit (verified)
Finding: the miss path's final cp of /var/cache/apt/archives/*.deb fails if apt downloaded nothing; today's runner images don't ship libvips, so it can't happen yet — noted
Task T8: complete — commits 4dd0c94b..ee177520 — tests: ci_definition_spec and ci_worker_run_spec, 29 examples, 0 failures; bin/ci fast smoke 1m54s with 4 workers; one hard-coded worker-1 path found and fixed (backup/databases_spec)
Ruling: T8's two edits outside its file list are kept (parallel_rspec reads a groups file path, per the plan's contract; CiWorkerRun reads logs as UTF-8, with a regression example) — both were needed for the contract and the smoke run — cost if wrong: none, both are tested
Finding: scanner_result_spec's guide example raced the OCR engine's ready line under parallel load (seed 56430), fixed in the example per decision 3 (8fb43945) — noted
Wave 2: complete — parallel bin/ci green, 5333 examples across 4 workers, 0 failures, 5m41s at load 8.5 (first parallel run 5m06s, one timing failure fixed in 8fb43945)
Wave 3: check — files disjoint: yes (single task); deps earlier-wave: yes
Ruling: T10 is split, local evidence by an implementer in this checkout now and GitHub evidence after the maintainer approves the push — pushing is outward and needs the maintainer's yes — the GitHub half starts later
Finding: main's rename (spec 092, #471) landed mid-wave; merged in a92ca78e, this branch's files moved to lib/wyrms_hoard and WyrmsHoard; parallel bin/ci green after the merge, 5350 examples, 5m11s at load 16.6 — noted
Ruling: AC-3.4 is met by the probe run 49430293153, red only on serial_workflow_spec's trigger guard, which caught the temporary push trigger — the AC asks for the run and its duration, not a green run — cost if wrong: one more 13-minute run
Ruling: the run-time log is recorded at load 5.1 to 6.3, not under 4 — other sessions kept the machine above 4 and waiting had no end — cost if wrong: a less even split, fixed by a later re-record
Ruling: AC-5.6's "every spec file" means every file that runs examples; the eight *_timing_spec.rb files are :timing only, excluded unless SCANNER_TIMING, and have no line — the logger can't record a file with no examples — cost if wrong: none, they run in no CI group
Finding: scanner_measurement_spec's framing switch (a full reload) passed the 2 s wait on a cold GitHub shard (attempt 6, seed 34405); the replay passed three times locally, so timing; fixed with wait: 10 in 14ab2b6a — noted
Finding: on a warm cache, apt given the .deb paths skipped the update but fetched all 14 packages from the mirror; fixed in 4c00c8d0 (copy into /var/cache/apt/archives, install by name); warm runs re-measured on the new head — noted
Finding: main merged again in 821c29c8 (the rename's old-name check in bin/ci checks, spec 092); four conflicts kept both sides, the branch's files pass the check, parallel bin/ci green, 5400 examples, 4m15s — noted
Finding: query_counts_spec's card page example failed on warm attempt 2 (shard 4, seed 49220), 20 queries for 19; the overview sorts by set code as text and Lot::FreeCopies by id, so factory codes across a digit boundary turned a query-cache hit into a miss; the worker replay reproduced it, a probe failed the old example at 92, 95 and 98 sets made before it and passed the fixed one at all six; fixed in 65ac3bcf (one set) — noted
Finding: menu_tab_bar_clearance_spec:420 failed on warm attempt 3 (shard 3, seed 610), the list unscrolled; the replay passed twice, so timing: settle took 300 ms without a move as settled though a smooth scroll moves only on rendered frames; fixed in a6fb405b (six frames without a move, and the click waits for the menu's controller); not reproducible locally, so it's evidenced by later green shards — noted
Ruling: the run-time log stays at 3d29a2b1 below the merge and these fixes, not moved to the top — AC-5.6 needs the log to match the files, and neither fix adds or removes a spec file; moving it means rewriting pushed history under a merge — cost if wrong: one re-record
Finding: the package cache key named no runner image (env.ImageOS and env.ImageVersion are empty in a workflow expression), so a new image would have kept the old packages; found in run 49659318733's logs, fixed in 6e3fe473 (a shell step reads both) — noted
Ruling: the run-time log is re-recorded in 01b790e3 as the last code commit, at load 3.76, which withdraws the two rulings that kept it at 3d29a2b1 and accepted load 5.1 to 6.3 — AC-5.6 asks for the last code commit and a line for every file, and the merge had added two files and removed one — cost if wrong: none, it meets the AC as written but for the eight timing-only files
Phase: execute — complete — 2026-12-16
Phase: review — started — 2026-12-16
Fix: I1 — workers outlived a killed bin/ci with its lock free; the runner stops when its parent dies, a guard process kills the workers when the runner is killed, and bin/ci shares the lock with the database and RSpec steps (ffb16978) — 5 examples failed first, 39 examples 0 failures after; the real bin/ci fast killed both ways left nothing after 0.3 s
Fix: M1 — a finished worker's leftover children are killed, fixed with I1 because the guard needs the same step when a worker is reaped — its example failed first, passes after
Finding: GitHub's shard 4 took 240 and 215 s in both runs after 01b790e3 (134 and 151 s before it): that log's split put both touch-floor specs and 113 s of browser examples on it, and they run slower on GitHub than the Mac's log says; re-recorded in 1ffa7993, which separates them — noted
Ruling: the run-time log is re-recorded in 1ffa7993 as the last code commit, replacing 01b790e3 — the review's fix came after 01b790e3, and AC-5.6 asks for the last code commit — cost if wrong: one re-record
Finding: M2: workers' logs test2.log to test4.log are never cleared, about 390 MB in this checkout — deferred
Finding: M3: a comment in script/ci/prepare_worker_databases says the schema loads only when it changed; Rails reloads it every time — deferred
Finding: M4: bin/ci rspec serial inherits an exported TEST_ENV_NUMBER — deferred
Finding: M5: an empty or invalid SEED stops bin/ci with a backtrace instead of a message — deferred
Finding: M6: on a package cache miss, a runner image that already ships both packages would fail the shard's copy — deferred
Finding: M7: README.md's test instructions mention no groups or workers — deferred
Finding: M8: two line references and one repository link in the area doc are out of date — deferred
Finding: M10: the scripts and config/ci.rb's parallel wiring have no automated example — deferred
Ruling: the eight deferred minor findings (M2 to M8, M10) are fixed on this branch, not deferred — the maintainer asked for it — cost if wrong: none
Ruling: the run-time log of b5c4867c is 1ffa7993's serial recording with only the seven added or changed spec files re-timed and merged in, not one serial run — the laptop slept through two full recordings, and the kept split took 216 s on GitHub — cost if wrong: one full re-recording
Ruling: the review's evidence stays in verification.md, with no separate evidence.md — the project's documentation rule puts it there and no spec here has the other file — cost if wrong: the plugin's evidence check can't pass, and the file is written later
Phase: review — complete — 2026-12-16
Phase: finish — complete — 2026-12-16

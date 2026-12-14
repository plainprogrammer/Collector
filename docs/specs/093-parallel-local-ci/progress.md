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

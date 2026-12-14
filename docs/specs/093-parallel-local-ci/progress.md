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

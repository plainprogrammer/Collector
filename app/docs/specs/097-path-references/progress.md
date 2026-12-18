# SDD progress — spec: docs/specs/097-path-references/
Phase: specify — started — 2026-12-18
Finding: spec review round 1 found 2 blocking and 5 major, all fixed in 0.2.0 — noted
Finding: spec review round 2 found 0 blocking, 2 major and 5 minor, all fixed in 0.3.0 (no third round) — noted
Phase: specify — complete — 2026-12-18
Phase: plan — started — 2026-12-18
Ruling: Execution mode Native — the script's tasks edit the same files in sequence and the rest is path rewriting and prose, so no two tasks can run in parallel — cost if wrong: a slower run, never a wrong one
Finding: plan review round 1 found 1 blocking and 6 major, all fixed in the plan's second revision (no second round) — noted
Phase: plan — complete — 2026-12-18
Phase: execute — started — 2026-12-18
Ruling: Implementer batches run in place on Sonnet, 2 to 4 consecutive tasks each, one commit per task, inside Native mode with no worktrees — the coordinator's brief asks for it — cost if wrong: a slower run, never a wrong one
Ruling: The baseline is the targeted old-name and CI-definition specs (87 examples, 0 failures), not a full bin/ci — a full run needs a coordinator slot and no app code changes until T1 — cost if wrong: a failure found at the T16 gate
Task T0: complete — commits e33ecfae..8852f8cf — tests: 3 contract examples red as intended
Task T1: complete — commits 8852f8cf..2d9eb840 — tests: tokenizer examples green
Task T2: complete — commits 2d9eb840..94aa72fd — tests: layout and verdict examples green
Task T3: complete — commits 94aa72fd..ab40dca4 — tests: check, exempt and KEPT examples green
Task T4: complete — commits ab40dca4..d0a3a70b — tests: report and flag examples green
Task T5: complete — commits d0a3a70b..d691b660 — tests: 116 examples, 0 failures

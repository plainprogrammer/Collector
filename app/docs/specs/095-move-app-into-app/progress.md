# SDD progress — spec: docs/specs/095-move-app-into-app/
Phase: specify — started — 2026-12-17
Phase: specify — complete — 2026-12-17
Phase: plan — started — 2026-12-17
Ruling: Execution mode Native — tasks are sequential (the move splits them into before and after, one shared worktree and test database), and half are path edits — cost if wrong: a slower run, never a wrong one
Finding: plan review round 1 found 1 blocking and 7 major, all fixed in the plan's second revision — noted
Finding: plan review round 2 found 0 blocking, 2 major and 14 minor, all fixed in the plan's third revision (no third review round) — noted
Phase: plan — complete — 2026-12-17
Phase: execute — started — 2026-12-17
Task T0: complete — commits e06bc5b6..6cb7f4a4 — tests: 12 of 38 contract examples red as intended
Task T1: complete — commits 6cb7f4a4..56b87ebf — tests: layout, root and image examples green
Task T2: complete — commits 56b87ebf..c16c9b15 — tests: 159 examples, 0 failures (targeted)
Task T4: complete — commits c16c9b15..2c01916a — tests: session_start_spec 18 examples, 0 failures (2 red against the old script)
Task T3: complete — commits 2c01916a..7e60a9c9 — tests: ci_definition_spec 32 examples, 0 failures (4 red against the old hook)
Task T5: complete — commits 7e60a9c9..27a1d493 — tests: pre_commit_spec 4 examples, 0 failures (1 red before the edit)
Wave 1: check — files disjoint: yes; deps earlier-wave: yes
Handoff: execute — done: T0 to T6 (code that works in both layouts, pushed) — next: T7 (Gate C, the move) by the supervising worker, then a session started in app/ takes T8 onward — open: Gate C, who starts the session in app/, plan's Hand-over section is the whole brief

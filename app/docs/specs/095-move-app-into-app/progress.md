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
Task T7: complete — commits 656935fa, afff0c58 — checks: 3,049 renames at 100%, root holds the 8 kept paths
Task T8: complete — commits d6db95e5 — tests: project_config worktree example (no red state)
Task T9: complete — commits ed3328ce — checks: R100 rename
Task T10: complete — commits 82a7f1dc — tests: 6 red first, workflow specs green
Task T11: complete — commits 8ee28252 — tests: 6 red first, 75 green
Task T12: complete — commits 6ad44f0e — tests: licence copy red first
Task T13: complete — commits 1372ec80 — tests: 3 red first, 48 green
Task T14: complete — commits 968a809e — tests: 9 red first, 46 green
Task T15: complete — commits 0b9f8754 — tests: 25 green (red not observed)
Task T16: complete — commits 88159e81 — tests: 3 red first, 86 green
Task T17: complete — commits dcd6d1e2 — tests: 6 red first, 109 green
Task T18: complete — commits 68e3ffa6 — tests: 9 red first, 52 green
Task T19: complete — commits b111181a — tests: 6 red first, 104 green
Task T20: complete — bin/ci from app/ green at b111181a (1361+1356+1490+1314 examples, 0 failures)
Task T21: complete — commits 4c46aa44 — checks: blame, follow, yard
Task T22: complete — commits 73431231, 3788c953 — read, yard and old-name check green
Task T23: complete — commits 1fc2f89e — probe run 50217201914, tag deleted
Task T25: complete — commits 4d661fb5 — procedure run on a clone
Task T26: complete — App run 50218005449 green at 1fc2f89e, three scheduled workflows dispatched green
Task T24: complete — commits fb0a67de — tests: ask rules red first
Review: round 1 SPEC-ALIGNED WITH NOTES at fb0a67de — fixes in the following commit, round 2 to confirm
Handoff: finish — done: T8 to T27 and the Opus review (2 rounds), evidence.md PASS at a40f58ba — next: push, rewrite PR 498 body, CI green, gh pr ready, coordinator merges from the root with --merge — open: AC-2.4, 2.5, 5.4, the .. matcher of AC-3.7 and the plugin merge-gate matter are the maintainers

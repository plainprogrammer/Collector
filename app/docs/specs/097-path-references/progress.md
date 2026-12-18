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
Task T6: complete — commits d691b660..4004488f — tests: first report 352 moved, 5 with a line, sample of 60 needed no rule change
Task T7: complete — commits 4004488f..b680284a — tests: 12 entries kept, moved 352 to 340, 0 stale
Task T8: complete — commits b680284a..4a82e100 — tests: 83 changed in the root documents, every changed link resolves
Task T9: complete — commits 4a82e100..afae8bb4 — tests: 4 changed in the ADRs, bin/yard doc builds
Task T10: complete — commits afae8bb4..3e883f1b — tests: 17 changed in memory
Task T11: complete — commits 3e883f1b..b4fc0814 — tests: 28 links and 203 paths changed in shipped specs, moved 0
Task T12: complete — commits b4fc0814..feaa72af — tests: 5 line references kept, exit 0
Finding: the path rewrite changed five link labels (code spans that are a link's whole label); the tokenizer now leaves them alone (commit 19538b54) and the five were put back before the mechanical commit — noted
Task T13: complete — commits feaa72af..c83b283a — tests: reading; the old-name check passes
Phase: execute — complete — 2026-12-18
Ruling: the link-label rule is added to spec 097 as PATCH 0.3.1 (decision 2) — it was found by running the rewrite and recorded only in verification.md — the rule would stay unwritten for a reader of the spec
Phase: review — started — 2026-12-18
Fix: M1 — Result::VERDICTS and BROKEN defined on Result — 120 examples, 0 failures
Fix: M2 — the link-label rule written into spec 097 decision 2 as PATCH 0.3.1 — spec read
Fix: M4 — the report names the rules and skills folders first, with a 0 when clean — red then green
Fix: M6 — a failed Git call ends with status 2 (Layout::GitFailed) — red then green
Fix: M7 — check_spec.rb's outer describe indented — whitespace-only, 120 examples, 0 failures
Finding: M3, the spec 030 and 020 verification records now mix app.yml with pre-rename paths, for the maintainer — deferred
Finding: M5, CLAUDE.md's new sentence conflicts with its own bare root-file names (11 references, reported only by decision 1) — deferred
Handoff: review — done: script, sweep, hand edits, review fix pass, full bin/ci green on a4e1e98e, digest L1 L2 M1 M2 written uncommitted — next: after #481 lands merge origin/main, rerun check.rb to exit 0, write reports/last.txt, fill verification After #481, evidence.md PASS, commit the digest, push once, draft PR Closes #482, CI green, ready and assignee, worker_done — open: #481 not landed, the two deferred notes for the maintainer
Ruling: spec PATCH v0.3.2: spec 096's folder joins the exempt list (written after the move, its 42 bare root names were never broken by it) and a tracked symbolic link is read once — the alternative is 42 ../ edits in a frozen spec the move did not break — cost if wrong: the maintainer rules them in and I rewrite them
Phase: review — complete — 2026-12-18 — evidence PASS

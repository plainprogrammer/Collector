# SDD progress — spec: docs/specs/092-rename-to-wyrms-hoard/
Phase: execute — started — 2026-12-13
Ruling: Phase 1 only (pull request A, #445); Phase 0 (#435) is done, the repository renamed — the plan's phases are sequential pull requests — none
Ruling: Parallel mode, two implementers on disjoint files: implementer 1 writes T1.2 commits 1 and 3 (lib/collector/backup*, 12 objects; the 4 outside lib/collector), implementer 2 writes commit 2 (the other 82 under lib/collector); the coordinator ran T1.1 (98 objects, as expected) because both need its list — the plan gives T1.1 to implementer 1 — a lopsided split costs only wall time
Ruling: every Ruby command runs through script/worktree/with_mise with LANG=en_US.UTF-8 — this session's PATH has mise's Ruby 4.0.4 and an ASCII locale, which broke bundler and the list script — none
Ruling: progress.md is committed on 092-rename-comments, and T1.3 step 2's diff --stat check excludes docs/specs/092-rename-to-wyrms-hoard/ — sdd-execute commits the spec directory; AC-1.3 is about lib, app and spec — one tracking file in pull request A's diff

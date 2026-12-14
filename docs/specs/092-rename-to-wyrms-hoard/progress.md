# SDD progress — spec: docs/specs/092-rename-to-wyrms-hoard/
Phase: execute — started — 2026-12-13
Ruling: Phase 1 only (pull request A, #445); Phase 0 (#435) is done, the repository renamed — the plan's phases are sequential pull requests — none
Ruling: Parallel mode, two implementers on disjoint files: implementer 1 writes T1.2 commits 1 and 3 (lib/collector/backup*, 12 objects; the 4 outside lib/collector), implementer 2 writes commit 2 (the other 82 under lib/collector); the coordinator ran T1.1 (98 objects, as expected) because both need its list — the plan gives T1.1 to implementer 1 — a lopsided split costs only wall time
Ruling: every Ruby command runs through script/worktree/with_mise with LANG=en_US.UTF-8 — this session's PATH has mise's Ruby 4.0.4 and an ASCII locale, which broke bundler and the list script — none
Ruling: progress.md is committed on 092-rename-comments, and T1.3 step 2's diff --stat check excludes docs/specs/092-rename-to-wyrms-hoard/ — sdd-execute commits the spec directory; AC-1.3 is about lib, app and spec — one tracking file in pull request A's diff
Task T1.1: complete — commits 13d12a31..13d12a31 — tests: list script 98 objects (tmp/ list, nothing committed)
Ruling: add a fourth commit, a summary on the Collector namespace (lib/collector/backup.rb) — implementer 2 moved three header comments from above module Collector to their classes, as the comment rules ask, which left the namespace with none, and B renames it — one extra commit in pull request A
Task T1.2: complete — commits f27911b3..244aced1 — tests: list script 0 objects; non-comment diff against origin/main empty
Task T1.3: complete — commits 13d12a31..244aced1 — tests: bin/ci passed, 5279 examples, 0 failures, 1 pending
Ruling: Phase 2 (pull request B, #436) runs in Native mode, in place — T2.1 to T2.6 are a chain (each consumes the previous task's tree), so parallel implementers would only add worktree setup — none
Ruling: the coordinator runs RuboCop and Brakeman before each commit — this session started in the ops repo, so Collector's Claude Code hooks (pre-commit RuboCop and Brakeman, pre-push bin/ci) may not fire — none
Ruling: T2.3's rewrite leaves out spec/rename_internal_names_spec.rb — its lib/collector expectation asserts the old directory is gone, and the substitution would turn it into a check that the new one doesn't exist — none (plan defect, the list's pathspec didn't exclude it)
Ruling: T2.5 moves db/prices_structure.sql aside before db:drop/create/migrate:prices — on an empty database Rails 8.1's db:migrate loads the structure file instead of running the migrations, so the plan's command dumped the old application tag back unchanged — none (plan defect; the regenerated file differs only in the five tags)
Task T2.1: complete — commits 7160adfd..7160adfd — tests: red as planned, 4 examples, 3 failures
Task T2.2: complete — commits fca674f7..fca674f7 — tests: zeitwerk:check All is good; 99 examples, 0 failures
Task T2.3: complete — commits fca674f7..fca674f7 — tests: plan search empty; RuboCop 903 files, no offenses
Task T2.4: complete — commits fca674f7..fca674f7 — tests: 4 ignored warnings re-fingerprinted; Brakeman exit 0
Task T2.5: complete — commits c762ba99..c762ba99 — tests: 8 examples, 0 failures
Task T2.6: complete — commits e158386b..e158386b — tests: bin/ci passed, 5283 examples, 0 failures, 1 pending; manual AC-2.3 (all assets 200), AC-2.7 (stale token refused once, sign-in kept, fresh token accepted), AC-2.8 (Button preview styled)
Wave 3: check — files disjoint: no; deps earlier-wave: yes
Ruling: Phase 3 (pull request C, #437) runs its three implementers one at a time, in place on 092-rename-operator-contract (T3.1-T3.3, then T3.4-T3.6, then T3.7-T3.8); the coordinator runs T3.9 — T3.2, T3.3 and T3.7 share bin/image-smoke, compose.yaml, config/deploy.yml and ci.yml, and T3.6 and T3.7 share spec/script/upgrade/harness_spec.rb — wall time only

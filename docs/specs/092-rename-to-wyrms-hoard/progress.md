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
Task T3.1: complete — commits 9e97659b..9e97659b — tests: red, old_settings_spec 5 failures
Task T3.2: complete — commits fa032893..fa032893 — tests: 271 examples, 0 failures; COLLECTOR_ grep outside documents empty
Task T3.3: complete — commits ecd60e44..ecd60e44 — tests: 48 examples, 0 failures
Finding: T3.1's listed spec files omitted session_start, post_checkout, with_mise and dev_certificate specs, which its own grep renames; the implementer used the grep as written — noted
Task T3.4: complete — commits 581133e5..581133e5 — tests: red, 12 failures
Task T3.5: complete — commits 308f33ee..308f33ee — tests: 128 examples, 0 failures
Task T3.6: complete — commits 2f549ba8..2f549ba8 — tests: 307 examples, 0 failures (upgrade, ghcr_cleanup, backup)
Finding: T3.4's bulk rename matched spec/image_publishing_spec.rb's /srv/collector-backups assertion, which T3.7 owns; left for T3.7 — noted
Task T3.7: complete — commits 822c9877..822c9877 — tests: 130 examples, 0 failures; step-4 grep empty
Task T3.8: complete — commits 8bd67a7f..e5dac515 — tests: documents only; the coordinator corrected one citation (AC-3.8 → AC-3.8, AC-4.1 to AC-4.4)
Finding: 038 and 084 index cells hold only the settings' criteria; their display-name criteria wait for pull request D — noted
Task T3.9: complete — commits e5dac515..e5dac515 — tests: bin/ci passed, 5296 examples, 0 failures; upgrade-smoke OK from v0.3.0; Kamal and Compose notes run as written (notes in tmp/092/t39-notes.md); AC-5.1 and AC-5.5 wait for the merge
Wave 4: check — files disjoint: no; deps earlier-wave: yes
Ruling: Phase 4 (pull request D, #438) runs its three implementers one at a time, in place on 092-rename-display-name (T4.1-T4.3, then T4.4-T4.6, then T4.7-T4.8); the coordinator runs T4.9 — T4.4 to T4.7 work from the worklist T4.2's check writes, and the check's real-tree example is pending until T4.7 — wall time only
Task T4.1: complete — commits 49d850ef..49d850ef — tests: red, LoadError
Task T4.2: complete — commits 80249ef8..80249ef8 — tests: 45 examples, 0 failures, 1 pending (real tree until T4.7); worklist 226 findings
Task T4.3: complete — commits d0d56d19..d0d56d19 — tests: ci_definition_spec 16 examples, 0 failures (step 6 is the coordinator's, in T4.9)
Task T4.4: complete — commits 5ff9a5b9..5ff9a5b9 — tests: red as planned
Task T4.5: complete — commits b42ae920..b42ae920 — tests: T4.4 specs green but links and User-Agents
Ruling: T4.6's swap rule keeps :has(.c-appbar__nav > :nth-child(2)) instead of dropping :has — four links at 640px don't fit (five fit from 737px, mark and text 180.57px, S = 762), and the plan's 'drop :has' would also swap the brand app bar and the visitor's one-link header at 640px, which AC-6.3 forbids; the spec is the authority — 057 AC-1.6 is superseded in full for two-or-more-link headers
Task T4.6: complete — commits 1296252a..0e6eac55 — tests: 913 + 47 examples, 0 failures; check reports nothing left in code or agent instructions
Finding: after #471 merged, ghcr.io/plainprogrammer/wyrmshoard:edge exists (sha-a60ebe6) and the package is already public and linked (AC-5.1; #439 nearly done); AC-5.5's live cleanup dry run needs the maintainer's token, so it is owed to the maintainer — noted
Task T4.7: complete — commits 92ce6f97..92ce6f97 — tests: check_spec 41 examples, 0 failures, nothing pending; check prints its all-clear
Task T4.8: complete — commits 303d34a7..303d34a7 — tests: documents; 85 examples, 0 failures (export document, push_scope, design_system_files)
Task T4.9: complete — commits cf9eff4a..275344c9 — tests: review SPEC-ALIGNED on its second pass; AC-7.8 scratch run failed as required; check 0.79 s; screenshots taken; distillation done; final bin/ci running
Finding: one final bin/ci failed two scanner layout examples because the coordinator ran the screenshot spec on the same test database meanwhile; rerun alone, bin/ci on 27c15fe6 passed, 5345 examples, 0 failures — noted
Task T5.1: complete — commits ee58f20b..ee58f20b — tests: anonymous pull of wyrmshoard:edge → 200 (no commit needed); #439 closed
Task T5.2: complete — commits b9a2eef5..ee58f20b — tests: release run 49604536362 green on both architectures with the upgrade smoke from 0.3.0; tags 0.4.0, 0.4, latest, no 0; anonymous pull of 0.4.0 → 200; bin/image-smoke passed on the pulled image
Finding: the old package's list kept before #471 was taken seven minutes before #470's edge was published, so the old package has three versions more than that list, all #470's edge; nothing after #471 — noted
Task T5.3: complete — commits ee58f20b..ee58f20b — tests: the maintainer upgraded their TrueNAS Apps instance to 0.4.0 by the notes without issue (no commit needed); #440 and #433 closed
Phase: execute — complete — 2026-12-15
Finding: AC-5.5's live dry run, taken by the maintainer after #475, read the wyrmshoard package's 9 versions and selected none — noted

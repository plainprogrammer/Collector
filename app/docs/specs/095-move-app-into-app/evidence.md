# Evidence: spec 095, the Rails app moves into `app/`, and every path follows

**Status:** PASS
**SHA:** a40f58ba8e9533eeb42ca522320ec72171edd7c7

Implementation review (Mode B, `sdd-review`): SPEC-ALIGNED WITH NOTES, two rounds, recorded in `verification.md` under `## Implementation review`. The move is commit `656935fa378c658d64cfd7700a321a9ab5ee5c88` (3,049 renames, all at 100%).

What the evidence is, by criterion, is in `verification.md` (per-task proofs T7 to T26, the AC-7.1 reading of the plugin's gates). The criteria owed after the merge, and by whom, are in the pull request body: AC-2.4 (a real release tag), AC-2.5, AC-5.4, the `..` matcher of AC-3.7, and the plugin fix of AC-7.1 (the plugin's merge gate is vacuous from the repository root and denies from `app/`, spec decision 18).

Commits after the reviewed one touch documents only: two cosmetic fixes to the area doc and the layout document from the reviewer's round-2 notes, this file, and the session wrap and distillation (area docs, lessons, memory), so the plugin's "changed since the reviewed SHA" check would name those paths if the merge gate ran against this branch; decision 18 says it does not.

New head after the reviewed commit: the rule swap (spec PATCH 0.3.3, `Edit(//**/.github/workflows/**)`, one settings line, one spec example, spec text and `verification.md`) is on top of `bbe6656c`; the maintainer read that diff and ruled no new review round, so Status and SHA above stay as they are.

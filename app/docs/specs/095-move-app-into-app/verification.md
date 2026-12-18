# Verification: spec 095

Running notes of the session started in `app/` (tasks T8 onward). The implementation review (T27) is added under `## Implementation review`.

## Hand-over checks (2026-12-17, head `afff0c58`)

- **Working folder.** `pwd` ends in `/095-move-app-into-app/app`.
- **`CLAUDE_PROJECT_DIR`.** `echo "$CLAUDE_PROJECT_DIR"` in the Bash tool prints an empty string: Claude Code sets the variable in a hook's environment, not the Bash tool's (the coordinator confirmed this), so the empty echo proves nothing. What was seen instead: `app/CLAUDE.md`, `app/.claude/CLAUDE.md` and `app/.claude/rules/*.md` loaded as the project's instructions; the `SessionStart` hooks ran and injected `app/.claude/memory/` and `app/docs/specs/095-move-app-into-app/progress.md`; the auto-mode deny rules shown are the `app/` ones. So a session started in `app/` has `app/` as its project folder, and the hook commands need no `app/` prefix (spec decision 5's assumption holds). Direct proof from the hooks themselves, taken at the first natural point and recorded below as it comes: the post-edit RuboCop hook, the pre-commit hook on the first Ruby commit, the pre-push hook at the first push.
- **`.worktreeinclude`.** Whether Claude Code reads it from the repository root or the session's folder is not observable without a `claude --worktree`; spec decision 5 covers both (`.githooks/post-checkout` reads the root file). Left as an open observation for the maintainer.
- **Mise.** `script/worktree/with_mise --optional ruby -v` from `app/` prints `ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [arm64-darwin25]`; `../.ruby-version` is found, `app/.ruby-version` does not exist (decision 6 holds).
- **Layout helper.** `bin/rspec spec/lib/wyrms_hoard/repository_layout_spec.rb spec/repository_root_spec.rb`: 9 examples, 0 failures.
- **`bin/ci checks` at the move's head (the expected red list, spec decision 17).** Red: `Docs: YARD builds without warnings` (the seven ADR and area-doc links to `../north-star.md` and `../roadmap.md`, T19) and `Docs: new and changed public code has a comment` (the ratchet's base is in the old layout, so every public method of `app/` counts as added, T16). Green but **inert**: `Upgrade: released migrations unchanged` printed "v0.4.0: its 0 migrations are unchanged" (T17) and `Names: the old name stays out` read nothing of `.github/`, `.githooks/`, `orca.yaml`, `.worktreeinclude` (T18). Brakeman, gem audit, importmap audit and the licence check pass. Log of the run: scratchpad `ci-checks-first.log`.

## Running notes: how each task was proved (T8 to T19)

Red first means the new or changed example was run and failed for the stated reason before the code changed.

- **T8** (`d6db95e5`): the worktree-ignore example reads the root's `.gitignore` through `RepositoryRoot.dir`. It was green at once (the transitional root `.gitignore` of the move already carries the pattern), so there was no red state; the example is a reader fix. The four examples that read `orca.yaml` and `.worktreeinclude` stayed red until T15, as the plan says.
- **T9** (`ed3328ce`): `git diff --cached -M100% --name-status` showed `R100 .github/workflows/ci.yml -> app.yml`; nothing else in the commit.
- **T10** (`82a7f1dc`): 6 of 18 `app.yml` examples red (release tags beside the filter, the filter equals `APP_TRIGGERS`, `working-directory: app`, the Ruby version step, context `app`, the capybara path), then green after the edit. A fifth-vs-sixth count in one example was corrected (five `bin/` steps).
- **T11** (`8ee28252`): 6 red (serial: shape and path; Dependabot; advisory: setup ids and shape; ghcr: shape), then 75 examples green across the four workflow specs.
- **T12** (`6ad44f0e`): the `app/LICENSE` equals the root's example red before `cp ../LICENSE LICENSE`; the Dockerfile examples were already true.
- **T13** (`1372ec80`): 3 red (the printenv count, the licence check, the source address), then 48 green in `image_publishing_spec`.
- **T14** (`968a809e`, implementer): 9 new examples red (no `repository_root`, `.worktreeinclude` looked up in the app, `DevPort` 3000 for a worktree whose root is `app/`), 46 green.
- **T15** (`0b9f8754`): the specs and the three root files were written before the first run, so the red state was not observed; 25 examples green (`project_config_spec`, `post_checkout_spec`), including the new-layout examples that run the real hook in a sandbox.
- **T16** (`88159e81`, implementer): 3 of 4 new examples red (a head in `app/` against an old-layout base counted every public method as added), 86 green.
- **T17** (`dcd6d1e2`, implementer): 6 red (the guard said "its 0 migrations are unchanged" for an old-layout tag from `app/`), 109 green. The manual check of `script/scanner/asset_growth.rb` in a sandbox whose `main` is in the old layout printed `app/javascript/controllers/a_controller.js 40 -> 82 (+42)`, `app/javascript/scanner/new.js 0 -> 42 (+42)` and the total of 84 bytes.
- **T18** (`68e3ffa6`, implementer): 9 of 52 red (`OldName::ROOT_DIRECTORIES` missing), 52 green.
- **T19** (`b111181a`, implementer): 6 red, 104 green in `spec/script/yard/`; `bin/yard doc` has no warning.

## T20: `bin/ci` from `app/` at `b111181a` (2026-12-17)

Every step passed: Setup, Upgrade guard ("v0.4.0: its 40 migrations are unchanged", not the 0 of the first check), Style, YARD, comment ratchet, Brakeman, gem audit, importmap audit, licences, old-name check, and RSpec in 4 workers (1361, 1356, 1490 and 1314 examples, 0 failures, 1 pending). Total 6 m 26 s. Log: scratchpad `ci-t20.log`.

## T21 and T22: how they were proved

- **T21** (`4c46aa44`): checks, no spec. `git blame --ignore-revs-file ../.git-blame-ignore-revs app/app/models/lot.rb` names commits from before the move (`db69b5692`, `8223c8b36`) for unchanged lines; `git log --follow --oneline app/app/models/lot.rb` lists 7 commits, down to `8223c8b3 feat(collection): add lots with merge-on-identity…`; `bin/yard doc` builds with no warning (the app's ADR index links the root index and the roadmap by `../../../docs/…`).
- **T22** (`73431231`, `3788c953`): read, no spec. The app-side documents (CLAUDE.md, release-and-deploy.md, releasing.md, README.md, the specs index) were written by an implementer against the real files and read by the supervisor in diff; `bin/yard doc` has no warning and `ruby script/old_name/check.rb` passes. The root `docs/repository-layout.md` was updated by the supervisor ("What #480 decided"). The line references in release-and-deploy.md's tables were re-derived from `app.yml`.

## T25: the existing-checkout procedure, run once (2026-12-17)

Run in the scratchpad, from a `git clone` of this repository's local `main` (the pre-move head `06a2f89b`, no remote access), with `script/worktree/with_mise bin/setup --skip-server` first in the old layout (it made the development databases, `tmp/local_secret.txt`, `vendor/ocr` (a copy from this worktree, so no download), `log/`; it warned that `config/master.key` was missing).

- `git pull origin 095-move-app-into-app` fast-forwarded to `3788c953`. **`git status` at the root printed nothing** between the pull and step 3, and `git status --ignored` listed the leftovers: `log/`, `storage/`, `tmp/`, `vendor/` (AC-6.2). The transitional root `.gitignore` hid them.
- Step 3: the contents of `tmp/local_secret.txt`, `storage/*.sqlite3`, `vendor/ocr` and `log/*` were moved into `app/tmp`, `app/storage`, `app/vendor`, `app/log` (the folders themselves exist after the pull, with their `.keep` files); the empty `log/`, `storage/`, `vendor/` and the cache-only `tmp/` were removed. The root then holds exactly the tracked paths.
- Step 4: `cd app && script/worktree/with_mise bin/setup --skip-server` exited 0 ("OCR engine v7.0.0 already installed", databases prepared, no copy, the master-key warning now names `app/config/master.key`). `git status --short` printed nothing at the root and in `app/`.
- **Deviation (stand-in key):** the plan says to use stand-ins for `config/master.key`. A stand-in file, well-formed (32 hex characters) or not, makes the app fail to boot (`key must be 16 bytes`, then `AEAD authentication tag verification failed`), because the committed credentials can't be decrypted with it. So the run had no key at all, which boots in development with the warning; moving `config/master.key` is the same `mv` as the other files and was not exercised. Step 5 (`git config blame.ignoreRevsFile`) and step 6 (Orca) are not exercisable in a scratch clone.

## T23: the tag probe (AC-2.4), 2026-12-17

The maintainer's yes (with conditions) was honoured as the plan describes. A throwaway branch `probe-095-path-filter` (local only, never pushed) held one commit `08edb97d` adding `.github/workflows/probe-095-tag-filter.yml`: `on.push.tags: ["probe-095-tag-filter"]` and `on.push.paths: ["nothing/**"]`, `permissions: {}`, one job running `echo probe`, no checkout, no secret. The tag `probe-095-tag-filter` at that commit was pushed alone (`git push origin refs/tags/probe-095-tag-filter`; the push gate ran the full `bin/ci` first, from `app/`, and passed).

- **Result:** a run started although the commit changed nothing under `nothing/**`: **https://github.com/plainprogrammer/wyrmshoard/actions/runs/50217201914** (event `push`, ref `probe-095-tag-filter`, job `probe` succeeded in 4 s). So a path filter beside `tags` does not stop a tag's run, which is what keeps release tags running `app.yml` (AC-2.4). `gh run list --workflow probe-095-tag-filter.yml` gives a 404 while the file is on no default branch; the run was found with `gh run list --limit 5`.
- **Cleanup:** `gh api -X DELETE repos/plainprogrammer/wyrmshoard/git/refs/tags/probe-095-tag-filter`, `git tag -d`, `git switch 095-move-app-into-app`, `git branch -D probe-095-path-filter`; `git ls-remote --tags origin probe-095-tag-filter` prints nothing (0 lines), and `git ls-remote --heads origin probe-095-path-filter` prints nothing. The probe commit is not on this branch.
- **Not tested by the probe:** that `app.yml`'s own release jobs run on a real `vX.Y.Z` tag (the probe's tag could not match those patterns by design); that stays with the first release tag.

## T26: the first push and the workflows on GitHub (2026-12-17 and 18 UTC)

- **Push of `1fc2f89e`** (the pre-push gate ran the full `bin/ci` from `app/` first, about 5 minutes, and let the push through). Workflow `App` (renamed `ci.yml`), pull request #498: https://github.com/plainprogrammer/wyrmshoard/actions/runs/50218005449, success: `checks`, `RSpec (1/4)` to `(4/4)`, `ci`, `Image (linux/amd64)` (3 m 58 s) and `Image (linux/arm64)` (3 m 14 s) with Smoke test, Backup smoke test and Upgrade smoke test green on both; `Publish manifest list` skipped, as on any pull request. Green on the first run of the renamed workflow, no fix round.
- **The three scheduled workflows, dispatched once on the branch** (`gh workflow run <file> --ref 095-move-app-into-app`, with the coordinator's yes): `advisory-audit.yml` https://github.com/plainprogrammer/wyrmshoard/actions/runs/50219151106 success (Read the Ruby version, Set up Ruby in `app/`, Gem audit, Importmap audit); `ghcr-cleanup.yml` with `-f dry_run=true` https://github.com/plainprogrammer/wyrmshoard/actions/runs/50219157670 success (the `dry-run` job ran `bin/ghcr-cleanup` without `--delete`, `delete` skipped, `packages: read` only); `serial.yml` https://github.com/plainprogrammer/wyrmshoard/actions/runs/50219154284 success (`bin/ci rspec serial` in `app/`).
- The old `CI` run on the earlier head (run 50181437768) is the pre-rename workflow's last run on the pull request.

## T7: the move commit (AC-1.1, AC-1.4), checked again at the end

- `git show --name-status -M100% --format= 656935fa | grep -vc '^R100'` prints `0` and `... | grep -c '^R100'` prints `3049`: the commit is renames only.
- `git ls-tree --full-tree --name-only 656935fa` lists exactly `.githooks .github .ruby-version .worktreeinclude LICENSE app docs orca.yaml`, and `git ls-tree --full-tree --name-only 656935fa docs/ docs/adr/` lists `docs/adr/0034-…md`, `docs/north-star.md`, `docs/repository-layout.md`, `docs/roadmap.md` and nothing else (run from the repository root: `ls-tree` is relative to the folder it runs in, so from `app/` it lists the app).
- `.git-blame-ignore-revs` names `656935fa378c658d64cfd7700a321a9ab5ee5c88`; the next commit `afff0c58` is the transitional root `.gitignore` (it also lists `/.sdd/`, which decision 3's list does not name: a deviation, harmless).

## T24: the restored `ask` rules (AC-3.7)

Done last, after the renamed workflow had run green on the pull request, on the coordinator's instruction (a deviation of order from the plan: once `Edit(../.github/workflows/**)` is back, a fix to a workflow file stops at a prompt). Commit `fb0a67de`: the old and new text was sent to the coordinator first (two lines after `Edit(./config/deploy*.yml)`), the maintainer answered the prompt, JSON parses. Red first: the new examples in `spec/config/ci_definition_spec.rb` ("the permission rules in .claude/settings.json") failed on the missing `Edit(./Dockerfile)` and `Edit(../.github/workflows/**)` before the edit and passed after (the spec was kept out of the tree until then as a patch, so the earlier pushes ran green). The spec asserts ten of the secrets' deny rules, not every deny entry; the diff of `.claude/settings.json` since `27a1d493` shows only the two `ask` lines added. Whether the `..` matcher prompts is the maintainer's check (post-merge list). Afterwards the first edit of a workflow file with the rule in place (the `.gitignore` filter entry, below) went through the Edit tool; a script write to the same file was refused by the auto-mode check, as the rule intends.

## Hooks seen working in this session (the hand-over's promise)

The post-edit RuboCop hook and the pre-commit hook were silent on every clean change (a clean run prints nothing), so they are shown only by their specs (`pre_commit_spec`, 4 examples). The pre-push hook is shown by use: every push of this branch from `app/` (`1fc2f89e`, `fb0a67de` and the tag push) waited about five minutes before reaching GitHub, the time of the full `bin/ci` it runs, and the pushes were let through only after it passed; the hook's own line naming which `bin/ci` it ran is not captured by the background redirect used for the pushes.

## AC-7.1: the SDD plugin's gates, read again at the end (sdd-superpowers 6.0.2)

Read from the plugin's scripts, run by no one: `scripts/lib/detect-active-spec.sh` (lines 15 to 52, `detect_sdd_project` and `spec_dir_for_source`), `scripts/lib/merge-gate.sh` (`_gate_head`) and `scripts/lib/evidence.sh` (line 30). From the repository root: in the coordinator's old-layout checkout `detect_sdd_project` passes, `git ls-tree <head> -- docs/specs/` finds nothing in this branch's head (the specs are under `app/`), so `_gate_head` returns 0 and **the merge gate is vacuous**; in a checkout already in the new layout, run from the root, `detect_sdd_project` itself fails (no `docs/specs/`) and every SDD hook exits 0. From `app/`: the project is detected, the spec is found as `docs/specs/095-…` (`ls-tree` prints folder-relative paths), but `git show <ref>:docs/specs/…/evidence.md` is relative to the tree's root, so the gate reports "no evidence.md" and **denies every merge**. This matches decision 18; it is a plugin matter for the maintainer, and the pull request body says so and says to merge from the root with `--merge`. This pull request's evidence is `evidence.md`, owed by the spec and recorded, not enforced.

## Implementation review, round 1 (Opus, read-only, head `fb0a67de`): SPEC-ALIGNED WITH NOTES

Nothing blocking, two MAJOR, the rest MINOR and NOTE. What was done with each:

- **MAJOR, the trigger list leaves out root files the app's checks read.** (a) the root `.gitignore` (`spec/project_config_spec.rb` reads its `/.claude/worktrees/` pattern): fixed by the coordinator's ruling (option 2, PATCH 0.3.2 of the spec): `.gitignore` joins `PushScope::APP_TRIGGERS` and both filters of `app.yml`, with examples in `push_scope_spec` (root `.gitignore` matches, `site/.gitignore` doesn't) and the equality guard; the area doc, the layout document and the spec's decision 7 and changelog say so. (b) four links from `release-and-deploy.md` to root documents (`docs/repository-layout.md`, ADR 0034) would break `bin/ci checks` if a root-only pull request renamed them: turned into code spans.
- **MAJOR, the pull request body is still the skeleton:** written at T26's end, before `gh pr ready` (below).
- **MINOR, gaps in the proof record:** this section, T7 and T24 above; `progress.md` gets its task lines.
- **MINOR, `release-and-deploy.md` listed `.github/` and `.githooks/` in `OldName::DIRECTORIES`:** corrected (they are in `ROOT_DIRECTORIES`).
- **MINOR, `docs/specs/README.md` linked the layout document as `../repository-layout.md`:** now `../../../docs/repository-layout.md`.
- **MINOR, the old-name script's own main block was untested:** a sandbox example runs `ruby script/old_name/check.rb` from `app/` and expects exit 1 naming the root workflow.
- **NOTEs fixed:** the layout document's "Required checks" sentence now says "no path of the app's filter"; the `licence_copy_spec` label is AC-5.1.
- **NOTEs left, listed as deviations in the pull request:** `WorktreeSetup#in_new_layout` compares a realpath with an expanded path (cosmetic, only an old-layout checkout under a symlinked path loses the master-key hint); `Upgrade::Release` and the comment ratchet read a ref with neither Gemfile as the old layout (harmless: the next git calls fail loudly); `app/.dockerignore` still lists three root files that are outside the build context now (dead lines; the root `.dockerignore` is #481's); the workflow's display name is `App`, so checks read "App / …"; T24's spec asserts a subset of the deny rules; the transitional root `.gitignore` carries `/.sdd/`.
- **Owed to the maintainer, from the review's list:** the post-merge checks (AC-2.4 on a real release tag, AC-2.5, AC-5.4, the `..` matcher of AC-3.7), and in addition: whether Claude Code reads `.worktreeinclude` from the root or the session's folder; whether Orca, once pointed at `app/`, still reads `orca.yaml` and `.worktreeinclude` at the root; the first real `git worktree add` after the merge; moving `config/master.key` in an existing checkout (T25 could not exercise it); `git config blame.ignoreRevsFile .git-blame-ignore-revs`.

## Implementation review

SPEC-ALIGNED WITH NOTES (round 2 of 2, Opus, read-only, high effort, reviewed commit `a40f58ba8e9533eeb42ca522320ec72171edd7c7`). Round 1 (`fb0a67de`, above) found two MAJOR and a list of MINOR and NOTE; round 2 confirms every finding fixed correctly except the pull request body, which is written when the branch leaves draft, and finds nothing new that blocks.

- The root `.gitignore` entry in `PushScope::APP_TRIGGERS` and both filters of `app.yml` matches only the root file on GitHub (no basename matching) and in `File.fnmatch?` with `FNM_PATHNAME | FNM_DOTMATCH`, the same rule `LICENSE` and `orca.yaml` already rely on; the three lists are in the same order, so the equality guard holds.
- All 50 distinct `app.yml:NN` references in the area doc were checked against the file after the two added lines: correct.
- The four YARD links to root documents are code spans now; the links to `north-star.md` and `roadmap.md` stay, and both are in the filter.
- Two cosmetic notes from round 2 were fixed after the reviewed commit, in documents only: the layout document's Hooks bullet says "a path of the app's filter" (and `bin/ci checks` alone for a documentation-only branch), and the area doc's opening list of root paths names the root `.gitignore`.
- Owed by the branch before `gh pr ready`, and not owed by the maintainer: the pull request body (T26), a green CI run at the final head, the digest of the session wrap.
- Counts: `bin/rspec --dry-run` lists 5,524 examples. The last full `bin/ci` from `app/` was at `b111181a` (T20, above); the `App` workflow ran green at `1fc2f89e` and `fb0a67de`, and runs again at each push.

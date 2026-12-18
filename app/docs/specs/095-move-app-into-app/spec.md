# Feature 095: The Rails App Moves into `app/`, and Every Path Follows

**Type:** architectural
**Status:** Approved (by the coordinator under the maintainer's delegation, 2026-12-17, v0.3.0; PATCH 0.3.1 narrows decision 7's workflow paths; PATCH 0.3.2 adds the root `.gitignore` to the filter; PATCH 0.3.3 writes the workflow `ask` rule as an absolute pattern)
**Version:** 0.3.3
**Created:** 2026-12-17
**Last Updated:** 2026-12-17
**Branch:** `095-move-app-into-app`
**Issue:** [#480](https://github.com/plainprogrammer/wyrmshoard/issues/480), under the tracking issue [#485](https://github.com/plainprogrammer/wyrmshoard/issues/485)
**Frozen:** the current rules are in [`release-and-deploy.md`](../../architecture/release-and-deploy.md) (whole spec); see the [specs index](../README.md)
**Plan:** retired in `1ba72fc89dd64b45ba20e7ff0bb5786408351323`; read it with `git show 1ba72fc89dd64b45ba20e7ff0bb5786408351323^:app/docs/specs/095-move-app-into-app/plan.md`

---

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.3.3 | 2026-12-18 | PATCH to decision 5 (and AC-3.7), ruled by the maintainer: the workflow `ask` rule is `Edit(//**/.github/workflows/**)`, not `Edit(../.github/workflows/**)`. A relative rule anchors at the session's folder, `..` is not a documented pattern, and the T24 edit of `app.yml` (commit `fbf325ca`, auto mode) drew no prompt; `//` is Claude Code's absolute-path pattern, so the rule matches the workflows folder from a session in `app/` and from one at the root. No other criterion changes |
| 0.3.2 | 2026-12-18 | PATCH, from the implementation review and ruled by the coordinator under the maintainer's delegation: decision 7's filter (and `PushScope::APP_TRIGGERS`) gains the root `.gitignore`, because `spec/project_config_spec.rb` reads it for the `/.claude/worktrees/` pattern and #481 is about to rewrite that file as a root-only pull request. No criterion changes |
| 0.3.1 | 2026-12-17 | PATCH, in planning: decision 7's filter names the app's four workflow files instead of `.github/workflows/**`, so a later `site.yml` doesn't run the app's CI (ADR 0034: a change to one side runs that side's checks). No criterion changes |
| 0.3.0 | 2026-12-17 | Revised after the second Opus review: the merge is a merge commit (decision 1); `session-start.sh` joins the pre-move group (c); the trigger list gains `docs/north-star.md` and `docs/roadmap.md` and its matcher is translated from GitHub s glob to Ruby s (decision 7); an old-layout checkout is classified by its own layout and the hook s order for `bin/ci` is stated (decision 11); decision 18 s mechanism for this merge is exact; Gate C list details, leftovers and hand-over text |
| 0.2.0 | 2026-12-17 | Revised after the Opus review: the hook work moves before the move and a session in `app/` does the rest (decisions 4, 17); the transitional `.gitignore` is written before the move commit and lists every leftover (1, 3); silently inert guards named (17); layout helper and `--full-tree` contract (11); cloud and root sessions (5); the SDD plugin's gates after the move (new decision 18, Story 7); smaller fixes to decisions 2, 6, 7, 10, 16 and the criteria |
| 0.1.0 | 2026-12-17 | Draft from #480, ADR 0034 and `docs/repository-layout.md` (both merged by pull request #496), and the survey of what reads a path |

## Problem Statement

ADR 0034 makes the repository a monorepo in place: the Rails app moves into `app/`, and `site/`, `mobile/` and a private `deploy/` clone come beside it. Today the app fills the root, so everything that builds, tests, ships or develops it names a root path: three workflows and Dependabot, the image's build context, `bin/ci` and the guards inside it, the Claude Code hooks and permission rules, `orca.yaml`, the worktree setup, and a good part of the suite, which reads the workflows and Git hooks as files. Moved by a plain `git mv` and nothing else, all of these break at once, and two of them break the next session of this very branch (the hooks, decision 4). This spec says how the move is made so that `git log --follow` and `git blame` keep working, which path each reader gets, which guard is red between the move and its fix, and what a checkout that already exists has to do.

## Goals

- `bin/ci` passes from `app/`, and CI on the pull request is green, the image, backup and upgrade smoke tests on both architectures included.
- `git log --follow app/app/models/<any file>.rb` shows the history from before the move, because the move is one commit of renames at 100% similarity, and `git blame` skips it through `.git-blame-ignore-revs`.
- A release tag `vX.Y.Z` still runs the release jobs under the new path filter, and the `edge` image from `main` reports the right version, revision and source address.
- The upgrade proof still compares a build with the previous release, whose layout is the old one, and the comment ratchet, the migration guard and the push gate judge a branch that renames every file as the branch it is.
- Nothing in `bin/ci`'s checks goes silent: a guard that read a root path reads it from its new place or fails.
- A maintainer with an existing checkout has a written procedure that ends with a working checkout.

## Non-Goals

- The root files that [#481](https://github.com/plainprogrammer/wyrmshoard/issues/481) owns: the root `AGENTS.md`, the one-line root `CLAUDE.md`, the root `README.md`, `NOTICE`, the root `.dockerignore`, the `deploy/` entries and the `deploy/` guard. The one root `.gitignore` this spec adds is transitional (decision 3).
- Path references in specs, ADRs, area docs and agent memory that no check reads: [#482](https://github.com/plainprogrammer/wyrmshoard/issues/482). Decision 14 lists what this spec does fix.
- `site/` ([#483](https://github.com/plainprogrammer/wyrmshoard/issues/483)), `mobile/`, per-folder licences ([#401](https://github.com/plainprogrammer/wyrmshoard/issues/401)).
- An always-run summary job (decision 7), and any change to what the app does.
- Pointing Orca and editors at `app/` (a maintainer step of #485), and cloning the ops repository into `deploy/`.
- Rewriting history: no rebase, no force push, no filtering. The previous releases keep the layout they were tagged in.

## Decisions

### 1. The move is one commit of `git mv` and nothing else, and its SHA is recorded next

The move commit contains renames only: no content edit, no mode change, no new file, no deleted file, so Git records every file at 100% similarity. **The pull request is merged with a merge commit** (`gh pr merge <branch> --merge`, as `git-convention.md` has it), never squashed or rebased: either would discard the move commit or rewrite its SHA, and with it `git log --follow`, the blame file and the 100% renames, none of which can be restored afterwards. Its SHA goes into a new root `.git-blame-ignore-revs` in a later commit, because the SHA exists only after the move is committed. A rename of a directory called `app/` into `app/app/` can't be one `git mv` (a directory into itself), so the move commit does it in two steps inside one commit: `git mv app app.moving`, `mkdir app`, `git mv app.moving app/app`, then every other moving path into `app/`. The intermediate name never exists in a commit. The exact list of paths is in decision 2. Gate C is asked with `git status` clean and the exact `git mv` list (with the `mkdir -p` for `app/`, `app/docs/` and `app/docs/adr/`, since `git mv` creates no parent folder, and `.claude/` moved last), no dev server and no `bin/ci` running (open SQLite files under `storage/`), before any `git mv` runs (after the moves the status shows renames, so "clean" can only be shown before); `main` is frozen for other merges from the commit until this pull request merges. The commit stages renames only: the moves are `git mv` of **whole directories**, so each directory takes its ignored files with it (`config/master.key`, `vendor/ocr/`, `storage/`, `tmp/`, `log/`, `public/assets/`, `.claude/settings.local.json` and `.claude/worktrees/` go with theirs; this is why `storage/`, `tmp/` and `log/` move as directories and not as their `.keep` files). The one thing a move leaves at the root is what no tracked file holds: `doc/`, `.yardoc/`, `.bundle/`, `coverage/` and `.superpowers/`. Decision 3's transitional `.gitignore` is written, **unstaged**, between the last `git mv` and the commit, so the leftovers are never untracked at the root, and the commit takes the staged renames only (never `-a`, never `git add -A`).

### 2. What moves, and what stays at the root (maintainer's rulings, 2026-12-17; ADR 0034 decisions 3 and 6)

**Stays at the root:** `.ruby-version`, `.github/`, `.githooks/`, `orca.yaml`, `.worktreeinclude`, `LICENSE`, `docs/north-star.md`, `docs/roadmap.md`, `docs/repository-layout.md` and `docs/adr/0034-the-repository-is-a-monorepo-in-place.md`.

**Moves into `app/`:** every other tracked path, among them `CLAUDE.md`, `README.md`, `.claude/`, `Dockerfile`, `compose.yaml`, `.kamal/`, `.gitignore`, `.dockerignore`, `.rubocop.yml`, `.rspec`, `.yardopts`, `.gitattributes`, `Gemfile`, `Gemfile.lock`, `Rakefile`, `config.ru`, `app/`, `bin/`, `config/`, `db/`, `lib/`, `log/`, `public/`, `script/`, `spec/`, `spikes/` (it loads the app, so it moves with it), `storage/`, `tmp/` (with its tracked `.keep` files, `tmp/pids/.keep` and `tmp/storage/.keep` among them), `vendor/`, and the rest of `docs/` (`specs/`, `architecture/`, `design-system/`, `export-format/`, `lessons/`, `superpowers/`, `screenshots/`, `git-convention.md`, `releasing.md`, `backup-restore.md`), with `docs/adr/` split: ADRs 0001 to 0033 and `docs/adr/README.md` move to `app/docs/adr/`, ADR 0034 stays.

`.kamal/secrets` and `config/credentials*.enc` are tracked and move like any file; a rename is not a read, and no one reads them to move them.

### 3. What the root holds between this pull request and #481's

After this pull request the root holds: `.ruby-version`, `LICENSE`, `.git-blame-ignore-revs`, `.github/`, `.githooks/`, `orca.yaml`, `.worktreeinclude`, `docs/` (the three documents, `adr/0034…` and a root `docs/adr/README.md` index, decision 13), and **a transitional root `.gitignore`**. Without it, an existing checkout shows its leftover ignored files at the old root (`config/master.key`, `storage/`, `tmp/`, `log/`, `vendor/ocr/`, `public/assets/`, `doc/`, `.yardoc/`, `.bundle/`, `coverage/`, `.superpowers/`, `.env*`, `.claude/settings.local.json`, `.claude/worktrees/`) as untracked, one `git add -A` away from committing a secret at the wrong path; the app's own `.gitignore` anchors its patterns to `app/` and no longer covers them. The root `.gitignore` this pull request adds lists those patterns, anchored (`/config/*.key`, `/.env*`, `/storage/`, `/tmp/`, `/log/`, `/vendor/ocr/`, `/public/assets/`, `/doc/`, `/.yardoc/`, `/.bundle/`, `/coverage/`, `/.superpowers/`, `/.claude/settings.local.json`, `/.claude/worktrees/`) and says in its header that #481 owns the file and replaces it with the root's own (with `/deploy/`). It is the only root file this spec writes that #481 also touches, and it is the first commit after the move, written before it (decision 1). Whether `/.claude/worktrees/` stays is #481's to decide: Claude Code may create worktrees under the Git root.

The root has no `README.md`, no `CLAUDE.md` and no `AGENTS.md` until #481 merges: GitHub's repository page shows no README, and **a session started at the root loads no instructions, no permission rules and no hooks**, so it has no deny rule on the secrets either (decision 5). #481 should merge promptly after this one.

### 4. How this branch is committed, linted and pushed across the move

The session that makes the move commit loaded its hooks at start. They call `$CLAUDE_PROJECT_DIR/.claude/hooks/pre_push_ci.rb` and `cd "$CLAUDE_PROJECT_DIR"` to find `bin/rubocop`. After the move commit those paths are gone, and in **that** session: the pre-commit hook does nothing (every step exits 0 when `bin/rubocop` is missing); the pre-push hook command tests the whole tool-call JSON for the text `push` before it looks at the command, and then exits 2 because its script is missing, so **it blocks every Bash call whose command or description contains "push"**, not only a `git push` (a spec file named `push_scope_spec.rb`, a `grep push`, a description); and whether the session keeps its project permission rules (allow and deny) once `.claude/settings.json` is gone is not documented. So the move is a hand-over point:

1. **Before the move**, in this session and with hooks working: the spec, the plan, the layout-document ruling (decision 15), and **the hook work of decisions 5, 9 and 11 that must exist when the move lands** (group (c), decision 17), written to work in both layouts: the pre-commit hook's `git diff --relative`, `pre_push_ci.rb` choosing `bin/ci` by the checkout's layout, and the layout helper they use, each with its spec. These are pushed (the branch holds code by then, so the push gate runs the full `bin/ci`, with a CI slot) and the draft pull request is opened then, and the old `ci.yml` runs on it; the renamed workflow's first run is seen at the first push after group (e). The **hand-over** is written down before the move too: the plan's hand-over section and `progress.md`'s Handoff line say what is done, what is next and what the session in `app/` must check first.
2. **The move commit and the root `.gitignore` commit** are made by this session and nothing else after them: no spec run, no edit, no word "push" in a command or a description.
3. **The rest of the plan (groups (d) to (j)) is done in a session started in `app/` of this worktree**, where the fixed hooks load, `bin/rubocop`, Brakeman and the push gate run as written, and the SDD plugin's own hooks work (decision 18). The worker hands over with the plan's task list ticked to the move and `progress.md`'s Handoff line, and asks the coordinator who starts the session (a worker started with its folder set to `app/`, or the maintainer). A coordinator's brief for it says `cd app` first.
4. If no such session can be had, the old session may continue only on tasks whose commands and descriptions don't contain the word "push", each commit preceded by `bin/rubocop` on its Ruby files and, before the last of a batch, `bin/brakeman`, run by hand from `app/` and recorded in `verification.md`; every task about the push gate waits for a session in `app/`. The worker asks before doing this; it is not chosen quietly.
5. **No hook is edited around, and none is answered for the maintainer.** The maintainer's approval prompt on every edit to `.claude/settings.json` waits for the maintainer; the exact edits are told to the coordinator before the first one (decision 5).

### 5. Sessions: where they start, and what `.claude/` does at `app/.claude/`

`.claude/` moves to `app/.claude/`, so a session loads it only when started in `app/`. Orca starts agents at the worktree root, and what Orca can be told about that is for the maintainer ("point Orca and editors at `app/`", #485): `orca.yaml` carries only the setup script, which runs `cd app` (decision 9); it can't change where an agent starts. Until that is done, a session at the root loads no `CLAUDE.md`, no rules, no skills, no hooks and no permission rules, so **it has no deny rule on the secrets either**, and **a cloud session** (which starts at the root, and whose `SessionStart` hook builds Ruby, installs the gems and the OCR engine and prepares the databases) gets none of that setup, so cloud sessions are unsupported between this merge and #481 and #485. Claude Code loads a subfolder's `CLAUDE.md` once a session reads a file there, so a root session that reads `app/` files gets the app's instructions, which describe hooks it doesn't have. A coordinator's brief for a worker starts it at the root, so the brief says `cd app`; a session started in `app/` sees the app's `CLAUDE.md` and `.claude/` and, once #481 merges, the root's `AGENTS.md` (Claude Code reads instruction files from the working folder up).

**`CLAUDE_PROJECT_DIR`** is the folder the session started in, so for a session in `app/` it is `app/`, and the hook commands that say `$CLAUDE_PROJECT_DIR/.claude/hooks/…` and `cd "$CLAUDE_PROJECT_DIR"; bin/rubocop` need no change. This is an assumption the first session in `app/` confirms (`verification.md` records its value); if it is the repository root, the hook commands take `app/` in front of both paths in one more edit. The same session records whether Claude Code reads `.worktreeinclude` from the repository root or from the session's folder; if from the folder, a `claude --worktree` worktree gets its files from `.githooks/post-checkout`'s setup (decision 9), which reads the root file, and nothing more is needed.

**Git paths in the hooks.** `git diff --name-only` prints paths relative to the repository root, and the pre-commit hook passes them to `bin/rubocop` run in `app/`. The two `git diff` calls in that command take `--relative`, which prints paths relative to the working folder and prints the same paths in the old layout; `git ls-files --others` already does.

**What a relative permission rule resolves against.** Claude Code's permission documentation says a `Read`/`Edit` pattern of the form `./path` or `path` is relative to the **current directory** of the session, and `/path` is relative to the settings source's primary working directory, not to the repository root and not to the settings file's own folder. With the session in `app/`, `Edit(./Dockerfile)` and `Edit(./config/deploy*.yml)` mean `app/Dockerfile` and `app/config/deploy.yml`, as intended, and the existing deny rules (`Read(./config/master.key)`, `Read(./storage/**)`, …) keep meaning the app's files. The workflows are outside `app/`, so the rule that asks before editing them was first written `Edit(../.github/workflows/**)` and is, from PATCH 0.3.3, `Edit(//**/.github/workflows/**)`: the documentation doesn't list a `..` pattern, a relative rule anchors at the session's folder, and the T24 edit of `app.yml` drew no prompt, while `//` is an absolute-path pattern that matches the workflows folder from a session in `app/` and from one at the root. In a default permission mode Claude Code asks before any write outside the session's folder, which would hide a rule that does nothing. So the rule is tested in a session in `app/` in **bypass-permissions mode**, where only an `ask` rule prompts: an edit of a workflow file that prompts shows the rule matches (the maintainer's check, listed in the pull request, after the merge). If it doesn't, the rule is dropped and the spec amended; `additionalDirectories` is not used, since it would open writes to `deploy/`. The two `ask` rules lifted by pull request #495 (`Edit(./Dockerfile)`, `Edit(./.github/workflows/**)`) go back as `Edit(./Dockerfile)` and the workflow rule in one of the last commits. The edits to `.claude/settings.json` are two Edit calls, each a prompt for the maintainer: the `--relative` change (before the move), and the two rules added after `Edit(./config/deploy*.yml)` (last).

### 6. The `.ruby-version` readers (the file stays at the root)

| Reader | Change |
|---|---|
| `Dockerfile` | Can't see it (build context `app/`); keeps its own `ARG RUBY_VERSION`. A new guard spec compares that ARG with the root `.ruby-version`, so the by-hand step of the comment becomes a failing test, not a habit |
| `ruby/setup-ruby` in every workflow job | Resolves `.ruby-version` and the bundle from its `working-directory` input, not from `defaults.run`. Each job reads the root file with a step that writes its content to a step output, and passes `ruby-version: ${{ steps.<id>.outputs.ruby }}` with `working-directory: app` (the content `ruby-4.0.10` is a form the action accepts) |
| `.claude/hooks/session-start.sh` | Both branches (the local one, #289, and the cloud one that reads `./.ruby-version` twice under `set -e`) look for `.ruby-version` in the project folder, then in each parent up to the repository root, and use the first found; with none found the local branch still exits quietly. A cloud session starts at the root and doesn't run the hook at all (decision 5) |
| `script/worktree/with_mise` | Unchanged: `mise exec` finds a `.ruby-version` in a parent folder, which the plan proves by running it from `app/` before the commit that depends on it |
| mise itself, in `app/` | As above; `bin/rubocop`, `bin/setup` and the rest keep `#!/usr/bin/env ruby` |

### 7. Workflows, the path filter, release tags and the checks a filter skips

- `ci.yml` is renamed `app.yml` (a rename, then edits); its jobs keep their names, so a check keeps its name in the pull request's list. `serial.yml`, `advisory-audit.yml` and `ghcr-cleanup.yml` keep their names and work in `app/` and have no path filter. Every step that runs Ruby, a `bin/` or a `script/` file sets `working-directory: app` itself; there is **no** workflow-level `defaults.run.working-directory`, because the `ci` and `publish` jobs have no checkout and run `test` and `jq` where they are. The step that reads the Ruby version reads `.ruby-version` from the repository root (a step with no `working-directory`). The image builds with `context: app`, and the artifact path is `app/tmp/capybara`.
- **The filter** is on `pull_request` and on `push`: `app/**`, `.ruby-version`, the workflow's own file, and the root files that the app's guard specs and the YARD build read: `LICENSE`, the root `.gitignore` (a guard spec reads its `/.claude/worktrees/` pattern), `orca.yaml`, `.worktreeinclude`, `.githooks/**`, `.github/dependabot.yml`, the app's four workflow files (`app.yml`, `serial.yml`, `advisory-audit.yml`, `ghcr-cleanup.yml`; not a later `site.yml`, so a site change doesn't run the app's CI), `docs/north-star.md` and `docs/roadmap.md` (the YARD links resolve to them). This widens ADR 0034's CI paragraph (which names `app/**`, `.ruby-version` and the workflow file) because a guard spec that reads a root file must run when that file changes, or it fails later on an unrelated pull request; the layout document's CI paragraph is updated in this pull request (decision 15). One list serves the workflow and the pre-push gate (decision 11), and a guard spec compares them. The list is kept in GitHub's syntax so it can equal `app.yml`'s. GitHub's `**` matches any depth and dotfiles (`app/app/models/lot.rb`, `app/.claude/settings.json`); Ruby's `File.fnmatch?` treats `**` as recursive only as `**/`, so the gate translates `dir/**` into `dir/**/*` and matches with `File::FNM_PATHNAME | File::FNM_DOTMATCH`. A guard spec has examples of both a nested file and a dotfile under `app/` (they match) and a root file outside the list (it doesn't).
- **Release tags.** GitHub's workflow documentation states, for `push` and `pull_request`: "Path filters are not evaluated for pushes of tags." The `push` trigger keeps `tags: [vX.Y.Z patterns]` beside `branches: [main]` and `paths`, so a tag push runs every job whatever its diff, and `main` runs only when a filtered path changed. The plan cites the sentence's source (`github/docs`, `data/reusables/actions/workflows/triggering-a-workflow-paths1.md`), adds a guard spec on the shape (tags present on the same `push` as `paths`), and, if the maintainer approves creating and deleting one throwaway tag, runs a probe workflow on a tag (not a release tag) to see it. The first real release tag after the merge is the final proof, and a pull request that changes only `docs/repository-layout.md` and shows no app check is the proof of the filter's other half; both are on the maintainer's post-merge list (the pull request's body), not among the criteria this pull request's tests prove.
- **No always-run summary job.** `main`'s branch protection has no required status check (checked 2026-12-17), so a pull request that touches no filtered path simply has no app check. If a path-filtered check is ever made required, an always-run summary job comes first (layout document, "CI").
- The `ci` job named "the one verdict the image jobs wait for" keeps its job id; `bin/ci`'s `config/ci.rb` is unchanged except where decision 11 says.

### 8. Dependabot

Bundler entry at `/app` with `labels: ["app"]` and its security group kept; GitHub Actions at `/` with `labels: ["repo"]`. The labels exist (ruling 2026-12-17). `spec/advisory_response_spec.rb` reads the file from its new place and asserts both.

### 9. Worktree setup, Git hooks, Orca and the dev port assume the repository root is the app

| File | Change |
|---|---|
| `orca.yaml` | `setup`: `cd app && script/worktree/with_mise bin/setup --skip-server` |
| `.worktreeinclude` | Entries `app/config/master.key`, `app/tmp/local_secret.txt`: paths relative to the repository root, as Orca and Claude Code read it |
| `.githooks/post-checkout` | Tests `app/bin/setup` and runs it from `app/` through `app/script/worktree/with_mise --optional` |
| `WyrmsHoard::WorktreeSetup` | Takes the app's root and finds the repository root with `git rev-parse --show-toplevel`; reads `.worktreeinclude`, copies files from the main worktree and warns for missing ones at repository-relative paths; the lock (`tmp/setup.lock`) and `bin/setup` stay in the app. `REGENERATED_IF_MISSING` and the `config/master.key` hint use the new paths |
| `WyrmsHoard::DevPort` | Looks for the `.git` file of a linked worktree in the repository root (walking up from the app root), and hashes the repository root's path, so a worktree keeps the port it has today |
| `bin/setup` | Unchanged apart from passing what the two classes need |

### 10. The image: build context, licence text and build facts

- **Context.** `context: app` for both builds in the workflow; `bin/image-smoke`, `bin/backup-smoke` and the README's "Building from source" are run or written from `app/`. The `Dockerfile` needs no `COPY` change: `COPY . .` copies `app/`.
- **The licence text.** The root `LICENSE` is outside the build context, and the image holds `/rails/LICENSE` today only because `COPY . .` copies the root. After the move the image gets `app/LICENSE`, a tracked copy of the root file (a new file in a later commit, not part of the move). A guard spec asserts the two are byte-identical, and `bin/image-smoke` asserts that `/rails/LICENSE` exists and is the AGPL-3.0 text, so a build without it never publishes. If #401 rules per-folder licences, `app/LICENSE` is the app's own, which is why it is a copy and not a link: Docker doesn't follow a link out of its context.
- **Build facts.** `WYRMS_HOARD_VERSION`, `WYRMS_HOARD_REVISION` and `WYRMS_HOARD_SOURCE_URL` keep their arguments and values in the workflow: the version comes from the metadata action, the revision is `github.sha`, and the source address is `<server>/<repository>/tree/<sha>`, the whole repository at the commit, which is the complete corresponding source of a build made from `app/`. `bin/image-smoke` adds an assertion that the source address is an `https` address, and, when `CI` is set (GitHub's build, whose address is always `/tree/<sha>`), that it ends in `/tree/<the 40-character revision>`; a self-builder with another source address (README, "Building from source") still passes, as `WyrmsHoard::BuildFacts` accepts it. #485's done-when ("the `edge` image from `main` reports the right version and source") is checked after the merge from the `edge` image's footer and `printenv`, and listed for the maintainer.
- **Kamal.** `config/deploy.yml` is unchanged: a deploy runs from `app/` with `--skip-push --version X.Y.Z`, as `docs/releasing.md` says, and builds nothing. A Kamal build of one's own image is `builder: context` for the maintainer to set; the README says so.

### 11. The guards that compare a branch with its merge base, and the ones that read a path

A branch that renames every file, compared with a base in the old layout, must not be judged as all new, and after the move their path lists mean something else.

- **Layout of a ref.** A helper (`WyrmsHoard::RepositoryLayout`, Standard library only, a development file left out of the image like `push_scope.rb`) reports whether a commit holds the app in `app/` (it has `app/Gemfile`) or at the root, and returns the prefix. Every merge-base reader uses it, so the comparison is by app-relative path. Git prints `ls-tree` paths relative to the working folder and reads `show ref:path` from the tree's root, so every reader runs `ls-tree` with `--full-tree`, or from the repository root, never from `app/` with a bare path.
- **Comment ratchet** (`script/yard/comment_ratchet.rb`): lists the base's judged files with `git ls-tree --full-tree` and the layout's prefix stripped (inside `app/`, a plain `ls-tree` would list the old `app/` folder), exports them with the prefix, and judges the head from `app/`. This pull request adds and changes judged code of its own (`worktree_setup.rb`, `dev_port.rb`, `push_scope.rb`, `repository_layout.rb` and a `spec/support/` helper), which needs summaries like any branch's; what the move alone changes is judged equal.
- **Migration guard** (`script/upgrade/guard.rb`, `Upgrade::Release`): reads the previous release's migrations from `db/migrate` or `app/db/migrate`, whichever its tag holds, and compares them with the working tree's. `Release::MIGRATION_DIRECTORIES` stay app-relative; the prefix is the tag's. A migration renamed by the move is not "deleted or renamed since the tag": the guard compares contents by app-relative path. The harness reads the same directories (`harness.rb`'s previous-release migration versions and its prices check, which turns silently false when the directory isn't found), so it goes through the same `Release` methods.
- **Push gate** (`WyrmsHoard::PushScope`, `.claude/hooks/pre_push_ci.rb`): `CODE_DIRS`, `EXCLUDED_DIRS` and `EXCLUDED_FILES` are repository-relative with `app/` in front; documentation is `docs/` or `app/docs/` or a Markdown file outside the code directories, except `app/docs/export-format/`, `app/.claude/hooks/` and the two settings files. A branch that changed no path in the app's trigger list (decision 7) runs no `bin/ci` and says so; a documentation-only branch runs `bin/ci checks`; anything else, or anything it can't tell, runs the full `bin/ci`. The hook picks the folder of `bin/ci` by the **pushed checkout's layout** (`app/bin/ci` when it holds the app in `app/`, `bin/ci` at its root), so a push of an old-layout checkout from a session in `app/` still runs that checkout's gate, and a checkout with neither still exits 0 as spec 035 FR-4 has it. It classifies a branch by the pushed checkout's layout: in the **old** layout every path triggers (the old `ci.yml` has no filter) and the unprefixed exclusions (`docs/export-format/`, `.claude/hooks/`, the two settings files) apply as today; in the new layout the trigger list and the `app/`-prefixed exclusions apply. The hook is therefore correct before and after the move, and the push of group (c) runs the full `bin/ci` (decision 4). The order that picks `bin/ci` is: `app/bin/ci` executable, else `bin/ci` executable, else exit 0; a checkout `RepositoryLayout` can't classify takes the same order and never reaches the hook's catch-all, which blocks.
- **Old-name check** (`script/old_name/check.rb`): runs from `app/` as now, and a second pass reads the root's `.github/`, `.githooks/`, `orca.yaml` and `.worktreeinclude`, which it read before the move. A stale exclusion still fails.
- **YARD links** (`script/yard/links.rb`): a link that leaves YARD's root (`app/`) and resolves to an existing repository file becomes a link to that file on GitHub's `main`; a link to nothing is still a warning and fails the build. Every GitHub address the rewriter builds, for a link that leaves the root and for the many that stay inside it (`docs/specs/…`, `.claude/rules/…`), is built from the **repository-relative** path, with `app/` in front when the file is under the root, so the addresses on the generated pages don't 404 once `main` has the new layout. The ten links that now leave (`docs/adr/0016` to `0019`, `docs/architecture/prices.md`, `tenancy-and-accounts.md`, to the root `north-star.md` and `roadmap.md`) are rewritten to the correct relative path (`../../../docs/north-star.md`), so they work on GitHub as well. This edits those ADRs' link targets only; it is the exception #480's brief allows for what a check reads.
- **Guard specs that read a root file** (`project_config_spec`, `advisory_response_spec`, `image_publishing_spec`, `serial_workflow_spec`, `script/upgrade/files_spec`, `githooks/post_checkout_spec`, the session-start spec's sandbox, `git_sandbox`, `worktree_setup_spec`) read it through one support helper (`RepositoryRoot.dir`, the repository root as a directory; `RepositoryRoot.path(*parts)`, a file under it that must exist) and fail with the path they looked for when it isn't there. Named here because they too read a path that moves: `spec/config/ci_definition_spec.rb`'s sandbox repository (it has `bin/ci` at its root), `spec/lib/wyrms_hoard/push_scope_spec.rb`, `dev_port_spec.rb`, the `bin/image-smoke` lines `image_publishing_spec.rb` asserts, `serial_workflow_spec.rb`'s artifact path (computed against `Rails.root`) and `project_config_spec.rb`'s ignore check (which `.gitignore` covers `.claude/worktrees/`). `script/scanner/asset_growth.rb`, a development script outside `bin/ci`, mixes `git show main:<path>` with a working-folder `ls-tree` and gets the same `--full-tree` fix.
- **`bin/ci`** runs from `app/` and needs no change in `config/ci.rb`. Its steps that need Git run Git from `app/` and use `--full-tree` or `--relative` where a path crosses the boundary.

### 12. The upgrade proof across two layouts

`bin/upgrade-smoke` pulls the previous release's image (old layout inside the repository, but an image's `/rails` has no `app/`), seeds it with the seeds in `script/upgrade/seeds/` and starts the build on the same volume; none of that depends on the repository's layout. What does is `Upgrade::Release` (decision 11) and the harness's reading of `db/migrate` and `db/prices_migrate` for "the working tree's versions": its root is `app/`, where `bin/upgrade-smoke` lives, so those paths stay right. The proof stays valid when the previous release is in the old layout (every release until the first one made after this move) and when it isn't. `docs/releasing.md` and the area doc say that `bin/upgrade-smoke` runs from `app/`.

### 13. The ADR folders and their indexes (ADR 0034 decision 6)

`docs/adr/README.md` moves to `app/docs/adr/README.md` unchanged by the move commit. A later commit edits it to name itself the app's index, point to the root index, and state that **one counter serves both folders**; a new root `docs/adr/README.md` lists ADR 0034 under "Repository", points to the app's index, and states the same counter and the test for the folder. The next free number is 0035. No ADR is written by this spec: the decisions here follow from ADR 0034.

### 14. What this pull request fixes in documents, and what it leaves for #482

Fixed here: what a check reads (the YARD links, decision 11; `docs/export-format/`'s paths if it names any root file; the guard specs), `app/CLAUDE.md`'s commands and paths that an agent acts on (`bin/ci` from `app/`, the workflow and hook paths, where a session starts), `app/docs/releasing.md`'s workflow names, and the area doc [release and deploy](../../architecture/release-and-deploy.md), which describes the workflows, the image build, the hooks and `bin/ci` and is updated in this pull request with each statement's source. Left for #482 and listed in the pull request: every other path in specs, ADRs, other area docs and `.claude/memory/`, and the root `docs/north-star.md` and `docs/roadmap.md` links into folders that moved.

### 15. A third exception to "one side per pull request" (maintainer's ruling, 2026-12-17)

`docs/repository-layout.md`, section "Work and releases", gets the exception "or a pull request whose change needs both a root file and a side", with its reason: a Ruby upgrade changes the root `.ruby-version`, the app's `Dockerfile` `RUBY_VERSION` and the app's `Gemfile.lock` together, and splitting it would leave `main` out of step between two merges. It is one `docs:` commit of its own, dated as a ruling of 2026-12-17, needing no review round beyond the implementation review's reading. ADR 0034 doesn't state the rule, so it is unchanged. The layout document's CI paragraph and its "Left for #480" section are updated in the same pull request to say what decisions 6, 7, 10 and 11 chose.

### 16. An existing checkout, and the worktrees open at the time

The procedure is in `app/docs/` where a checkout's owner finds it (the README's section "Moving an existing checkout", and the layout document keeps its list). In order, from the main checkout's root:

1. Finish or remove every linked worktree; a worktree on a pre-move branch keeps working with the old layout and one made after the merge starts clean.
2. `git pull` (or merge `main`): Git removes the tracked files and moves them into `app/`; ignored files stay behind at the root.
3. After the pull, `app/storage/`, `app/log/` and `app/tmp/` exist (they hold tracked `.keep` files), so move **the contents**, not the folders: `config/master.key` to `app/config/`, `tmp/local_secret.txt` (and any other file in `tmp/` worth keeping; the rest is cache) to `app/tmp/`, the files of `storage/` (the development databases) to `app/storage/`, `vendor/ocr/` to `app/vendor/` (or run `bin/fetch-ocr-engine` in `app/`), `log/*` to `app/log/`, `.claude/settings.local.json` to `app/.claude/`, any `.env*` to `app/`; then remove whatever `git status --ignored` still lists at the root (`config/`, `vendor/`, `tmp/`, `log/`, `storage/`, `.claude/`, `doc/`, `.yardoc/`, `.bundle/`, `coverage/`, `public/`, `.superpowers/`, and files like `spec/examples.txt`, which the repository's ignore rules don't name). The transitional root `.gitignore` hides the leftovers until then and doesn't hide a mistake after.
4. `cd app && bin/setup --skip-server` (it re-copies nothing for the main checkout).
5. `git config blame.ignoreRevsFile .git-blame-ignore-revs`.
6. Point Orca and the editor at `app/` (#485).

A fresh clone needs only `cd app && bin/setup`. The README section is written for the main checkout; a checkout whose branch is still in the old layout needs none of it. A linked worktree created after the merge gets its files from the main checkout's `app/`, as `.worktreeinclude` lists them, so the main checkout has to have been moved first.

### 17. The order of commits, and the guards that are red, or silently inert, between

The pull request is one branch, each plan task one commit; the plan names, per task, the guard that is red before and green after, and the manual checks. The groups:

- **(a)** documents and the ruling (decision 15), the spec, the plan and their reviews.
- **(c)** the code that must work in **both** layouts before the move lands, so the next session can commit, push and use the right Ruby: `WyrmsHoard::RepositoryLayout` (with its `.dockerignore` line and its place in `bin/image-smoke`'s absent-paths list, which `image_publishing_spec` reads), `pre_push_ci.rb` and `PushScope` choosing `bin/ci` and classifying paths by layout, `session-start.sh`'s parent lookup for `.ruby-version` (both branches), and the `--relative` edit in `.claude/settings.json` (a prompt for the maintainer); each with its spec, and `ci_definition_spec`'s sandbox adjusted so (c) leaves `bin/ci` green in the old layout. These and (a) are pushed and the draft pull request opened before the move. The guard that `APP_TRIGGERS` equals `app.yml`'s `paths` arrives with (e), not (c).
- **(b)** Gate C; the move commit; the root `.gitignore` commit (written before the move commit, decision 1). Then the hand-over (decision 4).
- **(d)** `RepositoryRoot` and the guard specs' readers, with the workflow rename and edits they read (**(e) is in the same tasks as the spec readers of the workflow files**: a spec that reads `app.yml` can't pass before the rename).
- **(e)** the workflows, Dependabot, `bin/image-smoke`'s new assertions.
- **(f)** `orca.yaml`, `.worktreeinclude`, `.githooks/post-checkout`, `WorktreeSetup`, `DevPort`, the comment ratchet, `Release` and the migration guard and the harness, the old-name check, YARD's links and the ten links.
- **(g)** `app/LICENSE` and the guard specs of decisions 6 and 10.
- **(h)** the ADR split, `.git-blame-ignore-revs`.
- **(i)** the documents of decision 14.
- **(j)** the restored permission rules, last.

**What is red after (b).** Loudly, wherever a spec reads a file by its old path: `project_config_spec`, `advisory_response_spec`, `image_publishing_spec`, `serial_workflow_spec`, `script/upgrade/files_spec`, `githooks/post_checkout_spec`, `ci_definition_spec`'s sandbox, `push_scope_spec` and `dev_port_spec` where they read real files; and in `bin/ci checks`, `bin/yard doc` (the ten links) and the comment ratchet (its base is in the old layout). **Silently inert, which is worse and is why each gets a failing spec in a sandbox with the real layout before its fix:** the migration guard ("0 migrations are unchanged"), the old-name check (it stops reading `.github/`, `.githooks/`, `orca.yaml` and `.worktreeinclude`), `bin/setup` (it copies nothing and prints port 3000 in a worktree), and `.githooks/post-checkout` (its `[ -x bin/setup ] || exit 0` at the worktree root). `session-start.sh` is the same case, which is why its fix is in (c). The first commit after which `bin/ci` is green is the last of (f); the image jobs need (e) and (g). The comment ratchet and the YARD build need no guard of their own on `.git-blame-ignore-revs`: AC-1.3 is a one-time check of the finished branch.

### 18. The SDD plugin's gates after the move (a finding, and where sessions start)

The spec-driven plugin's hooks look for `docs/specs/` under the folder the tool call runs in (read from `scripts/lib/detect-active-spec.sh`, `evidence.sh`, `merge-gate.sh` and `scripts/hooks/*.sh`; read only, run by no one). After the move the specs are in `app/docs/specs/`, so:

- **A merge from the repository root (this pull request's):** the coordinator's checkout is in the old layout until the merge, so `detect_sdd_project` passes, but `spec_dir_for_source` lists `docs/specs/` in the **head's** tree root, finds nothing (the specs are under `app/`), and `_gate_head` returns 0: **the merge gate is vacuous**, a `gh pr merge <branch> --merge` or `git merge` is let through without reading any `evidence.md`. In a checkout already in the new layout, run from the root, `detect_sdd_project` itself fails (no `docs/specs/`) and every SDD hook exits 0: the plan gate (`pre-write-plan-gate.sh`), the state gate and the stop and start reminders do nothing there either.
- **A session or a merge in `app/`:** the project is detected, the spec of a branch is found (`git ls-tree` prints paths relative to the folder it runs in) as `docs/specs/095-…`, and then `git show <branch>:docs/specs/095-…/evidence.md` reads a path relative to the **tree's root**, where it doesn't exist, so the gate **denies every merge with "no evidence.md"**, whatever the evidence says (and its check that later commits touch only the spec folder compares root-relative paths, `app/docs/specs/…`, with `docs/specs/…`, so it would fail too). The plan gate and the other write gates do work in `app/` (their patterns are `*/docs/specs/*/plan.md`).
- **So:** SDD sessions start in `app/` to keep the plan and state gates; this pull request's merge is run by the coordinator **from the repository root** (it is then not checked, so the evidence is owed by this spec and recorded, not enforced by the gate), and **the gate can't work after the move**: that is a plugin matter for the maintainer, who is told in the pull request. No copy of the spec folder is kept at `docs/specs/` to satisfy it, and the plugin is not edited.
- The implementation review writes `evidence.md` (**Status:** PASS, **SHA:** the reviewed commit) in this spec's folder, committed on the branch before `worker_done`, beside `verification.md`'s `## Implementation review`. The gate's own rule that later commits touch only the spec folder, `docs/lessons/` and `.claude/memory/` doesn't hold for this branch's distilled documents; that is the same plugin matter.

## Users and Context

**Primary users:** the maintainer, and the agents that work in this repository (a coordinator, workers, a session in `app/`).
**Secondary users:** a self-hoster who builds the image or reads `README.md`; a contributor with an existing checkout.
**Usage context:** one pull request, reviewed once, whose move commit freezes `main` for other merges until it lands.
**User mental model:** "the app is in a folder now, and every command I knew runs from it."

## User Stories

### Story 1: History and blame survive the move

**As a** maintainer **I want** every moved file's history and blame to stay intact **so that** the move costs nothing in the record.

- [ ] **AC-1.1** Given the move commit When `git diff --name-status -M100% <move>^ <move>` runs Then every line is `R100` and no line is `A`, `D` or `M`.
- [ ] **AC-1.2** Given the merged branch When `git log --follow --oneline app/app/models/lot.rb` runs Then it lists commits from before the move commit.
- [ ] **AC-1.3** Given `.git-blame-ignore-revs` When it is read Then it names the move commit's full SHA, and `git blame --ignore-revs-file .git-blame-ignore-revs app/app/models/lot.rb` names an author from before the move for a line the move didn't change.
- [ ] **AC-1.4** Given the move commit's tree When its root is listed Then it holds exactly the paths decision 2 says stay (plus `app/`), and `docs/adr/` holds only ADR 0034.

### Story 2: CI and releases keep working

**As a** maintainer **I want** the renamed workflows to behave as the old ones did **so that** merging, releasing and the nightly jobs don't change.

- [ ] **AC-2.1** Given this pull request When its checks finish Then `app.yml` ran, its `checks`, `RSpec (1/4)` to `(4/4)`, `ci`, `Image (linux/amd64)` and `Image (linux/arm64)` jobs passed, and the image job's smoke, backup smoke and upgrade smoke steps passed on both platforms.
- [ ] **AC-2.2** Given `app.yml` When parsed Then every step that runs Ruby, a `bin/` or a `script/` file sets `working-directory: app` itself (no workflow-level default), both image builds use `context: app`, the failure artifact's path is `app/tmp/capybara`, and each `ruby/setup-ruby` step passes `working-directory: app` and a `ruby-version` read from the root `.ruby-version`.
- [ ] **AC-2.3** Given `app.yml`'s `push` trigger When parsed Then it has `branches: [main]`, the two release tag patterns of today, and `paths` equal to the list in `WyrmsHoard::PushScope`; `pull_request` has the same `paths`.
- [ ] **AC-2.4** Given a push of a tag `vX.Y.Z` that changes no file under any filtered path When GitHub evaluates `app.yml` Then the workflow runs. Shown before the merge by the documentation's sentence (cited in the plan), the shape spec of AC-2.3 and, if the maintainer approves it, a probe workflow run by a throwaway non-release tag; **observed** after the merge on the first release tag (the maintainer's list, decision 7).
- [ ] **AC-2.5** Given a pull request that changes only `docs/repository-layout.md` When it is opened Then `app.yml` doesn't run and nothing waits on it, because `main` has no required status check. Observed after the merge (the maintainer's list), not by this pull request's tests.
- [ ] **AC-2.6** Given `serial.yml`, `advisory-audit.yml` and `ghcr-cleanup.yml` When parsed Then each works in `app/`, runs `bin/ci rspec serial`, `bin/bundler-audit` and `bin/ghcr-cleanup`, `bin/importmap audit` there, and has no `paths` filter.
- [ ] **AC-2.7** Given `.github/dependabot.yml` When parsed Then Bundler is at `/app` labelled `app` with its security group, and GitHub Actions is at `/` labelled `repo`.

### Story 3: Working in `app/`

**As a** developer or agent **I want** setup, the hooks and the gate to work from `app/` **so that** I develop as before.

- [ ] **AC-3.1** Given a clean checkout of the branch When `cd app && bin/ci` runs Then every step passes.
- [ ] **AC-3.2** Given a new linked worktree When Git's post-checkout hook runs Then it runs `app/bin/setup --skip-server` from `app/` through `with_mise`, and `.worktreeinclude`'s `app/config/master.key` and `app/tmp/local_secret.txt` are copied from the main checkout into the worktree's `app/`.
- [ ] **AC-3.3** Given a linked worktree under `app/` When `bin/setup` prints its dev URL Then the port is the one `WyrmsHoard::DevPort.for_worktree` gives the worktree root's real path, and 3000 in the main checkout.
- [ ] **AC-3.4** Given a session started in `app/` When it starts Then `session-start.sh` finds `../.ruby-version`, and puts that Ruby first in the session's `PATH`; given none above the project folder it exits 0 and changes nothing.
- [ ] **AC-3.5** Given a staged Ruby file in a checkout of either layout When the pre-commit hook's command runs from the project folder (`app/` or the root) Then `bin/rubocop` receives the file by a path relative to that folder, and a file with an offence blocks the commit (a sandbox spec of the command's file-listing part).
- [ ] **AC-3.6** Given a `git push` of a checkout holding the app in `app/` and one holding it at the root When the pre-push hook runs Then it runs that checkout's own `bin/ci` (`bin/ci checks` for a documentation-only branch, nothing for a branch that changed no filtered path) in the folder that holds it, whichever folder the session is in, and a checkout with no `bin/ci` exits 0 as spec 035 FR-4 has it; a missing hook script blocks the push.
- [ ] **AC-3.7** Given `app/.claude/settings.json` When parsed Then `permissions.ask` holds `Edit(./Dockerfile)` and `Edit(//**/.github/workflows/**)` besides `Edit(./config/deploy*.yml)`. That the second rule matches is the maintainer's check in a bypass-permissions session in `app/` (decision 5).
- [ ] **AC-3.8** Given decision 5 and decision 18 When read Then they say what a session at the root loads, what a cloud session gets, and where SDD sessions start, and the pull request's body repeats it for the maintainer (checked by reading, recorded in `verification.md`).
- [ ] **AC-3.9** Given the hooks and `PushScope` committed before the move (group (c)) When the move commit is applied to a copy of the branch Then the same hook commands, run from `app/`, pick the files and the `bin/ci` of the new layout without another edit.

### Story 4: The guards still judge the right thing

**As a** maintainer **I want** the guards that compare with a merge base or read a path to survive the move **so that** a rename of every file is not a fresh codebase.

- [ ] **AC-4.1** Given a repository whose base commit holds the app at the root and whose head holds it in `app/` with the same files When the comment ratchet runs from `app/` Then it reports no uncommented public code, and it does when the head adds one public method with no comment.
- [ ] **AC-4.2** Given a previous release tagged in the old layout and a head in the new When `script/upgrade/guard.rb` runs from `app/` Then it counts the tag's migrations (not zero), passes when every one is unchanged and fails, naming the app-relative path, for one edited and for one deleted; given a tag in the new layout it behaves the same, and the harness's previous-release migration versions and prices check read the same files.
- [ ] **AC-4.3** Given changed paths under `app/docs/` and `docs/` only When `PushScope.documentation_only?` runs Then it is true; given `app/docs/export-format/x.md`, `app/.claude/hooks/x.rb`, `app/.claude/settings.json` or any path under `app/app/` it is false; given only `docs/repository-layout.md` the decision is "run nothing", and given `.github/workflows/app.yml` it is the full `bin/ci`; given a checkout in the old layout, `lib/x.rb` triggers the full run, `docs/export-format/x.md` is not documentation, and `docs/adr/0001-x.md` is.
- [ ] **AC-4.4** Given the old name in `.github/workflows/app.yml`, `.githooks/post-checkout`, `orca.yaml` or `.worktreeinclude` When `ruby script/old_name/check.rb` runs from `app/` Then it fails and names the file; given none it passes.
- [ ] **AC-4.5** Given an area doc or ADR with a relative link to the root's `north-star.md` When `bin/yard doc` runs from `app/` Then it builds without a warning and the link in the page is the document on GitHub's `main`; given a link to a path that exists nowhere it warns and fails.
- [ ] **AC-4.6** Given the support helper for the repository root When a guard spec reads a file that is not at the root Then it fails with the path it looked for.
- [ ] **AC-4.7** Given `WyrmsHoard::RepositoryLayout` When asked about a commit holding `app/Gemfile`, one holding `Gemfile` at its root and one with neither Then it answers `app/`, the root and a named error.
- [ ] **AC-4.8** Given `PushScope`'s trigger list When matched against `app/app/models/lot.rb`, `app/.claude/settings.json`, `app/.gitignore`, `.githooks/post-checkout` and `docs/repository-layout.md` Then the first four match and the last doesn't, and the list equals `app.yml`'s `paths` for `pull_request` and `push`.

### Story 5: The image is complete and says what it is

**As a** self-hoster **I want** the image built from `app/` to carry the licence and its build facts **so that** what I run says what it is.

- [ ] **AC-5.1** Given the `app/LICENSE` file When compared with the root `LICENSE` Then they are byte-identical (a guard spec), and `bin/image-smoke` fails an image whose `/rails/LICENSE` is missing or isn't the AGPL-3.0 text.
- [ ] **AC-5.2** Given the `Dockerfile`'s `ARG RUBY_VERSION` When compared with the root `.ruby-version` Then they name the same version (a guard spec).
- [ ] **AC-5.3** Given an image with `WYRMS_HOARD_SOURCE_URL` When `bin/image-smoke` runs Then it fails unless the address is an `https` address, and, with `CI` set, unless it ends in `/tree/<the image's own 40-character revision>`; the footer's licence line shows the version and short SHA as before.
- [ ] **AC-5.4** Given the `edge` image from `main` after the merge When `printenv` and the sign-in page are read Then the version is `edge`, the revision is `main`'s head SHA, and the source address is `https://github.com/plainprogrammer/wyrmshoard/tree/<that SHA>` (the maintainer's check, listed in the pull request).

### Story 6: A checkout that exists can be moved

**As a** maintainer with a main checkout and open worktrees **I want** a procedure **so that** I end with a working checkout and no lost secret.

- [ ] **AC-6.1** Given decision 16's steps run on a clone of the pre-move `main` that has run `bin/setup` (so it holds `config/master.key` or a stand-in, `tmp/local_secret.txt`, `storage/` databases, `vendor/ocr/`, `log/`, `doc/`, `.yardoc/` and `.claude/settings.local.json` at its root) and then pulled this branch When the steps are followed Then `cd app && bin/setup --skip-server` succeeds and `git status` shows nothing at the root or in `app/`.
- [ ] **AC-6.2** Given that clone After the pull and before step 3 When `git status` runs at the root Then it shows no untracked file (the transitional `.gitignore`), and `git status --ignored` lists the leftovers so the owner sees them.
- [ ] **AC-6.3** Given the README When read Then its "Moving an existing checkout" section is the procedure in decision 16, in that order.

### Story 7: The merge, and the sessions after it

**As a** coordinator **I want** to know how this pull request is merged and where sessions start **so that** no gate is believed to work that doesn't.

- [ ] **AC-7.1** Given decision 18 When the plugin's scripts it cites are read Then each statement about the root and `app/` matches them (recorded in `verification.md`).
- [ ] **AC-7.2** Given the finished branch When the implementation review ends Then `evidence.md` in this spec's folder holds `**Status:** PASS` and a `**SHA:**` that is an ancestor of the head, committed before `worker_done`.

## Functional Requirements

### FR-1: The move

**Must:** be one commit of renames (decision 1); leave the paths of decision 2 at the root; leave no file with changed content; record its SHA in `.git-blame-ignore-revs`.
**Must not:** edit a file in the move commit, add a root file there, or rewrite history afterwards.

### FR-2: Paths in code and configuration

**Must:** give each reader in decisions 5 to 12 the path it needs, as stated; name the guard that proves each change; fail, not skip, a check that can't find what it reads.
**Must not:** hard-code `app/` where a helper that finds the layout of a ref or the repository root exists; read a file the repository doesn't hold with a rescue that returns an empty list.

### FR-3: Documents

**Must:** update the release and deploy area doc, `app/CLAUDE.md`'s commands and the layout document as decisions 14 and 15 say, each statement sourced.
**Must not:** edit a shipped spec, renumber an ADR, or restate the layout in `CLAUDE.md` (it points to `docs/repository-layout.md`).

## Design and Contracts

### Data Model

None. No table, column or export format changes; `ExportFormat` is unchanged.

### Interface Contracts

- **`WyrmsHoard::WorktreeSetup.new(root:)`**: `root` is the app's root; `repository_root` is derived from Git and is nil outside Git. `included_paths`, `copy_included_files` and the missing-file warnings are relative to `repository_root`; a non-Git directory still returns `NOT_GIT`.
- **`WyrmsHoard::DevPort.resolve(root:)`**: `root` is the app root; the repository root is found by walking up to the folder holding `.git`.
- **`WyrmsHoard::PushScope`**: gains `APP_TRIGGERS` (the list of decision 7, matched with `FNM_PATHNAME | FNM_DOTMATCH`) and `triggers_app?(paths)`; `decide` returns `[[], reason]` for the full run, `[["checks"], reason]` for documentation-only, and `[nil, reason]` for no run, which the hook treats as exit 0; it classifies the paths of a branch in either layout.
- **`Upgrade::Release`**: `migration_files(ref, directory)` and `show(ref, path)` take app-relative paths, ask `RepositoryLayout` for the ref's prefix and read with `--full-tree`, returning app-relative names.
- **`YardRatchet::Git`**: `base_files` and `export` do the same for the merge base.
- **A spec support helper `RepositoryRoot`** (`spec/support/`): `RepositoryRoot.dir` returns the repository root as a directory (it need not hold any given file); `RepositoryRoot.path(*parts)` returns the absolute path of a file under it and raises with the path when it is missing.
- **`WyrmsHoard::RepositoryLayout`** (`lib/wyrms_hoard/`, Standard library only): `.of(repo, ref)` returns the folder prefix, `"app/"` or `""`, that `ref` holds the app in, and raises when it holds neither; `.of_checkout(dir)` does the same for a working tree. `Upgrade::Release`, `YardRatchet::Git` and `PushScope` use it.

## Non-Functional Requirements

### Performance

- A pull request that changes no filtered path runs no app CI. A pull request that does runs the same jobs as today; the added steps (reading `.ruby-version`) take seconds.

### Security

- `.kamal/secrets` and `config/credentials*.enc` are moved, never read; every `git grep` in this work ends with `':!.kamal/secrets'` before the move and `':!app/.kamal/secrets'` after it.
- The workflows keep their pinned actions and their `permissions:`; the path filter doesn't widen a token. No secret path is written into a committed file; the root `.gitignore` ignores `config/*.key` at the old root.
- A session at the root loses the deny rules on secrets (decision 5); the maintainer's pointing Orca at `app/` closes this, and #481's `AGENTS.md` says so.

### Reliability

- A failing check between commits is expected and named (decision 17); the last commit of group (f) restores a green `bin/ci`. The pull request's final head runs the whole of CI.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| A hook script is missing after the move | The pre-push hook blocks and says so; the pre-commit hook does nothing (decision 4); no hook is edited around |
| `ruby/setup-ruby` can't read the Ruby version step's output | The job fails at setup, not on a default Ruby |
| The previous release's tag holds the old layout | The migration guard and the upgrade proof read it with no prefix |
| The base of a comment ratchet run is in the old layout | The ratchet strips nothing and reads the base from the root; a head in `app/` is read from `app/` |
| A guard spec reads a root file that was deleted | It fails naming the path, never passes on an empty list |
| `Edit(//**/.github/workflows/**)` (before PATCH 0.3.3, `Edit(../.github/workflows/**)`) isn't matched by Claude Code | No prompt appears on a workflow edit; the rule is replaced and the spec's decision 5 is amended |
| `CLAUDE_PROJECT_DIR` is the repository root in a session in `app/` | The hook commands take `app/` in front of their paths in one more edit |
| An existing checkout isn't moved before a worktree is created | The new worktree's setup warns that `app/config/master.key` is missing in the main checkout |
| The path filter skips a root-only pull request | Nothing runs, nothing waits (decision 7) |

## Supersedes

- Spec 035 decision 3 (the pre-push hook's documentation-only rule): its paths become repository-relative and the hook gains a "no filtered path" outcome (decision 11).
- Spec 003 FR-2 and FR-3 (worktree setup): `.worktreeinclude` and `.githooks/post-checkout` are read at the repository root, the setup runs in `app/` (decision 9).
- Spec 056 decision 1 and spec 031 decision 2: the merge base is read in either layout (decision 11).
- Spec 001 (CI) and spec 012 (image publishing) where they name `ci.yml` or the image's build context: `app.yml`, `context: app`.
- Spec 035 FR-4 in part (the hook exits 0 for a checkout without `bin/ci`: it now looks for it where the checkout's layout puts it); spec 054 FR-3 and decision 6 (the link rule: a link that leaves YARD's root and exists in the repository becomes a GitHub link); spec 092 decision 11 (what the old-name check reads: also the root's `.github/`, `.githooks/`, `orca.yaml` and `.worktreeinclude`); spec 003 FR-5 (the dev port: the worktree's `.git` is looked for at the repository root).

## Documents that change

[`release-and-deploy.md`](../../architecture/release-and-deploy.md) (workflows, image build, hooks, `bin/ci`, upgrade proof), `app/CLAUDE.md` (commands, paths), `app/docs/releasing.md` (workflow names), `docs/repository-layout.md` (the exception, the CI paragraph, "Left for #480"), the two ADR indexes, the README's section for an existing checkout, `docs/specs/README.md` (this spec's row and the supersession rows).

## Open Questions

- [NEEDS CLARIFICATION: Gate A asks the coordinator to confirm the choices that go beyond what #480's brief states: the filter's extra root paths (decision 7), the transitional root `.gitignore` (decision 3), `app/LICENSE` as a copy (decision 10), the hook work done before the move (decision 4) and the hand-over to a session in `app/`.]
- [NEEDS CLARIFICATION: Is a probe on a throwaway tag (not a release tag) approved, to show AC-2.4 beyond the documentation's sentence? Asked at Gate B.]
- [NEEDS CLARIFICATION: Who starts the session in `app/` of this worktree after the move commit (decision 4)? Asked at Gate C.]
- [NEEDS CLARIFICATION: Does Orca, once pointed at `app/` (#485), still read `orca.yaml` and `.worktreeinclude` from the repository root, and does `ORCA_ROOT_PATH` then differ from git's main checkout (`WorktreeSetup#orca_root_notice` would print on every setup)? The maintainer's to confirm; the spec assumes the root.]

## Out of Scope (Future Considerations)

- An always-run summary job, and required status checks.
- `site/`'s workflow and Dependabot entry (#483), the `deploy/` guard (#481).
- Building the image with Kamal from `app/` (decision 10).
- Moving the app's memory in `~/.claude/projects/…`: a session in `app/` has its own project key, a cosmetic cost listed for the maintainer.

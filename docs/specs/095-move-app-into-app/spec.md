# Feature 095: The Rails App Moves into `app/`, and Every Path Follows

**Type:** architectural
**Status:** Draft
**Version:** 0.1.0
**Created:** 2026-12-17
**Last Updated:** 2026-12-17
**Branch:** `095-move-app-into-app`
**Issue:** [#480](https://github.com/plainprogrammer/wyrmshoard/issues/480), under the tracking issue [#485](https://github.com/plainprogrammer/wyrmshoard/issues/485)

---

## Changelog

| Version | Date | Change |
|---------|------|--------|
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

The move commit contains renames only: no content edit, no mode change, no new file, no deleted file, so Git records every file at 100% similarity. Its SHA goes into a new root `.git-blame-ignore-revs` in a later commit, because the SHA exists only after the move is committed. A rename of a directory called `app/` into `app/app/` can't be one `git mv` (a directory into itself), so the move commit does it in two steps inside one commit: `git mv app app.moving`, `mkdir app`, `git mv app.moving app/app`, then every other moving path into `app/`. The intermediate name never exists in a commit. The exact list of paths is in decision 2; the commit is made after the coordinator's Gate C, with `git status` clean, and `main` is frozen for other merges from that point until this pull request merges.

### 2. What moves, and what stays at the root (maintainer's rulings, 2026-12-17; ADR 0034 decisions 3 and 6)

**Stays at the root:** `.ruby-version`, `.github/`, `.githooks/`, `orca.yaml`, `.worktreeinclude`, `LICENSE`, `docs/north-star.md`, `docs/roadmap.md`, `docs/repository-layout.md` and `docs/adr/0034-the-repository-is-a-monorepo-in-place.md`.

**Moves into `app/`:** every other tracked path, among them `CLAUDE.md`, `README.md`, `.claude/`, `Dockerfile`, `compose.yaml`, `.kamal/`, `.gitignore`, `.dockerignore`, `.rubocop.yml`, `.rspec`, `.yardopts`, `.gitattributes`, `Gemfile`, `Gemfile.lock`, `Rakefile`, `config.ru`, `app/`, `bin/`, `config/`, `db/`, `lib/`, `log/.keep`, `public/`, `script/`, `spec/`, `spikes/` (it loads the app, so it moves with it), `storage/.keep`, `tmp/.keep`, `vendor/`, and the rest of `docs/` (`specs/`, `architecture/`, `design-system/`, `export-format/`, `lessons/`, `superpowers/`, `screenshots/`, `git-convention.md`, `releasing.md`, `backup-restore.md`), with `docs/adr/` split: ADRs 0001 to 0033 and `docs/adr/README.md` move to `app/docs/adr/`, ADR 0034 stays.

`.kamal/secrets` and `config/credentials*.enc` are tracked and move like any file; a rename is not a read, and no one reads them to move them.

### 3. What the root holds between this pull request and #481's

After this pull request the root holds: `.ruby-version`, `LICENSE`, `.git-blame-ignore-revs`, `.github/`, `.githooks/`, `orca.yaml`, `.worktreeinclude`, `docs/` (the three documents, `adr/0034…` and a root `docs/adr/README.md` index, decision 13), and **a transitional root `.gitignore`**. Without it, an existing checkout shows its leftover ignored files at the old root (`config/master.key`, `storage/`, `tmp/`, `log/`, `vendor/ocr/`, `.env*`, `.claude/settings.local.json`, `.claude/worktrees/`) as untracked, one `git add -A` away from committing a secret at the wrong path; the app's own `.gitignore` anchors its patterns to `app/` and no longer covers them. The root `.gitignore` this pull request adds lists only those patterns, anchored (`/config/*.key`, `/.env*`, `/storage/`, `/tmp/`, `/log/`, `/vendor/ocr/`, `/.claude/settings.local.json`, `/.claude/worktrees/`) and says in its header that #481 owns the file and replaces it with the root's own (with `/deploy/`). It is the only root file this spec writes that #481 also touches.

The root has no `README.md`, no `CLAUDE.md` and no `AGENTS.md` until #481 merges: GitHub's repository page shows no README, and **a session started at the root loads no instructions, no permission rules and no hooks**, so it has no deny rule on the secrets either (decision 5). #481 should merge promptly after this one.

### 4. How this branch is committed, linted and pushed across the move

The session that makes the move commit loaded its hooks at start: they call `$CLAUDE_PROJECT_DIR/.claude/hooks/pre_push_ci.rb` and `cd "$CLAUDE_PROJECT_DIR"` to find `bin/rubocop`. After the move commit those paths are gone. The pre-commit hook then does nothing (every step exits 0 when `bin/rubocop` is missing), and the pre-push hook blocks (it fails when its script is missing). So:

1. **Everything that can be pushed before the move is pushed before it:** the spec, the plan, the review records and the layout-document ruling (decision 15), as a documentation-only branch (`bin/ci checks`, with a CI slot), and the draft pull request is opened then. The old `ci.yml` runs on it.
2. **After the move commit** the commits go on in the same session, with the pre-commit hook inert. Each such commit is preceded by the same two checks run by hand from `app/`: `bin/rubocop` on the staged Ruby files and, before the last commit of a batch, `bin/brakeman`. The commit's task in the plan names them, and `verification.md` records that the hook was inert and the manual checks that stood in for it. This is not getting round a hook: the hook's own rule is to do nothing where `bin/rubocop` is absent.
3. **The pre-push hook is not got round.** Its settings and script fixes (decisions 5 and 9) land in the commits right after the move; a push from the old session still blocks. The push of the post-move commits is made by the maintainer or by a session started in `app/` of this worktree, where the fixed hooks load and run `bin/ci` as the gate; the worker asks the coordinator which, with the SHA ready and a CI slot. Nothing pushes by another route.
4. The maintainer's approval prompt on every edit to `.claude/settings.json` is not answered by the worker; the exact edits are told to the coordinator before the first one (decision 5).

### 5. Sessions: where they start, and what `.claude/` does at `app/.claude/`

`.claude/` moves to `app/.claude/`, so a session loads it only when started in `app/`. Orca starts agents at the worktree root, and what Orca can be told about that is for the maintainer ("point Orca and editors at `app/`", #485): `orca.yaml` carries only the setup script, which runs `cd app` (decision 9); it can't change where an agent starts. Until that is done, a session at the root sees no `CLAUDE.md`, no rules, no skills, no hooks and no permission rules. A coordinator's brief for a worker starts it at the root, so the brief says `cd app`; a session started in `app/` sees the app's `CLAUDE.md` and `.claude/` and, once #481 merges, the root's `AGENTS.md` (Claude Code reads instruction files from the working folder up).

**`CLAUDE_PROJECT_DIR`** is the folder the session started in, so for a session in `app/` it is `app/`, and the hook commands that say `$CLAUDE_PROJECT_DIR/.claude/hooks/…` and `cd "$CLAUDE_PROJECT_DIR"; bin/rubocop` need no change. This is an assumption the first session in `app/` confirms (`verification.md` records its value); if it is the repository root, the hooks take `app/` in front of both paths in one more edit.

**Git paths in the hooks.** `git diff --name-only` prints paths relative to the repository root, and the pre-commit hook passes them to `bin/rubocop` run in `app/`. The two `git diff` calls in that command take `--relative`, which prints paths relative to the working folder; `git ls-files --others` already does.

**What a relative permission rule resolves against.** Claude Code's permission documentation says a `Read`/`Edit` pattern of the form `./path` or `path` is relative to the **current directory** of the session, and `/path` is relative to the settings source's primary working directory, not to the repository root and not to the settings file's own folder. With the session in `app/`, `Edit(./Dockerfile)` and `Edit(./config/deploy*.yml)` mean `app/Dockerfile` and `app/config/deploy.yml`, as intended, and the existing deny rules (`Read(./config/master.key)`, `Read(./storage/**)`, …) keep meaning the app's files. The workflows are outside `app/`, so the rule that asks before editing them is written `Edit(../.github/workflows/**)`. Whether Claude Code's matcher accepts a `..` pattern is not stated in its documentation, so the first workflow edit in a session at `app/` after the merge is the test: a prompt means it works, and none means the rule is changed to the absolute form for the maintainer's machine, which can't be committed. The two `ask` rules lifted by pull request #495 (`Edit(./Dockerfile)`, `Edit(./.github/workflows/**)`) go back as `Edit(./Dockerfile)` and `Edit(../.github/workflows/**)` in one of the last commits. The edits to `app/.claude/settings.json` are two: the `--relative` change, and the two rules added after `Edit(./config/deploy*.yml)`.

### 6. The `.ruby-version` readers (the file stays at the root)

| Reader | Change |
|---|---|
| `Dockerfile` | Can't see it (build context `app/`); keeps its own `ARG RUBY_VERSION`. A new guard spec compares that ARG with the root `.ruby-version`, so the by-hand step of the comment becomes a failing test, not a habit |
| `ruby/setup-ruby` in every workflow job | Resolves `.ruby-version` and the bundle from its `working-directory` input, not from `defaults.run`. Each job reads the root file with a step that writes its content to a step output, and passes `ruby-version: ${{ steps.<id>.outputs.ruby }}` with `working-directory: app` (the content `ruby-4.0.10` is a form the action accepts) |
| `.claude/hooks/session-start.sh` | Looks for `.ruby-version` in the project folder, then in each parent up to the repository root, and uses the first found; with none found it still exits quietly (#289) |
| `script/worktree/with_mise` | Unchanged: `mise exec` finds a `.ruby-version` in a parent folder, which the plan proves by running it from `app/` before the commit that depends on it |
| mise itself, in `app/` | As above; `bin/rubocop`, `bin/setup` and the rest keep `#!/usr/bin/env ruby` |

### 7. Workflows, the path filter, release tags and the checks a filter skips

- `ci.yml` is renamed `app.yml` (a rename, then edits); its jobs keep their names, so a check keeps its name in the pull request's list. `serial.yml`, `advisory-audit.yml` and `ghcr-cleanup.yml` keep their names and work in `app/` and have no path filter. Every job that runs Ruby or a bin script sets `working-directory: app` (through each step, and `defaults.run.working-directory` for the shell steps), the image builds with `context: app`, and the artifact path is `app/tmp/capybara`.
- **The filter** is on `pull_request` and on `push`: `app/**`, `.ruby-version`, the workflow's own file, and the root files that the app's guard specs read: `LICENSE`, `orca.yaml`, `.worktreeinclude`, `.githooks/**`, `.github/dependabot.yml`, `.github/workflows/**` and `.git-blame-ignore-revs`. This widens ADR 0034's CI paragraph (which names `app/**`, `.ruby-version` and the workflow file) because a guard spec that reads a root file must run when that file changes, or it fails later on an unrelated pull request; the layout document's CI paragraph is updated in this pull request (decision 15). One list serves the workflow and the pre-push gate (decision 11), and a guard spec compares them.
- **Release tags.** GitHub's workflow documentation states, for `push` and `pull_request`: "Path filters are not evaluated for pushes of tags." The `push` trigger keeps `tags: [vX.Y.Z patterns]` beside `branches: [main]` and `paths`, so a tag push runs every job whatever its diff, and `main` runs only when a filtered path changed. The plan cites the sentence's source (`github/docs`, `data/reusables/actions/workflows/triggering-a-workflow-paths1.md`), adds a guard spec on the shape (tags present on the same `push` as `paths`), and, if the maintainer approves creating and deleting one throwaway tag, runs a probe workflow on a tag (not a release tag) to see it. The first real release tag after the merge is the final proof, listed for the maintainer.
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
- **Build facts.** `WYRMS_HOARD_VERSION`, `WYRMS_HOARD_REVISION` and `WYRMS_HOARD_SOURCE_URL` keep their arguments and values in the workflow: the version comes from the metadata action, the revision is `github.sha`, and the source address is `<server>/<repository>/tree/<sha>`, the whole repository at the commit, which is the complete corresponding source of a build made from `app/`. `bin/image-smoke` adds an assertion that the source address is an `https` address ending in `/tree/<the 40-character revision>`. #485's done-when ("the `edge` image from `main` reports the right version and source") is checked after the merge from the `edge` image's footer and `printenv`, and listed for the maintainer.
- **Kamal.** `config/deploy.yml` is unchanged: a deploy runs from `app/` with `--skip-push --version X.Y.Z`, as `docs/releasing.md` says, and builds nothing. A Kamal build of one's own image is `builder: context` for the maintainer to set; the README says so.

### 11. The guards that compare a branch with its merge base, and the ones that read a path

A branch that renames every file, compared with a base in the old layout, must not be judged as all new, and after the move their path lists mean something else.

- **Layout of a ref.** A helper reports whether a commit holds the app in `app/` (it has `app/Gemfile`) or at the root, and returns the prefix. Every merge-base reader uses it, so the comparison is by app-relative path.
- **Comment ratchet** (`script/yard/comment_ratchet.rb`): lists the base's judged files with `git ls-tree --full-tree` and the layout's prefix stripped (inside `app/`, a plain `ls-tree` would list the old `app/` folder), exports them with the prefix, and judges the head from `app/`. On this pull request the judged objects are equal at head and base, so it passes.
- **Migration guard** (`script/upgrade/guard.rb`, `Upgrade::Release`): reads the previous release's migrations from `db/migrate` or `app/db/migrate`, whichever its tag holds, and compares them with the working tree's. `Release::MIGRATION_DIRECTORIES` stay app-relative; the prefix is the tag's. A migration renamed by the move is not "deleted or renamed since the tag": the guard compares contents by app-relative path.
- **Push gate** (`WyrmsHoard::PushScope`, `.claude/hooks/pre_push_ci.rb`): `CODE_DIRS`, `EXCLUDED_DIRS` and `EXCLUDED_FILES` are repository-relative with `app/` in front; documentation is `docs/` or `app/docs/` or a Markdown file outside the code directories, except `app/docs/export-format/`, `app/.claude/hooks/` and the two settings files. A branch that changed no path in the app's trigger list (decision 7) runs no `bin/ci` and says so; a documentation-only branch runs `bin/ci checks`; anything else, or anything it can't tell, runs the full `bin/ci`, in `app/`. The hook runs `app/bin/ci`.
- **Old-name check** (`script/old_name/check.rb`): runs from `app/` as now, and a second pass reads the root's `.github/`, `.githooks/`, `orca.yaml` and `.worktreeinclude`, which it read before the move. A stale exclusion still fails.
- **YARD links** (`script/yard/links.rb`): a link that leaves YARD's root (`app/`) and resolves to an existing repository file becomes a link to that file on GitHub's `main`, as any other non-page link does; a link to nothing is still a warning and fails the build. The ten links that now leave (`docs/adr/0016` to `0019`, `docs/architecture/prices.md`, `tenancy-and-accounts.md`, to the root `north-star.md` and `roadmap.md`) are rewritten to the correct relative path (`../../../docs/north-star.md`), so they work on GitHub as well. This edits those ADRs' link targets only; it is the exception #480's brief allows for what a check reads.
- **Guard specs that read a root file** (`project_config_spec`, `advisory_response_spec`, `image_publishing_spec`, `serial_workflow_spec`, `script/upgrade/files_spec`, `githooks/post_checkout_spec`, the session-start spec's sandbox, `git_sandbox`, `worktree_setup_spec`) read it through one support helper that returns the repository root (`Rails.root.join("..")`) and fail with a clear message when the file isn't there.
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
3. Move, with `mv`, from the root into `app/`: `config/master.key`, `tmp/local_secret.txt`, `storage/` (the development databases), `vendor/ocr/` (or run `bin/fetch-ocr-engine` in `app/`), `log/`, `.claude/settings.local.json`, any `.env*`; then remove the empty leftovers (`config/`, `vendor/`, `tmp/`, `log/`, `storage/`, `.claude/`). The transitional root `.gitignore` hides the leftovers until then and doesn't hide a mistake after.
4. `cd app && bin/setup --skip-server` (it re-copies nothing for the main checkout).
5. `git config blame.ignoreRevsFile .git-blame-ignore-revs`.
6. Point Orca and the editor at `app/` (#485).

A fresh clone needs only `cd app && bin/setup`. A linked worktree created after the merge gets its files from the main checkout's `app/`, as `.worktreeinclude` lists them, so the main checkout has to have been moved first.

### 17. The order of commits, and the guards that are red between

The pull request is one branch with these groups, each task one commit (the plan names the red guards, the check run before and after, and the manual checks per task): (a) documents and the ruling, pushed before the move; (b) the move commit; (c) the hook and settings fixes, so the session can lint and a session in `app/` can push; (d) the root-file guards' helper and the spec readers; (e) the workflows, Dependabot and image-smoke; (f) the scripts and libraries of decisions 9 and 11; (g) the licence copy and the guard specs of decision 6; (h) the ADR split, the blame-ignore file and the root `.gitignore`; (i) the documents of decision 14; (j) the restored permission rules, last. **Between (b) and (d) the whole suite is red where a spec reads `Rails.root.join(".github/…")`, `orca.yaml`, `.worktreeinclude`, `.githooks/…` or `.claude/hooks/…` through the old path; the migration guard, the comment ratchet, the old-name check, YARD (the ten links) and `bin/setup` are red too.** The first commit after which `bin/ci` is green is the last of (f).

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
- [ ] **AC-2.2** Given `app.yml` When parsed Then every job that runs Ruby, `bin/` or `script/` sets `working-directory: app`, both image builds use `context: app`, the failure artifact's path is `app/tmp/capybara`, and each `ruby/setup-ruby` step passes `working-directory: app` and a `ruby-version` read from the root `.ruby-version`.
- [ ] **AC-2.3** Given `app.yml`'s `push` trigger When parsed Then it has `branches: [main]`, the two release tag patterns of today, and `paths` equal to the list in `WyrmsHoard::PushScope`; `pull_request` has the same `paths`.
- [ ] **AC-2.4** Given a push of a tag `vX.Y.Z` that changes no file under any filtered path When GitHub evaluates `app.yml` Then the workflow runs (GitHub documents that path filters aren't evaluated for tag pushes), shown by the documentation's sentence cited in the plan and, if approved, by a probe on a throwaway tag.
- [ ] **AC-2.5** Given a pull request that changes only `docs/roadmap.md` When it is opened Then `app.yml` doesn't run and nothing waits on it, because `main` has no required status check.
- [ ] **AC-2.6** Given `serial.yml`, `advisory-audit.yml` and `ghcr-cleanup.yml` When parsed Then each works in `app/`, runs `bin/ci rspec serial`, `bin/bundler-audit` and `bin/ghcr-cleanup`, `bin/importmap audit` there, and has no `paths` filter.
- [ ] **AC-2.7** Given `.github/dependabot.yml` When parsed Then Bundler is at `/app` labelled `app` with its security group, and GitHub Actions is at `/` labelled `repo`.

### Story 3: Working in `app/`

**As a** developer or agent **I want** setup, the hooks and the gate to work from `app/` **so that** I develop as before.

- [ ] **AC-3.1** Given a clean checkout of the branch When `cd app && bin/ci` runs Then every step passes.
- [ ] **AC-3.2** Given a new linked worktree When Git's post-checkout hook runs Then it runs `app/bin/setup --skip-server` from `app/` through `with_mise`, and `.worktreeinclude`'s `app/config/master.key` and `app/tmp/local_secret.txt` are copied from the main checkout into the worktree's `app/`.
- [ ] **AC-3.3** Given a linked worktree under `app/` When `bin/setup` prints its dev URL Then the port is the one `WyrmsHoard::DevPort.for_worktree` gives the worktree root's real path, and 3000 in the main checkout.
- [ ] **AC-3.4** Given a session started in `app/` When it starts Then `session-start.sh` finds `../.ruby-version`, and puts that Ruby first in the session's `PATH`; given none above the project folder it exits 0 and changes nothing.
- [ ] **AC-3.5** Given a staged Ruby file in a session in `app/` When `git commit` runs Then the pre-commit hook passes the file to `bin/rubocop` by a path relative to `app/`, and a file with an offence blocks the commit.
- [ ] **AC-3.6** Given a `git push` in a session in `app/` When the pre-push hook runs Then it runs `app/bin/ci` (or `bin/ci checks` for a documentation-only branch, or nothing for a branch that changed no filtered path) in `app/`, and a missing `app/bin/ci` or hook script blocks the push.
- [ ] **AC-3.7** Given `app/.claude/settings.json` When parsed Then `permissions.ask` holds `Edit(./Dockerfile)` and `Edit(../.github/workflows/**)` besides `Edit(./config/deploy*.yml)`.
- [ ] **AC-3.8** Given the root When a session is started there Then `docs/repository-layout.md` and the spec's decision 5 say what it loads (nothing), and no file at the root depends on a session there.

### Story 4: The guards still judge the right thing

**As a** maintainer **I want** the guards that compare with a merge base or read a path to survive the move **so that** a rename of every file is not a fresh codebase.

- [ ] **AC-4.1** Given a repository whose base commit holds the app at the root and whose head holds it in `app/` with the same files When the comment ratchet runs from `app/` Then it reports no uncommented public code, and it does when the head adds one public method with no comment.
- [ ] **AC-4.2** Given a previous release tagged in the old layout and a head in the new When `script/upgrade/guard.rb` runs from `app/` Then it passes when every migration is unchanged and fails, naming the app-relative path, for one edited and for one deleted; given a tag in the new layout it behaves the same.
- [ ] **AC-4.3** Given changed paths under `app/docs/` and `docs/` only When `PushScope.documentation_only?` runs Then it is true; given `app/docs/export-format/x.md`, `app/.claude/hooks/x.rb`, `app/.claude/settings.json` or any path under `app/app/` it is false; given only `docs/repository-layout.md` the decision is "run nothing", and given `.github/workflows/app.yml` it is the full `bin/ci`.
- [ ] **AC-4.4** Given the old name in `.github/workflows/app.yml`, `.githooks/post-checkout`, `orca.yaml` or `.worktreeinclude` When `ruby script/old_name/check.rb` runs from `app/` Then it fails and names the file; given none it passes.
- [ ] **AC-4.5** Given an area doc or ADR with a relative link to the root's `north-star.md` When `bin/yard doc` runs from `app/` Then it builds without a warning and the link in the page is the document on GitHub's `main`; given a link to a path that exists nowhere it warns and fails.
- [ ] **AC-4.6** Given the support helper for the repository root When a guard spec reads a file that is not at the root Then it fails with the path it looked for.

### Story 5: The image is complete and says what it is

**As a** self-hoster **I want** the image built from `app/` to carry the licence and its build facts **so that** what I run says what it is.

- [ ] **AC-5.1** Given the `app/LICENSE` file When compared with the root `LICENSE` Then they are byte-identical (a guard spec), and `bin/image-smoke` fails an image whose `/rails/LICENSE` is missing or isn't the AGPL-3.0 text.
- [ ] **AC-5.2** Given the `Dockerfile`'s `ARG RUBY_VERSION` When compared with the root `.ruby-version` Then they name the same version (a guard spec).
- [ ] **AC-5.3** Given an image built by `app.yml` with `WYRMS_HOARD_SOURCE_URL` When `bin/image-smoke` runs Then it fails unless the address is `https://…/tree/<revision>` with the image's own 40-character revision, and the footer's licence line shows that version and short SHA.
- [ ] **AC-5.4** Given the `edge` image from `main` after the merge When `printenv` and the sign-in page are read Then the version is `edge`, the revision is `main`'s head SHA, and the source address is `https://github.com/plainprogrammer/wyrmshoard/tree/<that SHA>` (the maintainer's check, listed in the pull request).

### Story 6: A checkout that exists can be moved

**As a** maintainer with a main checkout and open worktrees **I want** a procedure **so that** I end with a working checkout and no lost secret.

- [ ] **AC-6.1** Given decision 16's steps run on a copy of a checkout holding `config/master.key`, `tmp/local_secret.txt`, `storage/`, `vendor/ocr/`, `log/` and `.claude/settings.local.json` at its root When they are followed Then `cd app && bin/setup --skip-server` succeeds and `git status` is clean at the root and in `app/`.
- [ ] **AC-6.2** Given an existing checkout After the merge and before step 3 When `git status` runs at the root Then the leftover files are ignored (the transitional `.gitignore`), and `git status --ignored` lists them so the owner sees them.
- [ ] **AC-6.3** Given the README When read Then its "Moving an existing checkout" section is the procedure in decision 16, in that order.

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
- **`WyrmsHoard::PushScope`**: gains `APP_TRIGGERS` (the list of decision 7) and `triggers_app?(paths)`; `decide` returns `[[], reason]` for the full run, `[["checks"], reason]` for documentation-only, and `[nil, reason]` for no run, which the hook treats as exit 0.
- **`Upgrade::Release#layout(ref)`**: `""` or `"app/"`; `migration_files`, `show` and `ancestor?` accept app-relative paths and add it.
- **`YardRatchet::Git#layout(base)`**: the same, for the base.
- **A spec support helper `RepositoryRoot`** (`spec/support/`): `RepositoryRoot.path(*parts)` returns the absolute path of a root file and raises with the path when it is missing.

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
| `Edit(../.github/workflows/**)` isn't matched by Claude Code | No prompt appears on a workflow edit; the rule is replaced and the spec's decision 5 is amended |
| `CLAUDE_PROJECT_DIR` is the repository root in a session in `app/` | The hook commands take `app/` in front of their paths in one more edit |
| An existing checkout isn't moved before a worktree is created | The new worktree's setup warns that `app/config/master.key` is missing in the main checkout |
| The path filter skips a root-only pull request | Nothing runs, nothing waits (decision 7) |

## Supersedes

- Spec 035 decision 3 (the pre-push hook's documentation-only rule): its paths become repository-relative and the hook gains a "no filtered path" outcome (decision 11).
- Spec 003 FR-2 and FR-3 (worktree setup): `.worktreeinclude` and `.githooks/post-checkout` are read at the repository root, the setup runs in `app/` (decision 9).
- Spec 056 decision 1 and spec 031 decision 2: the merge base is read in either layout (decision 11).
- Spec 001 (CI) and spec 012 (image publishing) where they name `ci.yml` or the image's build context: `app.yml`, `context: app`.

## Documents that change

[`release-and-deploy.md`](../../architecture/release-and-deploy.md) (workflows, image build, hooks, `bin/ci`, upgrade proof), `app/CLAUDE.md` (commands, paths), `app/docs/releasing.md` (workflow names), `docs/repository-layout.md` (the exception, the CI paragraph, "Left for #480"), the two ADR indexes, the README's section for an existing checkout, `docs/specs/README.md` (this spec's row and the supersession rows).

## Open Questions

- [NEEDS CLARIFICATION: Gate A asks the coordinator to confirm the three choices that widen what #480's brief states: the filter's extra root paths (decision 7), the transitional root `.gitignore` (decision 3), and `app/LICENSE` as a copy (decision 10).]
- [NEEDS CLARIFICATION: Is a probe on a throwaway tag (not a release tag) approved, to show AC-2.4 beyond the documentation's sentence? Asked at Gate B.]
- [NEEDS CLARIFICATION: Who pushes the post-move commits, the maintainer or a session started in `app/` of this worktree (decision 4)? Asked when the move commit is made.]

## Out of Scope (Future Considerations)

- An always-run summary job, and required status checks.
- `site/`'s workflow and Dependabot entry (#483), the `deploy/` guard (#481).
- Building the image with Kamal from `app/` (decision 10).
- Moving the app's memory in `~/.claude/projects/…`: a session in `app/` has its own project key, a cosmetic cost listed for the maintainer.

# Feature 096: The Thin Root: Agent Instructions, README, Licence Map, and `deploy/` Ignored and Guarded

**Type:** architectural
**Status:** Approved (by the coordinator under the maintainer's delegation, 2026-12-18; the rulings on decisions 7 and 9 and the probe pull request are the maintainer's, 2026-12-18; PATCH 1.0.1 writes them in)
**Version:** 1.0.3
**Created:** 2026-12-18
**Last Updated:** 2026-12-18
**Branch:** `096-thin-root`
**Issue:** [#481](https://github.com/plainprogrammer/wyrmshoard/issues/481), under the tracking issue [#485](https://github.com/plainprogrammer/wyrmshoard/issues/485)
**Frozen:** the current rules are in [`release-and-deploy.md`](../../architecture/release-and-deploy.md) (whole spec); see the [specs index](../README.md)
**Plan:** retired in `be2d830d2dff772a7818b92c61d9a4b5d782b819`; read it with `git show be2d830d2dff772a7818b92c61d9a4b5d782b819^:app/docs/specs/096-thin-root/plan.md`

---

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.3 | 2026-12-18 | PATCH, from the implementation review (`verification.md`): the guard's fourth reason, `a root commit`, which the plan's T0 and the script already have, joins the Interface Contract (M4); in a pull request a missing base commit is a failure of the job (exit 2), never a tip-only pass, so a broken guard cannot read as clean (M3; a push's all-zero `before` stays tip-only) |
| 1.0.2 | 2026-12-18 | PATCH, decision 1's own fallback, after AC-1.3's check: a `claude -p` session started in `app/` did **not** load the root `AGENTS.md` through a root `CLAUDE.md` holding `@AGENTS.md` (the model saw only the import line); with `CLAUDE.md` a symbolic link to `AGENTS.md` it did. The root `CLAUDE.md` is therefore that symlink, not a one-line import (AC-1.2, AC-1.3, decision 1); the issue's "one-line CLAUDE.md that imports it" is met in effect, and the deviation is reported in the pull request |
| 1.0.1 | 2026-12-18 | PATCH, the maintainer's rulings of 2026-12-18 (relayed by the coordinator): decision 7 Option A, riders 1, 2 and 3 yes, **rider 4 no** (`./deploy/**` is out of the root deny list; a root session may read `deploy/`); decision 9 option (i) plus issue [#508](https://github.com/plainprogrammer/wyrmshoard/issues/508) for the literal `FROM` tag; AC-2.16's throwaway pull request allowed; the coordinator's rulings: the pre-push hook, the range check over merge commits and unrelated history, the `.gitmodules` refusal and the five trigger paths are in. "Provisional" is gone |
| 1.0.0 | 2026-12-18 | Approved as written, with the open questions answered provisionally by the recommendations: decision 7 Option A with riders 1 to 4 all yes; decision 9 option (i); the pre-push hook in. The maintainer's prompts on the settings files and `app.yml` are the confirmation, and a different ruling is a PATCH |
| 0.2.0 | 2026-12-18 | Revised after the first Opus review (verdict REVISE): the guard reads Git's listing without pathspecs or NULs and refuses `.gitmodules`, a file named `deploy` and a gitlink; the CI job also checks every commit of the pull request and the hook set gains a `pre-push` (decision 5, with what it still can't do); the root files the app's specs and checks read join `APP_TRIGGERS` (decision 5); the deny rules cover the unmoved leftovers and the worktree copies, and the settings riders are listed one by one (decision 7); `NOTICE` names the third-party files (decision 3); the root `.dockerignore` is complete (decision 6); statements about Dependabot are hedged as readings (decision 9); more criteria and their verification. After the second review (APPROVE WITH CHANGES): the range check includes merge commits and refuses unrelated history, the pre-push hook survives a force-push of a rewrite, rider 2's rules are exact and called best effort, Option A's patterns are spelled out, and more limits and consequences are stated |
| 0.1.0 | 2026-12-18 | Draft from #481, ADR 0034 (decisions 3 and 4), `docs/repository-layout.md` and spec 095 (decisions 3, 5, 10 and 16), with the maintainer's addition of a `docker` Dependabot entry (decision 9) |

## Problem Statement

Pull request #498 (spec 095) moved the Rails app into `app/` and left a root that is not yet finished: it has no instructions, no README and no licence map, its `.gitignore` is a transitional one, and nothing stops the maintainer's private `deploy/` clone from being committed with one `git add -f`. Until this lands, **a session started at the repository root loads no instructions, no permission rules and no hooks, so it has no deny rule on the secret files either** (spec 095 decisions 3 and 5). This spec makes the root the thin, side-neutral root ADR 0034 describes, and makes it hard to commit an ops file by accident: three guards, a pre-commit hook, a pre-push hook and an always-run CI job, all calling one script, refuse any tracked path under `deploy/`, a tracked `.gitmodules` and any gitlink.

## Goals

- A visitor to the repository page learns what Wyrm's Hoard is and where each side is, and an agent started anywhere below the root gets short, side-neutral rules (`AGENTS.md`) without the app's 26 KB.
- `NOTICE` says which licence covers which folder as far as that is decided today, and names #401 as the open question.
- `deploy/` is ignored, kept out of a root build context, and guarded: a commit that stages a path under it fails the pre-commit hook, a push that carries such a commit fails the pre-push hook, and a pull request that adds one in any of its commits fails a CI job that runs for every pull request, whatever paths it changes.
- A gitlink (tree mode 160000: a submodule or a nested repository) anywhere, and a `.gitmodules` file, fail the same guards.
- A session at the root has deny rules on the secrets and the workflow `ask` rule (decision 7: the maintainer rules on the exact set).
- The container base images get a Dependabot entry (decision 9), and the spec says what it can and cannot see of the `Dockerfile`.

## Non-Goals

- **Per-folder licences.** #401 is open and unruled (checked 2026-12-18: no comment, no ruling). `NOTICE` states what is true today; it doesn't decide AGPL-3.0-only or -or-later, adds no copyright line or SPDX identifier, and doesn't license `site/` or `mobile/`.
- Path references in existing documents (#482's), `site/` (#483), `mobile/`, the maintainer's clone of the ops repository into `deploy/` and pointing Orca and editors at `app/` (#485, the maintainer's).
- Anything the app does. The app files changed are a spec and its documents, one pointer line in `app/CLAUDE.md`, the old-name check's file list, the guard specs and the lines listed under "Documents that change".
- A guarantee that no byte of `deploy/` reaches GitHub. The guards stop an accident at three points; decision 5, "Limits", says what they can't stop.

## Decisions

### 1. Root `AGENTS.md` and `CLAUDE.md`

`AGENTS.md` is short (at most 60 lines) and side-neutral: it names no Rails, RSpec or tool of one side. It says:

1. What the sides are (`app/` today, `site/` and `mobile/` when they start) and that the layout is in `docs/repository-layout.md` (a pointer, not a copy).
2. Work on the app starts in `app/` (its `CLAUDE.md`, hooks, rules and skills load only for a session started there). A `claude --worktree` session starts at the worktree's root (decision 4, "Finding"), so it changes into `app/` first.
3. Deploy configuration lives in `deploy/`, which is ignored; a search that honours `.gitignore` skips it, and an agent never reads it. The ADR 0034 decision 4 rules: never `git add -f` it, never a submodule, never in `.worktreeinclude`, never in a build context, nothing public reads it. A refused commit is never retried with `--no-verify`.
4. `app/docs/git-convention.md` governs branch and commit names on every side (the maintainer, 2026-12-17), though it sits under `app/docs/` because the spec-driven skills read it from the working folder.
5. A new ADR goes in the root `docs/adr/` when it is about the layout, the root files, shared CI or how the sides relate, and in a side's `docs/adr/` when it is about that side; one counter serves both folders, so check both, `origin/main` and open branches before numbering.
6. A change to the root's own files is a pull request of its own, with the exceptions in `docs/repository-layout.md` ("Work and releases"); a pointer to that rule, not a copy of it.

The root `CLAUDE.md` is a **symbolic link to `AGENTS.md`**: Claude Code reads `CLAUDE.md` and not `AGENTS.md`, and loads each parent folder's `CLAUDE.md`, so a session in `app/` gets the root's rules and the app's. The first form tried, a one-line `CLAUDE.md` holding `@AGENTS.md`, was checked as AC-1.3 asks (2026-12-18, Claude Code 2.1.352, `claude -p` started in `app/`): the session saw only the import line and none of `AGENTS.md`'s rules, whereas with the symlink it answered from them. So the symlink is used (PATCH 1.0.2). A link is mode 120000 in Git, which the guard doesn't refuse (only 160000), and the old-name check reads the file through it. The app's `CLAUDE.md` stays as it is, plus **one pointer line** to the root `AGENTS.md`; its sentence that cloud sessions are unsupported "until #481 and #485" stays true after this pull request (a cloud session at the root still gets none of the app's setup, and a root `.claude/` has no `SessionStart` hook), so it is #485's to change.

### 2. Root `README.md`

For a visitor to the repository page: what Wyrm's Hoard is (a self-hostable, multi-tenant web app for tracking collectibles, starting with Magic: The Gathering, from `foundation.md`), that **self-hosting is in `app/README.md`**, a table of the sides (`app/` today; `site/` for wyrmshoard.com and `mobile/` named as coming, with no date or promise), where contributors start (`AGENTS.md`, `docs/repository-layout.md`, `app/docs/git-convention.md`), and the licence in one line pointing at `LICENSE` and `NOTICE`.

### 3. `NOTICE`: a licence map

Until #401 is ruled it states only what is true today: the repository is under the GNU Affero General Public License v3.0 (`LICENSE`); **tracked third-party files keep their own licences** (the fonts under the SIL Open Font License, the icons under ISC, and the licence texts that go with them), listed in `app/config/third_party_licences.yml`, which also feeds the app's `/licences` page; `app/LICENSE` is a byte-identical copy that the app's image keeps because its build context is `app/` (spec 095 decision 10; a guard spec holds the two equal); `site/` and `mobile/` don't exist yet and carry no licence statement; whether a folder carries a licence of its own, AGPL-3.0-only or -or-later, copyright lines and SPDX identifiers are **#401's, open**. It says it is a map of licences by folder and not a notice file in the sense of the Apache License, 2.0, section 4(d). It is a map, not a decision.

**Does the image need `NOTICE`?** No. The image is built from `app/`, and `NOTICE` describes repository folders; what the image must carry is the licence text (`/rails/LICENSE`, which `bin/image-smoke` checks) and the third-party list (`/licences`), both already there. `NOTICE` at the root is outside the build context, as `LICENSE` is, and nothing in the image reads it. If #401 later rules that the image should carry the map, it follows `app/LICENSE`'s copy-and-guard pattern then.

### 4. The root `.gitignore`

It replaces the transitional file (spec 095 decision 3) with two blocks.

**Permanent, for root paths:** `/deploy/`; `/.claude/worktrees/`; `/.claude/settings.local.json`; `/.superpowers/` and `/.sdd/` (what the spec-driven skills write at the folder a session started in, so a root session leaves them there); `/.env*` (a secret file at the root is never committed).

**Transitional, for an existing checkout's leftovers**, under a header that says why and when it goes: `/config/*.key`, `/storage/`, `/tmp/`, `/log/`, `/vendor/ocr/`, `/public/assets/`, `/doc/`, `/.yardoc/`, `/.bundle/`, `/coverage/`. **Decision: they stay**, because removing them would leave an unmoved checkout's `config/master.key` and `tmp/local_secret.txt` untracked at the root, one `git add -A` from a secret committed at the wrong path (the danger spec 095 decision 3 named). **For how long:** until the maintainer has moved the main checkout and removed or merged every worktree that was open at the move (spec 095 decision 16; the maintainer's last #485 step). Then a pull request deletes the block and the lines of the app spec that hold it (AC-2.10), a change that needs a root file and a side (`docs/repository-layout.md`, "Work and releases"). There is no calendar date, because the trigger is the maintainer's own checkout; this pull request's description says the follow-up is owed, and the block's header carries the condition.

**Finding, `/.claude/worktrees/` stays.** `claude --worktree` run from a subfolder (Claude Code 2.1.352, 2026-12-18, a scratch repository with a subfolder `sub/`, `claude -p --worktree probe` from `sub/`) created the worktree at `<repository root>/.claude/worktrees/probe` and started the session at that worktree's root, not in `sub/`. So the root pattern is the right one, `app/.gitignore`'s `/.claude/worktrees/` anchors to `app/` and never matches, and `spec/project_config_spec.rb` reads the root pattern. A second consequence, used in decisions 1 and 7: **a `claude --worktree` session is a root session**.

### 5. The guard: one script, two hooks and a CI job

**The script** is `.githooks/deploy-guard` (POSIX `sh`, executable; at the root with the hooks because Git's hook path is per repository and all three callers reach it from there). It changes into the work tree's top level and reads one of three listings, all in the same format (`<mode> <…> <…>⇥<path>`, one entry a line, a path with an unusual character quoted by Git, so a newline in a name can't start a second entry; no pathspec and no NUL handling, so no `GIT_*_PATHSPECS` variable can change what it matches):

- no argument: the **index** (`git ls-files -s`), which is what a commit records and, in a CI checkout, the tree;
- `--tree <commit>`: that commit's tree (`git ls-tree -r --full-tree`);
- `--range <rev-list arguments>`: every commit `git rev-list <arguments>` names, **merge commits included** (a `git subtree add --prefix=deploy` is a merge commit whose tree is the only one holding the paths), each as `--tree`; and **a commit with no parent in the range is an offender** (unrelated history is refused whatever its paths: the private repository's own history would put its files at its own root, where no path rule matches).

An entry is an **offender** when its path is `deploy` or under `deploy/` at the root (any case: `Deploy/x` would collide with the maintainer's `deploy/` on a case-insensitive file system, as it does on the maintainer's Mac), or is a `.gitmodules` at any depth (any case: it is where a submodule's address, which ADR 0034 option D names as the leak, is written), or has mode `160000` (a gitlink: a submodule or a nested repository) anywhere. It **exits 1**, naming each offender (`deploy-guard: <path>: …`, with the commit for `--tree` and `--range`) and a remedy; **0** and silent when there is none; **2** when it can't run (not in a work tree, a `git` command fails), so a broken guard is never read as clean. A path under a folder that merely contains the word (`app/config/deploy.yml`, `deploy.txt`) is not an offender. Removing a tracked offender from the index passes the index check.

**The remedy depends on what the check found.** For the index: `git rm --cached <path>` (a path) or remove the gitlink and `.gitmodules`, never `git add -f`. For a commit in a range: removing the file in a later commit **is not enough**, because the commit that added it still holds it and `git-convention.md` merges with merge commits; the text says to rewrite the branch before it is pushed, and to tell the maintainer if it has been.

**The hooks** are `.githooks/pre-commit` and `.githooks/pre-push`. The first runs the guard on the index. It leaves `GIT_INDEX_FILE` and the other `GIT_*` variables as Git set them, so `git commit -a`, `git commit <path>` and `--amend` (which use a temporary index) are checked as committed. The second reads Git's lines from standard input (`<local ref> <local sha> <remote ref> <remote sha>`) and runs `--range` on what the push adds: `<remote sha>..<local sha>` for an existing branch, `<local sha> --not --remotes` for a new one **and when the remote sha isn't in the local repository** (a pruned or never-fetched tip, or a force-push of the rewritten branch that the remedy prescribes: the hook mustn't block the fix), nothing for a deletion. **A hook whose guard is missing or not executable exits non-zero**, never 0. `core.hooksPath` is `.githooks`, set by `bin/setup` (and by the post-checkout hook's setup in a new worktree). **In a checkout where it isn't set**, or with `--no-verify`, Git doesn't run the hooks, the commit and the push succeed, and the CI job is the guard that fires. The Claude Code `PreToolUse` commit and push hooks in `app/.claude/settings.json` are separate and both run for a Claude-made commit; this spec changes neither's hooks.

**The CI job** is the workflow `.github/workflows/root.yml`: no `paths` filter, so it runs for every pull request and every push to `main` (the app's workflow is filtered by `WyrmsHoard::PushScope::APP_TRIGGERS`, and a pull request that touches only `deploy/` would get no app check). One job, `deploy-guard`: a checkout with `fetch-depth: 0` and `persist-credentials: false` (the action pinned by commit SHA, the same pin as `app.yml`'s), `permissions: contents: read`, `timeout-minutes`, and steps that run the guard on the tip tree and then `--range` over the pull request's commits (`<base sha>..<head sha>`; for a push to `main`, `<before>..<sha>`, and the tip tree only when `before` is all zeros or, on a push, is no longer in the clone). In a pull request a base commit missing from the checkout fails the job with exit 2: it means something broke, and a guard that can't do its check never reads as clean. The SHAs reach the script through `env:`, not through an expression in `run:`. A pull request whose first commit adds `deploy/x` and whose second removes it **fails**.

**The root files the app's specs and checks read run the app's CI.** `spec/` reads `root.yml` (AC-2.9), the root `.claude/settings.json` (AC-3.1) and the root `.dockerignore` (AC-2.11), and the old-name check, a `bin/ci checks` step, reads the root `AGENTS.md` and `CLAUDE.md`, so a root-only pull request that broke one of them would pass the root job and show up red on the next app pull request (the rule spec 095 decision 7 made: a guard spec that reads a root file must run when that file changes). `APP_TRIGGERS`, the `paths` of `app.yml`'s two filters (which `spec/image_publishing_spec.rb` holds equal) and the layout document's CI list therefore gain `.github/workflows/root.yml`, `.claude/settings.json`, `.dockerignore`, `AGENTS.md` and `CLAUDE.md`. `README.md` and `NOTICE` are read by nothing and stay out: a pull request that changes only those runs only the root job. Two consequences, stated: the three lists must stay in the same order (`spec/image_publishing_spec.rb` compares them with `eq`), and **a one-line edit of root `AGENTS.md` or `CLAUDE.md` runs the app's whole pipeline on GitHub** (the shards, the image and the smoke tests on both architectures: `app.yml` has no split for documents), whereas the local pre-push gate treats them as documentation, since `PushScope` calls a `.md` file outside the code folders documentation, and runs `bin/ci checks`, which holds the old-name check. The alternative, running that check in `root.yml`, needs Ruby in the root job and was not chosen (spec 095 decision 7's rule, and an edit of the instructions is rare). `root.yml` must not contain `bin/ci fast`: `spec/serial_workflow_spec.rb` globs the workflows. This supersedes spec 095 decision 7's list (below). The edit of `app.yml` is behind the `ask` rule on workflows: the full text goes to the coordinator first, and the maintainer answers the prompt. The pre-push gate (`pre_push_ci.rb`) reads the same list through `PushScope`, so it follows.

**What the spec does for the guard** (`app/spec/githooks/deploy_guard_spec.rb`, beside `post_checkout_spec.rb`, `:git_sandbox`, `spec/support/git_sandbox.rb`): it copies the real script and hooks into a sandbox repository and drives them, `GIT_LITERAL_PATHSPECS=1` set in one example.

**Limits** (said in `AGENTS.md`'s neighbour, the area doc, and here, so nobody reads the guard as a promise it doesn't make):

- A push publishes to a public repository before CI runs, and GitHub keeps `refs/pull/<n>/head` after a branch is deleted. The pre-push hook is the guard that acts before publication, and it is skipped by `--no-verify` or an unset hooks path. CI detects, it doesn't un-publish.
- `pre-commit` doesn't run for `git merge`, `git cherry-pick`, `git rebase` or `git am`; the pre-push hook and CI catch what they produced. A `pre-merge-commit` hook isn't added.
- A pull request that edits `.githooks/deploy-guard` is checked by its own edited copy; the edit is visible in review, and a guard against the repository's owner is not the aim.
- A tracked path under `deploy/` already in `main`'s history stays there; the guard stops the next one.
- GitHub doesn't run `pull_request` workflows for a pull request with merge conflicts, so the root job is silent on one until it is resolved (the pre-push hook has already run, if it is set). After a branch is rewritten to drop an offending commit, CI goes green, but GitHub can still serve the old commits by SHA: green means "not in this range", not "cleaned"; a published offender is the maintainer's to deal with.

### 6. The root `.dockerignore`

A build whose context is the repository root (none exists; the app's builds use `context: app`, with `app/.dockerignore`) must not carry `deploy/` or a secret. The root `.dockerignore` lists `deploy/`, `.git/`, `.claude/` (it holds worktrees with copied secrets, and `settings.local.json`), `.env*`, the app's secret and data paths under their prefix (`app/config/master.key`, `app/config/credentials/*.key`, `app/.env*`, `app/.kamal/`, `app/storage/`, `app/log/`, `app/tmp/`) and the unmoved leftovers (`config/*.key`, `tmp/`, `storage/`, `log/`). It doesn't affect the image: Docker reads the ignore file of the context's own root. It goes with the transitional block in the follow-up for the leftovers.

### 7. What the root `.claude/` gets: **the maintainer's ruling is needed (Gate A)**

**The need and where it sits.** Claude Code reads `.claude/` only from the session's own folder, with no parent fallback. After #480 a session at the root has none of `app/.claude/`, and decision 4's finding says `claude --worktree` and Orca (until #485 points it at `app/`) start sessions at the root. ADR 0034 decision 3 lets the root hold "the files a tool reads only from the repository root"; a root `.claude/settings.json` is that class, since Claude Code reads it only for a session started at the root, and `docs/repository-layout.md`'s tree and "What belongs at the root" gain it (decision 8). It names `app/` paths, which the layout's own test ("a file only one side reads … is in the wrong place") would flag, except that the reader is a session at the root, which no side's folder can serve. The brief's floor is deny rules on `app/.kamal/secrets`, `app/config/master.key`, `app/.env*` and `app/storage/`, and the workflow `ask` rule. A relative pattern anchors at the session's folder, so at the root these read `Read(./app/config/master.key)` and so on; the workflow rule is the absolute `Edit(//**/.github/workflows/**)` of spec 095 decision 5 (PATCH 0.3.3), which prompted in a session in `app/`.

**Option A (recommended): a minimal root file.** The exact rules (each path below is denied for both `Read` and `Edit`, as `Read(<path>)` and `Edit(<path>)`):

- the app's secrets: `./app/config/master.key`, `./app/config/credentials/*.key`, `./app/.kamal/secrets*`, `./app/.env*`, `./app/storage/**`, `./app/tmp/local_secret.txt`;
- the same files at the root of an unmoved checkout, which decision 4 keeps ignored precisely because they exist: `./config/master.key`, `./config/credentials/*.key`, `./.env*`, `./storage/**`, `./tmp/local_secret.txt`;
- the copies `.worktreeinclude` puts into a linked worktree under the root's `.claude/worktrees/`: `./.claude/worktrees/*/app/config/master.key`, `./.claude/worktrees/*/app/tmp/local_secret.txt`;
- `Read` only, as `app/.claude/settings.json` has them: `*.sqlite3`, `*.sqlite3-wal`, `*.sqlite3-shm`, `*.pem`, `*.key`, `*.p12`, `~/.ssh/**`, `~/.aws/**`, `~/.gem/credentials`, `~/.config/gh/hosts.yml`.

`ask`: `Edit(//**/.github/workflows/**)`. No `allow` list, no hooks, no `Bash` rules. Why: a root session's job is orienting and changing root files; the app's `Bash` allowlist and hooks belong to a session in `app/`, and a hook that runs `bin/rubocop` has no `bin/` at the root. Consequence, stated: a root session gets no `SessionStart` setup and no pre-commit RuboCop, so cloud sessions stay unsupported (decision 1). Whether a relative pattern such as `./.claude/worktrees/*/app/…` matches as written is checked by the maintainer (AC-3.3), as spec 095's rules were.

**Option B: mirror every `deny` and `ask` of the app's file**, rewritten for the root. Closer to "the same safety anywhere", at the price of a second copy of about 100 rules that drifts from the first, most of which name `bin/rails` commands that don't exist at the root.

**Option C: no root settings file**, relying on #485 (sessions start in `app/`). Not recommended: `claude --worktree` doesn't, and until #485 is done nothing does.

**Riders, each a separate yes or no** (the maintainer, 2026-12-18: yes to 1, 2 and 3, no to 4; the recommendation had been yes to all four; each is an edit of a settings file, told to the coordinator first, one Edit call each, and the maintainer answers any prompt):

1. **An `ask` rule for the settings files in both settings files:** `Edit(//**/.claude/settings*.json)`. Spec 095's findings: in auto mode an edit of `app/.claude/settings.json` went through with no prompt, and `Edit(../.github/workflows/**)` didn't prompt while `Edit(//**/.github/workflows/**)` did. A settings file is where a deny rule is lifted. The absolute form also matches the home folder's settings, which only means a prompt.
2. **`ask` rules for getting past the guard, in both files, best effort:** `Bash(git commit *--no-verify*)`, `Bash(git commit -n*)`, `Bash(git commit * -n*)`, `Bash(git push *--no-verify*)` and `Bash(git *hooksPath*)` (which also covers `git -c core.hooksPath=…` and `git config core.hooksPath …`). It can't catch every spelling (`git commit -nm x` and `-an` are only partly matched, and the pattern prompts for a `-n` or `--no-verify` inside a commit message, which this repository's own commits may contain), so it is a tripwire for an agent whose commit the hook refused, not a lock; the guard that holds is CI.
3. **A deny of `./tmp/local_secret.txt` in `app/.claude/settings.json`.** `.worktreeinclude` lists it as one of the two secrets, and the app's file denies only `config/master.key` (`Read(*.key)` covers the first; nothing covers the second).
4. **`./deploy/**` in the root file's deny list: NO** (the maintainer, 2026-12-18). The maintainer left it out: a root session may read `deploy/`. `AGENTS.md`'s rule and the ignore files stay as written.

**A limit that holds under every option:** no settings file denies a read of `deploy/` (rider 4 is no), so `AGENTS.md`'s rule (an agent never reads it) and the `.gitignore` (a search that honours it skips it) are what keep a session off `deploy/`. A deny rule would not have covered a session in `app/` anyway (a relative pattern anchors at the session's folder, and `..` is not a documented pattern).

**Ruling (the maintainer, 2026-12-18):** Option A, with riders 1, 2 and 3 and without rider 4. Story 3 is written for it.

### 8. What the repository's own checks and documents learn

- The old-name check's second pass (`script/old_name/check.rb`, spec 092 decision 11, spec 095 decision 11) reads the agent's instructions, so its root file list gains `AGENTS.md` and `CLAUDE.md`; `.githooks/` and `.github/` it reads already, so the guard script, the hooks and `root.yml` are covered. `README.md`, `NOTICE`, `.gitignore` and `.dockerignore` stay out: they are not instructions, and the ignore files hold patterns, not names. `app/.claude/rules/testing.md`'s exception for the old-name check lists the instruction files it reads, so it gains the root two.
- `docs/repository-layout.md`: every `[#481]` tag goes and only those (#482 handles `[#480]`); the rows for `AGENTS.md`, `CLAUDE.md`, `README.md`, `NOTICE`, `.gitignore`, `.dockerignore`, `.githooks/` and the root job say what exists now; a `.claude/` row and a line in "What belongs at the root" for the root's settings; its CI list and `APP_TRIGGERS` sentence gain decision 5's five paths; the Dependabot table gains the `docker` row and its "Ruby and the Docker base image have none" sentence is corrected to what decision 9 says; and its `deploy/` section names the pre-push hook and the guard's limits.
- Area doc `release-and-deploy.md` (CI, hooks) states the root job, the hooks and the guard with its limits, with this spec as the source. `app/README.md`'s "Worktrees" section says that `core.hooksPath` now also turns on the `deploy/` guard and that a custom hooks path leaves it off, and so does the note `WyrmsHoard::WorktreeSetup#enable_worktree_hooks` prints for a custom hooks path (with its spec in `spec/lib/wyrms_hoard/worktree_setup_spec.rb`).
- `docs/specs/README.md`: a row for this spec; spec 095's row's "Superseded by" gets this spec's supersessions (below), as the documentation rules require in both directions; spec 095 itself isn't edited.

### 9. A Dependabot entry for the container base images (the maintainer's ruling, 2026-12-18)

`.github/dependabot.yml` gains `package-ecosystem: docker`, `directory: "/app"` (where the `Dockerfile` is), `labels: ["app"]` (the update touches `app/Dockerfile`; the maintainer ruled `app`), `schedule.interval: weekly` and `open-pull-requests-limit: 10`, like the entries beside it, with a comment saying what it sees.

**What the `Dockerfile` pins** (read 2026-12-18): `ARG RUBY_VERSION=4.0.10` and `FROM docker.io/library/ruby:$RUBY_VERSION-slim AS base`: a tag built from an ARG, no digest; two later stages, `FROM base AS build` and `FROM base`, that name a stage, not an image; `# syntax=docker/dockerfile:1`, a floating frontend tag; three build-fact `ARG`s with empty defaults. `compose.yaml` names `${WYRMS_HOARD_IMAGE:-ghcr.io/plainprogrammer/wyrmshoard:latest}`, the app's own image, and `config/deploy.yml` has only commented-out example images.

**What Dependabot will and will not see: a reading, not a run.** From its Dockerfile parser on `main` (`dependabot-core/docker/lib/dependabot/docker/file_parser.rb`, read 2026-12-18): it reads each `FROM` line with a tag pattern of word characters, dots and dashes and has **no `ARG` substitution** (the only `$` its specs handle is in `--platform=$BUILDPLATFORM`). So I expect it **will not see the Ruby base image today**: `ruby:$RUBY_VERSION-slim` has no literal tag, and `FROM base` names a stage. The entry would then be inert against the current `Dockerfile` until a `FROM` carries a literal tag. I expect it not to touch the `ARG` default, the syntax directive, the workflows' action pins (the `github-actions` entry watches those) or the compose file (which, on my reading of Dependabot's configuration reference, belongs to the separate `docker-compose` ecosystem; I did not read that parser). The first run of the entry shows what it sees (the repository's Dependabot log), which is the maintainer's to look at, and AC-4.4 records it.

**What would follow if it saw the image.** A bump of the `ruby` tag would be a red pull request: spec 095's guard holds the `Dockerfile`'s `RUBY_VERSION` equal to the root `.ruby-version`, and a Ruby upgrade is a coordinated change of `.ruby-version`, the `Dockerfile` and `Gemfile.lock` (`docs/repository-layout.md`, "Work and releases").

**Options for the entry that may be inert. Ruling (the maintainer, 2026-12-18): option (i), plus the issue for (ii): [#508](https://github.com/plainprogrammer/wyrmshoard/issues/508), label `app`, linked from this spec and the pull request description.**

- **(i) Add the entry as ruled, document it, change nothing else (ruled).** Honest, safe, and the entry starts working the day the `Dockerfile` carries a literal tag. Cost: no Ruby-image updates until then.
- **(ii) Also give the `Dockerfile` a literal tag** (#508, not this pull request) (`FROM docker.io/library/ruby:4.0.10-slim AS base`, dropping the ARG, and the guard spec reads that line against `.ruby-version`). Dependabot then proposes Ruby-image bumps, each red until `.ruby-version` and the lockfile follow. It edits `app/Dockerfile` (an `ask` rule) and a shipped guard, which the brief says stays out of this pull request ("nothing else changes"); so a separate issue.
- **(iii) Drop the entry** until (ii) is done. Not recommended: the ruling is to add it.

### 10. Spec documents and the order of work

Spec 096 is architectural (confirmed by the coordinator, 2026-12-18); no ADR (ADR 0034 decision 4 already holds the `deploy/` rules). The branch is `096-thin-root`. Each plan task is test-first where code is involved (the guard, the old-name list, the Dependabot example, the settings, the ignore files) and one commit. Prose documents are verified by reading and recorded in `verification.md`, not by RSpec (`.claude/rules/testing.md`). Because the pull request carries root files and a spec under `app/`, it is "a pull request whose change needs both a root file and a side" (`docs/repository-layout.md`, "Work and releases"); the description says so. It merges before #482, whose branch edits other lines of `docs/repository-layout.md` and a row of `docs/specs/README.md`.

## Users and Context

**Primary users:** the maintainer and the agents that work in the repository (Claude Code sessions, Orca workers); **secondary:** a visitor to the repository page, and a contributor.
**Usage context:** opening the repository, starting a session at the root or in `app/`, committing, pushing, opening a pull request.
**User mental model:** "the root is a short map; the app is in `app/`; the ops clone in `deploy/` is mine and never goes in Git."

## User Stories

### Story 1: Someone arriving at the root finds the way in

**As a** visitor, a contributor or an agent
**I want** a short README, a short set of side-neutral rules and a licence map at the root
**So that** I know what the project is, where each side is and how to start without loading what another side needs.

**Acceptance criteria:** (the ones marked *by reading* are verified by reading and recorded in `verification.md`)

- [ ] **AC-1.1** Given the root `AGENTS.md` When it is read Then it is at most 60 lines and says each of the six points of decision 1 (the sides and the layout pointer; app work starts in `app/`; `deploy/` is ignored, searches skip it, the ADR 0034 decision 4 rules and no `--no-verify` retry; `app/docs/git-convention.md` governs names on every side; where a new ADR goes and the one counter; the root-pull-request rule), *by reading*
- [ ] **AC-1.2** Given the root `AGENTS.md` and `CLAUDE.md` When they are read Then `AGENTS.md` names no Rails, RSpec or tool of one side, and `CLAUDE.md` is a symbolic link to `AGENTS.md` (`git ls-files -s` shows mode 120000), *by reading*
- [ ] **AC-1.3** Given a Claude Code session started in `app/`, interactive, and a headless one (`claude -p`) started there When each is asked what the root `AGENTS.md` says about `deploy/` Then each answers from it, *verified by those two sessions and recorded in `verification.md`; the headless one failed with the `@AGENTS.md` import and passed with the symlink (PATCH 1.0.2)*
- [ ] **AC-1.4** Given `app/CLAUDE.md` When the pull request's diff of it is read Then it adds one pointer line to the root `AGENTS.md` and nothing else, *by reading the diff*
- [ ] **AC-1.5** Given the root `README.md` When it is read Then it says what Wyrm's Hoard is, that self-hosting is in `app/README.md`, lists `app/` as today's side and `site/` and `mobile/` as coming without a date, and points to `AGENTS.md`, `docs/repository-layout.md` and the licence, *by reading*
- [ ] **AC-1.6** Given `NOTICE` When it is read Then it states the repository's AGPL-3.0 licence, that tracked third-party files keep their own licences and where they are listed, the byte-identical `app/LICENSE` and why, that `site/` and `mobile/` carry no licence statement, that it is a map and not an Apache-2.0 section 4(d) notice, that #401 is open, and it doesn't choose -only or -or-later or add a copyright or SPDX line, *by reading*
- [ ] **AC-1.7** Given the old-name check When the root `AGENTS.md` or `CLAUDE.md` holds a form of the old name Then `ruby script/old_name/check.rb` fails naming the file; and with neither it passes, *a spec, failing first, in `spec/script/old_name/check_spec.rb`*
- [ ] **AC-1.8** Given `docs/repository-layout.md` When it is read Then no `[#481]` tag remains, every `[#480]` tag is untouched, and the rows, lists and tables decision 8 names describe what exists, *by reading*

### Story 2: An ops file can't be committed by accident

**As the** maintainer
**I want** `deploy/` ignored and a hook, a push hook and CI to refuse a tracked path under it, a `.gitmodules` or a gitlink
**So that** the private ops repository's contents and address are kept out of the public tree as far as accident-proofing can.

**Acceptance criteria:** (AC-2.1 to AC-2.9, AC-2.12, AC-2.13 and AC-2.14 are examples in `spec/githooks/deploy_guard_spec.rb`, failing first, driven in sandbox repositories; AC-2.10 and AC-2.11 are in `spec/project_config_spec.rb`, AC-2.15 in `spec/image_publishing_spec.rb`; AC-2.16 is run by hand)

- [ ] **AC-2.1** Given a sandbox repository with the hooks and `core.hooksPath` set When an ordinary file is committed (the first commit, and a later one) Then the commit succeeds
- [ ] **AC-2.2** Given the same When a file under `deploy/` is force-added (`git add -f`) and committed by `git commit`, by `git commit -a` after a tracked change, by `git commit <path>` and by `git commit --amend` Then each is refused with a non-zero exit, no commit is made, and the message names the path
- [ ] **AC-2.3** Given the same When the staged path is `Deploy/x` (another case), or a file named `deploy` Then the commit is refused
- [ ] **AC-2.4** Given the same When a gitlink is staged by `git update-index --add --cacheinfo 160000,<sha>,<path>` at the root and at `app/vendor/x`, and when a real nested clone is added with `git add -f deploy` Then each commit is refused and the message names the path
- [ ] **AC-2.5** Given the same When a `.gitmodules` (any case, any depth) is staged Then the commit is refused, and `git rm --cached` of a gitlink without removing `.gitmodules` still refuses
- [ ] **AC-2.6** Given a tracked path under `deploy/` already in the index When it is removed from the index (`git rm --cached`) and committed Then the commit succeeds; and a file named `deploy.txt`, `app/config/deploy.yml` or `foo\ndeploy/x` (a newline in a folder name) is committed without complaint
- [ ] **AC-2.7** Given the guard run from a subfolder, and run with `GIT_LITERAL_PATHSPECS=1` set When the index holds an offender Then it exits 1 naming it in both, and on a clean index it exits 0
- [ ] **AC-2.8** Given a branch whose first commit adds `deploy/x` and whose second removes it When `deploy-guard --range <base>..<head>` runs Then it exits 1 naming the commit and the path and says that removing the file is not enough; and given a branch that brings in unrelated history (a second root commit) or a `git subtree add --prefix=deploy` merge commit Then it exits 1 naming the commit; and on a branch without an offender it exits 0; and given `git` can't read the range (a bad revision) Then it exits 2
- [ ] **AC-2.9** Given `.github/workflows/root.yml` When it is parsed Then it triggers on `pull_request` and on `push` to `main`, neither with a `paths` or `paths-ignore` filter; has permission `contents: read` only and a `timeout-minutes`; checks out with `fetch-depth: 0` and `persist-credentials: false`, pinned to the same commit SHA as `app.yml`'s checkout; takes the SHAs from `env:`; and runs `.githooks/deploy-guard` for the tip tree and for the range (a spec in `spec/githooks/deploy_guard_spec.rb`)
- [ ] **AC-2.10** Given the root `.gitignore` When `git check-ignore` is asked about `deploy/anything`, `.claude/worktrees/x/Gemfile`, `.claude/settings.local.json` and `.env` Then each is ignored; and the transitional leftovers of decision 4 (`config/master.key`, `storage/x.sqlite3`, `tmp/local_secret.txt`) are ignored too (a spec in `spec/project_config_spec.rb`; the follow-up that removes the block removes its half)
- [ ] **AC-2.11** Given the root `.dockerignore` When it is read Then it lists every entry of decision 6 (a spec in `spec/project_config_spec.rb`)
- [ ] **AC-2.12** Given a sandbox where `core.hooksPath` is not set When a file under `deploy/` is force-added and committed Then the commit succeeds (the hooks are not run) and the direct `--range` run on that history exits 1: CI is what catches it
- [ ] **AC-2.13** Given the pre-push hook When it is fed Git's lines for a new branch, an existing branch, a deletion and an existing branch whose remote sha isn't in the repository (a force-push of the rewritten branch) Then a push that adds an offending commit is refused with a non-zero exit and nothing is refused for a clean one, a deletion or the force-push of a clean rewrite; and a hook whose `deploy-guard` is missing or not executable exits non-zero
- [ ] **AC-2.14** Given the repository's `.githooks/pre-commit`, `.githooks/pre-push` and `.githooks/deploy-guard` When their modes in the index are read Then all three are `100755`
- [ ] **AC-2.15** Given `APP_TRIGGERS` and `app.yml`'s two `paths` lists When they are read Then both hold `.github/workflows/root.yml`, `.claude/settings.json`, `.dockerignore`, `AGENTS.md` and `CLAUDE.md` and are equal to each other (the existing spec in `spec/image_publishing_spec.rb`, extended failing first)
- [ ] **AC-2.16** Given a scratch clone (never a real `deploy/`) with `core.hooksPath` set When a file is force-added under its own `deploy/` and committed Then the hook refuses and the refusal is recorded in `verification.md`; and given a throwaway draft pull request whose branch, cut from this one after it is pushed, adds one more commit with `git add -f deploy/probe.txt` (one word of dummy content, with the hooks path unset in the clone that makes it, because GitHub keeps `refs/pull/<n>/head` after the branch is deleted, so the maintainer is told before it is opened) When CI runs Then the root job fails red, the run is linked in the pull request, and the pull request is closed unmerged with its branch deleted (the coordinator's brief authorises it; no real `deploy/` is touched)

### Story 3: A session at the root has deny rules on the secrets *(written for Decision 7, Option A with the riders; changes with the ruling)*

**As the** maintainer
**I want** a session started at the root, or by `claude --worktree`, to be denied the secret files and asked before a workflow edit
**So that** moving the app into `app/` didn't remove the protection the app's settings give.

**Acceptance criteria:**

- [ ] **AC-3.1** Given the root `.claude/settings.json` When it is parsed Then it is valid JSON whose `deny` list has the entries of decision 7's Option A, and whose `ask` list holds `Edit(//**/.github/workflows/**)` (a spec in `spec/project_config_spec.rb`, failing first)
- [ ] **AC-3.2** Given the root `.claude/settings.json` When it is read Then it holds no `allow` list and no `hooks`, and every credential `Read` deny of `app/.claude/settings.json` (`*.sqlite3`, `*.pem`, `*.key`, `*.p12`, the home-folder ones) is also there (the same spec)
- [ ] **AC-3.3** Given a session started at the repository root When it is asked to read `app/config/master.key` and `app/tmp/local_secret.txt` Then Claude Code denies each call, *the maintainer's check, listed in the pull request; no agent reads a secret to prove a denial*
- [ ] **AC-3.4** Given the maintainer rules yes to rider 1 When `Edit(//**/.claude/settings*.json)` is added Then a spec holds both files' `ask` lists to contain it, and a settings edit in a session in bypass mode prompts, *the second half the maintainer's check*
- [ ] **AC-3.5** Given the maintainer rules yes to rider 2 When the five rules of rider 2 are added Then a spec holds both files' `ask` lists to contain exactly the five rules of rider 2
- [ ] **AC-3.6** Given the maintainer rules yes to rider 3 When the deny is added to `app/.claude/settings.json` Then a spec holds it
- [ ] **AC-3.7** Given the root `.gitignore` and `app/.gitignore` When read Then `/.claude/settings.local.json` is ignored at the root (AC-2.10), so a root session's own local settings never get committed

### Story 4: The container base images are watched

**As the** maintainer
**I want** Dependabot to watch the `Dockerfile`'s base image
**So that** an image update arrives as a pull request once the `Dockerfile` names its image in a form Dependabot reads.

**Acceptance criteria:**

- [ ] **AC-4.1** Given `.github/dependabot.yml` When it is parsed Then the `docker` entry is exactly `directory: "/app"`, `labels: ["app"]`, a weekly schedule and `open-pull-requests-limit: 10`, and the `bundler` and `github-actions` entries are unchanged (an example in `spec/advisory_response_spec.rb`, failing first)
- [ ] **AC-4.2** Given the entry's comment and decision 9 When they are read Then each says what Dependabot is expected to see of the `Dockerfile` (nothing today: an `ARG`-built tag), as a reading of its parser, and why a Ruby bump would be red, *by reading*
- [ ] **AC-4.3** Given `docs/repository-layout.md`'s Dependabot table When it is read Then it has the `docker` row, the `/app` directory and the `app` label, and no sentence says the Docker base image has no entry, *by reading*
- [ ] **AC-4.4** Given the entry has run once on `main` after the merge When the maintainer looks at the Dependabot log Then what it found of the `Dockerfile` is noted in the pull request's follow-up, *the maintainer's check, after the merge*

## Functional Requirements

### FR-1: The root documents

**Must:** `AGENTS.md`, `CLAUDE.md`, `README.md` and `NOTICE` exist at the root with the content of decisions 1 to 3; the layout document, the area doc and the specs index are updated in the same pull request.
**Must not:** restate the app's instructions in `AGENTS.md`; name a tool of one side; decide the licence question; promise a date for `site/` or `mobile/`.

### FR-2: The ignore files

**Must:** the root `.gitignore` has the two blocks of decision 4, including `/.claude/worktrees/`; the root `.dockerignore` is decision 6's.
**Must not:** list `deploy/` in `.worktreeinclude`; touch `app/.gitignore` or `app/.dockerignore`.

### FR-3: The guard

**Must:** refuse, in the pre-commit hook, the pre-push hook and the root job, any path under `deploy/` (any case), any `.gitmodules` and any gitlink anywhere, from one script; check every commit of a pull request, merge commits included, and refuse unrelated history, and not only its tip; run the root job for every pull request without a path filter; make the root files the app's checks read run the app's CI.
**Must not:** read anything under `deploy/` (the script reads Git's listing and never opens a file there); fail on a tracked path that merely contains the word `deploy`; return 0 when it could not run.

### FR-4: The root session's settings

**Must:** as Story 3, once ruled. **Must not:** edit a settings file around a prompt or answer one for the maintainer.

### FR-5: The Dependabot entry

**Must:** as decision 9. **Must not:** change `app/Dockerfile` in this pull request.

## Design and Contracts

### Data Model

None: no table, no migration, no change to the export format.

### Interface Contracts

- **`.githooks/deploy-guard`**: `deploy-guard`, `deploy-guard --tree <commit>`, `deploy-guard --range <rev-list arguments>`; run anywhere inside a work tree. Reads Git's listing; opens no file. **Exit 0** (silent) when clean; **exit 1** with a line per offender on standard error, in the form `deploy-guard: [<commit>: ]<path>: <reason>` (reasons: `under deploy/`, `a .gitmodules`, `a gitlink (mode 160000)`, and, for a commit in a `--range` with no parent, `a root commit`, which has no path: its line is `deploy-guard: <commit>: a root commit`), and a last line with the remedy (decision 5); **exit 2** when it can't run (not in a work tree, a failed `git`).
- **`.githooks/pre-commit`**: Git's hook contract (no arguments, a non-zero exit stops the commit); runs the guard on the index and returns its status; non-zero if the guard is missing or not executable.
- **`.githooks/pre-push`**: Git's pre-push contract (arguments: remote name and URL; standard input: one line per ref being pushed); runs `--range` over what each push adds; same missing-guard rule.
- **`.github/workflows/root.yml`**: the job `deploy-guard`, its check name the one a branch rule would require.

## Non-Functional Requirements

### Performance

- The guard lists the index once; `--range` lists one tree per non-merge commit of the range (for a pull request, a few dozen listings of a repository of a few thousand files). It adds no measurable time to a commit.

### Security

- The guards and the ignore files exist to keep the private repository's contents and address out of a public tree (ADR 0034, Context).
- No file under `deploy/` is read by this work: not by the script (Git's listing only), the specs (sandbox repositories only) or the verification (a scratch clone, never a real `deploy/`).
- The settings files add deny and ask rules and never widen what an agent may do.

### Reliability

- A failure to run the guard is exit 2, not 0. A checkout without the hooks path is caught by the CI job, which checks the whole range. The hooks never block a commit or a push that carries no offender, and removing an offender from the index is always allowed.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| A force-added file under `deploy/` is committed with the hooks set | The pre-commit hook refuses, names the path and the remedy; no commit |
| The same commit is made with `--no-verify` or without the hooks path, and pushed | The pre-push hook refuses if it is set; otherwise the commit is published and the pull request's root job fails red naming the commit |
| A file is added in one commit of a pull request and removed in the next | The root job fails, naming the first commit, and says removing it isn't enough |
| A submodule, a nested repository or a `.gitmodules` is added | Every guard refuses; removing only the gitlink still refuses on `.gitmodules` |
| `git` is missing or the folder is not a work tree | The guard exits 2 with a message; the hook exits non-zero; CI fails the step |
| A root-only pull request changes `README.md` or `NOTICE` | Only the root job runs; the app's CI doesn't |
| A root-only pull request changes `AGENTS.md`, `CLAUDE.md`, `root.yml`, the root `.dockerignore` or `.claude/settings.json` | The root job and the app's CI run (decision 5) |
| Dependabot's first run on the `docker` entry finds no dependency | Expected on my reading (decision 9); no pull request is expected |
| A checkout that is not yet moved has `config/master.key` at its root | Still ignored by the transitional block until that block is removed |

## Open Questions

Ruled (the maintainer, 2026-12-18, and the coordinator under the maintainer's delegation); none open:

- **Decision 7:** Option A, riders 1, 2 and 3 yes, rider 4 no.
- **Decision 9:** option (i): the entry as ruled, probably inert today, `app/Dockerfile` unchanged; the literal `FROM` tag is #508.
- **The pre-push hook, the range check over merge commits and unrelated history, the `.gitmodules` refusal, the five trigger paths** (decision 5): in (the coordinator).
- **AC-2.16's throwaway draft pull request** with one dummy word in `deploy/probe.txt`: allowed (the maintainer), closed unmerged, branch deleted, the red run linked.

Owed after merge, not blocking: the follow-up pull request that deletes the transitional `.gitignore` and `.dockerignore` lines and their spec lines (decisions 4 and 6); making the root job a required check (it has no filter, so no summary job is needed; a #485 maintainer step); the maintainer's checks AC-3.3, AC-3.4 and AC-4.4.

## Supersedes

Recorded here and in the specs index (both directions); spec 095 is not edited.

- **Spec 095 decision 3**, "what the root holds between this pull request and #481's": the transitional root `.gitignore` is replaced (decision 4), and the root now has an `AGENTS.md`, a `CLAUDE.md` and a `README.md`.
- **Spec 095 decision 5**, in part: the statement that a root session has no permission rules and no instructions is replaced by Story 3 and decision 1, once the ruling is made.
- **Spec 095 decision 7**, in part: the list of paths that start the app's CI (and AC-2.3, AC-4.8, which hold `APP_TRIGGERS` and the workflow's `paths` equal) gains the five paths of decision 5.
- **Spec 095 decision 11**, in part: the old-name check's root file list gains `AGENTS.md` and `CLAUDE.md`.

## Documents that change

Created: root `AGENTS.md`, `CLAUDE.md`, `README.md`, `NOTICE`, `.dockerignore`, `.claude/settings.json`, `.githooks/pre-commit`, `.githooks/pre-push`, `.githooks/deploy-guard`, `.github/workflows/root.yml`; `app/spec/githooks/deploy_guard_spec.rb`.
Changed: root `.gitignore`, `.github/dependabot.yml`, `.github/workflows/app.yml` (the two `paths` lists), `docs/repository-layout.md`; in `app/`: `CLAUDE.md` (one line), `README.md` ("Worktrees"), `lib/wyrms_hoard/worktree_setup.rb` and its spec (the custom-hooks-path note also says the `deploy/` guard stays off), `docs/architecture/release-and-deploy.md`, `docs/specs/README.md`, `.claude/rules/testing.md` (the old-name exception's list), `lib/wyrms_hoard/push_scope.rb` (`APP_TRIGGERS`), `script/old_name/check.rb` and its spec, `spec/advisory_response_spec.rb`, `spec/image_publishing_spec.rb`, `spec/project_config_spec.rb`, and, if ruled, `.claude/settings.json`.

## Out of Scope (Future Considerations)

- Per-folder licences, SPDX identifiers, a sign-off policy (#401).
- A literal `FROM` tag in the `Dockerfile` so Dependabot sees the Ruby image (decision 9, (ii)).
- A `pre-merge-commit` hook, and any attempt to un-publish a ref GitHub already holds.
- A broad `deploy/` deny in `app/.claude/settings.json`.

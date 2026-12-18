# Implementation Plan: The Thin Root and the `deploy/` Guard

**Goal:** Give the root its instructions, README, licence map, ignore files, a `deploy/` guard (one script behind a pre-commit hook, a pre-push hook and an always-run CI job), a minimal root `.claude/settings.json`, and a `docker` Dependabot entry.
**Spec:** docs/specs/096-thin-root/spec.md (v1.0.2)
**Decisions:** none new (ADR 0034 decisions 3 and 4 are the source; no ADR for this spec)
**Created:** 2026-12-18

All paths are relative to `app/` (where the session runs) unless they start with `../`, which is the repository root. A root file is written as `../AGENTS.md`.

## Global Constraints

- Every command runs from `app/`. Never read anything under a `deploy/` folder at the repository root, `.kamal/secrets`, `config/master.key`, `.env*` or `storage/`; `git grep` from the root ends with `':!app/.kamal/secrets'`. Never force-add anything under a real `deploy/`.
- Test-first: a failing example, then the code, one commit per task, Conventional Commits `type(096): …`, each ending with the line `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`. One git operation per shell call. Write commit messages to a file and use `git commit -F` (a command whose text holds "git" and then "push" triggers the pre-push hook). Stage separately from committing.
- Specs tag their type explicitly (`type: :request`, none inferred); a multi-expectation example uses `:aggregate_failures`; the guard spec is tagged `:git_sandbox` and uses `spec/support/git_sandbox.rb`. Don't write an RSpec example for a prose document (`AGENTS.md`, the README, `NOTICE`, the layout document); those are verified by reading and recorded in `verification.md`.
- New public Ruby code needs a YARD summary comment (`.claude/rules/code-documentation.md`); a YARD `{…}` goes in backticks. RuboCop runs on every edited Ruby file (a hook).
- Targeted spec runs: `bin/rspec <file>[:line]`, expected `0 failures`. Never two test runs at once, and none while a full `bin/ci` runs (the test database is shared). A full `bin/ci` needs a CI slot from the coordinator.
- Editing `.github/workflows/*`, `app/.claude/settings.json` or the root `.claude/settings.json` prompts the maintainer; the main session (not a subagent) makes those edits, writes a new file in one call, and edits an existing guarded file with one Edit call per change (T9: one in all), each after telling the coordinator its text, and waits at the prompt. Never answer a prompt, never edit permission settings by another route.
- `docs/repository-layout.md`: remove the `[#481]` tags of what this spec makes and no other tag (#482 owns `[#480]`).
- The guard script is POSIX `sh`; it never opens a file under `deploy/` and passes no pathspec to Git.

## How the new Git hooks behave for a worker in this worktree

`core.hooksPath` is `.githooks` here, so from T2 on every `git commit` and `git push` in this worktree runs the new hooks beside the Claude Code `PreToolUse` hooks in `app/.claude/settings.json` (which run first, from the command text, and are unchanged). On a clean tree the guard is silent and returns 0 after one `git ls-files -s` of a few thousand lines; `pre-push` runs the range check only on what the push adds. Neither prints on success (AC: the clean examples assert empty output), and Wave 5 records their time on this repository in `verification.md`. A worker's commit is refused only if its index holds a path under `deploy/`, a `.gitmodules` or a gitlink, which no task here stages except inside sandbox repositories; the sandbox specs run in temporary repositories with their own `core.hooksPath`, never in this worktree. A worker never works around a refusal with `--no-verify` (an `ask` rule from T9 on), and a guard failure (exit 2, a git problem) is reported, not bypassed.

## Review Focus

1. **Add-then-remove across two commits, and unrelated or subtree history, must fail the range check.** A tip-only guard lets the guard's own remedy publish the file. Pinned in T1: test cases "range: added in one commit, removed in the next" and "range: a second root commit and a subtree merge".
2. **A commit made with `git commit -a`, `git commit <path>` or `--amend` uses a temporary index.** The hook must not clear `GIT_INDEX_FILE`. Pinned in T0/T2: test cases "pre-commit: refuses under commit -a, commit <path> and --amend" and "pre-commit: a path-limited commit of another file succeeds and leaves deploy/x out".
3. **A force-push of the rewritten branch must not be blocked by the pre-push hook** (the remote tip isn't in the local repository). Pinned in T2: test case "pre-push: remote sha missing locally falls back to the new-branch range".
4. **Three lists must stay equal**: `APP_TRIGGERS` and the two `paths` of `app.yml`, now holding the five root paths. Pinned in T5: test case "app.yml filters equal APP_TRIGGERS, which hold the root paths".
5. **A guard that can't run must never read as clean.** Pinned in T1: test case "guard: exit 2 outside a work tree and on a bad revision" and in T2: "pre-push and pre-commit: a missing or non-executable guard fails the hook".

## Wave 0: Contracts and Stubs

### Task T0: The guard's contract tests and stubs

**Implements:** FR-3 | **Satisfies:** AC-2.1 to AC-2.9, AC-2.12 to AC-2.14 (as failing tests)
**Files:**
- Create: `spec/githooks/deploy_guard_spec.rb`
- Create (stub): `../.githooks/deploy-guard` (mode 100755; prints `deploy-guard: not implemented` to standard error and exits 2). **No hook stubs:** `bin/setup` sets `core.hooksPath=.githooks` in this worktree, so a `pre-commit` or `pre-push` stub that exits 2 would refuse T0's own commit and every one after it. The hook examples fail on `RepositoryRoot.path`'s "expected … in the repository root" until T2 creates the hooks. From T2 on, the real hooks guard every commit and push in this worktree.

**Interfaces:**
- Consumes: `GitSandbox#git`, `#git!`, `#new_repo` (`spec/support/git_sandbox.rb`), `RepositoryRoot.path`.
- Produces (contracts, spec Interface Contracts): `.githooks/deploy-guard` with no argument (the index), `--tree <commit>`, `--range <rev-list arguments>`; exit 0 silent when clean, 1 with `deploy-guard: [<commit>: ]<path>: <reason>` lines (reasons `under deploy/`, `a .gitmodules`, `a gitlink (mode 160000)`, `a root commit`) and a final remedy line, 2 when it can't run. `.githooks/pre-commit` (no arguments), `.githooks/pre-push <remote> <url>` with Git's lines on standard input.

**Test cases:** (each is one `it`; the names are the identifiers the later tasks cite. Every refusal example asserts the exact exit status, `eq(1)` for the guard, non-zero for Git, and that stderr names the path, and the range examples also name the commit; the exit-2 example and the missing-guard example first show a clean run passing, so a stub that always fails can't satisfy them.)
- `pre-commit: lets an ordinary file through (first commit and later)` — Given a fresh `git init` repository with the real hooks copied in and `core.hooksPath` set before its first commit, when a file is committed as the first and then as a second commit, then both succeed and neither prints anything on standard output or standard error.
- `pre-commit: refuses a force-added file under deploy/` — Given the same, when `deploy/x` is `git add -f`-ed and committed, then the exit status is non-zero, `git log` shows no new commit and stderr names `deploy/x`.
- `pre-commit: refuses under commit -a, commit <path> and --amend` — Given a tracked change and `deploy/x` force-added, when `git commit -a`, `git commit -m m deploy/x` and `git commit --amend` each run (a fresh sandbox per form), then each is refused with status non-zero and stderr naming `deploy/x`.
- `pre-commit: a path-limited commit of another file succeeds and leaves deploy/x out` — Given `deploy/x` staged and a modified tracked file `f`, when `git commit -m m f` runs, then it succeeds and `git show --stat HEAD` lists only `f` (a hook that cleared `GIT_INDEX_FILE` and read `.git/index` would wrongly refuse; this example tells it apart).
- `pre-commit: refuses another case and a file named deploy` — Given staged `Deploy/x`, then separately a file `deploy`, each commit is refused.
- `pre-commit: refuses a gitlink anywhere` — Given `git update-index --add --cacheinfo 160000,<sha>,path` at `gl` and at `app/vendor/x`, and a real nested clone added with `git add -f deploy`, each commit is refused naming the path.
- `pre-commit: refuses .gitmodules, also after the gitlink is removed` — Given a staged `.gitmodules` (and `sub/.GitModules`), refused; given the gitlink `git rm --cached` but `.gitmodules` still staged, refused.
- `pre-commit: lets an offender be removed and odd names through` — Given `deploy/x` tracked, when `git rm --cached` is committed, it succeeds; a file `deploy.txt`, `app/config/deploy.yml` and a path `foo\ndeploy/x` (newline in a folder name) commit without complaint.
- `guard: runs from a subfolder and with GIT_LITERAL_PATHSPECS=1` — Given an index holding an offender, when the script runs from `sub/` and again with `GIT_LITERAL_PATHSPECS=1`, then both exit 1 naming it; on a clean index exit 0.
- `guard: exit 2 outside a work tree and on a bad revision` — Given a clean sandbox, exit 0 (shown first); given a plain directory, exit 2; given `--range nosuchrev..HEAD`, exit 2.
- `range: added in one commit, removed in the next` — Given a branch cut from `main` whose first commit adds `deploy/x` and second removes it, when `--range main..HEAD` runs, then exit 1 naming the first commit and `deploy/x` and the text says removing it isn't enough; given a clean branch, exit 0.
- `range: a second root commit and a subtree merge` — Given a branch with an unrelated root commit, and another with `git subtree add --prefix=deploy` (or the equivalent merge of an unrelated history), when `--range` runs, then exit 1 naming the commit and, for the subtree merge, `deploy/`.
- `no hooks path: the commit goes through and the range check catches it` — Given `core.hooksPath` unset, when `deploy/x` is force-added and committed, then the commit succeeds and `--range main..HEAD` exits 1.
- `pre-push: refuses a push that adds an offender, passes clean pushes and deletions` — Given a sandbox with a bare `origin` that `main` was pushed to (so `refs/remotes/origin/main` exists and the repository's first commit isn't "new"; without it `--not --remotes` would list the first commit and refuse it as a root commit), and Git's lines for a new branch, an existing branch (`<remote sha>` present), and a deletion (`local sha` all zeros), then a bad commit in the first two is refused, a clean one and a deletion pass.
- `pre-push: remote sha missing locally falls back to the new-branch range` — Given an existing-branch line whose remote sha isn't an object of the repository, when the push adds a clean commit, then it passes; when it adds an offender, refused.
- `pre-push and pre-commit: a missing or non-executable guard fails the hook` — Given a clean commit that passes with the guard present (shown first), when the guard is deleted or `chmod 644`, then each hook exits non-zero.
- `root.yml: no path filter, least privilege, pinned and range-checking` — Given `../.github/workflows/root.yml` parsed (and its text read for the `# vN` pin comment, as `advisory_response_spec.rb`'s `pinned_uses` does), then (AC-2.9): triggers `pull_request` and `push` to `main` without `paths` or `paths-ignore`; `permissions` is `contents: read` only; every job has `timeout-minutes`; the checkout step has `fetch-depth: 0`, `persist-credentials: false` and the same `uses:` string as `../.github/workflows/app.yml`'s checkout; the SHAs reach the run step through `env:`; a step runs `.githooks/deploy-guard` and one runs it with `--range`; the file doesn't contain `bin/ci fast`.
- `modes: the three scripts are executable in the index` — Given `git ls-files -s` in the repository root for `.githooks/deploy-guard`, `.githooks/pre-commit`, `.githooks/pre-push`, then each mode is `100755` (fails until T2 has created the hooks and they are staged).

**Depends on:** nothing
**Wave:** 0

```ruby
# spec/githooks/deploy_guard_spec.rb (skeleton: the implementer writes every example named above)
require "rails_helper"
require "tmpdir"

# Drives the real .githooks/deploy-guard, pre-commit and pre-push in sandbox repositories (spec 096 decision 5).
RSpec.describe "deploy/ guard", :git_sandbox, :aggregate_failures do
  let(:dir) { File.realpath(Dir.mktmpdir) }
  let(:guard_files) do
    %w[deploy-guard pre-commit pre-push].to_h { |name| [ ".githooks/#{name}", RepositoryRoot.path(".githooks/#{name}").read ] }
  end
  let(:repo) do
    new_repo(File.join(dir, "main"), extra_files: guard_files).tap do |path|
      guard_files.each_key { |file| File.chmod(0o755, File.join(path, file)) }
      git!(path, "add", ".")
      git!(path, "commit", "-q", "-m", "hooks", "--no-verify")
      git!(path, "config", "core.hooksPath", ".githooks")
    end
  end

  after { FileUtils.remove_entry(dir) }

  def write(path, body = "x") = FileUtils.mkdir_p(File.dirname(File.join(repo, path))).then { File.write(File.join(repo, path), body) }

  it "pre-commit: refuses a force-added file under deploy/" do
    write("deploy/x")
    git!(repo, "add", "-f", "deploy/x")
    _out, err, status = git(repo, "commit", "-q", "-m", "ops")
    expect(status).not_to be_success
    expect(err).to include("deploy/x")
    expect(git!(repo, "log", "--oneline").lines.size).to eq(2)
  end
end
```

```sh
#!/bin/sh
# .githooks/deploy-guard: a stub until T1 (the shebang is the file's first line)
echo "deploy-guard: not implemented" >&2
exit 2
```

Run `bin/rspec spec/githooks/deploy_guard_spec.rb` and confirm the examples FAIL (not error on a missing file). Commit: `test(096): add the deploy/ guard's contract tests and stubs`.

## Wave 1: The guard

### Task T1: The `deploy-guard` script

**Implements:** FR-3 | **Satisfies:** AC-2.2 to AC-2.8, AC-2.14
**Files:**
- Modify: `../.githooks/deploy-guard` (replace the stub)
- Modify (if an example is added): `spec/githooks/deploy_guard_spec.rb`

**Interfaces:**
- Consumes: Git only (`git rev-parse --show-toplevel`, `git ls-files -s`, `git ls-tree -r --full-tree <commit>`, `git rev-list`, `git rev-list --max-parents=0`).
- Produces: `deploy-guard [--tree <commit> | --range <rev-list args>…]` as the spec's Interface Contracts; the listings are `<mode> <x> <y>⇥<path>` lines, matched with an optional leading quote on the path: `deploy` or `deploy/…` at the root, any case; any `.gitmodules` (any depth, any case); mode `160000` anywhere. A commit in a `--range` whose `git rev-list --max-parents=0` lists it is a `a root commit` offender. Merge commits are listed and checked. Output goes to standard error; the last line is the remedy. **POSIX `sh` traps:** capture each listing with `listing=$(git …) || exit 2` and loop over the variable (a piped `while read` hides Git's exit status, there is no `pipefail` in dash, and a flag set in a piped loop is lost); `read -r` so quoted paths keep their backslashes; match the tab with `$(printf '\t')`, `case` patterns or `awk -F`, never `\t` in `grep`; a C-quoted path can start and end with a quote, so the `.gitmodules` match allows an optional trailing `"`; end the rev-list arguments with `--` where it disambiguates (no pathspec follows it); `--range` takes several arguments (`<sha> --not --remotes`), so the script passes `"$@"` through unquoted-split-safe (index: `git rm --cached`; commit: rewrite the branch before pushing, removing the file in a later commit is not enough).

**Test cases:** the T0 examples named `guard: …` and `range: …` pass after this task (`guard: runs from a subfolder and with GIT_LITERAL_PATHSPECS=1`, `guard: exit 2 outside a work tree and on a bad revision`, `range: added in one commit, removed in the next`, `range: a second root commit and a subtree merge`); the `pre-commit:` and `pre-push:` examples and `modes` stay red until T2. Add a direct-script example for each offender kind in the index (path, case, gitlink, `.gitmodules`, `deploy.txt` allowed, a newline in a folder name allowed) if T0 drove them only through the hook.
**Depends on:** T0
**Wave:** 1

### Task T2: The `pre-commit` and `pre-push` hooks

**Implements:** FR-3 | **Satisfies:** AC-2.1 to AC-2.6, AC-2.12, AC-2.13
**Files:**
- Create: `../.githooks/pre-commit`, `../.githooks/pre-push` (mode 100755, `git add --chmod=+x`)

**Interfaces:**
- Consumes: `deploy-guard` (T1) with no argument and with `--range`.
- Produces: `pre-commit` (no arguments): runs `"$(dirname "$0")/deploy-guard"` and returns its status, **non-zero if the guard is missing or not executable**; doesn't touch `GIT_INDEX_FILE` or any `GIT_*` variable. `pre-push <remote> <url>`: reads `<local ref> <local sha> <remote ref> <remote sha>` from standard input; skips a deletion (local sha all zeros); for an existing branch whose remote sha is an object of the repository runs `deploy-guard --range <remote sha>..<local sha>`; for a new branch, **and when the remote sha isn't an object here**, runs `deploy-guard --range <local sha> --not --remotes`; exits non-zero on the first refusal; same missing-guard rule; inside the read loop run the guard with `</dev/null` so it can't consume the lines. From this commit the hooks guard every commit and push in this worktree.

**Test cases:** the T0 examples `pre-commit: …`, `no hooks path: …`, `pre-push: …` `pre-push and pre-commit: a missing or non-executable guard fails the hook` and `modes` all pass.
**Depends on:** T1
**Wave:** 1

Run `bin/rspec spec/githooks/deploy_guard_spec.rb` after each task (after T1 the `guard:` and `range:` examples are green; after T2 everything but `root.yml: …`); commits: `feat(096): add the deploy/ guard script`, `feat(096): add the pre-commit and pre-push hooks that run it`.

### Task T3: The root CI job

**Implements:** FR-3 | **Satisfies:** AC-2.9
**Files:**
- Create: `../.github/workflows/root.yml` (main session; prompts the maintainer; text sent to the coordinator first)

**Interfaces:**
- Consumes: `deploy-guard` with no argument and with `--range`; the checkout pin string of `../.github/workflows/app.yml`.
- Produces: workflow `Root` with the single job `deploy-guard` on `ubuntu-latest`: `on: pull_request` and `on: push: branches: [ main ]`, neither with a path filter; `permissions: contents: read`; `timeout-minutes: 5`; a checkout (`fetch-depth: 0`, `persist-credentials: false`, the same pinned `uses:` as `app.yml`); step "Guard the tip" runs `.githooks/deploy-guard`; step "Guard the range" has `env:` `BASE` and `HEAD` set from `github.event.pull_request.base.sha` and `.head.sha` for a pull request and from `github.event.before` and `github.sha` for a push, and runs `.githooks/deploy-guard --range "$BASE..$HEAD"` unless `BASE` is all zeros **or isn't an object of the clone** (a force-push to `main` drops it; the step prints a notice and skips, the tip check having run). Checked before T1: the repository tracks no gitlink and no `.gitmodules` today, so the tip step can't go red on its first run.

**Test cases:** `root.yml: no path filter, least privilege, pinned and range-checking` (T0) passes.
**Depends on:** T0
**Wave:** 1

Commit: `ci(096): add the always-run root job that runs the deploy/ guard`.

## Wave 2: Ignore files, trigger lists, the old-name check, Dependabot

### Task T4: The root `.gitignore` and `.dockerignore`

**Implements:** FR-2 | **Satisfies:** AC-2.10, AC-2.11
**Files:**
- Modify: `../.gitignore` (two blocks: permanent, then the transitional one with its removal condition in the header)
- Create: `../.dockerignore` (the entries of spec decision 6)
- Modify: `spec/project_config_spec.rb` (examples)

**Interfaces:**
- Consumes: `git_ignored?` and `RepositoryRoot` as `project_config_spec.rb` uses them.
- Produces: nothing a later task consumes.

**Test cases:**
- `root .gitignore ignores deploy/, the worktrees, local settings, .env and tool state` — Given the root file, when `git check-ignore` is asked about `deploy/anything`, `.claude/worktrees/x/Gemfile`, `.claude/settings.local.json`, `.env`, `.superpowers/x` and `.sdd/x`, then each is ignored (only `deploy/anything` fails on today's file, so the example fails first on that).
- `root .gitignore still ignores the leftovers of an unmoved checkout` — `config/master.key`, `storage/x.sqlite3`, `tmp/local_secret.txt` are ignored.
- `root .dockerignore lists deploy/, .git/, .claude/, .env*, the app's and the leftovers' secret paths` — Given the file, each entry of decision 6 is a line.

**Depends on:** Wave 0
**Wave:** 2

Commit: `chore(096): the root .gitignore and .dockerignore`.

### Task T5: The root paths join the app's CI triggers

**Implements:** FR-3 | **Satisfies:** AC-2.15
**Files:**
- Modify: `lib/wyrms_hoard/push_scope.rb` (`APP_TRIGGERS`), `spec/image_publishing_spec.rb`, `spec/lib/wyrms_hoard/push_scope_spec.rb` (read it; adjust only what the new entries change)
- Modify: `../.github/workflows/app.yml` (the two `paths` lists only; main session; prompts; the exact diff goes to the coordinator first)

**Interfaces:**
- Consumes: nothing new.
- Produces: `WyrmsHoard::PushScope::APP_TRIGGERS` in exactly this order: `app/**`, `.ruby-version`, `LICENSE`, `.gitignore`, `.dockerignore`, `AGENTS.md`, `CLAUDE.md`, `orca.yaml`, `.worktreeinclude`, `.githooks/**`, `.claude/settings.json`, `.github/dependabot.yml`, `.github/workflows/app.yml`, `.github/workflows/serial.yml`, `.github/workflows/advisory-audit.yml`, `.github/workflows/ghcr-cleanup.yml`, `.github/workflows/root.yml`, `docs/north-star.md`, `docs/roadmap.md`; the same order in `app.yml`'s `pull_request.paths` and `push.paths`. Update the constant's comment.

**Test cases:**
- `app.yml filters equal APP_TRIGGERS, which hold the root paths` — Given the workflow parsed, when `pull_request.paths` and `push.paths` are read, then both `eq` `APP_TRIGGERS` and `APP_TRIGGERS` includes `.github/workflows/root.yml`, `.claude/settings.json`, `.dockerignore`, `AGENTS.md`, `CLAUDE.md`.
- `a branch that changes only AGENTS.md triggers the app's CI` (`push_scope_spec`) — Given the changed path `AGENTS.md`, when the scope is computed, then the trigger matcher matches it; and a branch changing only `README.md` or `NOTICE` matches none.

**Depends on:** Wave 0
**Wave:** 2

Commit: `ci(096): the root files the app's checks read start the app's CI`.

### Task T6: The old-name check reads the root instructions

**Implements:** FR-1 | **Satisfies:** AC-1.7
**Files:**
- Modify: `script/old_name/check.rb` (`ROOT_FILES`, and its header comment and the `ROOT_FILES` comment, which list the root files), `spec/script/old_name/check_spec.rb`, `.claude/rules/testing.md` (the exception sentence names the root `AGENTS.md` and `CLAUDE.md`)

**Interfaces:**
- Consumes: the check's existing second pass over `ROOT_FILES`.
- Produces: `OldName::ROOT_FILES` includes `AGENTS.md` and `CLAUDE.md` (paths relative to the repository root).

**Test cases:**
- `flags the old name in the root AGENTS.md` — Given a sandbox root with `AGENTS.md` holding a form of the old name, when the check runs, then it fails naming `AGENTS.md`.
- `flags the old name in the root CLAUDE.md` — same for `CLAUDE.md`.
- `passes when neither holds it` — Given both clean, then it passes.

**Depends on:** Wave 0
**Wave:** 2

Commit: `feat(096): the old-name check reads the root's agent instructions`.

### Task T7: The `docker` Dependabot entry

**Implements:** FR-5 | **Satisfies:** AC-4.1, AC-4.2
**Files:**
- Modify: `../.github/dependabot.yml` (not a workflow; no prompt), `spec/advisory_response_spec.rb`

**Interfaces:**
- Consumes: `update_for(ecosystem)` in the spec.
- Produces: the `docker` entry `directory: "/app"`, `labels: ["app"]`, `schedule.interval: weekly`, `open-pull-requests-limit: 10`, with a comment saying Dependabot is expected to see no image in today's `Dockerfile` (an `ARG`-built tag; a reading of its parser) and that a Ruby bump would be red against the `RUBY_VERSION` guard.

**Test cases:**
- `watches the container base images from app/ with the app label` — Given the config, when the `docker` entry is read, then it equals `{ "package-ecosystem" => "docker", "directory" => "/app", "labels" => ["app"], "schedule" => { "interval" => "weekly" }, "open-pull-requests-limit" => 10 }`, and the `bundler` and `github-actions` examples still pass unchanged.

**Depends on:** Wave 0
**Wave:** 2

Commit: `chore(096): watch the container base images with Dependabot`.

## Wave 3: Settings and the worktree note

### Task T8: The root `.claude/settings.json`

**Implements:** FR-4 | **Satisfies:** AC-3.1, AC-3.2, AC-3.7
**Files:**
- Create: `../.claude/settings.json` (main session; prompts; the whole text goes to the coordinator first)
- Modify: `spec/project_config_spec.rb` (examples)

**Interfaces:**
- Consumes: `app/.claude/settings.json`'s credential `Read` denies, read in the spec to hold the root's equal.
- Produces: the root file of spec decision 7, Option A with riders 1 and 2 (rider 3 is T9's; rider 4, `./deploy/**`, is ruled no and is not in the file): `deny` (`Read(p)` and `Edit(p)` for each path of the Option A list), `Read` credential denies identical to the app file's, `ask` with `Edit(//**/.github/workflows/**)`, `Edit(//**/.claude/settings*.json)`, and the five rider-2 `Bash` rules; no `allow`, no `hooks`.

**Test cases:**
- `root settings deny the secrets, the leftovers and the worktree copies, and leave deploy/ readable` — Given the parsed root file, then `deny` includes `Read(p)` and `Edit(p)` for each of `./app/config/master.key`, `./app/config/credentials/*.key`, `./app/.kamal/secrets*`, `./app/.env*`, `./app/storage/**`, `./app/tmp/local_secret.txt`, `./config/master.key`, `./config/credentials/*.key`, `./.env*`, `./storage/**`, `./tmp/local_secret.txt`, `./.claude/worktrees/*/app/config/master.key` and `./.claude/worktrees/*/app/tmp/local_secret.txt`; and no `deny` entry names `deploy`.
- `root settings ask before a workflow or a settings edit and before getting past the guard` — `ask` includes the workflow rule, `Edit(//**/.claude/settings*.json)` and the five rider-2 rules.
- `root settings have no allow list and no hooks, and carry the credential denies` — Given the parsed root file, then it has neither key and its `deny` includes `Read(*.sqlite3)`, `Read(*.sqlite3-wal)`, `Read(*.sqlite3-shm)`, `Read(*.pem)`, `Read(*.key)`, `Read(*.p12)`, `Read(~/.ssh/**)`, `Read(~/.aws/**)`, `Read(~/.gem/credentials)` and `Read(~/.config/gh/hosts.yml)`.

**Depends on:** Wave 0 (it shares `spec/project_config_spec.rb` with T4, so it follows it in order)
**Wave:** 3

Commit: `feat(096): give a session at the root deny rules on the secrets`.

### Task T9: The app settings riders

**Implements:** FR-4 | **Satisfies:** AC-3.4 to AC-3.6
**Files:**
- Modify: `.claude/settings.json` (**one** Edit call: the end of the `ask` list and the start of the `deny` list are adjacent, so riders 1, 2 and 3 are one replacement; every settings edit prompts the maintainer now that rider 1 is in place, so the coordinator is told before it), `spec/project_config_spec.rb`

**Interfaces:**
- Consumes: T8's root file.
- Produces: in `app/.claude/settings.json`: `ask` gains `Edit(//**/.claude/settings*.json)` (rider 1) and the five rider-2 `Bash` rules; `deny` gains `Read(./tmp/local_secret.txt)` and `Edit(./tmp/local_secret.txt)` (rider 3). Nothing else changes.

**Test cases:**
- `both settings files ask before editing a settings file` — Given both parsed, then both `ask` lists include `Edit(//**/.claude/settings*.json)`.
- `both settings files ask before committing or pushing past the guard` — both include the five rider-2 rules.
- `the app's settings deny the second worktree secret` — `deny` includes `Read(./tmp/local_secret.txt)` and `Edit(./tmp/local_secret.txt)`.

**Depends on:** T8
**Wave:** 3

Commit: `feat(096): ask before a settings edit or a commit past the guard; deny local_secret.txt`.

### Task T10: The worktree setup note names the guard

**Implements:** FR-3 | **Satisfies:** AC-2.12 (documentation of the unset path)
**Files:**
- Modify: `lib/wyrms_hoard/worktree_setup.rb` (`enable_worktree_hooks`'s custom-hooks-path note), `spec/lib/wyrms_hoard/worktree_setup_spec.rb`, `README.md` (the "Worktrees" section)

**Interfaces:**
- Consumes: `WyrmsHoard::WorktreeSetup#enable_worktree_hooks`.
- Produces: the note reads `Note: core.hooksPath is already <path>; automatic worktree setup and the deploy/ guard were not enabled.`; the README says `core.hooksPath` also turns on the `deploy/` guard and a custom path leaves it off. Update the method's YARD comment if it describes the note.

**Test cases:**
- `the custom hooks path note says the deploy/ guard is off too` — Given a checkout with `core.hooksPath` set to another folder, when `enable_worktree_hooks` runs, then a message includes `not enabled` and `deploy/ guard`.

**Depends on:** Wave 0
**Wave:** 3

Commit: `docs(096): the custom hooks path note names the deploy/ guard`.

## Wave 4: The documents

### Task T11: Root documents and the app pointer

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-1.2, AC-1.4, AC-1.5, AC-1.6
**Files:**
- Create: `../AGENTS.md`, `../CLAUDE.md` (a symbolic link to `AGENTS.md`, spec PATCH 1.0.2: the `@AGENTS.md` import did not load in a headless session), `../README.md`, `../NOTICE`
- Modify: `CLAUDE.md` (one pointer line to the root `AGENTS.md`, placed after the line that points at the layout document)

**Interfaces:** none (prose). Content is spec decisions 1 to 3, with the six points, the README's contents and `NOTICE`'s statements named there; the figures of the spec's AC text are the checklist. `AGENTS.md` is at most 60 lines and names no Rails, RSpec or tool of one side; `NOTICE` adds no copyright line or SPDX identifier and decides nothing of #401.

**Test cases:** none in RSpec (prose); verified by reading, each AC recorded in `verification.md`. The old-name check (T6) and `bin/ci checks` must pass with the files in place. **Right after this task and before T12:** AC-1.3, an interactive and a `claude -p` session started in `app/`, each asked what the root `AGENTS.md` says about `deploy/`; if the headless one can't, PATCH the spec to a symlink first (spec decision 1).

**Depends on:** T6
**Wave:** 4

Commit: `docs(096): root AGENTS.md, CLAUDE.md, README and the NOTICE licence map`.

### Task T12: Layout document, area doc and the specs index

**Implements:** FR-1 | **Satisfies:** AC-1.8, AC-4.3
**Files:**
- Modify: `../docs/repository-layout.md` (the `[#481]` tags in path columns and comments, and rows; the issue links `([#481](…))` in prose stay, the `.claude/` row and "What belongs at the root" line, CI list and `APP_TRIGGERS` sentence, the Dependabot `docker` row and the corrected sentence, the `deploy/` section's pre-push hook and limits), `docs/architecture/release-and-deploy.md` (the root job, the hooks and the guard with its limits, source: spec 096; and the lines this change makes stale, found by reading the file: the Scope list of root paths, the old-name check invariant that names `ROOT_FILES`, the `APP_TRIGGERS` invariant and its Named constants row, "Dependabot covers gems and GitHub Actions, not the base image", and the sentence that a root session has no deny rule on the secrets; add 096 to its Sources), `docs/specs/README.md` (a row for 096; spec 095's row's "Superseded by" gets the four supersessions of this spec (095 decisions 3, 5, 7 and 11); read the row #507 changed first)

**Interfaces:** none (prose).
**Test cases:** none in RSpec; verified by reading. `bin/ci checks` (YARD, the docs checks) passes.
**Depends on:** T3, T5, T6, T7, T8, T10, T11
**Wave:** 4

Commit: `docs(096): update the layout document, the area doc and the specs index`.

## Wave 5: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 5

- Time `.githooks/deploy-guard` on this repository's index and a `--range` of this branch against `origin/main`, and record both in `verification.md` (expected: well under a second).
- Targeted: `bin/rspec spec/githooks spec/project_config_spec.rb spec/advisory_response_spec.rb spec/image_publishing_spec.rb spec/lib/wyrms_hoard spec/script/old_name` passes; then `bin/ci checks` (ask for a CI slot first), then the full `bin/ci` through the push hook (a slot), expected all green.
- AC-1.3 was run after T11; record it.
- AC-2.16: the hook's refusal from a scratch clone, then the throwaway draft pull request (maintainer told first about the permanent `refs/pull` ref), red run linked, closed unmerged, branch deleted.
- Record every AC's evidence in `verification.md`; list the maintainer's checks (AC-3.3, AC-3.4, AC-4.4) and the owed follow-ups.
- Implementation review (`sdd-review` Mode B, Opus, read-only) under `## Implementation review` with the verdict first, and `evidence.md` (**Status:** PASS); then `session-wrap` and `distill-feature` (digest to the coordinator before committing); push with a slot; draft pull request saying `Closes #481`, linking issue #508 (the literal `FROM` tag, spec decision 9) and saying it is a pull request that needs both a root file and a side; CI green with the root job; `gh pr ready`.
- Commit: `docs(096): verification and evidence`.

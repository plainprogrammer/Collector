# Implementation Plan: The Rails App Moves into `app/`, and Every Path Follows

**Goal:** Move the app into `app/` in one pure-rename commit and give every reader of a path (workflows, hooks, scripts, guards, specs, documents) its new place, so `bin/ci` passes from `app/` and CI is green.
**Spec:** docs/specs/095-move-app-into-app/spec.md (v0.3.1)
**Decisions:** docs/adr/0034-the-repository-is-a-monorepo-in-place.md; docs/repository-layout.md. No new ADR: the choices follow from ADR 0034 (the next free number, 0035, stays free).
**Created:** 2026-12-17

## Global Constraints

- Paths in this plan are **today's** paths up to the move commit (task T7) and **app-relative** (`app/` implied, "from `app/`") after it. Tasks T8 to T27 run in a session started in `app/` of this worktree (spec decision 4), where the commands are written as `bin/rspec …` from `app/`; a repository-root path is written with a leading `../` or named "root".
- One task is one commit, Conventional Commits, each ending with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`; one git operation per shell call; a commit message goes in a file and `git commit -F` (a Bash command that holds `git` and then `push` triggers the pre-push hook); never rebase once pushed, never force-push, never `git stash`, `git reset`, `git checkout` on files.
- No code without a failing test where a test can exist (the task names the red spec). For configuration and the move itself, the task names the check that is red before and green after.
- Never read `.kamal/secrets`, `config/master.key`, `config/credentials*`, `.env*` or `storage/`; every `git grep` ends with the pathspec `':!.kamal/secrets'` before the move and `':!app/.kamal/secrets'` after it.
- Suite commands: a targeted spec `bin/rspec <file>[:line]` (no slot needed); the whole gate `bin/ci` (a **CI slot** from the coordinator first, "slot released" with the SHA and result afterwards); `bin/ci fast` for loops. Expected: `bin/ci` ends with every step passing and "0 failures".
- Every edit of `.claude/settings.json` is a prompt for the maintainer: before it the exact old and new text goes to the coordinator, who answers "go"; the worker never answers a prompt. Never change a guarded file by another route. Edits to `config/deploy*.yml` also prompt, and none is planned.
- A new or changed public class, module or method in `app/models/`, `app/helpers/`, `lib/` or `spec/support/` has a YARD summary (`.claude/rules/code-documentation.md`); no collectible's name in a core file's comment.
- No always-run summary job; release tags stay `vX.Y.Z`; the root files of #481 (`AGENTS.md`, root `CLAUDE.md`/`README.md`, `NOTICE`, root `.dockerignore`, `deploy/` guard) are not touched; the root `.gitignore` is the one transitional exception (T7).
- Writes outside the session's folder prompt (spec decision 5: a Claude Code session in `app/` asks before it edits `../…`), and `git mv`/`mkdir` are not on the allow list. An implementer subagent can't answer a prompt, so the tasks that write to the repository root or under `.claude/` (T3 and T4 edit `.claude/hooks/*`, which Claude Code may protect with a prompt; T9, T10, T11, T15, T21, T22, T23, T24), the move (T7), the copy of `LICENSE` (T12) and the clone-and-pull procedure (T25: `git clone` and `bin/setup --skip-server` in a scratch folder, with network use) are done by the supervising worker, who tells the coordinator before the first of them so the maintainer expects the prompts; everything else (`app/…`) goes to implementers.
- Implementers (Sonnet) get 2 to 4 consecutive tasks, test first, one commit per task; the move commit (T7) and every settings edit are made by the supervising worker, not a subagent. Reviews are read-only Opus subagents (plan review, implementation review).

## Review Focus

1. **The move stays pure.** One non-rename in the move commit loses `--follow` and blame for ever. Pinned in T7: check "every line of `git diff --cached --name-status -M100%` is `R100`" before the commit, and AC-1.1's command after.
2. **The push gate goes silent or wrong in either layout.** A hook that skips `bin/ci` for a filtered path, or blocks every push, breaks the gate before and after the move. Pinned in T3: test cases "runs app/bin/ci from app/ for a checkout in the new layout" and "runs bin/ci at the root for the old layout"; in T2: "new layout: a root-only doc runs nothing".
3. **A guard that goes inert after the move.** The migration guard, the old-name check, `bin/setup` and the post-checkout hook still pass while reading nothing. Pinned in T17 ("a tag in the old layout, a head in the new: counts the tag's migrations (not zero)"), T18 ("the old name in a root workflow fails and names the file"), T14 ("reads .worktreeinclude from the repository root and copies app/config/master.key into the worktree's app/") and T15 ("post-checkout runs app/bin/setup from app in a new worktree").
4. **The workflow runs where it must, and a release tag still runs it.** Pinned in T10: "the push trigger keeps the release tags beside paths", "its paths equal PushScope::APP_TRIGGERS for pull_request and push" and "every setup-ruby step reads the root .ruby-version".
5. **The image is complete.** The build context `app/` has no `LICENSE`. Pinned in T12: "app/LICENSE equals the root LICENSE" and in T13: "the smoke script asserts /rails/LICENSE".

## Wave 0: Contracts and Stubs

### Task T0: Contracts for the layout helper, the repository-root helper and the trigger list

**Implements:** FR-2 (decision 11) | **Satisfies:** AC-4.7, AC-4.6, AC-4.8
**Files:** `lib/wyrms_hoard/repository_layout.rb` (stub), `spec/lib/wyrms_hoard/repository_layout_spec.rb`, `spec/support/repository_root.rb` (stub; `rails_helper` requires every file under `spec/support/`), `spec/repository_root_spec.rb` (the two `RepositoryRoot` examples; outside `spec/support/` so they are registered once), `spec/lib/wyrms_hoard/push_scope_spec.rb` (the trigger examples, failing)
**Interfaces:**
- Consumes: nothing.
- Produces: `WyrmsHoard::RepositoryLayout.of(repo, ref)`, `.of_checkout(dir)`, `WyrmsHoard::RepositoryLayout::Unknown`; `RepositoryRoot.dir`, `RepositoryRoot.path(*parts)`; `WyrmsHoard::PushScope::APP_TRIGGERS`, `.triggers_app?(paths, layout: "app/")` (a superset of the spec's `triggers_app?(paths)`: a call with one argument is the spec's).

**Test cases:**
- `of returns app/ for a commit that holds app/Gemfile` — Given a sandbox repository whose commit has `app/Gemfile` and no `Gemfile`, when `of(repo, "HEAD")`, then `"app/"`.
- `of returns "" for a commit that holds Gemfile at its root` — Given a commit with `Gemfile` only, when `of`, then `""`.
- `of raises Unknown for a commit with neither` — Given a commit with `README` only, when `of`, then `WyrmsHoard::RepositoryLayout::Unknown`.
- `of_checkout answers from the working tree` — Given a directory with `app/bin/ci`, then `"app/"`; with `bin/ci`, `""`; with neither, `Unknown`.
- `triggers_app? matches GitHub's globs the way the workflow does` — Given layout `"app/"`, then `app/app/models/lot.rb`, `app/.claude/settings.json`, `app/.gitignore`, `.githooks/post-checkout`, `.ruby-version`, `docs/north-star.md` match and `docs/repository-layout.md`, `site/index.html` don't.
- `triggers_app? is true for every path in the old layout` — Given layout `""`, then any path matches.
- `RepositoryRoot.dir is the repository root as a directory` — Given the repository, then it is `Rails.root` in today's layout and the parent of `Rails.root` once the app is in `app/` (the same example holds on both sides of the move).
- `RepositoryRoot.path raises with the path it looked for` — Given a missing file, then it raises naming the absolute path.

**Depends on:** nothing
**Wave:** 0

```ruby
# lib/wyrms_hoard/repository_layout.rb (stub: every method raises NotImplementedError)
module WyrmsHoard
  module RepositoryLayout
    Unknown = Class.new(StandardError) # a summary comment is written in T1 (the comment ratchet judges it)
    def self.of(repo, ref) = raise(NotImplementedError)        # => "app/" | ""
    def self.of_checkout(dir) = raise(NotImplementedError)     # => "app/" | ""
  end
end

# spec/support/repository_root.rb (stub)
module RepositoryRoot
  def self.dir = raise(NotImplementedError)                    # => Pathname
  def self.path(*parts) = raise(NotImplementedError)           # => Pathname, raises when missing
end

# lib/wyrms_hoard/push_scope.rb (stub additions)
APP_TRIGGERS = [].freeze
def self.triggers_app?(paths, layout: "app/") = raise(NotImplementedError)
```

Run `bin/rspec spec/lib/wyrms_hoard/repository_layout_spec.rb spec/repository_root_spec.rb spec/lib/wyrms_hoard/push_scope_spec.rb` and confirm the new examples FAIL. Commit: `test(095): add contract tests for the layout helper and the trigger list`.

## Wave 1: Code that must work in both layouts, before the move (group c)

### Task T1: `RepositoryLayout`, `RepositoryRoot` and their place outside the image

**Implements:** FR-2 | **Satisfies:** AC-4.7
**Files:**
- Modify: `lib/wyrms_hoard/repository_layout.rb`, `spec/support/repository_root.rb`, `spec/support/git_sandbox.rb` (`new_repo(dir, extra_files: {}, app: false)`: with `app: true` the default files go under `dir/app/` and `.worktreeinclude` stays at `dir` with the repository-relative entries `app/config/master.key` and `app/tmp/local_secret.txt`; a caller's `extra_files` keys are repository-relative), `config/application.rb` (`wyrms_hoard/repository_layout.rb` joins the `autoload_lib(ignore:)` list, as `push_scope.rb` is: a development file required by path), `.dockerignore` (a line `/lib/wyrms_hoard/repository_layout.rb`, beside `push_scope.rb`'s), `bin/image-smoke` (the `for path in` list gains `lib/wyrms_hoard/repository_layout.rb`), `spec/image_publishing_spec.rb` (the example that reads those lines)

**Interfaces:**
- Consumes: T0's stub.
- Produces: `RepositoryLayout.of(repo, ref) -> String` ("app/" or ""; runs `git -C repo cat-file -e "<ref>:app/Gemfile"` then `"<ref>:Gemfile"` with the `GIT_*` variables cleared, as `PushScope::GIT_ENV` does); `RepositoryLayout.of_checkout(dir) -> String` (`app/` when `dir/app/Gemfile` or `dir/app/bin/ci` is a file, `""` when `dir/Gemfile` or `dir/bin/ci` is); both raise `Unknown` with the ref or directory named. Standard library only; YARD summary and `@raise`, and a summary comment on `RepositoryLayout::Unknown` (YARD registers it as a class, which the comment ratchet judges); header comment says it is development tooling left out of the image and required by path. `RepositoryRoot.dir -> Pathname` is `Rails.root.parent` when `Rails.root.parent/.git` exists and `Rails.root/.git` does not, else `Rails.root` (it works in both layouts, so the pre-move push stays green); `RepositoryRoot.path(*parts) -> Pathname` raises `"expected <absolute path> in the repository root"` when the file or folder is missing; YARD summaries.

**Test cases:**
- The T0 cases, now passing (`spec/repository_root_spec.rb` included).
- `new_repo(app: true) places .worktreeinclude at the root and the app under app/` — Given the option, then `dir/app/bin` exists, `.worktreeinclude` is at `dir`, and its entries start with `app/`.
- `the image keeps it out` — Given `.dockerignore` and `bin/image-smoke`, then both name `lib/wyrms_hoard/repository_layout.rb` (the existing example's list grows by one).
- `of ignores the GIT_* variables of an enclosing hook` — Given `GIT_DIR` set to another repository, when `of` runs, then it reads the repository named.

**Implements:** FR-2 | **Satisfies:** AC-4.7
**Depends on:** T0
**Wave:** 1

### Task T2: `PushScope` classifies by layout and knows the trigger list

**Implements:** FR-2 (decision 11) | **Satisfies:** AC-4.3, AC-4.8
**Files:**
- Modify: `lib/wyrms_hoard/push_scope.rb`, `spec/lib/wyrms_hoard/push_scope_spec.rb`

**Interfaces:**
- Consumes: `RepositoryLayout.of_checkout`.
- Produces: `PushScope::APP_TRIGGERS -> Array<String>` in GitHub's syntax: `app/**`, `.ruby-version`, `LICENSE`, `orca.yaml`, `.worktreeinclude`, `.githooks/**`, `.github/dependabot.yml`, `.github/workflows/app.yml`, `.github/workflows/serial.yml`, `.github/workflows/advisory-audit.yml`, `.github/workflows/ghcr-cleanup.yml`, `docs/north-star.md`, `docs/roadmap.md`; `PushScope.triggers_app?(paths, layout:) -> Boolean` (a `dir/**` is matched as `dir/**/*` with `File::FNM_PATHNAME | File::FNM_DOTMATCH`; layout `""` is true for any non-empty list); `PushScope.documentation?(path, layout: "app/")` and `.documentation_only?(paths, layout: "app/")` (one default, `"app/"`, for all three methods; the old layout is asked for explicitly) (layout `"app/"`: documentation is `docs/` or `app/docs/` or a `.md` outside `NEW_CODE_DIRS` = `app/app/ app/bin/ app/config/ app/db/ app/lib/ app/script/ app/spec/ app/vendor/`, except `app/docs/export-format/`, `app/.claude/hooks/`, `app/.claude/settings.json`, `app/.claude/settings.local.json`); `.decide(command, directory:, current_branch:, classifier: PushScope) -> [Array<String>|nil, String]` (nil arguments = run nothing, the reason says why; the layout comes from `of_checkout(directory)`, an `Unknown` runs the full `bin/ci`). `push_scope.rb` requires `repository_layout` by path (the hook loads it outside Rails). The old constants `CODE_DIRS`, `EXCLUDED_DIRS`, `EXCLUDED_FILES` keep their values for the old layout. Comments updated (spec 035 decision 3 now names two layouts).

**Test cases:**
- `old layout: lib/x.rb is a full run, docs/export-format/x.md is not documentation, docs/adr/0001-x.md is` — Given layout `""` examples from AC-4.3, then as stated.
- `new layout: docs-only branch` — Given layout `"app/"` and `app/docs/specs/x.md`, `docs/repository-layout.md`, then documentation-only; with `app/docs/export-format/x.md`, `app/.claude/hooks/x.rb`, `app/.claude/settings.json` or `app/app/x.rb` added, not.
- `new layout: a root-only doc runs nothing` — Given a sandbox in the new layout whose branch changes only `docs/repository-layout.md`, when `decide` with a plain push, then arguments `nil` and a reason naming "no path the app's CI reads".
- `new layout: a documentation change under app/docs runs checks` — then `["checks"]`.
- `new layout: a root workflow of the app runs the full bin/ci` — `.github/workflows/app.yml` changed, then `[]`.
- `new layout: a site workflow runs nothing` — `.github/workflows/site.yml` changed, then `nil`.
- `the existing sandbox examples gain a Gemfile and bin/ci` — Given `spec/lib/wyrms_hoard/push_scope_spec.rb`'s sandbox (built by `new_repo`, which writes neither), then its `extra_files` add an empty `Gemfile` and `bin/ci` so its layout is the old one and today's examples keep their meaning; the `Unknown` rule is never weakened to keep them green, and the example whose stand-in classifier's `documentation_only?(_paths)` takes one argument is given the new keyword.
- `unknown layout runs the full bin/ci` — Given a sandbox with neither `Gemfile` nor `bin/ci`, then `[]` with a reason.

**Implements:** FR-2 | **Satisfies:** AC-4.3, AC-4.8
**Depends on:** T1
**Wave:** 1

### Task T3: The pre-push hook picks `bin/ci` by layout and honours "run nothing"

**Implements:** FR-2 | **Satisfies:** AC-3.6
**Files:**
- Modify: `.claude/hooks/pre_push_ci.rb`, `spec/config/ci_definition_spec.rb` (its `pre_push_ci.rb` sandbox examples), `lib/wyrms_hoard/push_scope.rb` (comment only)

**Interfaces:**
- Consumes: `PushScope.decide` from T2; `RepositoryLayout::Unknown`.
- Produces: the hook script's order: `app/bin/ci` executable in the checkout, else `bin/ci` executable, else exit 0 (spec 035 FR-4); runs it with `chdir:` the folder that holds `bin/`; a `nil` argument list from `decide` prints "Pre-push: no path the app's CI reads changed; skipping bin/ci" and exits 0; the header comment says so.

**Test cases:**
- `runs app/bin/ci from app/ for a checkout in the new layout` — Given a sandbox with an executable stub `app/bin/ci`, a feature branch changing `app/lib/x.rb`, when a plain push runs, then the stub prints `pwd` ending in `/app`, exit 0.
- `runs bin/ci at the root for the old layout (the existing examples, unchanged)`.
- `skips a new-layout branch that changed only root docs` — then stderr names the skip and no `STUB`.
- `exits 0 for a checkout with no bin/ci` — as the existing example.
- `blocks when the script is missing` — the settings command's own rule, asserted on the command text (existing example).
- `a stub failure still blocks (exit 2)` in both layouts.

**Implements:** FR-2 | **Satisfies:** AC-3.6
**Depends on:** T2
**Wave:** 1

### Task T4: `session-start.sh` finds `.ruby-version` in a parent folder

**Implements:** FR-2 (decision 6) | **Satisfies:** AC-3.4
**Files:**
- Modify: `.claude/hooks/session-start.sh`, `spec/claude/hooks/session_start_spec.rb`

**Interfaces:**
- Consumes: nothing.
- Produces: a shell function `find_ruby_version` (project folder, then each parent, stopping at the first folder that holds `.git`, file or directory; prints the file's path, or nothing), used by the local branch (`wanted=`) and the cloud branch (`RUBY_VERSION=`, `pinned=`); with none found the local branch exits 0 and the cloud branch stops with a clear message.

**Test cases:**
- `finds .ruby-version in the repository root from a project in app/` — Given a sandbox `repo/` with `.git`, `.ruby-version` (ruby-4.0.7) and `repo/app/` holding `script/worktree/with_mise`, a fake mise, `CLAUDE_PROJECT_DIR=repo/app`, then the env file gets the PATH line (the existing local example, run from `app/`).
- `uses the nearest file` — Given both `repo/app/.ruby-version` and `repo/.ruby-version`, then `repo/app`'s.
- `does not walk past the repository root` — Given a `.ruby-version` above the `.git` folder only, then the hook exits 0 and writes nothing.
- `with none found it exits 0 and changes nothing` — as the existing case.
- the existing examples pass unchanged.

**Implements:** FR-2 | **Satisfies:** AC-3.4
**Depends on:** T0
**Wave:** 1

### Task T5: The pre-commit hook passes `bin/rubocop` paths relative to the project folder

**Implements:** FR-2 (decision 5) | **Satisfies:** AC-3.5
**Files:**
- Create: `spec/claude/hooks/pre_commit_spec.rb`
- Modify: `.claude/settings.json` (**one Edit call, a maintainer prompt**)

**Interfaces:**
- Consumes: nothing.
- Produces: in the first `PreToolUse` command, `git diff --cached --name-only` and `git diff --name-only` become `git diff --cached --relative --name-only` and `git diff --relative --name-only`; nothing else in the file changes. The exact old and new text is sent to the coordinator before the Edit.

**Test cases:**
- `old layout: the staged Ruby file reaches bin/rubocop as lib/x.rb` — Given a sandbox repository with a stub `bin/rubocop` that records its arguments and a stub `bin/brakeman`, `jq` on the PATH, the hook command read from `.claude/settings.json` run through `bash -c` with `CLAUDE_PROJECT_DIR` = the repository and `{"tool_input":{"command":"git commit -m x"}}` on stdin, and `lib/x.rb` staged, then the recorded argument is `lib/x.rb`.
- `new layout: the same file reaches bin/rubocop as lib/x.rb, from app/` — Given the sandbox repository holding everything under `app/` and `CLAUDE_PROJECT_DIR` = `repo/app`, with `app/lib/x.rb` staged, then the recorded argument is `lib/x.rb` (red before the edit: it is `app/lib/x.rb`).
- `a command that is no commit does nothing` — then no stub runs.
- `an offence blocks the commit` — Given the stub exits 1, then the command exits 2 with its message.

**Implements:** FR-2 | **Satisfies:** AC-3.5
**Depends on:** nothing
**Wave:** 1

### Task T6: Hand-over written, and the pre-move push

**Implements:** FR-2 (decision 4) | **Satisfies:** AC-3.9 (the code half), AC-7.2 (evidence.md is T27)
**Files:**
- Modify: `docs/specs/095-move-app-into-app/plan.md` (this file: tick T0 to T5 and fill the hand-over section below), `docs/specs/095-move-app-into-app/progress.md` (a `Handoff:` line)

**Interfaces:**
- Consumes: T0 to T5 green.
- Produces: a hand-over section in this plan (what is done, what the session in `app/` does first: record `CLAUDE_PROJECT_DIR`, whether Claude Code reads `.worktreeinclude` from the root or the session's folder, run `bin/ci checks` once for the red list of spec decision 17) and the pushed branch: **a CI slot is asked for; a full `bin/ci` runs in the old layout through the push gate; the branch is pushed in the background; the draft pull request ("Closes #480", the maintainer steps and the lists for #481 and #482 as a skeleton) is opened**; the old `ci.yml` runs on it.

**Test cases:**
- `bin/ci passes in the old layout with T0 to T5 in it` — Given the branch, when the push gate runs `bin/ci`, then it passes (the check, not a new spec).
- `the draft pull request runs the old workflow green` — Given the push, when CI finishes, then `checks`, `RSpec`, `ci` and the image jobs pass.

**Depends on:** T1, T2, T3, T4, T5
**Wave:** 1

## Wave 2: The move (group b), made by the supervising worker

### Task T7: Gate C, the move commit and the root `.gitignore`

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-1.4, AC-6.2
**Files:**
- Create (not in the move commit): root `.gitignore` (written unstaged before the move commit, committed after it)
- Move: everything in spec decision 2

**Interfaces:**
- Consumes: T6's pushed head; Gate C answered; `git fetch origin` then `git merge-base --is-ancestor origin/main HEAD` succeeds (when it fails, merge `origin/main` first and push, before asking Gate C: after the move a merge from `main` depends on Git's folder-rename detection).
- Produces: the move commit `chore(095): move the Rails app into app/`, then `chore(095): add the transitional root .gitignore`.

**Test cases:** (checks, red before and green after)
- `git status` is clean and no dev server or `bin/ci` runs (before).
- `the staged diff is renames only` — `git diff --cached --name-status -M100% | grep -v '^R100'` prints nothing (before the commit).
- `the commit's root holds exactly the paths decision 2 keeps` — `git ls-tree --name-only HEAD` lists `.github`, `.githooks`, `.ruby-version`, `.worktreeinclude`, `LICENSE`, `app`, `docs`, `orca.yaml` and nothing else; `git ls-tree HEAD docs/ docs/adr/` shows only `north-star.md`, `roadmap.md`, `repository-layout.md` and `adr/0034-…md` (AC-1.4; the working folder is not the test, it may hold ignored leftovers).
- `git status --short` after the move commit prints exactly `?? .gitignore`; after the `.gitignore` commit it prints nothing (AC-6.2's first half).
- For each of `storage`, `tmp/local_secret.txt`, `config/master.key` that existed before the move (`test -e` first): it exists under `app/` and not at the old place (existence only, nothing is read or listed from `storage/`).
- The commit message files are outside the worktree (the scratchpad), so `git status --short` is exactly as stated.

**Gate C list (sent with the question), in this order:** `git mv app app.moving`; `mkdir app`; `git mv app.moving app/app`; `mkdir -p app/docs/adr`; then `git mv` of each remaining root path into `app/`: the files, then the directories (`bin config db lib log public script spec spikes storage tmp vendor` and the hidden `.kamal`), `docs` entries one by one except `north-star.md`, `roadmap.md`, `repository-layout.md` (the three root documents) and `adr/0034-…md`, the ADRs 0001 to 0033 and the ADR index into `app/docs/adr/`, `.claude` last. The exact list is generated from `git ls-files` (never typed) and shown; it is about 60 `git mv` calls, which prompt (not on the allow list), so the maintainer is warned at Gate C. The root `.gitignore` is written unstaged after the last `git mv` (so it is not moved into `app/`) and before the move commit, with the header `# Transitional (spec 095): replaced by #481's root .gitignore. Anchored so an old checkout's leftovers and secrets stay ignored at the old root.` and the patterns of spec decision 3 (`/config/*.key`, `/.env*`, `/storage/`, `/tmp/`, `/log/`, `/vendor/ocr/`, `/public/assets/`, `/doc/`, `/.yardoc/`, `/.bundle/`, `/coverage/`, `/.superpowers/`, `/.claude/settings.local.json`, `/.claude/worktrees/`).

**Depends on:** T6
**Wave:** 2

### Hand-over

**Status at the hand-over (written at T6):** T0 to T5 are committed (`e06bc5b6..27a1d493`, see `progress.md`'s Task lines); each task's targeted specs are green, the pre-move `bin/ci` ran through the push gate (result in `progress.md` and the pull request). Wave 2 is the move (T7, the supervising worker, after Gate C); Wave 3 starts at T8. The ticks of this plan are the `Task T<n>: complete` lines of `progress.md`. A session that starts in `app/` needs nothing from the conversation: this plan, the spec and `progress.md` are the whole state. What to carry: the implementer pattern (briefs by `sdd brief`, 2 to 4 tasks each, one commit per task, red before green), the rule that every `git grep` ends with `':!app/.kamal/secrets'`, and the slot rule of the Global Constraints.

After T7 this session stops: no `bin/rspec`, no edit, no word "push" in a command or description (spec decision 4). The coordinator or maintainer starts a session in `app/` of this worktree for T8 onward. The first thing it does: read `docs/specs/095-move-app-into-app/progress.md` (now at `app/docs/specs/095-move-app-into-app/progress.md`) and this plan's ticked tasks; `echo $CLAUDE_PROJECT_DIR` and record it; run `bin/rspec spec/lib/wyrms_hoard/repository_layout_spec.rb` to see the helper works; run `script/worktree/with_mise --optional ruby -v` from `app/` (decision 6: mise must find the root `.ruby-version` from `app/`; record the output in `verification.md`, and if it fails stop and ask); run `bin/ci checks` once (with a slot) to see the checks half of the red list of spec decision 17 (the RSpec half is seen at T20); the answer to whether Claude Code reads `.worktreeinclude` from the root or the session's folder is recorded with `CLAUDE_PROJECT_DIR`. If `CLAUDE_PROJECT_DIR` is the repository root and not `app/`, the hook commands in `.claude/settings.json` need an `app/` prefix before any other work (the pre-push hook would otherwise block every Bash call that holds the word push, and the pre-commit hook would do nothing): that settings edit is asked for first, as the coordinator and maintainer decide.

## Wave 3: Path fixes, in a session started in `app/` (groups d to j)

### Task T8: The sandbox builds the new layout; the guards of the root's ignore file

**Implements:** FR-2 | **Satisfies:** AC-4.6
**Files:**
- Modify: `spec/project_config_spec.rb` (the `.claude/worktrees` ignore check reads the root's ignore file)

**Interfaces:**
- Consumes: `RepositoryRoot` from T1.
- Consumes: `GitSandbox#new_repo(app: true)` from T1.
- Produces: nothing new (T1 owns the option); T8 uses it for the ignore-file checks.

**Test cases:**
- `.claude/worktrees is ignored where Claude Code puts worktrees` — Given the repository, when `git check-ignore .claude/worktrees/x` runs in `RepositoryRoot.dir`, then it succeeds (the transitional root `.gitignore` carries the pattern; #481 keeps it).
- `the existing project-config examples pass` — the ignore examples of `app/.gitignore` run from `Rails.root`.

**Implements:** FR-2 | **Satisfies:** AC-4.6
**Depends on:** T7
**Wave:** 3

### Task T9: Rename `ci.yml` to `app.yml`, with nothing else

**Implements:** FR-2 (decision 7) | **Satisfies:** AC-2.1
**Files:**
- Move: `../.github/workflows/ci.yml` to `../.github/workflows/app.yml` (`git mv`, no edit)

**Interfaces:**
- Consumes: nothing.
- Produces: the file under its new name, so T10's edits show as a normal diff.

**Test cases:**
- `git diff -M100% --name-status HEAD~1 HEAD` shows `R100`. Red before and after for the specs that read `ci.yml` (T10 fixes them).

**Depends on:** T8
**Wave:** 3

### Task T10: `app.yml`: working folder, filter, Ruby version, context, artifact path, and the specs that read it

**Implements:** FR-2 (decisions 6, 7, 10) | **Satisfies:** AC-2.2, AC-2.3, AC-4.8
**Files:**
- Modify: `../.github/workflows/app.yml`, `spec/image_publishing_spec.rb`, `spec/serial_workflow_spec.rb` (the `ci` side), `spec/script/upgrade/files_spec.rb`, `spec/advisory_response_spec.rb` (the `ci_pins` helper)

**Interfaces:**
- Consumes: `RepositoryRoot.path`; `PushScope::APP_TRIGGERS`.
- Produces: `name: App` (the workflow's display name follows its file's new name; the spec gives no other basis, and no check reads it); `on.pull_request.paths` and `on.push.paths` equal to `APP_TRIGGERS`, `on.push.branches: [main]`, the two tag patterns unchanged; a step after the checkout of each Ruby job, `Read the Ruby version` (`id: ruby-version`, no `working-directory`, writes `ruby=$(tr -d '[:space:]' < .ruby-version)` to `$GITHUB_OUTPUT`); every `ruby/setup-ruby` step has `working-directory: app` and `ruby-version: ${{ steps.ruby-version.outputs.ruby }}` (the `checks`, `rspec` and `image` jobs); every step that runs `bin/ci`, `bin/image-smoke`, `bin/backup-smoke`, `bin/upgrade-smoke` has `working-directory: app` itself; no workflow-level `defaults`; both builds `context: app`; the artifact path `app/tmp/capybara`; job ids and the `ci` job's name unchanged.

**Test cases:**
- `reads app.yml` (the readers of `ci.yml` in the four specs now read `RepositoryRoot.path(".github/workflows/app.yml")`); their existing examples pass.
- `the push trigger keeps the release tags beside paths` — Given `app.yml`, then `on.push` has `branches: ["main"]`, both `v…` tag patterns and `paths`.
- `its paths equal PushScope::APP_TRIGGERS for pull_request and push` (AC-2.3, AC-4.8).
- `every Ruby step works in app/ and no default is set` — Given the steps whose `run` starts with `bin/` or `ruby script/`, then each has `working-directory: app`, and `defaults` is absent.
- `every setup-ruby step reads the root .ruby-version` — Given the steps `uses: ruby/setup-ruby…`, then each has `working-directory: app` and a `ruby-version` from the step output, and a step with id `ruby-version` precedes it in its job.
- `both image builds use context app, and the capybara artifact is under app/tmp`.
- `the actions are still pinned by SHA` (the existing pin example).
- The citation for AC-2.4 goes into `verification.md` and the workflow's comment: GitHub's documentation sentence "Path filters are not evaluated for pushes of tags" (`github/docs`, `data/reusables/actions/workflows/triggering-a-workflow-paths1.md`).

**Implements:** FR-2 | **Satisfies:** AC-2.2, AC-2.3, AC-4.8
**Depends on:** T9
**Wave:** 3

### Task T11: The three scheduled workflows and Dependabot

**Implements:** FR-2 (decisions 7, 8) | **Satisfies:** AC-2.6, AC-2.7
**Files:**
- Modify: `../.github/workflows/serial.yml`, `../.github/workflows/advisory-audit.yml`, `../.github/workflows/ghcr-cleanup.yml`, `../.github/dependabot.yml`, `spec/serial_workflow_spec.rb`, `spec/advisory_response_spec.rb`, `spec/image_publishing_spec.rb` (its ghcr-cleanup examples)

**Interfaces:**
- Consumes: T10's step shape.
- Produces: the same `Read the Ruby version` step and `working-directory: app` on setup-ruby and every `bin/` step in each file; no `paths`; Dependabot `bundler` entry `directory: "/app"`, `labels: ["app"]`, group kept; `github-actions` entry `directory: "/"`, `labels: ["repo"]`.

**Test cases:**
- `serial.yml runs bin/ci rspec serial in app and uploads app/tmp/capybara` — Given the file, then as stated, and no `docker|ghcr|bin/kamal` text.
- `advisory-audit.yml runs bin/bundler-audit check --update and bin/importmap audit in app`.
- `ghcr-cleanup.yml dry-run and delete jobs run bin/ghcr-cleanup in app and keep their permissions`.
- `none of the three has a paths filter`.
- `the glob of workflow files reads the repository root's .github/workflows` — Given `spec/serial_workflow_spec.rb`'s `Dir[…/*.yml]` example (size > 1), then it globs `RepositoryRoot.path(".github/workflows")`.
- `dependabot: bundler at /app labelled app with the security group; github-actions at / labelled repo`.

**Implements:** FR-2 | **Satisfies:** AC-2.6, AC-2.7
**Depends on:** T10
**Wave:** 3

### Task T12: `app/LICENSE`, and the guards that keep two copies honest

**Implements:** FR-2 (decisions 6, 10) | **Satisfies:** AC-5.1, AC-5.2
**Files:**
- Create: `LICENSE` (made with `cp ../LICENSE LICENSE` by the supervising worker, never retyped), `spec/licence_copy_spec.rb`, `spec/ruby_version_pin_spec.rb`

**Interfaces:**
- Consumes: `RepositoryRoot.path`.
- Produces: `app/LICENSE` byte-identical to the root's.

**Test cases:**
- `app/LICENSE equals the root LICENSE` — Given both, then equal bytes (red before the file exists).
- `the Dockerfile's RUBY_VERSION is the root .ruby-version` — Given `ARG RUBY_VERSION=` in `Dockerfile` and `.ruby-version` (`ruby-4.0.10`), then the same version once `ruby-` is dropped.
- `the Dockerfile still copies the build context into /rails` — `COPY . .` present (so the licence reaches the image).

**Implements:** FR-2 | **Satisfies:** AC-5.1, AC-5.2
**Depends on:** T8
**Wave:** 3

### Task T13: `bin/image-smoke` checks the licence and the source address

**Implements:** FR-2 (decision 10) | **Satisfies:** AC-5.1, AC-5.3
**Files:**
- Modify: `bin/image-smoke`, `spec/image_publishing_spec.rb`

**Interfaces:**
- Consumes: `app/LICENSE` from T12.
- Produces: in `bin/image-smoke`, after the build-facts block: `[ -s /rails/LICENSE ]` and a line containing `GNU AFFERO GENERAL PUBLIC LICENSE` (`grep -q`; the file's title line starts with spaces) (through `$cli exec`), failing with the path named; `WYRMS_HOARD_SOURCE_URL` must match `^https://`, and, when `CI` is set, end in `/tree/<revision>`; the new lines appear before the "development-only paths" block.

**Test cases:**
- `the smoke script asserts /rails/LICENSE` — Given `bin/image-smoke`, then it contains the check and its failure message.
- `the smoke script asserts the source address with CI` — then it contains the https test and the `CI`-gated `/tree/` test.
- `the existing exact-line example is updated` — the example that reads the script's lines keeps asserting the old checks plus the new.

**Implements:** FR-2 | **Satisfies:** AC-5.1, AC-5.3
**Depends on:** T12
**Wave:** 3

### Task T14: `WorktreeSetup`, `DevPort` and `bin/setup` know the repository root

**Implements:** FR-2 (decision 9) | **Satisfies:** AC-3.2, AC-3.3
**Files:**
- Modify: `lib/wyrms_hoard/worktree_setup.rb`, `lib/wyrms_hoard/dev_port.rb`, `bin/setup`, `spec/lib/wyrms_hoard/worktree_setup_spec.rb`, `spec/lib/wyrms_hoard/dev_port_spec.rb`

**Interfaces:**
- Consumes: `GitSandbox#new_repo(app: true)`.
- Produces: `WorktreeSetup#repository_root -> String, nil` (`git rev-parse --show-toplevel` from `root`; nil outside Git); `included_paths` reads `<repository_root>/.worktreeinclude`; `copy_included_files` joins entries to `repository_root` and the main worktree's path; `REGENERATED_IF_MISSING = %w[app/tmp/local_secret.txt]`; the master-key hint matches `app/config/master.key`; `with_lock` stays in `root`. `DevPort.resolve(root:)` finds the `.git` file by walking up from `root` and hashes the repository root's real path (`for_worktree`'s argument); a worktree keeps today's port. YARD summaries and `@param` updated.

**Test cases:**
- `reads .worktreeinclude from the repository root and copies app/config/master.key into the worktree's app/` — Given a main sandbox in the new layout with the include list `app/config/master.key` and the key, a linked worktree, when `copy_included_files` runs with `root` = the worktree's `app/`, then the file is copied to `worktree/app/config/master.key`, mode 0600 (red: today it looks for `app/.worktreeinclude`).
- `warns for a missing key at the repository-relative path` — then the message names `<repo>/app/config/master.key`.
- `a missing app/tmp/local_secret.txt is not a warning`.
- `the old flat sandbox still works` — Given the old layout sandbox (`root` = the repository root), then the examples of today pass.
- `DevPort: a linked worktree whose root is app/ gets for_worktree(repository root)` — Given a sandbox worktree with a `.git` file at its root and `root` = its `app/`, then the port equals `for_worktree(realpath(worktree))`; the main checkout, 3000.
- `WorktreeSetup and DevPort work from a worktree's app/` — Given the `app: true` sandbox with a linked worktree, when `WorktreeSetup.new(root: <worktree>/app)` copies the included files and `DevPort.resolve(root: <worktree>/app)` runs, then the key is in `<worktree>/app/config/` and the port is the worktree's (the unit examples above; `bin/setup` itself is not run: it installs gems, fetches the OCR engine and prepares databases).
- `bin/setup still hands APP_ROOT to both` — Given `bin/setup`'s text, then it passes `APP_ROOT` to `WorktreeSetup.new(root:` and `DevPort.resolve(root:` (decision 9: unchanged apart from what the classes do with it).

**Implements:** FR-2 | **Satisfies:** AC-3.2, AC-3.3
**Depends on:** T8
**Wave:** 3

### Task T15: `orca.yaml`, `.worktreeinclude` and the post-checkout hook

**Implements:** FR-2 (decision 9) | **Satisfies:** AC-3.2
**Files:**
- Modify: `../orca.yaml`, `../.worktreeinclude`, `../.githooks/post-checkout`, `spec/project_config_spec.rb`, `spec/githooks/post_checkout_spec.rb`

**Interfaces:**
- Consumes: T14.
- Produces: `scripts.setup` = `cd app && script/worktree/with_mise bin/setup --skip-server`; `.worktreeinclude` entries `app/config/master.key`, `app/tmp/local_secret.txt`; `post-checkout` tests `app/bin/setup` and runs `app/script/worktree/with_mise --optional bin/setup --skip-server` from `app/` (it `cd`s in a subshell), falling back to the old root form when `app/bin/setup` is absent so an old-layout checkout still works; comments say why.

**Test cases:**
- `orca.yaml's setup runs bin/setup from app through with_mise` — Given the file, then the string.
- `every .worktreeinclude entry is a repository-relative path under app/ that app/.gitignore ignores` — `git check-ignore app/config/master.key` succeeds (the existing example, rerooted).
- `post-checkout runs app/bin/setup from app in a new worktree` — Given a sandbox in the new layout with a stub `app/bin/setup` that prints `pwd`, when the hook runs for a new linked worktree, then the stub ran with the worktree's `app/` as its directory.
- `post-checkout still runs bin/setup at the root for an old-layout checkout`.
- `post-checkout does nothing outside a new linked worktree` (the existing examples).

**Implements:** FR-2 | **Satisfies:** AC-3.2
**Depends on:** T14
**Wave:** 3

### Task T16: The comment ratchet reads a base in either layout

**Implements:** FR-2 (decision 11) | **Satisfies:** AC-4.1
**Files:**
- Modify: `script/yard/comment_ratchet.rb`, `spec/script/yard/comment_ratchet_spec.rb`

**Interfaces:**
- Consumes: `RepositoryLayout.of(repo, ref)` (the ratchet requires `../../lib/wyrms_hoard/repository_layout` by path).
- Produces: `YardRatchet::Git#base_files(base)` lists with `ls-tree -r -z --full-tree`, keeps entries under the layout's prefix and returns app-relative paths; `Git#export(base, paths, into)` reads `"#{base}:#{prefix}#{path}"`; `head_files` is unchanged (cwd-relative); the header comment explains the two layouts.

**Test cases:**
- `a base in the old layout and a head in the new compare equal` — Given a sandbox repository whose base commit has `lib/x.rb` (commented) and `app/models/y.rb` at the root, and a head that `git mv`s everything under `app/` and runs the check from `app/`, then the result is ok with no offender.
- `…and an uncommented public method added in the head is reported` — as AC-4.1.
- `a base in the new layout reads app-relative paths` — Given base and head both under `app/`, then the existing behaviours hold.
- `the existing examples pass` (old layout, from the repository root).

**Implements:** FR-2 | **Satisfies:** AC-4.1
**Depends on:** T8
**Wave:** 3

### Task T17: The migration guard and the harness read the previous release in either layout

**Implements:** FR-2 (decisions 11, 12) | **Satisfies:** AC-4.2
**Files:**
- Modify: `script/upgrade/release.rb`, `script/upgrade/harness.rb` (the reads at its migration and prices lines), `script/upgrade/guard.rb`, `script/scanner/asset_growth.rb`, `spec/script/upgrade/release_spec.rb`, `spec/script/upgrade/guard_spec.rb`, `spec/script/upgrade/harness_spec.rb` (where it reads released files)

**Interfaces:**
- Consumes: `RepositoryLayout.of`.
- Produces: `Upgrade::Release#migration_files(ref, directory = "db/migrate") -> Array<String>` (app-relative names, read with `git ls-tree -r --name-only --full-tree ref -- <prefix><directory>` and the prefix stripped), `#show(ref, path) -> String` (reads `"#{ref}:#{prefix}#{path}"`), `#migration_versions`, `#all_migration_versions` through them; the guard compares `File.join(@root, path)` with `show(tag, path)` unchanged; the harness's previous-release reads use the same methods; `asset_growth.rb` lists with `--full-tree`, takes `main`'s prefix from `RepositoryLayout.of(repo, "main")` and reads `git show main:<prefix><path>`, so it works while `main` still has the old layout (a recorded manual check: `script/scanner/asset_growth.rb` has no spec and runs when loaded, so T17 runs it once in a sandbox repository whose `main` is in the old layout and notes the output in `verification.md`).

**Test cases:**
- `a tag in the old layout, a head in the new: counts the tag's migrations (not zero)` — Given a sandbox with a tag `v0.1.0` holding `db/migrate/1_a.rb` and a head holding `app/db/migrate/1_a.rb`, when the guard runs from `app/`, then it passes and says "its 1 migrations are unchanged" (red: today it says 0).
- `…fails naming db/migrate/1_a.rb for an edited file and for a deleted one`.
- `a tag in the new layout behaves the same`.
- `prices migrations are found in either layout`.
- `the existing release and guard examples pass from the repository root of an old-layout sandbox`.

**Implements:** FR-2 | **Satisfies:** AC-4.2
**Depends on:** T8
**Wave:** 3

### Task T18: The old-name check reads the root's files too

**Implements:** FR-2 (decision 11) | **Satisfies:** AC-4.4
**Files:**
- Modify: `script/old_name/check.rb`, `spec/script/old_name/check_spec.rb`

**Interfaces:**
- Consumes: nothing.
- Produces: `OldName::ROOT_DIRECTORIES = %w[.github/ .githooks/]`, `OldName::ROOT_FILES = %w[orca.yaml .worktreeinclude]`; `OldName::Check.new(root, files: nil, exclusions: EXCLUSIONS, directories: DIRECTORIES, loose_files: FILES)`; the main block runs the app check from `Dir.pwd` and a second check with `root` = `git rev-parse --show-toplevel`, `directories: ROOT_DIRECTORIES`, `loose_files: ROOT_FILES`, no exclusions, and exits 1 if either finds anything (a stale exclusion of the first still fails). `OldName.read?` takes the two lists.

**Test cases:**
- `the old name in a root workflow fails and names the file` — Given a sandbox in the new layout with `.github/workflows/app.yml` holding the capitalised old name, when the script runs from `app/`, then exit 1 naming `.github/workflows/app.yml` (red today: the file isn't read).
- `…in .githooks/post-checkout, orca.yaml and .worktreeinclude likewise`.
- `none: passes and prints the success line`.
- `the existing exclusions and forms examples pass`.

**Implements:** FR-2 | **Satisfies:** AC-4.4
**Depends on:** T8
**Wave:** 3

### Task T19: YARD's links: repository-relative addresses, root documents, the ten links

**Implements:** FR-2 (decision 11) | **Satisfies:** AC-4.5
**Files:**
- Modify: `script/yard/links.rb`, `spec/script/yard/links_spec.rb`, `docs/adr/0016-sqlite-in-every-environment.md`, `docs/adr/0017-row-level-tenancy-one-user-per-account.md`, `docs/adr/0018-collectible-agnostic-catalog-core.md`, `docs/adr/0019-lot-as-the-unit-of-ownership.md`, `docs/architecture/prices.md`, `docs/architecture/tenancy-and-accounts.md` (link targets only)

**Interfaces:**
- Consumes: nothing.
- Produces: `YardLinks::Rewriter.new(root:, pages:, warn:, repository_root: nil)` (nil means `root`); a link whose resolved path leaves `root` but exists under `repository_root` becomes `GITHUB/blob/main/<repository-relative path>` (a directory, `tree`); a link inside `root` becomes `GITHUB/blob/main/<prefix><path>` where `prefix` is `root`'s path relative to `repository_root` plus `/` (`app/` in the app, empty when equal); a missing target still warns. The `Rewriter` finds the repository root from `.git` upward from `Dir.pwd` in the hook. The ten targets `../north-star.md` and `../roadmap.md` become `../../../docs/north-star.md` and `../../../docs/roadmap.md`, and `../roadmap.md` in `prices.md` becomes `../../../docs/roadmap.md` (from `docs/architecture/`).

**Test cases:**
- `a link out of YARD's root to an existing root document becomes its GitHub address` — Given root `repo/app`, repository `repo`, `docs/north-star.md` at `repo/docs`, and a page `app/docs/adr/0016-x.md` linking `../../../docs/north-star.md`, then `https://github.com/plainprogrammer/wyrmshoard/blob/main/docs/north-star.md`.
- `a link inside the root carries the app/ prefix` — Given `../specs/x.md`, then `…/blob/main/app/docs/specs/x.md`.
- `a link to nothing warns` — Given `../../../docs/missing.md`, then the warning names it.
- `with root equal to the repository root nothing is prefixed` (the existing examples).
- `bin/yard doc builds without a warning` (checked once the docs are edited; it runs in T20's `bin/ci checks`).

**Implements:** FR-2 | **Satisfies:** AC-4.5
**Depends on:** T8
**Wave:** 3

### Task T20: Checkpoint: `bin/ci` passes from `app/`

**Implements:** FR-2 | **Satisfies:** AC-3.1
**Files:** none (a verification task; no commit unless it finds a fix, which then is its own commit)

**Interfaces:**
- Consumes: T8 to T19.
- Produces: `bin/ci` green from `app/`, with the SHA and the result in `verification.md`'s running notes.

**Test cases:**
- `bin/ci passes from app/` — Given a CI slot, when `bin/ci` runs from `app/`, then every step ends passing; any red spec is fixed in the task that owns it (named in Review Focus 3) before moving on.

**Depends on:** T8–T19
**Wave:** 3

### Task T21: The ADR split and the blame-ignore file

**Implements:** FR-1, FR-2 (decision 13) | **Satisfies:** AC-1.3
**Files:**
- Modify: `docs/adr/README.md` (the app's: intro and the pointer to the root index, the shared counter)
- Create: `../docs/adr/README.md` (root index: ADR 0034 under "Repository", the pointer, the counter and the test for the folder), `../.git-blame-ignore-revs`

**Interfaces:**
- Consumes: the move commit's SHA (`git log --format=%H --diff-filter=R` of the commit named `chore(095): move the Rails app into app/`).
- Produces: the blame file (a comment line naming the commit, then its 40-character SHA); two indexes stating "one counter serves both folders; the next free number is 0035"; the 0034 line (and its link) moves from the app's index to the root's, and the app's index's link to `../roadmap.md` becomes `../../../docs/roadmap.md`, so `bin/yard doc` has no broken link.

**Test cases:** (checks)
- `git blame --ignore-revs-file ../.git-blame-ignore-revs app/models/lot.rb` names an author from before the move for an unchanged line.
- `git log --follow --oneline app/models/lot.rb` (from `app/`) lists commits from before the move.
- `bin/yard doc` still builds (the ADR pages are the app's).

**Implements:** FR-1 | **Satisfies:** AC-1.2, AC-1.3
**Depends on:** T20
**Wave:** 3

### Task T22: The documents that a check reads or an agent acts on

**Implements:** FR-3 (decisions 14, 15) | **Satisfies:** AC-3.8, AC-6.3
**Files:**
- Modify: `CLAUDE.md` (commands from `app/`, the workflow and hook paths, where a session starts, a one-line pointer to `../docs/repository-layout.md`), `docs/architecture/release-and-deploy.md` (workflows and the path filter, the image context, the licence copy, the build facts, hooks, push gate, the guards' two layouts, the upgrade proof; each new statement with its source), `docs/releasing.md` (workflow names; `bin/upgrade-smoke` and `bin/image-smoke` run from `app/`, decision 12), `README.md` (the section "Moving an existing checkout", "Building from source" from `app/`, and the note that Kamal's `builder: context` is not set because `config/deploy.yml` builds nothing here, decision 10), `../docs/repository-layout.md` (the CI paragraph's filter, "Left for #480" answered, the paths of this PR's tags), `docs/specs/README.md` (the supersession rows of 003, 035, 054, 056, 031, 092, 001 and 012, both directions, and this spec's row Plan column), `docs/export-format/README.md` only if it names a root file

**Interfaces:**
- Consumes: the finished behaviour of T8 to T21.
- Produces: statements that match spec decisions 5 to 18; the README's procedure is spec decision 16's, in order.

**Test cases:** (read, recorded in `verification.md`; no spec checks prose)
- `CLAUDE.md's Claude Code Hooks bullet matches the new documentation-only rule of T2, and CLAUDE.md names bin/ci from app/, the workflow app.yml, the hooks under app/.claude and where sessions start`.
- `release-and-deploy.md has no statement that contradicts the workflows as they are` — each table entry traced to a file.
- `the README's moving-a-checkout steps are executed once on a clone (T25)`.
- `docs/specs/README.md rows name the supersessions in both directions`.
- `bin/yard doc and the old-name check pass` (the checks that do read these files).

**Implements:** FR-3 | **Satisfies:** AC-3.8, AC-6.3
**Depends on:** T21
**Wave:** 3

### Task T23: Optional: the tag probe (droppable without renumbering)

**Implements:** FR-2 (decision 7) | **Satisfies:** AC-2.4
**Files:** a throwaway workflow `.github/workflows/probe-095-tag-filter.yml` on a throwaway branch `probe-095-path-filter` cut from this branch's head, never on this branch and never on `main`

**Interfaces:**
- Consumes: the maintainer's yes (given 2026-12-17 with conditions: the tag cannot match the `vX.Y.Z` patterns or anything the image, release or cleanup jobs act on; nothing is published; the tag is deleted straight after the run; the run URL and the tag's absence are reported; the exact name and commands go to the coordinator at Gate B).
- Produces: evidence in `verification.md`. The probe workflow: `on.push.tags: ["probe-095-tag-filter"]` with `on.push.paths: ["nothing/**"]`, `permissions: {}`, one job that runs `echo probe` on `ubuntu-latest`; no checkout, no secrets, no package, no release. Commands, each a separate shell call, run by the supervising worker after T20 with a CI slot (the push gate runs the full `bin/ci` for any push that is not a plain push of the current branch; a tag push is one, so one slot covers the one push):
  1. `git switch -c probe-095-path-filter`; add the workflow; commit `chore(095): tag-filter probe (throwaway)`; `git tag probe-095-tag-filter`.
  2. `git push origin refs/tags/probe-095-tag-filter` (the tag carries its commit; the branch is never pushed).
  3. `gh run list --workflow probe-095-tag-filter.yml --limit 3` repeated every 20 seconds until a run shows (up to 3 minutes), then `gh run watch <id>`; the run URL and conclusion go into `verification.md`. If no run appears after 3 minutes, that is the result too (the filter held), recorded as such.
  4. `gh api -X DELETE repos/plainprogrammer/wyrmshoard/git/refs/tags/probe-095-tag-filter` (no second push, so no second `bin/ci`), `git tag -d probe-095-tag-filter`, `git switch 095-move-app-into-app`, `git branch -D probe-095-path-filter`, and `git ls-remote --tags origin probe-095-tag-filter` prints nothing.

**Test cases:**
- `the probe runs for a tag whose commit changes no filtered path` — Given the probe commit and tag, when the tag is pushed, then a run named for the probe workflow appears and succeeds although `nothing/**` matches no changed path; afterwards the remote has neither the tag nor the branch. Not run if the maintainer withdraws the yes or if it turns out the tag could start a publishing job; then AC-2.4 rests on the documentation's sentence and the workflow-shape spec.

**Depends on:** T20
**Wave:** 3

### Task T24: The restored `ask` rules

**Implements:** FR-2 (decision 5) | **Satisfies:** AC-3.7
**Files:**
- Modify: `.claude/settings.json` (**one Edit call, a maintainer prompt**), `spec/config/ci_definition_spec.rb` (an example asserting the rules)

**Interfaces:**
- Consumes: nothing.
- Produces: after `"Edit(./config/deploy*.yml)"` in `permissions.ask`, the two lines `"Edit(./Dockerfile)",` and `"Edit(../.github/workflows/**)"` (the previous line gains a comma); the exact old and new text goes to the coordinator first.

**Test cases:**
- `permissions.ask holds Edit(./Dockerfile) and Edit(../.github/workflows/**)` — Given the parsed file, then both, besides `Edit(./config/deploy*.yml)` (red before the edit).
- `the deny rules for the secrets are unchanged` — then every `deny` entry of the file at the move is still there.

**Implements:** FR-2 | **Satisfies:** AC-3.7
**Depends on:** T22
**Wave:** 3

### Task T25: The existing-checkout procedure, run once

**Implements:** FR-3 (decision 16) | **Satisfies:** AC-6.1, AC-6.2
**Files:** none (a verification task); notes in `verification.md`

**Interfaces:**
- Consumes: the README's procedure (T22); a clone of the pre-move `main` in the scratch directory that has run `bin/setup --skip-server`.
- Produces: the recorded result.

**Test cases:**
- `the procedure ends in a working checkout` — Given a clone of pre-move `main` set up so, with stand-ins for `config/master.key`, when this branch is merged in and the README's steps followed, then `cd app && bin/setup --skip-server` succeeds and `git status` is empty at the root and in `app/`.
- `the leftovers are not untracked between the pull and step 3` — `git status` shows no untracked file; `git status --ignored` lists them.

**Depends on:** T22
**Wave:** 3

### Task T26: Push, CI, and the draft pull request's body

**Implements:** FR-2 | **Satisfies:** AC-2.1, AC-5.1, AC-5.3
**Files:** none; `gh pr edit` of the draft's body

**Interfaces:**
- Consumes: T20 green, T24.
- Produces: the pushed branch (a CI slot; the push in the background; the gate runs `bin/ci` from `app/`); the pull request body: "Closes #480"; at the top of the maintainer steps, **"sessions start in `app/` from the merge on, and #481 follows at once"** (a session at the root has no deny rule on the secrets); the hand steps after merge (move an existing checkout, `git config blame.ignoreRevsFile`, point Orca at `app/`, the bypass-mode test of `Edit(../.github/workflows/**)`, check the first release tag and the `edge` image's facts, a roadmap-only pull request shows no app check, whether Orca reads `orca.yaml` from the root); what is left for #481 and #482; the plugin's merge gate finding (decision 18) and how to merge (from the root, `--merge`); the transitional root `.gitignore`; deviations.

**Test cases:**
- `the renamed workflow runs and passes on this pull request` — Given the push, when CI finishes, then `checks`, `RSpec (1/4)` to `(4/4)`, `ci`, and both `Image` jobs pass, with the smoke, backup smoke and upgrade smoke steps green on both platforms (a failure means another round; each is a fix commit).

**Depends on:** T20, T24
**Wave:** 3

## Wave 4: Integration Verification

### Task T27: Implementation review, evidence and the wrap

**Implements:** All FRs | **Satisfies:** All ACs
**Files:** `docs/specs/095-move-app-into-app/verification.md`, `docs/specs/095-move-app-into-app/evidence.md`, `docs/specs/095-move-app-into-app/progress.md`
**Interfaces:**
- Consumes: T0 to T26 done.
- Produces: `verification.md` with an `## Implementation review` heading whose first line is the verdict; `evidence.md` with `**Status:** PASS` and `**SHA:**` of the reviewed head; the wrap's digest (approved by the coordinator) committed.

**Test cases:**
- `every acceptance criterion has evidence` — Given the spec's AC list, when each is checked, then `verification.md` names the command, file or run that shows it, and the maintainer-only ones (AC-2.4 if the probe was dropped, AC-2.5, AC-5.4, the matcher of AC-3.7) are listed as owed.
- `decision 18 is checked against the plugin's scripts` (AC-7.1) — Given the plugin's gate scripts, when read again at the end, then `verification.md` repeats what the gate does from the root and from `app/`, and the PR body says so.
- `bin/ci passes from app/ at the reviewed SHA` — Given a CI slot, when `bin/ci` runs, then every step passes; example counts from `bin/rspec --dry-run`.
- `the Opus review finds nothing blocking` — Given the read-only review, then its verdict line is SPEC-ALIGNED, or each blocking finding is fixed and re-reviewed (two rounds at most, then ask).
- `evidence.md is committed with a SHA that is an ancestor of the head` — `git merge-base --is-ancestor <SHA> HEAD` succeeds.

**Depends on:** T26
**Wave:** 4

- Run `bin/ci` (a slot) and `bin/rspec --dry-run` for the counts; check every acceptance criterion of the spec against evidence in `verification.md`; list what AC-2.4, AC-2.5, AC-5.4 and AC-3.7's matcher are waiting on (the maintainer).
- Dispatch the Opus implementation review (read-only, `sdd-review` Mode B); record it under `## Implementation review` in `verification.md` with the verdict on its first line; write `evidence.md` (**Status:** PASS, **SHA:** the reviewed commit) in this spec's folder and commit it.
- `sdd-superpowers:session-wrap`, then `distill-feature`; send the wrap's digest to the coordinator for approval before committing it.
- Push (a slot), `gh pr ready`, `gh pr edit --add-assignee @me`, `worker_done` with the pull request URL, the commit range, the move commit's SHA, test counts, the CI run, deviations and what is owed to the maintainer.
- Commit: `docs(095): record verification and evidence`.

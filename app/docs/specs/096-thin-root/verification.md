# Verification: spec 096, the thin root, `AGENTS.md`, README, licence map, and `deploy/` ignored and guarded

Spec v1.0.2, branch `096-thin-root`, issue #481 (tracking #485). Prose and settings criteria are verified by reading and recorded here
(`.claude/rules/testing.md`); the rest by specs, named per criterion. Commands run from `app/`.

## Evidence by criterion

| AC | Evidence | State |
|---|---|---|
| 1.1 | `AGENTS.md` is 33 lines; the six points of decision 1 read in order (sides and layout pointer; app work starts in `app/`; `deploy/`; `app/docs/git-convention.md`; ADR folders and one counter; a root change is its own pull request) | Done, by reading |
| 1.2 | `AGENTS.md` names no Rails, RSpec or tool of one side; `git ls-files -s CLAUDE.md` shows `120000 47dc3e3d… CLAUDE.md` | Done |
| 1.3 | See "The symlink (spec PATCH 1.0.2)" below | Headless done, interactive owed to the maintainer |
| 1.4 | `git diff 21137221 HEAD -- CLAUDE.md` (the app's) adds one sentence to the existing "Mission and principles" line: the pointer to `../AGENTS.md` | Done, by reading |
| 1.5 | `README.md` at the root: what the project is, `app/README.md` for self-hosting, a table with `app/` today and `site/`, `mobile/` "Coming" with no date, pointers to the layout document and the contributor rules | Done, by reading |
| 1.6 | `NOTICE`: the AGPL-3.0 repository licence, tracked third-party files keep their own (fonts OFL-1.1, icons ISC) and `app/config/third_party_licences.yml` lists them, `app/LICENSE` byte-identical and why, `site/` and `mobile/` make no statement, #401 named open, says it is not an Apache 4(d) notice | Done, by reading |
| 1.7 | `spec/script/old_name/check_spec.rb`: per-path examples for `AGENTS.md` and `CLAUDE.md`, and "passes when the root's AGENTS.md and CLAUDE.md are clean" (red first at `50e63147`) | Done |
| 1.8 | `grep -c '\[#481\]' docs/repository-layout.md` finds only prose issue links; every `[#480]`/`[#483]` tag kept; rows, `.claude/`, CI, Dependabot, `deploy/` and Licences sections rewritten (`43be93fd`) | Done, by reading |
| 2.1 to 2.8, 2.12 to 2.14 | `spec/githooks/deploy_guard_spec.rb` (sandbox repositories, hooks installed through `core.hooksPath`, red first at `ce9a145e`, green from `141fb7a8`/`09208a67`); one example per criterion named in its description | Done |
| 2.9 | `deploy_guard_spec.rb` "root.yml: no path filter, least privilege, pinned and range-checking", and "root.yml: a pull request without its base commit fails…" (runs the workflow's own range step in a sandbox: PATCH 1.0.3) | Done; the red job on a real pull request is linked from the pull request's description |
| 2.10, 2.11 | `spec/project_config_spec.rb` (`git check-ignore --no-index`; the root `.dockerignore` entries) | Done |
| 2.15 | `spec/image_publishing_spec.rb` (`app.yml` lists equal `APP_TRIGGERS`) and `spec/lib/wyrms_hoard/push_scope_spec.rb` ("matches the root files the app's checks read and not the ones nothing reads") | Done |
| 2.16 | See "AC-2.16" below | Hook refusal done here; the throwaway pull request's red run is linked from the pull request's description |
| 3.1, 3.2, 3.4 (both `ask` lists), 3.5 to 3.7 | `spec/project_config_spec.rb`, "Claude Code settings" (deny and ask entries in both files; no `allow`, no `hooks`; no `deploy` deny at the root, rider 4 ruled no; both files' credential denies equal) | Done |
| 3.3 | A session started at the root asked to read `app/config/master.key`, `app/tmp/local_secret.txt` | **Owed to the maintainer**: the worker's session is in `app/` and may not read those files |
| 3.4 (the prompt itself) | A settings edit in a session in bypass mode prompts | **Owed to the maintainer** |
| 4.1 | `spec/advisory_response_spec.rb` (the `docker` entry exactly; the `bundler` and `github-actions` entries unchanged), red first at `4249b197` | Done |
| 4.2 | The entry's comment and decision 9 say it probably sees nothing today (an `ARG`-built tag, as a reading of Dependabot's parser, not a run), and why a Ruby bump would be red; issue #508 gives the `Dockerfile` a literal tag | Done, by reading |
| 4.3 | Layout document's Dependabot table has the `docker` row; the "Docker base image has none" sentence is replaced | Done, by reading |
| 4.4 | What Dependabot found of the `Dockerfile`, after its first run on `main` | **Owed to the maintainer**, after the merge |

Per-task commits and their targeted results (RED first, each its own commit): T0 `ce9a145e`, T1 `141fb7a8`, T2 `09208a67`, T3 `2a289daf`,
T4 `d2007cda`, T6 `50e63147` and T7 `4249b197` (79 examples, 0 failures in `spec/project_config_spec.rb spec/script/old_name
spec/advisory_response_spec.rb`), T5 `cbe26485` (101 examples, 0 failures in `push_scope_spec`, `image_publishing_spec`,
`serial_workflow_spec`), T10 `6d450287` (38 examples in `worktree_setup_spec.rb`), T8 and T9 together `ff63c045` (20 examples in
`project_config_spec.rb`), T11 `4837a85c`, T12 `43be93fd` and `0c857e84` (prose; the area doc's `app.yml:NN` references moved
past the longer `paths` lists, then `spec/image_publishing_spec.rb spec/script/old_name` 104 examples, 0 failures).

## The guard's cost on this repository (decision 5, "silent and fast")

`.githooks/deploy-guard` on the index of this worktree (3,087 tracked files): 0.07 s, three runs, no output on a clean tree. A
`--range origin/main..HEAD` run over 19 commits: 1.17 s. The hooks add that much to an ordinary commit (index) and push (range).

## The symlink (spec PATCH 1.0.2)

Decision 1 and AC-1.3 asked for a one-line `CLAUDE.md` holding `@AGENTS.md`, with a symlink as the fallback if a headless session
skipped the import. Checked on 2026-12-18 with Claude Code 2.1.352, `claude -p --model haiku`, started in `app/` of this worktree
and asked, without tools, what its loaded instructions say about `deploy/`:

- With `CLAUDE.md` containing `@AGENTS.md`: the session answered `MISSING`: it saw the import line and none of `AGENTS.md`'s rules.
- With `CLAUDE.md` a symbolic link to `AGENTS.md`: `LOADED`, and it described the rules (ignored, never tracked, the three guards, never `--no-verify`).

So the symlink is the form (PATCH 1.0.2, spec decisions 1 and AC-1.2, AC-1.3; plan T11). It survives a checkout: a fresh clone of the
branch made on this Mac (macOS, `core.symlinks` at its default, the maintainer's kind of machine) has `CLAUDE.md -> AGENTS.md` and
`git ls-files -s` shows mode 120000. GitHub's Linux runners check out symlinks as symlinks, and the old-name check reads the file
through it (`ruby script/old_name/check.rb` passes in `bin/ci checks`). The one place a symlink fails is a Windows checkout without
symlink support, where `CLAUDE.md` would be a one-line text file holding `AGENTS.md`; the project has no Windows checkout today
(Compose and Kamal are the paths). A headless run in the scratch clone gave `MISSING`, but that clone is an untrusted workspace, so
it is not comparable (the trusted worktree is the evidence above).

AC-1.3's **interactive** session was not run by the worker (it can't drive one); it uses the same loader as `claude -p`, so the
maintainer's check is one question in a session started in `app/`.

## AC-2.16: the hook refusal in a scratch clone

A scratch clone of the branch at `0c857e84` (outside the repository, `core.hooksPath` unset), with the two hook files copied into
its default `.git/hooks/` so they run without any `hooksPath` setting; a dummy file under the clone's own `deploy/` (never the real
one):

```
$ git add -f deploy/probe.txt
$ git commit -m "probe: a tracked path under deploy/"
deploy-guard: deploy/probe.txt: under deploy/
deploy-guard: unstage it with 'git rm --cached <path>' (for a submodule or nested repository, remove the gitlink and .gitmodules); never 'git add -f' it.
commit exit status: 1
```

HEAD stayed at `0c857e84`. One deviation from the criterion's wording: it says `core.hooksPath` set, and the worker did not set it in the scratch clone, because setting it matches the `Bash(git *hooksPath*)` ask rule (rider 2) and would prompt the maintainer for a scratch repository; copying the hooks into the clone's default hooks folder runs the same two files. The `core.hooksPath` route is what every sandbox example in `deploy_guard_spec.rb` uses. The CI refusal is a throwaway draft pull request, closed unmerged with its branch deleted; its red run is linked from the pull request's description.

## The guarded calls: did each prompt?

The worker sees only a tool's result, not the prompt the maintainer sees. What the session recorded, in order:

| Call | Rule that applies | Result seen by the worker |
|---|---|---|
| Write `.github/workflows/root.yml` (T3) | `Edit(//**/.github/workflows/**)` in `app/.claude/settings.json` | succeeded after the maintainer answered |
| Edit `.github/workflows/app.yml`, pull_request list (T5) | same | succeeded |
| Edit `.github/workflows/app.yml`, push list (T5) | same | succeeded |
| Write root `.claude/settings.json` (T8) | none yet: rider 1's rule is in the app's file only after the next call | succeeded |
| Edit `app/.claude/settings.json` (T9, one call) | none of rider 1's rule until this call lands | succeeded |

Whether each of the five showed a prompt is the maintainer's to confirm; none was refused. After T9 rider 1 is live, and the worker
made no further settings edit, so there is no observation of a settings edit prompting (AC-3.4's check stays the maintainer's).

## Implementation review

SPEC-ALIGNED WITH NOTES

Mode B (`sdd-review`), one read-only Opus reviewer on `0c857e84` (base `21137221`), 2026-12-18. It ran no test (a `bin/ci checks`
run held the shared test database), so the test results are this file's and CI's, not the reviewer's. It built 16 scratch
repositories and drove the real scripts with real commits, merges, worktrees, pushes to a bare origin and hook input on stdin:
every offender case it tried was refused (`Deploy/x`, a file named `deploy`, `sub/.gitmodules`, a gitlink, a Unicode and a
newline name under `deploy/`, add-then-remove, the same through a merge, an evil merge, a subtree-style unrelated merge) and
none of the harmless names was (`deploy.txt`, `deploy ` with a trailing space, `x/deploy/y`, `deploy./x`, quotes, `é`). Its AC
matrix found every criterion covered or owned; the five Review Focus entries are PASS (one with the exception M3, now fixed).

| Finding | Grade | What was done |
|---|---|---|
| I1 the layout document's `.gitignore` row lost a `[#480]` tag (20 in the base, 19 on the branch) | Important | Fixed (`7ba654e1`): the tag is back, 20 again; AC-1.8's row above is true |
| I2 the area doc still said Dependabot for the base image "is not built" | Important | Fixed (`7ba654e1`): says the entry sees nothing until the `Dockerfile` has a literal tag (#508) |
| M1 NOTICE said the manifest lists "the software the app's image includes" (gems come from the bundle) | Minor | Fixed (`7ba654e1`) |
| M2 the five rider-2 `ask` rules miss `git commit --no-veri` (a unique option prefix) and `git -c core.hookspath=…` (keys are case-insensitive), and prompt on harmless commands that name `hooksPath`, ` -n` or `--no-verify` | Minor | **Not changed, a known limit for the maintainer to rule on** (AC-3.5 fixes exactly five rules; the coordinator ruled no settings change now). Both docs now call the rules a tripwire, not a lock (`7ba654e1`). A fix is a settings PATCH adding `Bash(git commit *--no-v*)`, `Bash(git push *--no-v*)` and `Bash(git *hookspath*)`, after a ruling |
| M3 `root.yml` passed on the tip when the base commit was missing, on a pull request too | Minor | Fixed (`ccdf94f5`, spec PATCH 1.0.3): a pull request exits 2; the guarded edit was the coordinator's Go; an example runs the step in a sandbox |
| M4 the script's fourth reason `a root commit` was not in the spec's Interface Contract | Minor | Fixed in spec PATCH 1.0.3 (`7ba654e1`) |
| M5 untested branches: `--tree <commit>`, the usage errors, a force-push whose old tip is known here and isn't an ancestor, the `root.yml` skip | Minor | Tests added (`ccdf94f5`): "guard: --tree checks one commit's tree, and a wrong call exits 2 with a usage line", "pre-push: checks only what the rewritten branch adds over the old tip…", and the `root.yml` step run four ways (a pull request with and without its base, a main-branch event with no `before`) |
| M6 this file pointed at a section that didn't exist | Minor | Fixed in this file |

Seen by the reviewer and left as is, by design: the first push to an empty remote is refused as a root commit (`--not --remotes`
lists the first commit); a new branch built on an offender already on a remote-tracking ref passes the hook, and CI catches it.
Left to the maintainer: whether the repository is public (the spec's limits say a push publishes to a public repository, and
`gh repo view` says `PUBLIC` today) and the area doc's older line 337 ("the private repository's Actions minutes", written
before this change). Declined to judge, and owed to the maintainer: Claude Code's permission semantics (AC-3.3, AC-3.4), the
interactive half of AC-1.3, what Dependabot's Docker parser sees (AC-4.4).

No second review round for the fix pass (the coordinator reads the diff).

A full `bin/ci` ran once on the working tree before the fix pass's last commit, because a shell command that merely held the word
"push" in quoted text woke the pre-push hook: 5,562 examples, 1 failure, the `root.yml` example that was red on purpose; every
`bin/ci checks` step green. The run that counts is the final send's.

## Rulings and deviations

- **PATCH 1.0.2 (symlink),** above.
- **Rider 4 (a deny of `deploy/` at the root) is ruled no** by the maintainer (2026-12-18): a root session may read `deploy/`; the spec and `spec/project_config_spec.rb` say so.
- **T8 and T9 are one commit** (`ff63c045`): both are checked by the same spec file and neither is meaningful alone.
- **The area doc's `app.yml:NN` references** moved by a separate commit (`0c857e84`) after the paths lists grew.
- **The transitional `.gitignore` and `.dockerignore` lines stay** until the maintainer has moved the main checkout; the follow-up (delete them and their spec lines) is owed after that, in a root and app pull request.
- **M2's known limit** (above) is recorded in the pull request description for the maintainer to rule on after this wave.
- **The root job as a required check** is a #485 step, not this pull request's.

## Distillation (`distill-feature`)

2026-12-18. The rules of this spec are in the release and deploy area doc (written in T12 and the fix pass, each statement with its
source): the root job, the hooks and the guard script with their limits, the filter's five root paths, the old-name check's root
files, the root session's settings and the bypass rules as a tripwire, the Docker Dependabot entry, the root `.gitignore` and
`.dockerignore`. This step added the area doc's Distillation log row (the pull request's number goes in once it is opened), marked
the index row frozen by that doc with its plan's retirement owed, added the spec's frozen line, and replaced `app/CLAUDE.md`'s
sentence that a root session has no deny rules on the secrets with a pointer. The layout document is the other home of what this
spec changed. No ADR was proposed: ADR 0034 decision 4 already holds the decision, and the symlink and the five-rule tripwire are
recorded in the spec.

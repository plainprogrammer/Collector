# Evidence: spec 098, start `site/` for wyrmshoard.com

**Status:** PASS
**SHA:** 85dee896cc7a9146a694dbb584f58c985efc474e

One read-only `code-reviewer` reviewed `9f051026..cec73298` (the head differs from it only in this folder): **ready to
merge, no Critical and no Important finding**, four Minor findings, no contract drift. The maintainer asked
for the four Minor findings to be fixed before sign-off; they were, in `568565ea` (see Deferred Minors). The criterion-by-criterion record, with what was read, is in
`verification.md`.

## Acceptance Criteria

The spec rules out an RSpec suite for the site, so the "test" of a build criterion is the build check or the probe
script, and of a document criterion a reading. Commands run from `site/` at the SHA above unless a line says otherwise.

| AC | Test (file:line) | Command | Output excerpt | SHA |
|----|------------------|---------|----------------|-----|
| AC-1.1 | `site/bin/build` | `bin/build; find _site -type f` | exit 0; `assets/site.css`, `index.html`, `licence/index.html`, `self-hosting/index.html` | `568565ea` |
| AC-1.2 | probe script (scratchpad, not tracked) | `build_check_probe.sh site` | `ok clean (exit 0)`; `ok missing_layout`, `liquid_syntax`, `undefined_variable`, `undefined_filter`, `invalid_front_matter` `(exit 1)` | `7b2e8761` |
| AC-1.3 | `site/index.md:8,11`, `site/_layouts/default.html:14-15` | read `_site/index.html` | "self-hostable web app for tracking collectibles", "This site is coming soon." | `568565ea` |
| AC-1.4 | `site/self-hosting.md:10-11` | read | one link, to `…/blob/main/app/README.md` | `568565ea` |
| AC-1.5 | `site/licence.md:8-10` | read | "GNU Affero General Public License, version 3 (GNU AGPL v3)", link to `…/blob/main/LICENSE` | `568565ea` |
| AC-1.6 | `site/_layouts/default.html:8,12,14-15` | grep of `_site/` for a loaded absolute address | none | `568565ea` |
| AC-1.7 | `site/Gemfile:4,9`, `site/Gemfile.lock` `PLATFORMS`, `site/_config.yml:2-3,10-13` | read | `jekyll`, `bigdecimal`; `x86_64-linux`; strict Liquid | `568565ea` |
| AC-1.8 | `site/.gitignore:1-5` | `git status --short --ignored site` | `!! site/.jekyll-cache/`, `!! site/_site/` only | `568565ea` |
| AC-2.1 | `.github/workflows/site.yml` | `gh pr checks 516` | `Build the site: pass`. Push half: run 50439217476, event `push`, branch `main`, head `21848c20` (the merge of #516): success (`gh run view 50439217476`) | `568565ea`; run: `21848c20` |
| AC-2.2 | pull request #517 | `gh pr view 517 --json files,statusCheckRollup` | files `site/README.md`; workflows Site and Root, no App; merged as `7b2e8761` | `cfc59262` |
| AC-2.3 | `site.yml:9-18`, `app.yml:11-56` | script over both `paths` lists | no app path under `site/`; no site path under `app/`; shared: `.ruby-version` | `568565ea` |
| AC-2.4 | `site.yml:20-21,27,30-32,36-45` | script over `uses:` lines | no pin of `site.yml` missing from `app.yml` | `568565ea` |
| AC-2.5 | pull request #516 | `gh pr checks 516` | every check passed at `568565ea` | `568565ea` |
| AC-3.1 | `.github/dependabot.yml:34-41`, `app/spec/advisory_response_spec.rb` | `bin/ci` (from `app/`) | "Continuous Integration passed" at `e46ced1b`; the reviewer's run of 11 spec files: 496 examples, 0 failures | `cec73298` |
| AC-3.2 to AC-3.5 | the documents named in the spec | read (`verification.md`) | met; stale sentences nearby are Minor M2 and M3 | `568565ea` |
| AC-3.6 | `site/CLAUDE.md:1`, `site/AGENTS.md`, `site/README.md:11-15` | read | met; no session was opened in `site/` to watch the files load | `568565ea` |

## Diff Branch Coverage

- Coverage command: `unsupported` (the test-strategy steering file declares none); the reviewer enumerated every
  changed branch by hand.
- Threshold: `90`
- Result: `93%` at sign-off, 14 of 15 enumerated branches shown by a run; `100%`, 15 of 15, after the merge, when the
  `push` to `main` trigger was shown (see Uncovered Branches). The reviewer found 10 of 15; four more were run
  afterwards: two warnings ("Jekyll logged 2 warnings or errors", exit 1), a warning followed by a raised error
  (exit 1), the `.ruby-version` trigger (throwaway pull request #519: workflows App, Root and Site, Site green) and an
  app-only change (throwaway pull request #520: App and Root, no Site). Both were closed without merging and their
  app runs cancelled. An earlier attempt, #518, carried a stray progress line and was closed as not showing anything.

## Uncovered Branches

| Branch (file:line) | Test or Ruling |
|--------------------|----------------|
| `.github/workflows/site.yml:13-18`, the `push` to `main` trigger | Ruling: it can only run after the merge; the run is linked from #483 then (AC-2.1). Shown after the merge: `site.yml` run 50439217476 for the push of `21848c20` to `main`, success, linked from #483. No branch is left uncovered |

## Rulings

- `Ruling:` the spec is numbered 098 and not the 486 that `sdd new` chose — it counted the stale remote branch `485-lift-ask-rules-for-the-move` — renamed before any commit, nothing to undo.
- `Ruling:` spec PATCH v1.0.1, AC-1.7 allows `bigdecimal` in the site's `Gemfile` beside Jekyll — Liquid 4 requires it undeclared and Ruby 4.0 no longer ships it, so Jekyll alone does not load — one gem line to remove if the maintainer prefers another route.
- `Ruling:` `bin/build` is a Ruby file that loads the `jekyll` program under the bundle and counts what Jekyll's logger warns or errors — Jekyll prints no level on a line, so a shell filter could not tell its warnings from a gem's notices — a different wrapper of the same build if a shell script is wanted.
- `Ruling:` the baseline `bin/ci` ran in the background while the site's files were written — nothing under `site/` is read by the app's suite — it was green before anything was pushed.
- `Ruling:` the `push` to `main` trigger is shown after the merge, not before — no branch but `main` can show it — if it failed to start, the site would have no check on `main` until the next pull request.

## Deferred Minors

None. The reviewer's four Minor findings were first recorded as deferred and then fixed at the maintainer's direction
(2026-12-18), in `568565ea`:

- M1, `site/bin/build` always uses the site's own `Gemfile`: red, `BUNDLE_GEMFILE=<the app's> site/bin/build` exit 1;
  green, exit 0.
- M2, `docs/repository-layout.md`: "(today at `/`, …)", "today's ci.yml" (twice), "moves to `app/.claude/`" and
  "after the move" for the push hook now describe the layout as it is.
- M3, `app/docs/architecture/release-and-deploy.md`: "Version updates of each Bundler entry reach only the gems its
  `Gemfile` names".
- M4, `site/AGENTS.md` says a template can't read a front matter key some page doesn't set.

After the fixes, at `568565ea`: the probe script's six cases as before; the old-name check clean; 88 examples, 0
failures in the four spec files that read the changed root files; and on #516 every check passed (`Build the site`,
`deploy-guard`, `checks`, `RSpec (1/4)` to `(4/4)`, `ci`, both images).

Declined to judge by the reviewer: whether `NOTICE`'s "no licence statement for it beyond the line under 'The
repository'" implies the site's content is AGPL, which #401 has not ruled.

## Changes after the reviewed head

The code review read `9f051026..cec73298` and the fix pass ended at `568565ea`. After it the branch changed documents
only: this folder, five lessons under `docs/lessons/` (`e6502d4c`), and the distillation, which added the area doc's
Distillation log row and rewrote the index row (`85dee896`) and added the spec's frozen line (`426de5c8`). No file
under `site/` or `.github/`, and no code, changed. The SHA above is `85dee896`, the last commit that changed a file
outside this folder and `docs/lessons/`. Verified again on the head `0fb70fe6`: the probe script's six cases as
before, and every check on #516 passed (`Build the site`, `deploy-guard`, `checks`, the four RSpec shards, `ci`, both
images). The approved lists did not change, so the approval below stands (a Ruling in `progress.md` records this).

## User Approval

- Approved by: James Thompson
- Date: 2026-12-18
- Lists approved: Rulings; Deferred Minors, by having the four fixed first (the chat answer "Fix the 4 minors first", whose terms were: fix them, re-verify, then PASS with the rulings approved)

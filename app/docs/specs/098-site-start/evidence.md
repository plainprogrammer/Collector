# Evidence: spec 098, start `site/` for wyrmshoard.com

**Status:** FAIL
**SHA:** f0afc9c5f07b8c63a8a2c15b190806cf9bf75a71

Status stays FAIL until the maintainer approves the two lists below (User Approval).

One read-only `code-reviewer` reviewed `9f051026..cec73298` (the head differs from it only in this folder): **ready to
merge, no Critical and no Important finding**, four Minor findings, no contract drift. There was nothing for the fix
pass to fix; the Minor findings are deferred below. The criterion-by-criterion record, with what was read, is in
`verification.md`.

## Acceptance Criteria

The spec rules out an RSpec suite for the site, so the "test" of a build criterion is the build check or the probe
script, and of a document criterion a reading. Commands run from `site/` at the SHA above unless a line says otherwise.

| AC | Test (file:line) | Command | Output excerpt | SHA |
|----|------------------|---------|----------------|-----|
| AC-1.1 | `site/bin/build` | `bin/build; find _site -type f` | exit 0; `assets/site.css`, `index.html`, `licence/index.html`, `self-hosting/index.html` | `f0afc9c5` |
| AC-1.2 | probe script (scratchpad, not tracked) | `build_check_probe.sh site` | `ok clean (exit 0)`; `ok missing_layout`, `liquid_syntax`, `undefined_variable`, `undefined_filter`, `invalid_front_matter` `(exit 1)` | `7b2e8761` |
| AC-1.3 | `site/index.md:8,11`, `site/_layouts/default.html:14-15` | read `_site/index.html` | "self-hostable web app for tracking collectibles", "This site is coming soon." | `f0afc9c5` |
| AC-1.4 | `site/self-hosting.md:10-11` | read | one link, to `…/blob/main/app/README.md` | `f0afc9c5` |
| AC-1.5 | `site/licence.md:8-10` | read | "GNU Affero General Public License, version 3 (GNU AGPL v3)", link to `…/blob/main/LICENSE` | `f0afc9c5` |
| AC-1.6 | `site/_layouts/default.html:8,12,14-15` | grep of `_site/` for a loaded absolute address | none | `f0afc9c5` |
| AC-1.7 | `site/Gemfile:4,9`, `site/Gemfile.lock` `PLATFORMS`, `site/_config.yml:2-3,10-13` | read | `jekyll`, `bigdecimal`; `x86_64-linux`; strict Liquid | `f0afc9c5` |
| AC-1.8 | `site/.gitignore:1-5` | `git status --short --ignored site` | `!! site/.jekyll-cache/`, `!! site/_site/` only | `f0afc9c5` |
| AC-2.1 | `.github/workflows/site.yml` | `gh pr checks 516` | `Build the site: pass`. The run for a push to `main` is owed after the merge | `f0afc9c5` |
| AC-2.2 | pull request #517 | `gh pr view 517 --json files,statusCheckRollup` | files `site/README.md`; workflows Site and Root, no App; merged as `7b2e8761` | `cfc59262` |
| AC-2.3 | `site.yml:9-18`, `app.yml:11-56` | script over both `paths` lists | no app path under `site/`; no site path under `app/`; shared: `.ruby-version` | `f0afc9c5` |
| AC-2.4 | `site.yml:20-21,27,30-32,36-45` | script over `uses:` lines | no pin of `site.yml` missing from `app.yml` | `f0afc9c5` |
| AC-2.5 | pull request #516 | `gh pr checks 516` | `Build the site: pass` at `f0afc9c5`; the app's shards were green at `6f0c6249` and are re-running on this head, which changed only `progress.md` | `f0afc9c5` |
| AC-3.1 | `.github/dependabot.yml:34-41`, `app/spec/advisory_response_spec.rb` | `bin/ci` (from `app/`) | "Continuous Integration passed" at `e46ced1b`; the reviewer's run of 11 spec files: 496 examples, 0 failures | `cec73298` |
| AC-3.2 to AC-3.5 | the documents named in the spec | read (`verification.md`) | met; stale sentences nearby are Minor M2 and M3 | `f0afc9c5` |
| AC-3.6 | `site/CLAUDE.md:1`, `site/AGENTS.md`, `site/README.md:11-15` | read | met; no session was opened in `site/` to watch the files load | `f0afc9c5` |

## Diff Branch Coverage

- Coverage command: `unsupported` (the test-strategy steering file declares none); the reviewer enumerated every
  changed branch by hand.
- Threshold: `90`
- Result: `93%`, 14 of 15 enumerated branches shown by a run. The reviewer found 10 of 15; four more were run
  afterwards: two warnings ("Jekyll logged 2 warnings or errors", exit 1), a warning followed by a raised error
  (exit 1), the `.ruby-version` trigger (throwaway pull request #519: workflows App, Root and Site, Site green) and an
  app-only change (throwaway pull request #520: App and Root, no Site). Both were closed without merging and their
  app runs cancelled. An earlier attempt, #518, carried a stray progress line and was closed as not showing anything.

## Uncovered Branches

| Branch (file:line) | Test or Ruling |
|--------------------|----------------|
| `.github/workflows/site.yml:13-18`, the `push` to `main` trigger | Ruling: it can only run after the merge; the run is linked from #483 then (AC-2.1) |

## Rulings

- `Ruling:` the spec is numbered 098 and not the 486 that `sdd new` chose — it counted the stale remote branch `485-lift-ask-rules-for-the-move` — renamed before any commit, nothing to undo.
- `Ruling:` spec PATCH v1.0.1, AC-1.7 allows `bigdecimal` in the site's `Gemfile` beside Jekyll — Liquid 4 requires it undeclared and Ruby 4.0 no longer ships it, so Jekyll alone does not load — one gem line to remove if the maintainer prefers another route.
- `Ruling:` `bin/build` is a Ruby file that loads the `jekyll` program under the bundle and counts what Jekyll's logger warns or errors — Jekyll prints no level on a line, so a shell filter could not tell its warnings from a gem's notices — a different wrapper of the same build if a shell script is wanted.
- `Ruling:` the baseline `bin/ci` ran in the background while the site's files were written — nothing under `site/` is read by the app's suite — it was green before anything was pushed.
- `Ruling:` the `push` to `main` trigger is shown after the merge, not before — no branch but `main` can show it — if it failed to start, the site would have no check on `main` until the next pull request.

## Deferred Minors

- `Finding:` M1, `site/bin/build:12` keeps a `BUNDLE_GEMFILE` the caller already set, so run from inside another bundle (an app hook under `bundle exec`) it fails with a load error instead of building; assign it unconditionally — deferred
- `Finding:` M2, `docs/repository-layout.md` still has "(today at `/`, with its security group)" in the Dependabot table and three sentences that speak of the move as future, under an opening that now says the document describes the layout as it is — deferred
- `Finding:` M3, `app/docs/architecture/release-and-deploy.md`'s sentence on which gems get version updates predates this branch, says "a manifest names" and now reads as being about the Docker entry — deferred
- `Finding:` M4, strict variables make `{{ page.x | default: … }}` and `{% if page.x %}` fail the build for a key a page doesn't set, and `site/AGENTS.md` doesn't warn about it — deferred

Declined to judge by the reviewer: whether `NOTICE`'s "no licence statement for it beyond the line under 'The
repository'" implies the site's content is AGPL, which #401 has not ruled.

## User Approval

- Approved by: not yet
- Date:
- Lists approved:

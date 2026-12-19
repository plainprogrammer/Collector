# Verification: spec 098, start `site/` for wyrmshoard.com

Spec v1.0.1, branch `098-site-start`, issue #483 (tracking #485), pull request #516. The spec rules out an RSpec suite
for the site, so the build criteria are shown by the build check and a probe script, and the document criteria by
reading (`.claude/rules/testing.md`). Commands run from `site/` unless a line says otherwise.

## Evidence by criterion

| AC | Evidence | State |
|---|---|---|
| 1.1 | `bin/build` exits 0 at `7b2e8761`; `find _site -type f` lists `assets/site.css`, `index.html`, `licence/index.html`, `self-hosting/index.html` and nothing else | Done |
| 1.2 | See "The build check's probe" below: missing layout, Liquid syntax error, undefined variable, undefined filter and invalid front matter each exit 1 | Done |
| 1.3 | `_site/index.html`: "Wyrm's Hoard is a self-hostable web app for tracking collectibles, starting with Magic: The Gathering", "This site is coming soon.", links to `/self-hosting/` and `/licence/` in the header | Done, by reading |
| 1.4 | `_site/self-hosting/index.html`: one link, to `https://github.com/plainprogrammer/wyrmshoard/blob/main/app/README.md`; two sentences, no instruction | Done, by reading |
| 1.5 | `_site/licence/index.html`: "licensed under the GNU Affero General Public License, version 3 (GNU AGPL v3)", link to `…/blob/main/LICENSE`; nothing about the site's content, and neither "only" nor "or later", which #401 has not ruled | Done, by reading |
| 1.6 | The three pages name `layout: default`; `_layouts/default.html` links `{{ '/assets/site.css' \| relative_url }}` and writes its three internal links with `relative_url`; a search of `_site/` for a `script`, `img`, `link`, `source` or `iframe` with an absolute address finds none | Done |
| 1.7 | `Gemfile` names `jekyll` and `bigdecimal` (PATCH 1.0.1, with the reason in the file); `Gemfile.lock` is tracked and its `PLATFORMS` has `x86_64-linux` and `arm64-darwin`; `_config.yml` has no `theme` and no `plugins` key, `url: https://wyrmshoard.com`, `baseurl: ""`, and `liquid` with `error_mode: strict`, `strict_filters: true`, `strict_variables: true` | Done, by reading |
| 1.8 | After a build, `git status --short --ignored site` shows only `!! site/.jekyll-cache/` and `!! site/_site/`; `site/.gitignore` names the four folders; `git diff main -- .gitignore` is empty | Done |
| 2.1 | Pull request half: the `Build the site` job on #516 and #517. Push half: the `site.yml` run on `main` after the merge | Done. Pull request half as above. Push half: `site.yml` run [50439217476](https://github.com/plainprogrammer/wyrmshoard/actions/runs/50439217476), event `push`, branch `main`, head `21848c20` (the merge of #516), conclusion success (`gh run view 50439217476`); linked from #483 |
| 2.2 | Probe pull request #517 (base `098-site-start`, diff `site/README.md` only): `Build the site` pass (run 50402982097), `deploy-guard` pass (run 50402982115), and no `app.yml` job. Merged into the branch as `7b2e8761` | Done: the issue's "done when" |
| 2.3 | A script read both workflows' `paths`: no path of `app.yml` is under `site/` or is `site.yml`; no path of `site.yml` is under `app/`; the one path both carry is `.ruby-version` | Done |
| 2.4 | `site.yml`: `actions/checkout@3d3c42e5… # v7.0.1` and `ruby/setup-ruby@d04e0ade… # v1.349.0`, both as `app.yml` has them (compared by script: no pin of `site.yml` is missing from `app.yml`); `persist-credentials: false`; the `Read the Ruby version` step; `working-directory: site` with `bundler-cache: true`; `permissions: contents: read` and no job-level block; `timeout-minutes: 10` | Done, by reading |
| 2.5 | See "Checks on the pull request" below | Recorded there |
| 3.1 | `.github/dependabot.yml`: the fourth entry is `bundler`, `/site`, `["site"]`, weekly, limit 10, after the `/app` entry; the comment above `/app` reads "The app's gems are in app/"; `bin/rspec spec/advisory_response_spec.rb` passes (in the 209-example run and in `bin/ci`) | Done |
| 3.2 | `docs/repository-layout.md`: `grep '\[#483\][^(]'` finds nothing (the two `[#483]` left are issue links); "Target and present" says the document describes the layout as it is and that all four issues have merged; the legend keeps `[maintainer]` and `[later]` only; Intent says two sides exist and the app alone releases; the Site line names `.ruby-version`; the Dependabot table's column is "Made by" | Done, by reading. "All four have merged" became true when #516 merged (`21848c20`) |
| 3.3 | `README.md`: `site/` row "Here, as a placeholder…", `app/` row "Here; the only side that releases", and the site's instructions named under Contributing. `AGENTS.md`: "the only side that releases", "a placeholder today", and `site/AGENTS.md` beside `app/CLAUDE.md`. `NOTICE`: `site/` has its own paragraph pointing at #401 through "Not decided here"; the `mobile/` sentence is kept | Done, by reading |
| 3.4 | `docs/architecture/release-and-deploy.md` (from `app/`): Scope bullet for the site's workflow and entry; the invariant "The site's workflow is…"; the Ruby paragraph names `site.yml`; the Dependabot paragraph names the `/site` entry and already says version updates cover the dependencies a manifest names; a Named constants row; Sources | Done, by reading |
| 3.5 | `docs/specs/README.md` (from `app/`), last row: 098, Approved, Release and deploy and the repository layout | Done |
| 3.6 | `site/CLAUDE.md` is the one line `@AGENTS.md`; `site/AGENTS.md` says what the side is, the no-theme, no-plugins, one-stylesheet rule, `bin/build`, and the `exclude` rule; `site/README.md` gives `bin/build` | Done, by reading. A session started in `site/` has not been opened to watch the files load |

## The build check's probe

`build_check_probe.sh` (a throwaway script, not in the repository) copies `site/` to a temporary folder once per case,
adds one broken page, and runs `bin/build` there. Run at `7b2e8761`:

```
ok    clean (exit 0)
ok    missing_layout (exit 1)
ok    liquid_syntax (exit 1)
ok    undefined_variable (exit 1)
ok    undefined_filter (exit 1)
ok    invalid_front_matter (exit 1)
```

Each failed for its own reason, read from its log: "Build Warning: Layout 'nope' requested in broken.md does not
exist." followed by `bin/build`'s own line; "Liquid Exception: Liquid syntax error"; "undefined variable
nothing_here"; "undefined filter no_such_filter"; "YAML Exception reading … broken.md". On the missing-layout copy,
plain `bundle exec jekyll build --strict_front_matter` exits 0, which is why the check counts warnings. The script
was red first: before `bin/build` existed its clean case failed with exit 127.

## The app's suite

`bin/ci` (from `app/`) passed on `main` at `9f051026` before the work (1423 examples in the last worker, 0 failures)
and on the branch at `e46ced1b` ("Continuous Integration passed in 4m34.74s"). The seven spec files that read
`.github/` or the old name (advisory response, serial workflow, push scope, image publishing, project config,
old-name check, deploy guard) ran alone: 209 examples, 0 failures. `ruby script/old_name/check.rb` is clean.

## Checks on the pull request

On #516 at head `6f0c6249` (the verification record's commit; the head with the last change under `site/` is the
probe's merge, `7b2e8761`, one commit earlier), every check passed:

- `Build the site` (site.yml), run 50403315239: AC-2.5.
- `deploy-guard` (root.yml), run 50403315334.
- `checks`, `RSpec (1/4)` to `(4/4)`, `ci`, `Image (linux/amd64)` and `Image (linux/arm64)` (app.yml), run 50403315288.
  The app's CI runs here because the pull request changes `.github/dependabot.yml`, `AGENTS.md` and files under
  `app/docs/` (Contracts, "This pull request's reach").

## Rulings and deviations

- **Spec PATCH 1.0.1.** The `Gemfile` names `bigdecimal` beside Jekyll; the spec's changelog has the reason.
- **`bin/build` is Ruby, not a shell line.** It loads the same `jekyll` program `bundle exec jekyll` runs and counts
  what Jekyll's logger warns or errors. Jekyll prints no level on a line, so a filter over its output could not tell
  Jekyll's warnings from a gem's notices, which the contract says must not fail the check.
- **The spec's number.** `sdd new` chose 486 from a stale remote branch (`485-lift-ask-rules-for-the-move`); the
  folder and branch were renamed to 098 before the first commit.
- **Not done here, by the spec:** `site/.claude/settings.json` (#514) and the old-name check reading `site/` (#515).

## Implementation review

SPEC-ALIGNED WITH NOTES. One read-only `code-reviewer` (`sdd-review`) reviewed `9f051026..cec73298`: ready to merge,
no Critical and no Important finding, no contract drift, four Minor findings, all fixed at the maintainer's direction
in `568565ea`. The matrix, the branch coverage (14 of 15 at sign-off; the push to `main` was shown after the
merge, so 15 of 15), the rulings and the approval are in `evidence.md`. Three throwaway pull requests against the branch served the coverage: #519
(`.ruby-version` alone starts `site.yml`), #520 (an app-only change does not) and #518 (closed as faulty).

## Distillation (`distill-feature`)

Run on 2026-12-18, before the merge. The spec lists one area with a doc, release and deploy.

- `docs/architecture/release-and-deploy.md` holds what the spec established there: the Scope bullet for the site's
  workflow and Dependabot entry, the invariant "The site's workflow is `.github/workflows/site.yml`…", `site.yml` in
  the Ruby paragraph and the path-filter paragraph, the `/site` entry in the Dependabot paragraph, a Named constants
  row, the spec in Sources (written with the change, `e46ced1b` and `568565ea`) and a Distillation log row naming #516
  (`85dee896`).
- Not distilled, because no area doc covers it: the site itself (Story 1 and AC-3.6). Its rules live in
  `site/AGENTS.md` at the repository root. The root documents of AC-3.2 and AC-3.3 are the layout's own home.
- The index row reads "Frozen in part: Story 2 … and AC-3.1 …, by release and deploy", Plan "none" (a bounded spec
  has no plan, so nothing is owed a retirement). The spec carries its frozen line (`426de5c8`). No supersession.
- No ADR proposed: Jekyll and the side's place were decided by ADR 0034 and the repository layout. `CLAUDE.md`
  restates nothing the spec changed.

## Follow-up after the merge (branch `098-followup-evidence`)

Run on 2026-12-18, after #516 merged at `21848c20`. It records the push half of AC-2.1 (`site.yml` run 50439217476,
success, linked from #483), settles the sentences above that called it owed or the merge future, and changes no
other record. `spec.md` is untouched (spec 027 D4) and the index row stays "Frozen in part" with Plan "none": the
area doc covers only Story 2 and AC-3.1. The coordinator confirmed the routing (a direct documentation fix, no spec
or plan). One read-only Opus review of `625fdaed`: SPEC-ALIGNED WITH NOTES, no Critical and no Important finding.
Its one Minor finding that mattered, "14 of 15 at the review" against evidence.md's "at sign-off", is fixed; the
other, a cell in evidence.md that reads a little redundantly, is left as history. `bin/ci checks` passes.

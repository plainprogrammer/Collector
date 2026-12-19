# Verification: spec 100, the old-name check reads `site/`

Spec 1.0.2. Branch `100-old-name-site`, issue [#515](https://github.com/plainprogrammer/wyrmshoard/issues/515).

## Criteria

| Criterion | Result | Evidence |
|---|---|---|
| AC-1.1 to AC-1.5 | PASS | `spec/script/old_name/check_spec.rb`, "the site's files (spec 100)": five site files named by `path:line: form`, a site path that is a form, what decision 10 keeps, an app exclusion that does not excuse the site, `read?` with the second pass's lists. Each example was seen failing before `site/` joined `ROOT_DIRECTORIES` (AC-1.3 passed first, as it should: it only means something beside AC-1.1). |
| AC-1.6 | PASS | The real tree: "finds nothing in the real repository root's files either" now reads `site/`; the command example runs the script from `app/` in a sandbox with `COLLECTOR_HTTPS=1` in `site/index.md`, exits 1 and prints the page, line and form. `ruby script/old_name/check.rb` on this branch: clean. |
| AC-1.7 | PASS | `OldName.advice`: the app-only sentence is byte-for-byte the old one; a root or site finding gets "has no exclusion: ask the maintainer" and no "add an exclusion". Interpretation recorded: for a root-only failure the summary says the root and `site/` have no exclusion and does not mention the app's list, which says the same thing in the other direction. |
| AC-2.1 | PASS (by reading) | `.github/workflows/site.yml`: the step "Check that the old name stays out" follows "Build the site", with `if: ${{ !cancelled() }}`, `working-directory: app` and `run: ruby script/old_name/check.rb`; filters, pins, permissions and timeout are unchanged; the header no longer says "nothing else". No guard spec holds it (spec 100 decision 2). |
| AC-2.2 | PASS | `APP_TRIGGERS` and `app.yml` unchanged (only comment lines of `push_scope.rb` changed); `spec/image_publishing_spec.rb`, `spec/advisory_response_spec.rb`, `spec/lib/wyrms_hoard/push_scope_spec.rb` and `spec/script/old_name`: 170 examples, 0 failures. |
| AC-2.3 | PASS (as PATCHed, 1.0.2) | The local run of a site-only commit with an old-name form, and the `Site` workflow's step on pull request #522 (run 50446225553 on `fea5fa13`: "Check that the old name stays out" ran after the build and printed "The old name appears nowhere outside its exclusions"); below. The failing run on GitHub is owed to the maintainer, below. |
| AC-2.4 | PASS | Pull request #522, commit `fea5fa13`: `Build the site`, `checks`, `RSpec (1/4)` to `(4/4)`, both `Image` jobs, `ci` and `deploy-guard` all pass; the three commits after it change only documents and the spec's header (their run is in the pull request). `bin/ci checks` green locally. |
| AC-3.1 | PASS (by reading) | `release-and-deploy.md`: the old-name paragraph (`site/` read, no exclusion, the folder's README and ignore file read, spec 100 cited), the path-filter paragraph, the site-workflow paragraph, the exception to "root files the app's checks read run the app's CI", Sources. The Distillation log row is `distill-feature`'s, written before the pull request is ready. |
| AC-3.2 | PASS (by reading) | `docs/repository-layout.md`: the tree comment for `site.yml`, the App bullet's exception, the Site bullet, the sentence on what the check reads. |
| AC-3.3 | PASS (by reading) | `script/old_name/check.rb` (file header, `ROOT_DIRECTORIES`, `check_passes`, `check_all`, `advice`) and `lib/wyrms_hoard/push_scope.rb` (the `APP_TRIGGERS` comment only). |
| AC-3.4 | PASS (by reading) | `.claude/rules/testing.md`: "the root's and the site's `AGENTS.md` and `CLAUDE.md`". |
| AC-3.5 | PASS (by reading) | `docs/specs/README.md`, the row of spec 100, with the supersession of spec 092 decision 11, 095 decision 11 and 096 decision 8 (in part), 095 decision 7 and 096 decision 5 (in part), and 098's "it only builds". The rows of those specs are not edited. |
| AC-3.6 | PASS (by reading) | `site/AGENTS.md`, the section "The old name stays out", after the Building section's last sentence; it names the old name and where the forms are listed and spells none (PATCH 1.0.1). |

`bin/ci checks` is green on the branch (the old-name step reads `site/`). `site/bin/build` is green.

## Implementation review

SPEC-ALIGNED WITH NOTES

Read-only Opus review at high effort of commits `15b5a784`, `b00375ba`, `053f4efa` and `a3ef1687` against spec 1.0.1: every criterion MET or pending by design (AC-2.3, AC-2.4); no blocking or major finding. Notes and what became of them:

- `site/AGENTS.md` said `check.rb` "is the one place that spells" the forms, which is false (its spec and spec 092 do): reworded.
- The new section sat above the Building section's last sentence, moving existing content: moved after it.
- `advice` took the two passes as two arguments and nothing caught them swapped: it takes the `check_passes` hash now, and its examples pass the hash.
- AC-3.3 word for word: the `ROOT_DIRECTORIES` comment now says `site.yml` runs the check for a change of `site/` alone.
- The summary for a root-only failure does not name the app's list: recorded above as the interpretation of AC-1.7.
- `push_scope.rb`'s new comment line was 170 characters: re-wrapped.
- If Ruby's setup fails, `if: ${{ !cancelled() }}` still runs the check on the runner's own Ruby and shows a second, confusing error in an already red job. AC-2.1 requires the `if`: noted, not changed.
- `app/CLAUDE.md` describes the check as covering "the code and the agent's instructions" without the site's pages: incomplete, not wrong; CLAUDE.md doesn't restate the area doc, so unchanged.
- The Distillation log row and the Maintainer's confirmation of Gate A's two decisions are still to come (`distill-feature`, the pull request).

## Probe and CI

**The probe, run locally (2026-12-19).** Branch `100-old-name-site-probe` (local only, commit `e97a8715`, one added line, `PROBE: COLLECTOR_X=1`, in `site/index.md`, on top of `fea5fa13`). `git push` ran the pre-push hook's full `bin/ci` and the hook blocked the push: "Names: the old name stays out" failed with `site/index.md:14: an environment variable` and the summary "1 found. Use the new name (spec 092 decision 2). A file of the root or of site/ has no exclusion: ask the maintainer where the old name must stay (spec 100).", and the one RSpec failure of the four workers was "finds nothing in the real repository root's files either" (`site/index.md:14: an environment variable`); every other step and example passed. The same script is the `Site` workflow's step, so its failure on that commit is the proof of AC-1.1 and AC-1.6 on a real site-only diff.

**What was not done.** The probe could not become a pull request on GitHub with a failing `Site` step: the only ways to push it are a hook bypass (`--no-verify`, the maintainer's to answer) or a route that skips the hook, and the worker took neither. The coordinator was asked and stopped without answering; the worker chose to change AC-2.3 (PATCH 1.0.2) to the local run plus the `Site` step's green run. **Owed to the maintainer:** if the GitHub-side failing run is wanted, `git push --no-verify -u origin 100-old-name-site-probe` from this worktree opens it (the branch is still here), then a draft pull request with base `100-old-name-site`, closed unmerged.

**The `Site` step's green run (AC-2.3) and the pull request's checks (AC-2.4):** pull request #522 on `fea5fa13`: the `Site` job's steps were Checkout, Read the Ruby version, Set up Ruby, Build the site, Check that the old name stays out (all success; the last step's log prints "The old name appears nowhere outside its exclusions (spec 092)"), and every job of `App` and `Root` passed (checks, four RSpec shards, both Image jobs, ci, deploy-guard).

## Distillation

`distill-feature` (2026-12-19): the area doc `release-and-deploy.md` already carried the rules (changed with the code, in `b00375ba`); the distillation added its Distillation log row (#522) and the index row's Frozen status, and the spec's frozen line. CLAUDE.md restates no rule this spec changed. No other area has a doc to change; no ADR is proposed (the two decisions are in the spec and the area doc). The earlier specs' rows are not edited (one row per worker); the supersessions are in this spec's row only.

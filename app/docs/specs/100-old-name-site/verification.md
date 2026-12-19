# Verification: spec 100, the old-name check reads `site/`

Spec 1.0.1. Branch `100-old-name-site`, issue [#515](https://github.com/plainprogrammer/wyrmshoard/issues/515).

## Criteria

| Criterion | Result | Evidence |
|---|---|---|
| AC-1.1 to AC-1.5 | PASS | `spec/script/old_name/check_spec.rb`, "the site's files (spec 100)": five site files named by `path:line: form`, a site path that is a form, what decision 10 keeps, an app exclusion that does not excuse the site, `read?` with the second pass's lists. Each example was seen failing before `site/` joined `ROOT_DIRECTORIES` (AC-1.3 passed first, as it should: it only means something beside AC-1.1). |
| AC-1.6 | PASS | The real tree: "finds nothing in the real repository root's files either" now reads `site/`; the command example runs the script from `app/` in a sandbox with `COLLECTOR_HTTPS=1` in `site/index.md`, exits 1 and prints the page, line and form. `ruby script/old_name/check.rb` on this branch: clean. |
| AC-1.7 | PASS | `OldName.advice`: the app-only sentence is byte-for-byte the old one; a root or site finding gets "has no exclusion: ask the maintainer" and no "add an exclusion". Interpretation recorded: for a root-only failure the summary says the root and `site/` have no exclusion and does not mention the app's list, which says the same thing in the other direction. |
| AC-2.1 | PASS (by reading) | `.github/workflows/site.yml`: the step "Check that the old name stays out" follows "Build the site", with `if: ${{ !cancelled() }}`, `working-directory: app` and `run: ruby script/old_name/check.rb`; filters, pins, permissions and timeout are unchanged; the header no longer says "nothing else". No guard spec holds it (spec 100 decision 2). |
| AC-2.2 | PASS | `APP_TRIGGERS` and `app.yml` unchanged (only comment lines of `push_scope.rb` changed); `spec/image_publishing_spec.rb`, `spec/advisory_response_spec.rb`, `spec/lib/wyrms_hoard/push_scope_spec.rb` and `spec/script/old_name`: 170 examples, 0 failures. |
| AC-2.3 | PENDING | The probe pull request (below). |
| AC-2.4 | PENDING | The `Site` workflow and the app checks on the head commit (below). |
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

To be filled in: the probe pull request's number and what its `Site` run showed (AC-2.3), and the pull request's checks on the head commit (AC-2.4).

# SDD progress — spec: docs/specs/098-site-start/
Phase: specify — started — 2026-12-18
Phase: specify — complete — 2026-12-18
Phase: execute — started — 2026-12-18
Ruling: the spec is numbered 098 and not the 486 that sdd new chose — sdd new counted the stale remote branch 485-lift-ask-rules-for-the-move; the spec counter stood at 097 — a renamed branch and folder before any commit, nothing to undo
Ruling: the baseline bin/ci runs in the background while the site's files are written — nothing under site/ is read by the app's suite, and no RSpec of this branch runs beside it — if the baseline is red, work stops and nothing is pushed
Ruling: spec PATCH v1.0.1: AC-1.7 allows bigdecimal in the site's Gemfile beside Jekyll — Liquid 4 requires bigdecimal undeclared and Ruby 4.0 no longer ships it, so Jekyll alone does not load — one extra gem line to remove if the maintainer prefers a pinned google-protobuf or another route
Ruling: bin/build is a Ruby file that loads the jekyll program under the bundle and counts what Jekyll's logger warns or errors — Jekyll prints no level on a line, so a shell filter over its output could not tell its warnings from a gem's notices; the program run is the one bundle exec jekyll runs — a different wrapper of the same build if the maintainer wants a shell script
Task AC-1.1..AC-1.8: complete — commits 2ec96f70..2ec96f70 — tests: build-check probe 6 of 6 cases as expected (clean exit 0; missing layout, Liquid syntax, undefined variable, undefined filter, invalid front matter exit 1); _site holds 4 files
Task AC-3.6: complete — commits 2ec96f70..2ec96f70 — tests: read; site/CLAUDE.md imports AGENTS.md; bin/build exit 0 with the three documents excluded
Task AC-1.1: complete — commits 2ec96f70..2ec96f70 — tests: build-check probe 6 of 6 as expected (clean exit 0, five broken inputs exit 1)
Task AC-1.2: complete — commits 2ec96f70..2ec96f70 — tests: build-check probe 6 of 6 as expected (clean exit 0, five broken inputs exit 1)
Task AC-1.3: complete — commits 2ec96f70..2ec96f70 — tests: bin/build exit 0 and _site holds 4 files, built pages and sources read
Task AC-1.4: complete — commits 2ec96f70..2ec96f70 — tests: bin/build exit 0 and _site holds 4 files, built pages and sources read
Task AC-1.5: complete — commits 2ec96f70..2ec96f70 — tests: bin/build exit 0 and _site holds 4 files, built pages and sources read
Task AC-1.6: complete — commits 2ec96f70..2ec96f70 — tests: bin/build exit 0 and _site holds 4 files, built pages and sources read
Task AC-1.7: complete — commits 2ec96f70..2ec96f70 — tests: bin/build exit 0 and _site holds 4 files, built pages and sources read
Task AC-1.8: complete — commits 2ec96f70..2ec96f70 — tests: bin/build exit 0 and _site holds 4 files, built pages and sources read
Task AC-3.6: complete — commits 2ec96f70..2ec96f70 — tests: bin/build exit 0 and _site holds 4 files, built pages and sources read
Task AC-2.1: complete — commits 498cfb1f..498cfb1f — tests: filters and pins compared with app.yml by script, 209 examples and 0 failures in the specs that read .github
Task AC-2.3: complete — commits 498cfb1f..498cfb1f — tests: filters and pins compared with app.yml by script, 209 examples and 0 failures in the specs that read .github
Task AC-2.4: complete — commits 498cfb1f..498cfb1f — tests: filters and pins compared with app.yml by script, 209 examples and 0 failures in the specs that read .github
Task AC-3.1: complete — commits 3079737e..3079737e — tests: 209 examples and 0 failures, spec/advisory_response_spec.rb among them
Task AC-3.2: complete — commits e46ced1b..e46ced1b — tests: read, old-name check clean
Task AC-3.3: complete — commits e46ced1b..e46ced1b — tests: read, old-name check clean
Task AC-3.4: complete — commits e46ced1b..e46ced1b — tests: read, old-name check clean
Task AC-3.5: complete — commits 14ee0505..14ee0505 — tests: read
Task AC-2.2: complete — commits cfc59262..7b2e8761 — tests: probe pull request 517 ran Build the site and deploy-guard green and no app.yml job
Task AC-2.5: complete — commits 6f0c6249..6f0c6249 — tests: pull request 516 Build the site pass on head 6f0c6249, all app.yml and root.yml checks pass
Phase: execute — complete — 2026-12-18
Phase: review — started — 2026-12-18
Finding: M1 site/bin/build keeps a BUNDLE_GEMFILE the caller already set and fails inside another bundle — deferred
Finding: M2 the repository layout keeps four sentences that speak of the move as future — deferred
Finding: M3 the area doc's sentence on version updates reads as being about the Docker entry — deferred
Finding: M4 site/AGENTS.md does not warn that strict variables forbid reading an optional front matter key — deferred
Ruling: the push to main trigger of site.yml is shown after the merge and not before — no branch but main can show it — the site would have no check on main until the next pull request if it failed to start
Fix: M1 — site/bin/build sets BUNDLE_GEMFILE unconditionally — red exit 1 then green exit 0 with the app's Gemfile in the environment
Fix: M2 — the repository layout's four sentences on a future move now describe the layout as it is — read
Fix: M3 — the area doc's sentence on version updates names the Bundler entries — read
Fix: M4 — site/AGENTS.md says what strict variables forbid — read
Phase: review — complete — 2026-12-18 — evidence PASS
Phase: finish — complete — 2026-12-18
Ruling: the evidence's SHA moves from 568565ea to 85dee896 without a new sign-off question — the commits between changed documents only (lessons, the distillation log row, the index row), the two approved lists are unchanged, and the build probe and every check on the pull request were run again on the head — the maintainer reads the distillation in the pull request and can ask for the question
Ruling: the push half of AC-2.1 is recorded after the merge, in verification.md and evidence.md only, spec.md untouched under spec 027 D4, the index row unchanged — site.yml run 50439217476 on 21848c20 passed and the row already reads Frozen in part per the legend — a later reading that wants the row changed is a one-line edit

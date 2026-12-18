# Verification: spec 092, rename the application to Wyrm's Hoard (#433)

**Status:** pull requests A to D built and checked, release 0.4.0 published (AC-5.6, AC-5.7), the maintainer's instance
upgraded to it (AC-5.8) and the cleanup's live dry run taken (AC-5.5): every criterion has its evidence. Evidence is
from fresh runs between 2026-12-13 and 2026-12-15; the rulings made during the work are in [progress.md](progress.md).

## Implementation review

SPEC-ALIGNED, AC-5.6 to AC-5.8 owed to the release (#439, #440)

`sdd-review` Mode B, read-only, on Opus, over `git diff 775d69a9..HEAD` (pull requests A to D), on 2026-12-14, before
pull request D's merge (decision 18).

- **First pass: NOT ALIGNED.** Four blocking document findings:
  - AC-8.4: spec 085's supersession was missing in both directions of the index.
  - AC-8.1: two 0.4.0 notes in `docs/releasing.md` still said "Collector".
  - The release and deploy area doc gave `UPSTREAM_SOURCE` as the old URL.
  - `Footer.md`'s example kept the old source link and a "Wyrm's Hoard 0.3.0".

  Non-blocking:
  - the old-name check crashed under `LC_ALL=C` (`line_at` read in the locale's encoding);
  - a pattern exclusion excused every form on its line;
  - `PARTIAL` and the upgrade proof spelled the old backup prefix as `(?:wyrms-hoard|collector)-backup`, which the check can't see, so the prefix had no written exclusion (AC-7.5);
  - the swap rule's comment said it ignored the number of links;
  - the spec's Branch line.
- **Fixed** in `cf9eff4a` (the check, with two new examples), `28fbd752` (the prefix spelled out, with a `create.rb` exclusion citing decision 12; the comment) and `eecba4e7` (the documents). The Branch line was set at distillation.
- **Second pass: SPEC-ALIGNED.** All seven findings closed, nothing new. One theoretical note, not blocking: `covers?` removes the exclusion's text before re-testing a line, which could join its neighbours into a new match. That would be a false failure, never a miss, and no current line does it.

## Phase 0: the repository (AC-8.6)

- `gh repo rename wyrmshoard --yes`; `gh repo view` → `plainprogrammer/wyrmshoard https://github.com/plainprogrammer/wyrmshoard`.
- `git remote -v` names `git@github.com:plainprogrammer/wyrmshoard.git` for fetch and push; `git ls-remote origin HEAD` → `775d69a9…`.
- `curl -sI https://github.com/plainprogrammer/Collector | grep -i '^location'` → `location: https://github.com/plainprogrammer/wyrmshoard`.
- The first push to the renamed repository was pull request A's branch; pull requests A (#468), B (#470) and C (#471) merged with CI green there.

## Story 1: the comments come first (pull request A, #468)

| AC | Evidence |
|---|---|
| AC-1.1 | T1.1's list script (`tmp/092_comment_list.rb`, the plan's code) on `main` before A: `98 objects` (94 under `lib/collector/`, the four of AC-1.2); after A: `0 objects`. A fourth commit gave the `Collector` namespace its own summary when the header comments moved to their classes (progress.md ruling). |
| AC-1.2 | `ScannersHelper#ocr_engine_path`, `BackupHelpers#release_versions`, `#restore_backup`, `#scratch_root` have summaries (commit `087c3c3f`). |
| AC-1.3 | `git diff origin/main -- lib app spec` filtered to non-comment, non-blank lines printed nothing; `bin/ci` passed on `244aced1` (5279 examples, 0 failures). |
| AC-1.4 | `bin/ci` on pull request B's branch: "Docs: new and changed public code has a comment" passed with the ratchet's rules unchanged. |

## Story 2: the internal names (pull request B, #470)

| AC | Evidence |
|---|---|
| AC-2.1, AC-2.2 | `spec/rename_internal_names_spec.rb` (red 4/3, then green; deleted in D as the plan says); the plan's search for `Collector::`, `module Collector`, `lib/collector` and the old asset directories printed nothing; `bin/rails zeitwerk:check` → "All is good!". Since D, the old-name check holds this. |
| AC-2.3 | Dev server on B's branch: every asset the licences page and three signed-in pages load returned 200 (33 per page, 7 under `/assets/wyrms_hoard/`: the four fonts and the four logos). |
| AC-2.4 | `spec/rename_internal_names_spec.rb`'s command example (until C renamed the command). |
| AC-2.5 | `bin/ci` on `e158386b` passed (5283 examples, 0 failures); Brakeman's ignore file re-fingerprinted: the same 4 ignored warnings, only the one naming the module changed its `fingerprint`, `code` and `note`; `bin/brakeman --exit-on-warn` exit 0. CI's image job passed its smoke tests on #470. |
| AC-2.6 | `.dockerignore` and `bin/image-smoke` name `lib/wyrms_hoard/ghcr_cleanup.rb`, `ci_groups.rb`, `ci_shard.rb`, `push_scope.rb`; the image smoke passed in CI. |
| AC-2.7 | Simulated with curl on the dev server: with the session cookie dropped (as `_collector_session` is ignored after the rename), a form posted with the old token was refused once (422, "Can't verify CSRF token authenticity"), the `session_id` sign-in survived, and a reloaded token passed the CSRF check. A real restart from `main` to B was not run. |
| AC-2.8 | `docs/design-system/previews/Button.html`, served from the checkout, loads the three `wyrms_hoard/` stylesheets and styles `c-btn--primary` (teal background, 8px radius, IBM Plex Sans). Its one font 404 is `tokens.css`'s absolute Propshaft path, the same on `main`; `preview-fonts.css`'s relative override loads. |
| AC-2.9 | Not exercised: the coordinating session started in another repository, so Collector's Claude Code pre-push hook didn't run on the pushes. `.claude/hooks/pre_push_ci.rb` requires `lib/wyrms_hoard/push_scope`, names `WyrmsHoard::PushScope`, and passes `ruby -c`; `spec/lib/wyrms_hoard/push_scope_spec.rb` passes. |
| AC-2.10 | `db/prices_structure.sql`'s five `CREATE` lines carry `/*application='WyrmsHoard'*/`, regenerated from the migrations with the old file moved aside (progress.md ruling: on an empty database `db:migrate` loads the structure file). |
| AC-2.11 | Every path in `spec/support/runtime_log.txt` exists (the plan's loop printed nothing). |
| AC-2.12 | `spec/rename_internal_names_spec.rb` pinned the command; B's diff left titles, messages, settings and the logo files' names alone. |
| AC-2.13 | `.claude/skills/wyrms-hoard-design-system/SKILL.md`'s `name:` is `wyrms-hoard-design-system`; `CLAUDE.md` names it. |

## Story 3: the operator contract (pull request C, #471)

| AC | Evidence |
|---|---|
| AC-3.1, AC-3.2 | `spec/old_settings_spec.rb` (each reader, new name on, old name off). On images built locally: `WYRMS_HOARD_CURRENCY=EUR` and `WYRMS_HOARD_TRUSTED_PROXIES=10.0.0.5` took effect; `WYRMS_HOARD_HTTPS=true` → `force_ssl` true, `COLLECTOR_HTTPS=true` → false. |
| AC-3.3 | Only `db/migrate` reads `COLLECTOR_CURRENCY`; since D the old-name check enforces it (C's grep example moved there). |
| AC-3.4 | `spec/tasks/wyrms_hoard_rake_spec.rb` (and `collector:user` is gone). |
| AC-3.5, AC-3.6 | `spec/image_publishing_spec.rb`. |
| AC-3.7 | `spec/old_settings_spec.rb` build-facts example; `printenv` in `wyrms-hoard:local` built with the three arguments. |
| AC-3.8 | `spec/lib/wyrms_hoard/backup/create_spec.rb`, `archive_spec.rb`, `spec/tasks/backup_restore_rake_spec.rb`. |
| AC-3.9 | `spec/lib/wyrms_hoard/dev_certificate_spec.rb`, `spec/script/worktree/with_mise_spec.rb`. |
| AC-3.10 | Pull request C's documents; read again in D (AC-8.1 below). |

## Story 4: data made before the rename

| AC | Evidence |
|---|---|
| AC-4.1 | Restore of `collector-backup-20261214T224136Z.tar.gz` (made by 0.3.0) with the new image: "Restored … into /rails/storage."; `restore_spec.rb`. |
| AC-4.2 | `restore_spec.rb` "whatever its file name's prefix". |
| AC-4.3, AC-4.4 | `create_spec.rb` (both prefixes swept), `restore_spec.rb` (both temporaries removed). |
| AC-4.5 | An export downloaded from 0.3.0 previewed on the renamed instance ("nothing to change"); a copy with one more location previewed "Locations added 1" and applied (303), giving `["Binder A", "Binder B"]`. |
| AC-4.6 | `spec/models/collection_export_spec.rb` and `spec/export_format_document_spec.rb`, 59 examples, 0 failures; no change under `app/models/export_format/` in C. D changes the schemas' `title` and `description` only (AC-6.9). |
| AC-4.7 | After the upgrade the account kept GBP while the instance default was EUR (`bin/rails runner` printed `GBP` and the EUR unit). |

## Story 5: the image and the upgrade proof

| AC | Evidence |
|---|---|
| AC-5.1 | After #471 merged, `main`'s CI (`a60ebe69`) succeeded and published `ghcr.io/plainprogrammer/wyrmshoard` version 1767557235 tagged `sha-a60ebe6,edge`. The old package's version list before the merge is kept for T5.2 (711 versions; `0.3,0.3.0,latest` on 1551648044). |
| AC-5.2 | `bin/upgrade-smoke collector:v030local wyrms-hoard:local --previous-version 0.3.0` → `OK: v0.3.0 (collector@sha256:9e5f51ae…) upgraded to e5dac5155d78; 28 tables compared, behaviour verified, 67 s` (0.3.0 built from its tag; local ghcr pulls are denied on this machine). |
| AC-5.3, AC-5.4 | `spec/script/upgrade/harness_spec.rb` (`.repository_for`, the override, both backup prefixes). |
| AC-5.5 | `spec/lib/wyrms_hoard/ghcr_cleanup_spec.rb` pins the three URLs to `wyrmshoard`. The maintainer's live dry run on 2026-12-15, from `main` after #475 (`GH_TOKEN="$(gh auth token)" script/worktree/with_mise bin/ghcr-cleanup`), printed `Dry run: nothing is deleted (pass --delete to delete).` and `9 versions: 3 tagged, 6 referenced, 0 too young, 0 selected`. The 9 are the `wyrmshoard` package's whole list (`gh api …/container/wyrmshoard/versions` lists 9; the old package has 714), so it reads the new package only. |
| AC-5.6 | T5.1, 2026-12-14, with no saved `ghcr.io` login: a pull token for `repository:plainprogrammer/wyrmshoard:pull` and a manifest request for `edge` → `200`. The package reports `visibility: public`, linked to `plainprogrammer/wyrmshoard`; #439 closed. |
| AC-5.7 | T5.2, 2026-12-15. #474 named the 0.4.0 seed; the annotated tag `v0.4.0` is on its merge commit `ee58f20b`. The release run 49604536362 succeeded: `bin/ci`'s checks and four RSpec shards, both `Image` jobs, `Publish manifest list`. Each `Image` job's upgrade smoke: `OK: v0.3.0 (ghcr.io/plainprogrammer/collector@sha256:6c5b691d…) upgraded to ee58f20b2414; 28 tables compared`, and the image and backup smokes passed. (1) The package's tags include `0.4.0`, `0.4` and `latest`, and no `0`. (2) The anonymous request for `0.4.0` → `200`; its index lists `linux/amd64` and `linux/arm64`. (3) Pulled with no `ghcr.io` login, `bin/image-smoke ghcr.io/plainprogrammer/wyrmshoard:0.4.0` → `OK: … passed the smoke test`; the image's build facts are `WYRMS_HOARD_VERSION=0.4.0` and revision `ee58f20b…`, and its licence line reads `Wyrm's Hoard 0.4.0 (ee58f20) is free software under the …`. (4) The old package's list has 714 versions against the 711 kept before #471's merge: the three new ones (1767307346, 1767308901, 1767312145 `sha-0217e5c,edge`, created 22:28Z on 2026-12-14) are #470's `edge`, published seven minutes after the list was taken, as the plan has A and B publish to the old package. Nothing was added after #471, and `0.3,0.3.0,latest` is still on 1551648044 (ADR 0033 decision 3). |
| AC-5.8 | T5.3, 2026-12-15. The maintainer upgraded their instance, a TrueNAS Apps install, from 0.3.0 to 0.4.0 by the 0.4.0 upgrade notes and reported: "I upgraded my TrueNAS Apps install to Wyrm's Hoard 0.4.0 without issue." No note was reported wrong, so no correction followed. #440 closed. |

### The upgrade notes, command by command (decision 17, AC-8.2)

Run on the development machine with scratch volumes (`092-old-storage`, `092-new-storage`, project `092compose`) and a
scratch host directory under the worktree; `chmod 0777` stood in for the notes' `sudo chown 1000:1000` / `sudo install
-o 1000 -g 1000`, which are for a Linux host.

- **Kamal form (plain `docker run`):** 0.3.0 with `COLLECTOR_CURRENCY=GBP`; `collector:user[admin@example.test]` with
  `COLLECTOR_PASSWORD` → "Created admin"; a location added; the export downloaded. Stopped. Step 6's backup →
  `Backup written: /backups/collector-backup-20261214T224136Z.tar.gz` (1 account, 1 user, 0 lots). Step 6's restore with
  `-u 1000` and the new image → restored. The new image started on the new volume; sign-in with the 0.3.0 password → 303.
- **Compose form:** 0.3.0's `compose.yaml` with `COLLECTOR_IMAGE`; step 5's three commands as written →
  `collector-backup-20261214T224424Z.tar.gz`; the new `compose.yaml` with `WYRMS_HOARD_IMAGE`; restore and `up -d` as
  written; sign-in → 303.
- **Step 8's recovery (Compose):** 0.4.0 on an empty volume redirected `/` to `/registration/new`; `docker compose down`
  and `docker volume rm 092compose_wyrms_hoard_storage` succeeded; 0.3.0 again on the old volume listed its admin.
- No command needed correcting. The three `bin/kamal` lines are first run by the maintainer's upgrade (AC-5.8).

## Story 6: the display name (pull request D)

| AC | Evidence |
|---|---|
| AC-6.1, AC-6.7 | `spec/requests/shell_spec.rb` (title and `application-name`), `spec/design_system_files_spec.rb` (the manifest), the title specs. |
| AC-6.2, AC-6.3 | `spec/system/design_system_deck_rules_spec.rb` and `app_bar_headers_spec.rb`; [screenshots](screenshots/), from a throwaway system spec with factory data, in both themes: the signed-in app bar at 1280px, 762px (mark and text), 761px (mark alone, five links on one line) and 360px (mark alone, tab bar), and the sign-in page at 1280px (mark and text) and 360px. The 761 and 762 shots are narrow frames of that width, because media queries count the scrollbar. Decision 14's measurements: five links fit beside the mark and text from 737px; the mark and text are 180.57px wide; four links at 640px don't fit. The swap point S is 762px (737 + 25): the signed-in header shows the mark and text at 762px and the mark alone at 761px and 640px. The swap rule keeps `:has(.c-appbar__nav > :nth-child(2))`, so the brand app bar and the visitor's one-link header keep the text at 640px as AC-6.3 requires (progress.md ruling); spec 057 AC-1.6 is superseded in full for headers of two or more links. |
| AC-6.4 | Request and system specs on the brand link's and search's accessible names; every logo `alt` is empty inside the labelled link. |
| AC-6.5 | `spec/design_system_files_spec.rb` expects `wyrms-hoard-mark.svg` and `wyrms-hoard-mark-reversed.svg`; the wordmark SVGs are deleted. |
| AC-6.6, AC-6.12 | `spec/requests/licence_line_spec.rb`, `footer_spec.rb`, `spec/lib/wyrms_hoard/build_facts_spec.rb`. |
| AC-6.8 | The message specs of the import, backup, restore and start check (T4.4's list). |
| AC-6.9 | `spec/models/export_format/rules_spec.rb` (the two copies identical), the schema specs; `$id` and `format` unchanged. |
| AC-6.10 | `spec/models/mtg/scryfall/client_spec.rb`, `ocr_engine_spec.rb`, the cleanup's specs (`wyrms-hoard/`). |
| AC-6.11 | `spec/script/yard/links_spec.rb`, `site_spec.rb`; `.yardopts`' title. |

## Story 7: the old name can't come back unnoticed

| AC | Evidence |
|---|---|
| AC-7.1 | `bin/ci` on `27c15fe6`, the final run: every step passed, "Names: the old name stays out" among them, and RSpec 5345 examples, 0 failures, 1 pending (an earlier run had two scanner layout failures from a test run overlapping it on the same database; the file alone passed, 19 examples, 0 failures). `ruby script/old_name/check.rb` → "The old name appears nowhere outside its exclusions (spec 092)." in 0.79 s (`time`: real 0.79, under the NFR's 5 s), under UTF-8 and, since `cf9eff4a`, under `LC_ALL=C`. |
| AC-7.2 to AC-7.6 | `spec/script/old_name/check_spec.rb`, 41 examples, 0 failures, nothing pending. |
| AC-7.7 | Read: `.claude/rules/testing.md`'s last line names the two exceptions. |
| AC-7.8 | `spec/config/ci_definition_spec.rb`; and with `Set COLLECTOR_HTTPS.` appended to `CLAUDE.md` (in place, then restored), `bin/ci checks` failed at "Names: the old name stays out" with `CLAUDE.md:68: an environment variable`, every earlier step passing. |

## Story 8: the documents and the records

| AC | Evidence |
|---|---|
| AC-8.1 | The reading below. |
| AC-8.2 | `docs/releasing.md`'s `### 0.4.0` notes, run as above. |
| AC-8.3 | Read: the release and deploy area doc states the two-package rule (ADR 0033 decision 4), the frozen old package (decision 3) and the sweep's two prefixes and old temporaries (spec 092 decision 12), with the Named constants table updated. |
| AC-8.4 | Read: row 092's Supersedes cell and each named row's Superseded by cell, filled in parts by B, C and D. |
| AC-8.5 | `git diff 775d69a9..HEAD -- 'docs/specs/0*/' 'docs/adr/0*.md' docs/lessons docs/superpowers ':!docs/specs/092-rename-to-wyrms-hoard'` is empty; so is the diff of `db/migrate`, `spikes` and `.kamal`. |

### The living documents (AC-8.1)

Each document of decision 15 was renamed in B, C or D and read in D. What each still names, and why:

- `README.md`, `CLAUDE.md`, `.claude/CLAUDE.md`, `.claude/rules/`, `.claude/skills/`: the application is Wyrm's Hoard; old forms only where decision 10 keeps them (the collector number, the person) and the 0.3.0 upgrade steps' old names.
- `docs/architecture/*.md`: issue, pull request and commit links to `plainprogrammer/Collector` (decision 15); the release and deploy doc's old-package and old-prefix rules (decisions 12, 13); tenancy's "Collector / visitor" and catalog core's "Collector-number order" (the person and the card's label, decision 10).
- `docs/releasing.md`: the 0.3.0-and-earlier notes and the 0.4.0 notes' "before" names.
- `../docs/roadmap.md`: its dated decision-log rows. `../docs/north-star.md`: "Collector choices are stored …" (the person).
- `docs/export-format/`: the identifier `collector-export`, `urn:collector:`, and the fixtures' `"generator": "Collector 0.2.1"` (a file 0.2.1 wrote).
- `docs/design-system/`: none.
- `.claude/memory/`: what a memory says happened (pulls from the frozen old package, kept with a note), checkout paths and the memory files' own names.

## Distillation (spec 027 D6)

`distill-feature`, state 2, on 2026-12-14 before pull request D's merge (`50e68fc9`, `275344c9`):

- **Release and deploy** gains the old-name check's rule (decision 11, AC-7.1 to AC-7.6). Its two-package rule, frozen old package, backup prefixes and sweep, and the upgrade proof's repository by version were written in pull request C.
- **Sources:** catalog operations, collection and lots and scanner gain spec 092; the other five had it from C and D.
- **Distillation log:** every area doc has a 2026-12-14 row for spec 092, naming "spec 092's pull request" until it merges.
- **Dated log rows:** two (specs 038 and 084) that the bulk rename had rewritten keep the names of their time again (decision 15).
- **Index:** row 092 is "Frozen in part: all but the release's criteria", and its plan's retirement is owed. The spec carries its `**Frozen:**` line, and its `**Branch:**` line names `092-rename-display-name`.
- **Not done:** no area doc was created, and no new ADR was proposed (ADRs 0032 and 0033 hold the decisions of lasting weight). `CLAUDE.md` lists the check among `bin/ci`'s steps and restates no rule the feature changed.

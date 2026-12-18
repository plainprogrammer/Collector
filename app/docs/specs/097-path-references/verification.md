# Verification: spec 097

How each criterion was proved. Documents are checked by reading (`.claude/rules/testing.md`: no RSpec on prose); the script's rule is proved by its own examples. The implementation review is added under `## Implementation review`.

## The script (Story 1, Story 2)

- `bin/rspec spec/script/path_references`: 117 examples, 0 failures (tokenizer 31, layout, verdict, check, report and rewrite examples, each in a sandbox repository built by `spec/support/path_references_sandbox.rb`). Each task was red before green (the three T0 contract examples stayed red until T3).
- AC-1.1 to AC-1.9, AC-1.17: `verdict_spec.rb` (one example per criterion). AC-1.10, AC-1.13: `tokenizer_spec.rb`. AC-1.11, AC-1.14 to AC-1.16: `check_spec.rb`. AC-1.12: `report_spec.rb`, "opens no file it must not" (spies on `File.open`, `read`, `binread` and `foreach` in a sandbox with a tracked `.kamal/secrets` and `deploy/ops.md`). AC-2.1 to AC-2.4: `rewrite_spec.rb`.
- One rule gap found by running the rewrite on the real tree, fixed test-first: a code span that is a link's whole label (`[`docs/roadmap.md`](…)`) is display text, not a path (commit `19538b54`, an example in `tokenizer_spec.rb`). Five labels the rewrite had changed were put back before the mechanical commit.

## The reports (AC-3.1, AC-3.2, AC-3.7, AC-3.8)

- **First report** (`reports/first.txt`, commit `4004488f`, before any document changed): exit 1; 352 moved, 5 moved with a line, 0 gone, 0 ambiguous; 439 history, 255 pinned, 208 pattern, 437 exempt (220 would have been moved). A 60-line sample (20 moved, 20 history, 20 pinned) needed no rule change.
- **Last report** (`reports/last.txt`): see "After #481" below.

## The sweep (AC-3.4)

| Commit | Folder or form | Changed |
|---|---|---|
| `4a82e100` | root `docs/roadmap.md` (81), `docs/north-star.md` (2) | 83 |
| `afae8bb4` | `app/docs/adr/` (`app/docs/architecture/` had none outside the exempt file) | 4 |
| `3e883f1b` | `app/.claude/memory/` | 17 |
| `fb1d18f2` | `app/docs/specs/`, links | 28 |
| `b4fc0814` | `app/docs/specs/`, paths | 203 |

Total 335 rewritten, plus 17 kept (12 in `b680284a`, 5 in `feaa72af`) is the 352 the first report counted, less the 5 labels the tokenizer now skips (352 − 12 = 340 = 335 + 5). Each mechanical commit's message gives its count; each was checked with `git diff --word-diff` (only the reference token differs) and by rerunning the rewrite (0 changed). No mechanical commit holds a hand edit. The hand commits: `feaa72af` (the five `ci.yml:N` references, kept: each is a statement about a commit or a quoted stale citation), the rules in words (`7cb00915`, `dda07a4d`, `5f251258`, `c83b283a`) and two plain-prose paths found by the search below.

## Sample of twenty changed references (AC-3.6)

Each token was resolved against the files on disk (`test -e`); all 20 exist. roadmap: `../app/docs/specs/079-deck-checks/spec.md`, `../app/docs/adr/0017-row-level-tenancy-one-user-per-account.md`, `../app/docs/adr/0020-export-format.md`, `../app/docs/export-format/README.md`. ADRs: `../.github/workflows/ghcr-cleanup.yml` (0033), `app.yml` (0010, twice; 0033). memory: `../.github/workflows/app.yml`, `../orca.yaml`, `../.ruby-version` (twice). spec links: `../../../../docs/north-star.md` (038, 057, 017), `../../../../docs/roadmap.md` (059). spec paths: `../docs/roadmap.md` and `../.github/workflows/app.yml` (020 verification), `../orca.yaml` (003 research), `../docs/roadmap.md` (035).

## Retirement pointers (AC-3.6)

`git show <sha>^:docs/specs/001-rails-app-skeleton/plan.md` (`96d5e651…`) prints "# Implementation Plan: Rails Application Skeleton"; `…079-deck-checks/plan.md` (`2086fd14…`) prints "# Implementation Plan: Deck Checks"; `…028-apply-import/plan.md` (`ee4c4fa4…`) prints "# Implementation Plan: Apply an Import"; and the form since #507, `1ba72fc8…^:app/docs/specs/095-move-app-into-app/plan.md`, prints "# Implementation Plan: The Rails App Moves into `app/`, and Every Path Follows". The script left all 255 pinned references as written.

## Plain prose outside a code span (spec decision 2, Gate A ruling 5)

A search of the swept documents (outside the exempt ones) for `ci.yml`, `.github/workflows/`, `orca.yaml`, `.worktreeinclude`, `.githooks/`, `.ruby-version` and the root documents' names, outside backticks and link targets, found 11 hits in 7 files. Two were real paths in plain lists and were fixed by hand in `docs/specs/030-backup-restore/verification.md` (`docs/roadmap.md`, `.github/workflows/ci.yml`; commit `ed7c7c5c`). The other nine stay: the file names `orca.yaml` in two memory descriptions and `ci.yml` in an RSpec description and a progress ruling (names in running prose), the printed RSpec group `.github/workflows/ci.yml` in spec 014's output block (kept, AC-1.14), and the labels of links that already resolve (spec 020, `[docs/roadmap.md](../../../../docs/roadmap.md)`).

## The rules in words (Story 4)

- **AC-4.1.** `CLAUDE.md` line 9 now ends with one sentence: a bare path in a document under `app/` is relative to `app/`, and a file of the root is written `../orca.yaml`.
- **AC-4.2.** `.claude/rules/documentation.md` has a new bullet after "Don't edit a shipped spec…": a link target or path the move broke may be corrected, in a commit that names #482 and changes nothing else in the line's meaning, citing the maintainer's ruling of 2026-12-18. Typos and everything else still stay.
- **AC-4.3.** `../docs/repository-layout.md`: 17 `[#480]` tags removed (each tagged path checked against `git ls-files`, and the behaviour tags against the workflows, hook, Dependabot file and `orca.yaml`); `git diff --word-diff` shows only the tags (and the spaces that kept the tree columns); the legend, the issue links and the `[#481]` and `[#483]` tags are untouched.
- **AC-4.4.** `docs/specs/README.md` has the row for 097, and the row of 027 ends with "D4's ban on editing a shipped spec, in one respect … 097".
- **AC-4.5.** One clause each in the specs index's Freezing paragraph, `.claude/skills/distill-feature/SKILL.md`, `.claude/memory/edit-specs-your-change-makes-stale.md` and its line in `MEMORY.md`, and `.claude/memory/steering/architecture.md` (commit `5f251258`); `git diff` shows nothing else. None of these edits drew a permission prompt.

## The gate (AC-3.5)

`config/ci.rb` is unchanged (`git diff origin/main -- config/ci.rb` is empty): the script is no `bin/ci` step. The steps of `bin/ci checks` were run one by one on 2026-12-18 at head `c83b283a` plus the verification commit: `ruby script/upgrade/guard.rb` ("v0.4.0: its 40 migrations are unchanged"), `bin/rubocop` (944 files, no offense), `bin/yard doc --no-cache` (no warning), `ruby script/yard/comment_ratchet.rb` ("2 added or changed public objects, all with a comment"), `ruby script/old_name/check.rb` (clean). The full `bin/ci checks` is run once with a coordinator's slot before the push (result below).

## After #481 (AC-3.2, AC-3.3, AC-3.7, AC-3.8)

#481 merged as `71446246` (pull request #509); `origin/main` was merged into the branch (`e303ee0b`, four conflicts in documents both sides edited, each resolved by keeping both sides, and `docs/repository-layout.md`'s 17 `[#480]` tags removed again on top of main's text).

- **First rerun** (before any change): exit 1, 42 moved, all in `app/docs/specs/096-thin-root/` (`plan.md`, `spec.md`, `verification.md`). Spec 096 was written after the move in the new layout and its plan says paths are relative to `app/`; its bare names of root files (`.githooks`, `.worktreeinclude`, `docs/repository-layout.md`, `.ruby-version`) were never broken by the move. Ruled: its folder joins the exempt list (spec PATCH 0.3.2), its 42 references stay in the would-be-moved list for the maintainer.
- **Root documents.** `AGENTS.md`, `README.md` and `NOTICE` are outside the sweep (decision 1), reported only. `README.md` and `NOTICE` have no finding; `AGENTS.md` has four `ambiguous` ones (`app/` line 8, `.gitignore` line 20, `docs/adr/` lines 29 and 30), each a root-relative name that is right (the monorepo's `app/` folder, the root's own `.gitignore` and `docs/adr/`). `CLAUDE.md` is a symbolic link to `AGENTS.md` and was counted twice; a tracked link is now read once, as its target (red example first, `Layout#symlinks`).
- **Last report** (`reports/last.txt`): exit 0; zero moved, zero moved with a line, zero gone, zero ambiguous, zero stale KEPT. The counts are in the file's head and in the pull request.
- **`bin/ci`.** The full run before the merge (head `a4e1e98e`, exit 0): 5644 examples, workers 1377, 1346 (1 pending), 1582 and 1339, 0 failures. The run on the final head is the push gate's (the pre-push hook runs the full `bin/ci`) and then GitHub's, once; their results are in the pull request and in `evidence.md`.

## Implementation review`.

## The script (Story 1, Story 2)

- `bin/rspec spec/script/path_references`: 117 examples, 0 failures (tokenizer 31, layout, verdict, check, report and rewrite examples, each in a sandbox repository built by `spec/support/path_references_sandbox.rb`). Each task was red before green (the three T0 contract examples stayed red until T3).
- AC-1.1 to AC-1.9, AC-1.17: `verdict_spec.rb` (one example per criterion). AC-1.10, AC-1.13: `tokenizer_spec.rb`. AC-1.11, AC-1.14 to AC-1.16: `check_spec.rb`. AC-1.12: `report_spec.rb`, "opens no file it must not" (spies on `File.open`, `read`, `binread` and `foreach` in a sandbox with a tracked `.kamal/secrets` and `deploy/ops.md`). AC-2.1 to AC-2.4: `rewrite_spec.rb`.
- One rule gap found by running the rewrite on the real tree, fixed test-first: a code span that is a link's whole label (`[`docs/roadmap.md`](…)`) is display text, not a path (commit `19538b54`, an example in `tokenizer_spec.rb`). Five labels the rewrite had changed were put back before the mechanical commit.

## The reports (AC-3.1, AC-3.2, AC-3.7, AC-3.8)

- **First report** (`reports/first.txt`, commit `4004488f`, before any document changed): exit 1; 352 moved, 5 moved with a line, 0 gone, 0 ambiguous; 439 history, 255 pinned, 208 pattern, 437 exempt (220 would have been moved). A 60-line sample (20 moved, 20 history, 20 pinned) needed no rule change.
- **Last report** (`reports/last.txt`): see "After #481" below.

## The sweep (AC-3.4)

| Commit | Folder or form | Changed |
|---|---|---|
| `4a82e100` | root `docs/roadmap.md` (81), `docs/north-star.md` (2) | 83 |
| `afae8bb4` | `app/docs/adr/` (`app/docs/architecture/` had none outside the exempt file) | 4 |
| `3e883f1b` | `app/.claude/memory/` | 17 |
| `fb1d18f2` | `app/docs/specs/`, links | 28 |
| `b4fc0814` | `app/docs/specs/`, paths | 203 |

Total 335 rewritten, plus 17 kept (12 in `b680284a`, 5 in `feaa72af`) is the 352 the first report counted, less the 5 labels the tokenizer now skips (352 − 12 = 340 = 335 + 5). Each mechanical commit's message gives its count; each was checked with `git diff --word-diff` (only the reference token differs) and by rerunning the rewrite (0 changed). No mechanical commit holds a hand edit. The hand commits: `feaa72af` (the five `ci.yml:N` references, kept: each is a statement about a commit or a quoted stale citation), the rules in words (`7cb00915`, `dda07a4d`, `5f251258`, `c83b283a`) and two plain-prose paths found by the search below.

## Sample of twenty changed references (AC-3.6)

Each token was resolved against the files on disk (`test -e`); all 20 exist. roadmap: `../app/docs/specs/079-deck-checks/spec.md`, `../app/docs/adr/0017-row-level-tenancy-one-user-per-account.md`, `../app/docs/adr/0020-export-format.md`, `../app/docs/export-format/README.md`. ADRs: `../.github/workflows/ghcr-cleanup.yml` (0033), `app.yml` (0010, twice; 0033). memory: `../.github/workflows/app.yml`, `../orca.yaml`, `../.ruby-version` (twice). spec links: `../../../../docs/north-star.md` (038, 057, 017), `../../../../docs/roadmap.md` (059). spec paths: `../docs/roadmap.md` and `../.github/workflows/app.yml` (020 verification), `../orca.yaml` (003 research), `../docs/roadmap.md` (035).

## Retirement pointers (AC-3.6)

`git show <sha>^:docs/specs/001-rails-app-skeleton/plan.md` (`96d5e651…`) prints "# Implementation Plan: Rails Application Skeleton"; `…079-deck-checks/plan.md` (`2086fd14…`) prints "# Implementation Plan: Deck Checks"; `…028-apply-import/plan.md` (`ee4c4fa4…`) prints "# Implementation Plan: Apply an Import"; and the form since #507, `1ba72fc8…^:app/docs/specs/095-move-app-into-app/plan.md`, prints "# Implementation Plan: The Rails App Moves into `app/`, and Every Path Follows". The script left all 255 pinned references as written.

## Plain prose outside a code span (spec decision 2, Gate A ruling 5)

A search of the swept documents (outside the exempt ones) for `ci.yml`, `.github/workflows/`, `orca.yaml`, `.worktreeinclude`, `.githooks/`, `.ruby-version` and the root documents' names, outside backticks and link targets, found 11 hits in 7 files. Two were real paths in plain lists and were fixed by hand in `docs/specs/030-backup-restore/verification.md` (`docs/roadmap.md`, `.github/workflows/ci.yml`; commit `ed7c7c5c`). The other nine stay: the file names `orca.yaml` in two memory descriptions and `ci.yml` in an RSpec description and a progress ruling (names in running prose), the printed RSpec group `.github/workflows/ci.yml` in spec 014's output block (kept, AC-1.14), and the labels of links that already resolve (spec 020, `[docs/roadmap.md](../../../../docs/roadmap.md)`).

## The rules in words (Story 4)

- **AC-4.1.** `CLAUDE.md` line 9 now ends with one sentence: a bare path in a document under `app/` is relative to `app/`, and a file of the root is written `../orca.yaml`.
- **AC-4.2.** `.claude/rules/documentation.md` has a new bullet after "Don't edit a shipped spec…": a link target or path the move broke may be corrected, in a commit that names #482 and changes nothing else in the line's meaning, citing the maintainer's ruling of 2026-12-18. Typos and everything else still stay.
- **AC-4.3.** `../docs/repository-layout.md`: 17 `[#480]` tags removed (each tagged path checked against `git ls-files`, and the behaviour tags against the workflows, hook, Dependabot file and `orca.yaml`); `git diff --word-diff` shows only the tags (and the spaces that kept the tree columns); the legend, the issue links and the `[#481]` and `[#483]` tags are untouched.
- **AC-4.4.** `docs/specs/README.md` has the row for 097, and the row of 027 ends with "D4's ban on editing a shipped spec, in one respect … 097".
- **AC-4.5.** One clause each in the specs index's Freezing paragraph, `.claude/skills/distill-feature/SKILL.md`, `.claude/memory/edit-specs-your-change-makes-stale.md` and its line in `MEMORY.md`, and `.claude/memory/steering/architecture.md` (commit `5f251258`); `git diff` shows nothing else. None of these edits drew a permission prompt.

## The gate (AC-3.5)

`config/ci.rb` is unchanged (`git diff origin/main -- config/ci.rb` is empty): the script is no `bin/ci` step. The steps of `bin/ci checks` were run one by one on 2026-12-18 at head `c83b283a` plus the verification commit: `ruby script/upgrade/guard.rb` ("v0.4.0: its 40 migrations are unchanged"), `bin/rubocop` (944 files, no offense), `bin/yard doc --no-cache` (no warning), `ruby script/yard/comment_ratchet.rb` ("2 added or changed public objects, all with a comment"), `ruby script/old_name/check.rb` (clean). The full `bin/ci checks` is run once with a coordinator's slot before the push (result below).

## After #481 (AC-3.2, AC-3.3, AC-3.7, AC-3.8)

#481 merged as `71446246` (pull request #509); `origin/main` was merged into the branch (`e303ee0b`, four conflicts in documents both sides edited, each resolved by keeping both sides, and `docs/repository-layout.md`'s 17 `[#480]` tags removed again on top of main's text).

- **First rerun** (before any change): exit 1, 42 moved, all in `app/docs/specs/096-thin-root/` (`plan.md`, `spec.md`, `verification.md`). Spec 096 was written after the move in the new layout and its plan says paths are relative to `app/`; its bare names of root files (`.githooks`, `.worktreeinclude`, `docs/repository-layout.md`, `.ruby-version`) were never broken by the move. Ruled: its folder joins the exempt list (spec PATCH 0.3.2), its 42 references stay in the would-be-moved list for the maintainer.
- **Root documents.** `AGENTS.md`, `README.md` and `NOTICE` are outside the sweep (decision 1), reported only. `README.md` and `NOTICE` have no finding; `AGENTS.md` has four `ambiguous` ones (`app/` line 8, `.gitignore` line 20, `docs/adr/` lines 29 and 30), each a root-relative name that is right (the monorepo's `app/` folder, the root's own `.gitignore` and `docs/adr/`). `CLAUDE.md` is a symbolic link to `AGENTS.md` and was counted twice; a tracked link is now read once, as its target (red example first, `Layout#symlinks`).
- **Last report** (`reports/last.txt`): exit 0; zero moved, zero moved with a line, zero gone, zero ambiguous, zero stale KEPT. The counts are in the file's head and in the pull request.
- **`bin/ci`.** The full run before the merge (head `a4e1e98e`, exit 0, 5644 examples: workers 1377, 1346 with 1 pending, 1582 and 1339, 0 failures) is not the run on the final head; the final head's `bin/ci checks` and the shards are GitHub's, once, on the pushed branch (the coordinator's instruction), and the local `bin/ci` result for the final head is below.

## Implementation review`.

## The script (Story 1, Story 2)

- `bin/rspec spec/script/path_references`: 117 examples, 0 failures (tokenizer 31, layout, verdict, check, report and rewrite examples, each in a sandbox repository built by `spec/support/path_references_sandbox.rb`). Each task was red before green (the three T0 contract examples stayed red until T3).
- AC-1.1 to AC-1.9, AC-1.17: `verdict_spec.rb` (one example per criterion). AC-1.10, AC-1.13: `tokenizer_spec.rb`. AC-1.11, AC-1.14 to AC-1.16: `check_spec.rb`. AC-1.12: `report_spec.rb`, "opens no file it must not" (spies on `File.open`, `read`, `binread` and `foreach` in a sandbox with a tracked `.kamal/secrets` and `deploy/ops.md`). AC-2.1 to AC-2.4: `rewrite_spec.rb`.
- One rule gap found by running the rewrite on the real tree, fixed test-first: a code span that is a link's whole label (`[`docs/roadmap.md`](…)`) is display text, not a path (commit `19538b54`, an example in `tokenizer_spec.rb`). Five labels the rewrite had changed were put back before the mechanical commit.

## The reports (AC-3.1, AC-3.2, AC-3.7, AC-3.8)

- **First report** (`reports/first.txt`, commit `4004488f`, before any document changed): exit 1; 352 moved, 5 moved with a line, 0 gone, 0 ambiguous; 439 history, 255 pinned, 208 pattern, 437 exempt (220 would have been moved). A 60-line sample (20 moved, 20 history, 20 pinned) needed no rule change.
- **Last report** (`reports/last.txt`): see "After #481" below.

## The sweep (AC-3.4)

| Commit | Folder or form | Changed |
|---|---|---|
| `4a82e100` | root `docs/roadmap.md` (81), `docs/north-star.md` (2) | 83 |
| `afae8bb4` | `app/docs/adr/` (`app/docs/architecture/` had none outside the exempt file) | 4 |
| `3e883f1b` | `app/.claude/memory/` | 17 |
| `fb1d18f2` | `app/docs/specs/`, links | 28 |
| `b4fc0814` | `app/docs/specs/`, paths | 203 |

Total 335 rewritten, plus 17 kept (12 in `b680284a`, 5 in `feaa72af`) is the 352 the first report counted, less the 5 labels the tokenizer now skips (352 − 12 = 340 = 335 + 5). Each mechanical commit's message gives its count; each was checked with `git diff --word-diff` (only the reference token differs) and by rerunning the rewrite (0 changed). No mechanical commit holds a hand edit. The hand commits: `feaa72af` (the five `ci.yml:N` references, kept: each is a statement about a commit or a quoted stale citation), the rules in words (`7cb00915`, `dda07a4d`, `5f251258`, `c83b283a`) and two plain-prose paths found by the search below.

## Sample of twenty changed references (AC-3.6)

Each token was resolved against the files on disk (`test -e`); all 20 exist. roadmap: `../app/docs/specs/079-deck-checks/spec.md`, `../app/docs/adr/0017-row-level-tenancy-one-user-per-account.md`, `../app/docs/adr/0020-export-format.md`, `../app/docs/export-format/README.md`. ADRs: `../.github/workflows/ghcr-cleanup.yml` (0033), `app.yml` (0010, twice; 0033). memory: `../.github/workflows/app.yml`, `../orca.yaml`, `../.ruby-version` (twice). spec links: `../../../../docs/north-star.md` (038, 057, 017), `../../../../docs/roadmap.md` (059). spec paths: `../docs/roadmap.md` and `../.github/workflows/app.yml` (020 verification), `../orca.yaml` (003 research), `../docs/roadmap.md` (035).

## Retirement pointers (AC-3.6)

`git show <sha>^:docs/specs/001-rails-app-skeleton/plan.md` (`96d5e651…`) prints "# Implementation Plan: Rails Application Skeleton"; `…079-deck-checks/plan.md` (`2086fd14…`) prints "# Implementation Plan: Deck Checks"; `…028-apply-import/plan.md` (`ee4c4fa4…`) prints "# Implementation Plan: Apply an Import"; and the form since #507, `1ba72fc8…^:app/docs/specs/095-move-app-into-app/plan.md`, prints "# Implementation Plan: The Rails App Moves into `app/`, and Every Path Follows". The script left all 255 pinned references as written.

## Plain prose outside a code span (spec decision 2, Gate A ruling 5)

A search of the swept documents (outside the exempt ones) for `ci.yml`, `.github/workflows/`, `orca.yaml`, `.worktreeinclude`, `.githooks/`, `.ruby-version` and the root documents' names, outside backticks and link targets, found 11 hits in 7 files. Two were real paths in plain lists and were fixed by hand in `docs/specs/030-backup-restore/verification.md` (`docs/roadmap.md`, `.github/workflows/ci.yml`; commit `ed7c7c5c`). The other nine stay: the file names `orca.yaml` in two memory descriptions and `ci.yml` in an RSpec description and a progress ruling (names in running prose), the printed RSpec group `.github/workflows/ci.yml` in spec 014's output block (kept, AC-1.14), and the labels of links that already resolve (spec 020, `[docs/roadmap.md](../../../../docs/roadmap.md)`).

## The rules in words (Story 4)

- **AC-4.1.** `CLAUDE.md` line 9 now ends with one sentence: a bare path in a document under `app/` is relative to `app/`, and a file of the root is written `../orca.yaml`.
- **AC-4.2.** `.claude/rules/documentation.md` has a new bullet after "Don't edit a shipped spec…": a link target or path the move broke may be corrected, in a commit that names #482 and changes nothing else in the line's meaning, citing the maintainer's ruling of 2026-12-18. Typos and everything else still stay.
- **AC-4.3.** `../docs/repository-layout.md`: 17 `[#480]` tags removed (each tagged path checked against `git ls-files`, and the behaviour tags against the workflows, hook, Dependabot file and `orca.yaml`); `git diff --word-diff` shows only the tags (and the spaces that kept the tree columns); the legend, the issue links and the `[#481]` and `[#483]` tags are untouched.
- **AC-4.4.** `docs/specs/README.md` has the row for 097, and the row of 027 ends with "D4's ban on editing a shipped spec, in one respect … 097".
- **AC-4.5.** One clause each in the specs index's Freezing paragraph, `.claude/skills/distill-feature/SKILL.md`, `.claude/memory/edit-specs-your-change-makes-stale.md` and its line in `MEMORY.md`, and `.claude/memory/steering/architecture.md` (commit `5f251258`); `git diff` shows nothing else. None of these edits drew a permission prompt.

## The gate (AC-3.5)

`config/ci.rb` is unchanged (`git diff origin/main -- config/ci.rb` is empty): the script is no `bin/ci` step. The steps of `bin/ci checks` were run one by one on 2026-12-18 at head `c83b283a` plus the verification commit: `ruby script/upgrade/guard.rb` ("v0.4.0: its 40 migrations are unchanged"), `bin/rubocop` (944 files, no offense), `bin/yard doc --no-cache` (no warning), `ruby script/yard/comment_ratchet.rb` ("2 added or changed public objects, all with a comment"), `ruby script/old_name/check.rb` (clean). The full `bin/ci checks` is run once with a coordinator's slot before the push (result below).

## After #481

To be filled after #481 merges and `origin/main` is merged: the rerun of the script, `reports/last.txt`, and the `bin/ci checks` result.

## Implementation review

SPEC-ALIGNED WITH NOTES (Mode B, one read-only Opus reviewer, one fix pass; reviewed head `a6088849`, no Critical or Important finding).

The reviewer ran `bin/rspec spec/script/path_references` (117 examples, 0 failures) and the script (exit 0), mapped every AC from 1.1 to 4.5 to an example or a reading, paired the word-diffs of the five mechanical commits (335 token pairs, none unpaired, no pinned pointer, label or prose changed) and read all 17 `KEPT` occurrences. AC-3.2 and AC-3.3 (the last report, the rerun) and the full `bin/ci checks` wait for #481. Review Focus: pinned tokens never rewritten, `KEPT` hiding nothing broken, the root ambiguity rule (to be re-checked after #481), nothing forbidden read, and the right frame: all held.

| Note | Handling |
|---|---|
| M1 `VERDICTS` and `BROKEN` landed on the module, not `Result` | Fixed (`fix(script)` commit); `Result::BROKEN` resolves |
| M2 the link-label rule was only in `verification.md` | Fixed: written into decision 2, spec PATCH 0.3.1 with a changelog line |
| M3 the records in spec 030 (`verification.md:102-103`, now `app.yml` beside `lib/collector/…`) and spec 020 (`:384`) mix eras | Deferred to the maintainer: either add `KEPT` entries or accept; the paths are right now, the sentence is a record of what was read then |
| M4 rules and skills did not show when clean | Fixed: a 0 line for each, first in the list; red example first |
| M5 `CLAUDE.md` line 9's new sentence against its bare root-file names on lines 19, 37, 62 (11 references) | Deferred to the maintainer: the document is outside the sweep (decision 1), reported only |
| M6 a failed Git call printed a backtrace | Fixed: `Layout::GitFailed`, status 2 and a message; the example corrupts the index |
| M7 `check_spec.rb` indentation | Fixed, whitespace only (`git diff -w` shows nothing) |

After the fix pass: 120 examples, 0 failures; `bin/rubocop` clean; the script exits 0.

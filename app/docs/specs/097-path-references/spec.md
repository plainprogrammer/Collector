# Feature 097: Documents and Agent Memory Point at Real Paths After the Move

**Type:** bounded (a plan is written anyway: the coordinator confirmed "spec 097 plus a short plan.md, no ADR" on 2026-12-18)
**Status:** Approved by the coordinator under the maintainer's delegation (2026-12-18, v0.3.0, after two Opus review rounds)
**Version:** 0.3.2
**Created:** 2026-12-18
**Last Updated:** 2026-12-18
**Branch:** `097-path-references`
**Issue:** [#482](https://github.com/plainprogrammer/wyrmshoard/issues/482), under the tracking issue [#485](https://github.com/plainprogrammer/wyrmshoard/issues/485)
**Follows:** spec 095 (decisions 11, 13 and 14: what #480 fixed because a check reads it, and what it left for this spec)
**Plan:** retired in `02f60e63b5352eae9efd3c8db1c0c685cdc0cddf`; read it with `git show 02f60e63b5352eae9efd3c8db1c0c685cdc0cddf^:app/docs/specs/097-path-references/plan.md`

---

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.3.2 | 2026-12-18 | PATCH, after #481 landed (spec 096): spec 096's folder `app/docs/specs/096-thin-root/` joins the exempt list (decision 1): it was written after the move, in the new layout, and its plan says paths are relative to `app/`, so its 42 bare names of root files were never broken by the move; they stay listed under "would have been moved" for the maintainer. A tracked symbolic link to a document (the root's `CLAUDE.md`, a link to `AGENTS.md`) is read once, as its target. The root `AGENTS.md`, `README.md` and `NOTICE` stay outside the sweep; the script's four `ambiguous` findings in `AGENTS.md` (`app/`, `.gitignore`, `docs/adr/` twice) are root-relative and right |
| 0.3.1 | 2026-12-18 | PATCH, found when the rewrite ran on the real tree and reviewed in the implementation review: a code span that is a link's whole label (`[` before the backticks, `](` after) is display text, not a path (decision 2); no criterion changes |
| 0.3.0 | 2026-12-18 | Revised after the second Opus review (no blocking finding; verdict APPROVE WITH CHANGES): a `KEPT` entry is keyed on file, line text and token, with an expected count; exit-1 conditions listed; a kept token is one whose verdict would have been `moved`, `moved, with a line`, `gone` or ambiguous; an `ambiguous` verdict for root documents (a name that now exists on both sides); `--form` beside `--only`; the architecture steering file and the memory index line join the places that get a clause; the sandbox criteria are exact |
| 0.2.0 | 2026-12-18 | Revised after the first Opus review: this spec's own folder is exempt; a renamed basename resolves to the renamed file (4.6); a leading `/` is not a reference; every `<rev>:` prefix pins, not only a hex SHA; a written `KEPT` list lets a hand ruling leave a reference, so the script can exit 0 (decision 6); replacement is by column offset; the shipped-spec rule is restated in more places and each gets a clause (decision 7); tokenizer and top-level names defined; GitHub addresses limited to `blob`/`tree` |
| 0.1.0 | 2026-12-18 | Draft from #482, the maintainer's two rulings of 2026-12-18 (a bare path in an app document is relative to `app/`; a shipped spec may be edited to correct a path the move broke), the coordinator's starting rule, and a prototype run over the tree that sized the work |

## Problem

#480 moved the Rails app into `app/` (the move commit is `656935fa`, 3,049 renames and nothing else). A document that names a path, or links to one, was written for the old layout. The links that cross the new boundary broke: from the root `docs/roadmap.md` and `docs/north-star.md` down into `app/`, and from the app's specs, ADRs, area docs and memory up to the root's `.github/`, `.githooks/`, `orca.yaml`, `.ruby-version`, `.worktreeinclude` and the two root documents. `ci.yml` is now `app.yml`. An agent that follows one of these reads a path that isn't there. #482's own wording of done ("a script finds none that don't exist") would also fail on paths the move never touched (a spec from October that names a file deleted in November), so this spec fixes what "broken by the move" means before anything is changed.

A prototype run over the in-scope files (not the report this spec requires, and rougher than the script will be) found about 550 references the move broke: roughly 395 in the specs, 80 in the root roadmap, 50 in the area docs, 17 in memory and 4 in ADRs, about 630 that name a path which didn't exist just before the move, and 240 `git show <sha>^:…` pointers and other commit-pinned references.

## Decisions

### 1. What is swept, and what is only reported

Swept (read, and rewritten where the move broke a reference): every tracked `.md` file under `app/docs/specs/`, `app/docs/adr/`, `app/docs/architecture/` and `app/.claude/memory/`, and the root `docs/roadmap.md` and `docs/north-star.md` (the coordinator widened #482's scope to the two root documents on 2026-12-17).

Reported, never changed: every other tracked `.md` file in the repository (the app's `CLAUDE.md`, `README.md`, `docs/lessons/`, `docs/superpowers/`, `docs/design-system/`, `docs/export-format/`, `.claude/rules/`, `.claude/skills/`, the root `docs/repository-layout.md` and `docs/adr/`), under the heading "outside the sweep", with a count per file. #480 fixed what a check reads; the rest is the maintainer's to rule on.

Exempt by name, counted and reported, never changed: the folders `app/docs/specs/095-move-app-into-app/` and `app/docs/specs/096-thin-root/`, `app/docs/architecture/release-and-deploy.md` and this spec's own folder `app/docs/specs/097-path-references/`. #480 wrote or rewrote the first two for the new layout, and their bare names of root files ("Stays at the root: `.ruby-version`, `orca.yaml`") are written in the repository's frame on purpose; the brief for this work leaves what #480 fixed to #480. This spec's folder holds the rule's own examples (`ci.yml:136`, `orca.yaml`), which a rewrite would corrupt. The list is one constant in the script (`EXEMPT`), with each entry's reason.

### 2. What a reference is

A reference is one of three forms, found by the script:

1. **A Markdown link target**, `[text](target)`, other than an address with a scheme (except the GitHub form in 3), an anchor alone or a `mailto:`. A `#fragment` and a trailing `/` are kept apart and put back.
2. **A path in a code span or a code block**: a token that has a `/` or is a top-level file of the tree before the move, and whose first segment is a top-level name of that tree (read from `git ls-tree` of the move commit's parent, never a written list), or the bare basename of a file the move renamed (`ci.yml`). A token is a run of characters other than whitespace, quotes, parentheses, brackets and backticks, with trailing `.`, `,` and `;` removed; an optional `:N` or `:N-M` line suffix is kept apart. **A token that starts with `/` is not a reference** (a `.dockerignore` line `/.github`, a route, a container path `/rails/LICENSE`).
3. **A GitHub address**: `https://github.com/plainprogrammer/wyrmshoard/blob/<ref>/<path>` or `/tree/<ref>/<path>`. Issue and pull request addresses, and addresses under the old repository name, are not references and stay.

A code span that is a link's whole label (`[` immediately before its opening backticks and `](` immediately after its closing ones) is display text, not a path: the link's target is the reference. A path in plain prose outside a code span is not extracted (a stated limit; the verification records a search for the old forms that would be missed). The tokenizer is one function with its own examples.

Not references, counted as "pattern": a token with `*`, `<`, `{`, `NNN`, `…`, `...` or `$`, which stands for many paths.

### 3. Where each form resolves (the maintainer's ruling, 2026-12-18)

- A link target resolves from the folder of the document that holds it.
- **A bare path in one of the app's documents is relative to `app/`, the side's own root**: `app/models/lot.rb`, `bin/ci` and `config/ci.rb` in an app document are right as they stand. A bare path in a root document is relative to the repository root.
- A branch address resolves from the repository root.

"Exists" means tracked by Git now (a file, or a folder that holds one). An ignored file, such as `config/master.key`, was never tracked, so a reference to one is history by decision 4. The test is on the tracked list, not the disk (YARD's link check reads the disk): a verdict must not depend on which ignored files one checkout holds.

### 4. The verdict on one reference

Taken in this order; the first that applies decides.

1. **pinned**: the path comes straight after a revision and a colon, `<rev>:` or `<rev>^:`, where `<rev>` is a 7 to 40 digit hexadecimal SHA, a release tag (`v0.2.1`), `HEAD` or `origin/<branch>` (every retirement pointer, `git show <sha>^:docs/specs/NNN-…/plan.md`, and since #507 `<sha>^:app/docs/specs/NNN-…/plan.md`), or a GitHub address whose ref is anything but the branch `main`. The path is right for its revision and wrong to "fix". Left.
2. **pattern** (decision 2) or not a reference. Left.
3. **ok**: it resolves now (decision 3). Left. One exception, in a **root** document only: a bare path that resolves now at the root, while its old path P0 (step 6) is also tracked at `app/` + P0 (`README.md`, `CLAUDE.md`, `LICENSE`, `.gitignore`, `.dockerignore`, `docs/adr/README.md` once #481 has made them root files too), is **ambiguous**: the old meaning was the app's file. It is a finding, listed and ruled by hand like a `gone`.
4. **exempt**: the document is on decision 1's list. Left, counted as exempt, and the report also says how many of them would have been `moved`.
5. **kept**: the verdict a hand ruling gives (decision 6). An entry of the `KEPT` list names a file, a piece of the line's text, the token and the reason, with the number of occurrences it covers; it applies to a token that steps 6 and 7 would have called `moved`, `moved, with a line` or `gone`, or that step 3 called ambiguous. Left, counted. A token with any other verdict (`ok`, `pinned`, `pattern`) never reaches this step, so an entry that names one is stale.
6. Otherwise read the reference as it was before the move: resolve the same text in the old layout, where an app document sat at its path without the leading `app/` and a root document sat where it is. Call that path P0. A bare basename the move renamed (`ci.yml`) reads as the renamed file's old path, `.github/workflows/ci.yml`.
   - P0 existed in the tree of the move commit's parent (`git ls-tree -r --name-only <sha>^`, the SHA in the root `.git-blame-ignore-revs`), as a file or a folder, **and** has a current place → **moved**: the move broke it, and it is fixed. The current place is `app/` + P0 if that is tracked now, else P0 if that is tracked now, else the one rename #480 made (`.github/workflows/ci.yml` to `.github/workflows/app.yml`).
   - P0 existed but has no current place → **gone**: a finding that stops the script, listed so it is ruled on by hand (a file deleted after the move is such a case); nothing is rewritten.
   - P0 did not exist → **history**: a path that was already wrong or never real before the move (a spec of October that names a file deleted in November, an invented example). Reported by count, never changed.
7. A `moved` reference with a line suffix on a file the move renamed (`ci.yml:136`) is **moved, with a line**: the line numbers of `app.yml` aren't the old file's, so the script never rewrites the line. It is listed, and decided by hand per reference: the new file and the checked line, or the new file with no line; never a line number nobody checked.

### 5. What fixing a `moved` reference changes

The text of the reference token and nothing else on its line.

- A link: the path recomputed relative to the document, to the current place; the fragment and a trailing `/` kept.
- A bare path: the current place written in the document's own frame. In an app document a root file or folder takes `../` in front (the form `app/CLAUDE.md` already uses, `../docs/north-star.md`); in a root document a moved path takes `app/` in front, and the renamed workflow is `.github/workflows/app.yml`.
- A branch address: the current place after the branch.
- The bare basename `ci.yml`: `app.yml` (a name, so no folder is added).

Tokens are replaced by their column offset on the line, so one line that holds the same path twice, once pinned and once moved, changes only the moved one. The fixing and the finding are one piece of code, so the rule and the rewrite can't disagree. The rewrite runs per folder (`--only PREFIX`) or per form (`--form link|path|address`), prints the count it changed, and a second run changes nothing.

### 6. A one-time tool, not a `bin/ci` step

The script lives in `script/path_references/` beside `script/old_name/check.rb`, uses only the Standard library, and has a spec for the rule. It is **not** a `bin/ci` step: as a permanent check it would fail an unrelated pull request each time a file named in a frozen spec is deleted. Its rule is also tied to one commit (the move's), which a permanent check shouldn't be. If the maintainer wants it permanent, that is a new decision with a rule for deleted files.

**The `KEPT` list.** The script exits 0 only with nothing left unruled, and a hand ruling can be "leave it": a line the move's own record quotes (a verification file's RSpec output that prints `.github/workflows/ci.yml`, a pin written in prose as `ci.yml:137` at a commit), a line a later document wrote on purpose with the old name ("names `ci.yml`" in an index row), or a file deleted after the move. Each such ruling is an entry of the `KEPT` constant: the file, a piece of the line's text, the token, the number of occurrences it covers, and the reason. A line that holds the same token once as quoted evidence and once as a live pointer is kept only if the entry's count says so. An entry whose count doesn't match what the file holds, or that matches nothing, is a finding (stale), as a stale entry is in `OldName::EXCLUSIONS`. The report counts `kept` and stale entries.

### 7. Rulings this pull request records

- **Bare paths** (decision 3): stated once, in `app/CLAUDE.md`.
- **Shipped specs may be edited for one thing** (maintainer's ruling, 2026-12-18): a link target or path that the move broke may be corrected in a shipped spec, in a commit that names #482 and changes nothing else in the line's meaning. Recorded in `.claude/rules/documentation.md` beside the rule it narrows ("Don't edit a shipped spec, frozen or not", spec 027 decision 4); typos and everything else still stay. This spec narrows spec 027 D4 in that one respect, and the specs index says so on both rows.
- **The same rule is written in five more places** (found by the reviews), and each gets one clause that points at the exception instead of restating it: the Freezing paragraph of `docs/specs/README.md`, `.claude/skills/distill-feature/SKILL.md` ("Never change a shipped spec beyond spec 027 D4"), the memory note `.claude/memory/edit-specs-your-change-makes-stale.md` (a clause added, its content otherwise kept), its index line in `.claude/memory/MEMORY.md` ("never edit the old spec") and `.claude/memory/steering/architecture.md` ("Don't plan edits to a shipped spec", which skills load while planning). The exception covers every file of a shipped spec's folder (`spec.md`, `prd.md`, `research.md`, `verification.md`, `contracts/`) and the ADRs, with `KEPT` protecting a record that quotes the old path.
- **`../docs/repository-layout.md`**: the `[#480]` tags for what now exists are removed, and only those (#481 removes its own).

## Acceptance Criteria

Story 1: the rule, as the script applies it (each example runs against a sandbox repository that has a "move" commit).

- [ ] **AC-1.1** Given a root document whose link `specs/001-x/spec.md` named a file that existed before the move and is now `app/docs/specs/001-x/spec.md` When the script runs Then it reports one `moved` reference with that current place, and the exit status is 1.
- [ ] **AC-1.2** Given an app document that names `.github/workflows/ci.yml`, and another that names the bare `ci.yml`, and `app.yml` in the sandbox's workflow folder When the script runs Then both are `moved`, with the current place `.github/workflows/app.yml`.
- [ ] **AC-1.3** Given a document that names a file that did not exist in the move's parent tree When the script runs Then the reference counts as `history`, nothing is reported as broken, and the exit status is 0.
- [ ] **AC-1.4** Given the pointer `git show <sha>^:docs/specs/001-x/plan.md`, and a GitHub address `…/blob/<sha>/docs/specs/001-x/plan.md`, whose path exists nowhere now When the script runs Then both are `pinned`, and nothing is reported.
- [ ] **AC-1.5** Given an app document whose bare `orca.yaml` and link `../../north-star.md` named root files that stayed at the root When the script runs Then both are `moved`, and the rewrite makes them `../orca.yaml` and, for a document at `app/docs/specs/001-x/spec.md`, `../../../../docs/north-star.md`.
- [ ] **AC-1.6** Given an app document that names `bin/ci` and `config/ci.rb` bare, both under `app/` now When the script runs Then both are `ok` (decision 3), and a bare `docs/specs/…` path in a root document that is now under `app/` is `moved`.
- [ ] **AC-1.7** Given a GitHub address on `main` whose path now has `app/` in front, and one on a SHA When the script runs Then the first is `moved` and the second `pinned`.
- [ ] **AC-1.8** Given `ci.yml:136` When the script runs Then it is `moved, with a line`, listed apart, and the rewrite leaves it as it is.
- [ ] **AC-1.9** Given a path that existed before the move and exists nowhere now When the script runs Then it is `gone` and the exit status is 1.
- [ ] **AC-1.10** Given a token with `*`, `<sha>` or `NNN` When the script runs Then it is counted as `pattern`.
- [ ] **AC-1.11** Given a document on the exempt list that holds a `moved` reference When the script runs Then the reference is counted as exempt and is neither reported as broken nor rewritten.
- [ ] **AC-1.13** Given a token that starts with `/` (`/.github`, `/rails/LICENSE`), and `v0.2.1:db/schema.rb`, `origin/main:docs/x.md` and an address `…/blob/v0.3.0/docs/x.md` When the script runs Then the first two are not references and the other three are `pinned`.
- [ ] **AC-1.14** Given a `KEPT` entry for a `moved` token, a piece of the line's text and a count of 1 When the script runs Then that token is counted `kept` and never rewritten, and the exit status is 0.
- [ ] **AC-1.16** Given a `KEPT` entry that matches nothing, or a file that holds the kept token on the same line twice while the entry's count is 1, or an entry for a token that is `ok` or `pinned` When the script runs Then each entry is reported as stale and the exit status is 1.
- [ ] **AC-1.17** Given a root document with a bare `README.md` in a sandbox where both `README.md` and `app/README.md` are tracked and `README.md` existed before the move When the script runs Then the reference is `ambiguous` and the exit status is 1; given the same bare name in an app document Then it is `ok`.
- [ ] **AC-1.15** Given a sandbox with an `EXEMPT` folder that holds a `moved` reference When the script runs Then the reference is counted exempt, the report says how many exempt references would have been `moved`, and the exit status is 0.
- [ ] **AC-1.12** Given a sandbox where `.kamal/secrets`, `config/master.key`, `.env.test`, a file under `storage/` and a file under `deploy/` exist, the first tracked, and a recording wrapper on `File.open` and `File.read` When the script runs Then none of them is opened, and only the tracked `.md` files of decision 1 and `.git-blame-ignore-revs` are (the other paths are learned from the list of tracked paths).

Story 2: the rewrite.

- [ ] **AC-2.1** Given a document with `moved` references When the rewrite runs on it Then each changed line differs from the old only in the reference token, and the count printed equals the number of tokens changed.
- [ ] **AC-2.4** Given one line that holds the same path twice, once after `git show <sha>^:` and once as a `moved` link When the rewrite runs Then only the link changes.
- [ ] **AC-2.2** Given the rewrite has run When it runs again Then it changes nothing and prints 0.
- [ ] **AC-2.3** Given references that are `pinned`, `history`, `pattern`, exempt or `moved, with a line` When the rewrite runs Then none of those tokens changes.

Story 3: the proof.

- [ ] **AC-3.1** Given the script and its spec are committed and no document has changed When the script runs over the repository Then its report (counts per folder and per kind, and the `moved` list) is committed as `reports/first.txt` in this spec's folder and shows `moved` greater than 0: the failing test.
- [ ] **AC-3.2** Given every mechanical commit and the by-hand commits for `moved, with a line` and `gone` When the script runs Then it exits 0 with zero `moved`, zero `moved, with a line`, zero `gone`, zero `ambiguous` and zero stale `KEPT` entries, and the report, committed as `reports/last.txt`, gives the counts left as history, pinned, pattern, exempt and kept.
- [ ] **AC-3.3** Given #481 has merged first (this pull request waits for it) and `origin/main` is merged into this branch When this pull request's script runs again Then it exits 0 (a document #481 added is covered), or what it finds is fixed and the report committed again.
- [ ] **AC-3.4** Given the mechanical commits When each is read Then its message gives the folder or kind and the count changed, and no commit mixes a hand edit with a mechanical rewrite.
- [ ] **AC-3.5** Given the finished branch When `bin/ci checks` runs Then it passes (YARD builds the area docs and the app's ADRs and fails on a link to nothing; the old-name check reads the agent's instructions), and `config/ci.rb` has no step for this script (decision 6).
- [ ] **AC-3.7** Given the exempt files When the script runs with `--list` Then it lists every reference of those files that would have been `moved`, with file and line, and `reports/last.txt` carries that list.
- [ ] **AC-3.8** Given the reported-only set When the script runs Then its report has a section "outside the sweep" with a count per file, `.claude/rules/` and `.claude/skills/` first, and `--list` prints the references of that section; `reports/last.txt` carries it.
- [ ] **AC-3.6** Given the finished branch When twenty changed references, sampled across the folders, are each opened, and three specs' retirement pointers are run (`git show <sha>^:docs/specs/…/plan.md` prints the plan) Then each resolves, recorded in `verification.md`.

Story 4: the rules in words.

- [ ] **AC-4.1** Given `app/CLAUDE.md` When it is read Then it says once that a bare path in an app document is relative to `app/`.
- [ ] **AC-4.2** Given `.claude/rules/documentation.md` When it is read Then, beside "Don't edit a shipped spec", it records the one exception (a path the move broke, in a commit that names #482, changing nothing else), citing the maintainer's ruling of 2026-12-18, and keeps typos and everything else as they were.
- [ ] **AC-4.3** Given `../docs/repository-layout.md` When it is read Then no `[#480]` tag remains for a path that exists, `[#481]` and `[#483]` tags are untouched, and no other line is changed.
- [ ] **AC-4.5** Given the Freezing paragraph of `docs/specs/README.md`, `.claude/skills/distill-feature/SKILL.md`, `.claude/memory/edit-specs-your-change-makes-stale.md`, its line in `.claude/memory/MEMORY.md` and `.claude/memory/steering/architecture.md` When they are read Then each points at the exception of AC-4.2 and no longer says no other edit is ever made, and nothing else in them changes.
- [ ] **AC-4.4** Given `docs/specs/README.md` When it is read Then it has a row for spec 097, and the row of spec 027 and this spec's row name the narrowing in both directions.

## Contracts

- `ruby script/path_references/check.rb` (from `app/`): prints the report; exit 0 when nothing is left that the move broke, and 1 when any of `moved`, `moved, with a line`, `gone`, `ambiguous` or a stale `KEPT` entry is above 0. Flags: `--list` (every finding with file and line), `--rewrite` (decision 5), `--only PREFIX` (limits the rewrite to files under a path prefix; repeatable) and `--form link|path|address` (limits it to one form of decision 2). The report's counts are per folder and per kind: ok, pinned, pattern, history, exempt, kept, moved, moved with a line, gone, ambiguous, and stale `KEPT` entries.
- The move commit is read from the root `.git-blame-ignore-revs` (its first non-comment line); a checkout without it, or whose history lacks that commit, stops the script with a message.
- The comment ratchet doesn't judge `script/`, but the script's header comment says why the rule is what it is, as `script/old_name/check.rb`'s does.

## Out of Scope

- Rewording a decision, a sentence or a typo in any document (changes are paths only).
- Everything #480 fixed (YARD's ten links, `app/CLAUDE.md`'s commands, the release-and-deploy area doc, the guard specs): reported if the script flags it, not changed.
- Line numbers inside `app.yml` beyond the by-hand decision per reference of decision 4.7.
- `app/.dockerignore`'s dead lines (`/.githooks`, `/orca.yaml`, `/.worktreeinclude`), which were left on purpose.
- `docs/repository-layout.md` beyond its `[#480]` tags, the root `NOTICE`, `AGENTS.md` and `README.md` (#481).
- A permanent `bin/ci` check (decision 6).

## Rulings at Gate A (2026-12-18)

By the coordinator, under the maintainer's delegation, taking the recommendations:

1. **Exempt list.** Spec 095's folder, spec 096's folder (added at 0.3.2: written after the move, in the new layout), `release-and-deploy.md` and this spec's folder, as written. Reason to record: the tool can't make `release-and-deploy.md` consistent anyway, because a root file #480 created (`app.yml`) is "history" by decision 4 and would stay bare beside a rewritten `../orca.yaml`. The report **lists**, and does not only count, the would-be-moved references of the exempt files, so the maintainer can rule on that frame afterwards (AC-3.7).
2. **Reported-only set.** As written. The "outside the sweep" section of `reports/last.txt` is usable on its own (file, count, and with `--list` the references), and names `.claude/rules/` and `.claude/skills/` first: agents act on those, and the coordinator takes that list to the maintainer (AC-3.8).
3. **Root-file names in app prose** take `../` (`../orca.yaml`): it follows from the maintainer's ruling.
4. **The shipped-spec exception** reaches a shipped spec's whole folder and the ADRs, with `KEPT` for quoted evidence. The five clauses of decision 7 are approved as documentation a change requires: one clause each, nothing else in those files.
5. **Plain-prose paths** outside a code span: the recorded search, no prose parser.

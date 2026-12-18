# Evidence: spec 097, documents and agent memory point at real paths after the move

**Status:** PASS
**SHA:** 3dd76328095d49c9cf72a3395a667d6c18466e73

Status PASS is set as the coordinator's brief for #482 instructs at this step (evidence with `**Status:** PASS`); the approval of the two lists below is not yet given, see User Approval.

Implementation review (Mode B, `sdd-review`): SPEC-ALIGNED WITH NOTES, one read-only Opus reviewer and one fix pass, recorded in `verification.md` under `## Implementation review`. The reviewed head was `a6088849`; no Critical or Important finding. Five of the seven Minor notes were fixed (`fix(script)` commit and spec PATCH 0.3.1) and two are deferred (below).

## Acceptance Criteria

The criterion-by-criterion matrix is in the reviewer's report and in `verification.md`. In short:

| AC | Evidence | Command and result |
|----|----------|--------------------|
| 1.1 to 1.17, 2.1 to 2.4 | `spec/script/path_references/{tokenizer,layout,verdict,check,report,rewrite}_spec.rb` (one example per criterion) | `bin/rspec spec/script/path_references`: 121 examples, 0 failures |
| 3.1 | `reports/first.txt`, committed (`4004488f`) before any document changed | 352 moved, 5 moved with a line, exit 1 |
| 3.2, 3.3 | `reports/last.txt`, after #481 (`71446246`) and the merge of `origin/main` | `ruby script/path_references/check.rb`: exit 0; 0 moved, 0 moved with a line, 0 gone, 0 ambiguous, 0 stale KEPT |
| 3.4 | commit messages give each count; the word-diffs of the mechanical commits were paired by the reviewer | 335 rewritten (83 + 4 + 17 + 28 + 203) |
| 3.5 | `git diff origin/main -- config/ci.rb` is empty | no step added |
| 3.6 | `verification.md`: 20 changed references resolved, three retirement pointers run | all 20 exist; the plans print |
| 3.7, 3.8 | `report_spec.rb`, `check_spec.rb`; `reports/last.txt` has the exempt would-be-moved list and "Outside the sweep" with `app/.claude/rules/` and `app/.claude/skills/` first (a 0 each) | |
| 4.1 to 4.5 | `verification.md` "The rules in words" | read; `git diff` shows the clause or sentence only |

## Diff Branch Coverage

Unsupported by the project (no `coverage-command` in the test-strategy steering file); the reviewer mapped every changed branch of the script to an example or a Ruling.

## Rulings

- `Ruling:` the five `ci.yml:N` line references are KEPT, not rewritten: each is a statement about a commit or a quoted stale citation, and `app.yml`'s lines are not the old file's; erasing the line would change what each sentence records.
- `Ruling:` spec 096's folder joins the exempt list (spec PATCH 0.3.2): written after the move in the new layout, its 42 bare root names were never broken by it; if the maintainer rules them in they are 42 `../` edits in a frozen spec.
- `Ruling:` the link-label rule is added to decision 2 (spec PATCH 0.3.1): found by running the rewrite on the real tree; otherwise it stayed unwritten.

## Deferred Minors

- `Finding:` specs 030 and 020's verification records now mix `app.yml` with pre-rename paths (`lib/collector/...`): deferred to the maintainer.
- `Finding:` `CLAUDE.md`'s new sentence (bare paths are relative to `app/`) against its own 11 bare root-file names, outside the sweep and reported only: deferred to the maintainer.

## Changes after the reviewed head

After `a6088849`: the review's fix pass (each fix with its own red-then-green example), the session wrap and distillation (lessons, memory), the merge of `origin/main` after #481 (four document conflicts, each resolved by keeping both sides), a symbolic link read once (`Layout#symlinks`, red example first), spec 096's folder on EXEMPT, and the verification notes and reports. No second review round was run (one review, by the gate); the script's post-review change is small, has its own example and is listed here.

## User Approval

- Approved by: nobody yet. The Rulings and the two Deferred Minors go to the maintainer, through the coordinator, in the `worker_done` report of #482.
- Date: not yet
- Lists approved: none yet

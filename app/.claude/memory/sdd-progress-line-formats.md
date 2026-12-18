---
name: sdd-progress-line-formats
description: sdd progress add rejects lines that don't match its formats (Ruling, Finding, Task), and sdd new mis-numbers a spec whose number is already fixed
metadata:
  type: reference
---

`sdd progress add <spec-dir> "<line>"` checks the shape of each line and exits 1 with only "expected …" when it doesn't fit; a rejected line writes nothing, so read the exit code.

- **`Ruling:`** takes three parts separated by an em dash: `Ruling: <decision> — <why> — <cost if wrong>`.
- **`Finding:`** is `Finding: <summary> — <deferred|noted>`; the summary may not hold a second em dash (use a comma or colon).
- **`Task Tn:`** needs a commit range: `Task Tn: complete — commits <sha>..<sha> — tests: …`.
- **`Fix:`** is `Fix: <finding-id> — <what> — <test result>`; `Phase: review — started — <date>` and `Phase: execute — complete — <date>` open and close a phase.
- **`sdd new <slug>` numbers the folder itself** (spec 097 got `486-097-path-references/`, from the issue counter). When the spec number is fixed by the branch, make `docs/specs/NNN-slug/` by hand and remove the stray folder.

Found in spec 097 (2026-12-18) by trying the lines. Related: [[orca-supervised-stages]].

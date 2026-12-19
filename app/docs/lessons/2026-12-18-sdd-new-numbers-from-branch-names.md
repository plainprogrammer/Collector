---
date: 2026-12-18
spec: "098"
tags: [sdd, tooling, numbering]
---

# Lesson: `sdd new` numbers a spec from branch names, so check the number it gives

## Context

Starting spec 098 (#483, `site/`) with `sdd new site-start` from `app/`, on `main`, with the spec counter at 097.

## What happened

`sdd new` created `docs/specs/486-site-start/` and switched to a new branch `486-site-start`. The repository still had a remote branch named after an issue, `485-lift-ask-rules-for-the-move`, and the tool took the highest number it could see and added one. Nothing was committed yet, so the branch and the folder were renamed to `098-site-start` and the identity line of `progress.md` rewritten by hand.

## What to do next time

After `sdd new`, compare the number with the last row of `docs/specs/README.md` before writing anything. If it is wrong, rename the branch and the folder at once, before the first commit. Name branches that aren't specs without a leading number higher than the spec counter, or delete them once merged.

## Signals to watch for

A new spec folder whose number is far from the index's last row; remote branches named after issue numbers; `sdd new` switching branches when you expected only a folder.

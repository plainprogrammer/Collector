---
date: 2026-12-18
spec: "095"
tags: [ci, path-filter, monorepo, review]
---

# Lesson: a guard that reads a root file needs that file in the CI path filter

## Context

Spec 095 moved the Rails app into `app/`. Decision 7 says a guard spec that reads a root file must run when that file changes, and the filter was written from that rule.

## What happened

The first list missed two readers: `spec/project_config_spec.rb` reads the root `.gitignore` for the `/.claude/worktrees/` pattern, and the YARD build resolves four links to root documents. The Opus implementation review found both. #481 was about to rewrite the root `.gitignore` as a root-only pull request, which neither the CI nor the push gate would have run a spec for, so `main` would have gone red later on an unrelated pull request.

## What to do next time

When a layout change moves files, derive the filter from the code: grep the app for `RepositoryRoot`, `../` reads, `git check-ignore` and YARD links to root files, and put each file named there in the filter and in the equality guard. Where a link is the only reader, a code span can remove the dependency instead.

## Signals to watch for

A spec that shells out in the repository root, a document link that climbs out of `app/`, or a root file that a later issue is said to rewrite.

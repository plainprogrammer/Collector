---
date: 2026-12-18
spec: "096"
tags: [ci, guards, review, testing, github-actions]
---

# Lesson: a guard's "skip" branch is a silent pass

## Context

Spec 096's root job runs `.githooks/deploy-guard` on the tip and then over the commits of a pull request. The workflow's shell
step had a fallback for a push to `main` whose `before` commit is all zeros: no base to compare with, check the tip only.

## What happened

The fallback was written as `[ -z "$BASE_SHA" ] || … || ! git cat-file -e …` and so it also covered a pull request whose base
commit was empty or absent from the checkout. There the job exited 0 on the tip alone, which is the add-then-remove hole the range
check exists to close, and the spec's own rule said a guard that can't do its check must never read as clean. The implementation
review found it by reading the step; the existing example only parsed the YAML. The fix (PATCH 1.0.3) makes a pull request without
its base exit 2, and the new example runs the workflow's own step in a sandbox repository with four sets of environment variables.

## What to do next time

When a check has a branch for "I could not do it", make the branch fail unless the spec names the exact case that may pass, and
name that case in the condition (here, the event name). Test the branch by running the shell step, not by reading the YAML, and
include the case that must still pass (a push with no `before`).

## Signals to watch for

A guard script or workflow step with `exit 0` after a "nothing to compare with" or "no base" message; a `||` chain of reasons that
share one outcome; an example that asserts a workflow's properties without running its commands.

---
date: 2026-12-18
spec: "098"
tags: [git, verification, process]
---

# Lesson: Stage by name on a throwaway branch too

## Context

During spec 098's review, a probe branch was cut from the feature branch to show that a change to `.ruby-version` alone starts `site.yml`. The working tree held one uncommitted line in `progress.md` ("review started").

## What happened

The probe's commit was made with `git commit -a`, which took the progress line with it. The pull request (#518) then changed `.ruby-version` and a file under `app/`, so it showed nothing about `.ruby-version` alone, and the progress line left the feature branch's working tree when the branch was switched back. The same command chain also wrote a stray file into `docs/lessons/` through a careless `||`. #518 was closed, its runs cancelled, the line re-added with `sdd progress add`, and the probes redone from a clean tree with `git add <file>`.

## What to do next time

Before cutting a probe branch, commit or confirm a clean tree (`git status --short` prints nothing). Stage by name on every branch, including one that will never merge; `-a` is `git add -A` for tracked files. After opening a probe, read its file list before reading its checks.

## Signals to watch for

A commit command with `-a` or `-A`; a probe pull request whose file list is longer than the one file it was meant to change; an append-only log with an uncommitted line while branches are being switched.

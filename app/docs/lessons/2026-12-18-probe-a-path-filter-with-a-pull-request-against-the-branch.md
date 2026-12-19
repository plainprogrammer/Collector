---
date: 2026-12-18
spec: "098"
tags: [ci, github-actions, verification]
---

# Lesson: Show what a path filter does with a pull request against the feature branch

## Context

Issue #483's "done when" was that `site.yml` builds the site on a pull request that touches only `site/`. The pull request that adds the site (#516) also touches root files and `app/docs/`, so it could not show that.

## What happened

A `pull_request` trigger with no `branches` filter runs for a pull request against any base, and takes the workflow files from the merge of head and base. So a draft pull request whose base is the feature branch and whose diff is one file shows exactly which workflows that path starts, before anything reaches `main`: #517 (`site/README.md` only: Site and Root, no App), #519 (`.ruby-version` only: App, Root and Site), #520 (one file under `app/`: App and Root, no Site). The first was merged into the branch; the other two were closed and their app runs cancelled as soon as the list of workflows was visible.

## What to do next time

When a criterion is about which workflows a change starts, open one draft pull request per case against the feature branch, read `gh pr view N --json files,statusCheckRollup`, record the numbers in the evidence, and close or merge it. Cancel the runs you don't need. The `push` trigger can't be shown this way; record it as owed after the merge.

## Signals to watch for

A "done when" that the feature's own pull request can't satisfy; a new workflow with a `paths` filter; a claim that a workflow "does not run" backed only by reading the filter.

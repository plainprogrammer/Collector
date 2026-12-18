---
date: 2026-12-18
spec: "097"
tags: [documentation, tooling, rewrite]
---

# Lesson: A rewrite rule is proved on the rewrite's diff, not on the report

## Context

Spec 097 (#482) fixed the paths that the move into `app/` broke, in about 350 places across the specs, ADRs, memory and two root documents. A script classified every path reference and a second mode rewrote the broken ones. The report's first run, before any document changed, was sampled at 60 lines (20 moved, 20 history, 20 pinned) and the sample showed nothing wrong.

## What happened

The first real rewrite of the shipped specs changed five link labels: in `[`docs/roadmap.md`](../../docs/roadmap.md)` the code span is display text, and the rewrite turned it into `../docs/roadmap.md`. The report could not show this, because it names tokens and verdicts, not what the rewritten line looks like. It was found by reading `git diff --word-diff` of the working tree before committing. The five labels were put back by hand before the mechanical commit, and the tokenizer was fixed test-first so that a code span that is a link's whole label is skipped (spec 097 decision 2, PATCH 0.3.1).

## What to do next time

Run a mechanical rewrite into the working tree first, read the word-diff of its first run (every changed token, not a sample of the report), and commit only after it shows nothing but the tokens meant to change. Keep the mechanical commit free of hand edits, and put a rule gap into the tool with a failing example before the commit that depends on it.

## Signals to watch for

A tool with a "report" mode and a "rewrite" mode; a sample that passes because it is drawn from the report's lines; markdown, where one token (a code span, a link label, a reference-style link) can be both text and target.

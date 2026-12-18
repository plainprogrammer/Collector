---
date: 2026-12-18
spec: "097"
tags: [planning, estimates, tooling]
---

# Lesson: Size a sweep from a prototype, not from the brief's estimate

## Context

The brief for #482 said there were about 85 references that point at a commit ("pinned pointers") and that the rest would be moved. The spec and plan for the path-reference sweep were written before the script existed.

## What happened

A throwaway extractor, written before the spec, showed roughly 550 broken references and 630 history references, and later 255 pinned ones: the brief's 85 counted only retirement pointers, while the rule's class also covers `v0.2.1:db/schema.rb`-style paths and GitHub addresses whose ref is not `main`. That changed the order of the verdict rule (pinned and pattern before "resolves now"), and added two classes (history, exempt) to the spec before any code. It also showed that two documents (`release-and-deploy.md`, spec 095) describe the move itself, so they became exempt by name and were listed for the maintainer instead of being rewritten. A separate catch: the old-name check reads `spec/`, so a test fixture cannot use the retired repository name (use a neutral owner and repository).

## What to do next time

Before writing a spec for a sweep, run a throwaway extractor over the tree and put its counts in the spec, with the classes it found. Treat an estimate in a brief as a question about which class it counted. Check which repository-wide guards read `spec/` and `docs/` before using a real-looking name in a fixture.

## Signals to watch for

"About N" in a brief for a mechanical change; a rule with a class named only by example; a tool that reads files other tools also guard.

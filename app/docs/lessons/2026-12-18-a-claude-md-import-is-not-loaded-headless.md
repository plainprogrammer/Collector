---
date: 2026-12-18
spec: "096"
tags: [claude-code, agents-md, claude-md, headless, symlink]
---

# Lesson: a `CLAUDE.md` that only imports `@AGENTS.md` is not loaded by a headless session

## Context

Spec 096 gave the repository root a short, side-neutral `AGENTS.md`, and wanted Claude Code to load it for a session started in
`app/` through a one-line root `CLAUDE.md` holding `@AGENTS.md` (decision 1). The spec said, ahead of the check, that a headless
run might skip the import, and named the fallback: make `CLAUDE.md` a symbolic link to `AGENTS.md` by a PATCH.

## What happened

AC-1.3 asked each kind of session what the root `AGENTS.md` says about `deploy/`. With the import, a `claude -p` session started
in `app/` (Claude Code 2.1.352) answered that it saw only an `@AGENTS.md` line and none of the rules. With `CLAUDE.md` a symlink
to `AGENTS.md`, the same question was answered from the rules. The spec was PATCHed to 1.0.2 (the symlink is the form), and a fresh
clone on macOS keeps it as a symlink (mode 120000 in Git). The old-name check reads the file through the link. A scratch clone
that isn't a trusted workspace answered `MISSING` for the symlink too, so that run proved nothing about either form.

## What to do next time

When a file must reach the model through `CLAUDE.md`, test it in a headless session (`claude -p`, no tools, asked what its loaded
instructions say) in a trusted workspace before choosing the import form; use a symlink when the import isn't expanded. Write
the fallback and the check into the spec before the work, as 096 did, so the answer is a PATCH and not a surprise.

## Signals to watch for

A `CLAUDE.md` or rules file whose whole content is `@something`; instructions that work in an interactive session and not under
Orca workers or `claude -p`; a "loaded" claim backed only by reading the file, not by asking a session. A symlink fails only on a
checkout without symlink support (a Windows one).

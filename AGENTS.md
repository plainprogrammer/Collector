# AGENTS.md

Rules for every agent working in this repository, whichever side it works on. A side's own instructions
(`app/CLAUDE.md` for the app, `site/AGENTS.md` for the site) add to these and are not repeated here.

## The sides

Wyrm's Hoard is a monorepo in place: `app/` (the self-hostable web app, the only side that releases), `site/` (the
project's site, a placeholder today) and `mobile/` (native shells, when they start). The layout, what the root may
hold and where each kind of work lives are in `docs/repository-layout.md`; that document is the one home of the
layout, so this file points to it and does not copy it.

Work on a side starts in that side's folder: its instructions, hooks, rules and skills load only for a session started
there. A session started at the root, or by `claude --worktree` (which starts at the worktree's root), changes into the
side's folder first.

## `deploy/`

Deployment configuration lives in `deploy/`, the maintainer's clone of a private repository. It is ignored by Git, so a
search that honours `.gitignore` skips it, and an agent never reads it. It is never tracked: never `git add -f` anything
under it, never make it a submodule, never list it in `.worktreeinclude`, never put it in a build context, and nothing
public reads it. A pre-commit hook, a pre-push hook and a root CI job refuse a tracked path under `deploy/`, a
`.gitmodules` file and any gitlink. If a commit is refused, fix the cause; never retry with `--no-verify`.

## Branches, commits and decisions

- `app/docs/git-convention.md` governs branch and commit names on every side. It sits under `app/docs/` because the
  spec-driven skills read it from the working folder.
- A new ADR goes in the root `docs/adr/` when it is about the layout, the root files, shared CI or how the sides relate,
  and in a side's own `docs/adr/` when it is about that side. One counter serves both folders: check both, `origin/main`
  and open branches before numbering.
- A change to the root's own files is a pull request of its own; `docs/repository-layout.md` ("Work and releases") lists
  the exceptions.

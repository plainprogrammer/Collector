# 0034: The repository becomes a monorepo in place: `app/`, `site/` and later `mobile/` under a thin root, with the private ops repository cloned into an ignored `deploy/`, never a submodule

## Status

Proposed (2026-12-17). Written for [#477](https://github.com/plainprogrammer/wyrmshoard/issues/477), under the tracking issue [#485](https://github.com/plainprogrammer/wyrmshoard/issues/485); the maintainer's rulings on the layout are in that issue and in #480 to #483, and those of 2026-12-17 are recorded in decision 6 and in `docs/repository-layout.md`. It becomes Accepted with the pull request. This is the first repository-level ADR. The maintainer ruled on 2026-12-17 that repository-level ADRs live in the root `docs/adr/` and the app's in `app/docs/adr/`, so this file stays where it is written when #480 moves ADRs 0001 to 0033 into `app/docs/adr/`.

**Date:** 2026-12-17
**Feature:** none (issues #477 and #485; the move itself is #480 to #483)

## Context

Everything in `plainprogrammer/wyrmshoard` today is the Rails app: its code, its CI, its image, its Dependabot entries, its agent instructions (a 26 KB `CLAUDE.md` at the root) and its documents. Three more things are coming that are not the app: the project's site for wyrmshoard.com ([#483](https://github.com/plainprogrammer/wyrmshoard/issues/483)), native shells for phones, and the maintainer's private operations repository, whose deployment files must sit beside the app's work without ever entering this public repository.

Facts that bound the choice:

- The repository's issues, pull requests, tags and stars are its history, and the container package `ghcr.io/plainprogrammer/wyrmshoard` is linked to it (ADR 0033). A new repository would start without any of them.
- A release is a tag `vX.Y.Z`, and the image workflow publishes on that tag shape (ADR 0009). Only the app is released.
- An agent started in the repository loads the root `CLAUDE.md`, the rules and the skills. A site or a native-shell agent would load the Rails app's 26 KB of instructions on top of its own.
- The repository is public, and the ops repository is private. What is tracked here is readable by anyone, so nothing of the private repository (its address, a commit of it) may be tracked here.
- The maintainer's other project, Truce Bearer, already runs this shape: sides in folders under a thin root, an ignored `deploy/`.

## Options considered

- **A. A monorepo in place: each side in its own folder under a thin root (chosen).** The repository keeps its identity; the app moves down one level. Costs: every path of the app changes once, and the app's own folder is called `app/` (decision 7).
- **B. Rails at the root, the other sides in subfolders.** No move, and Rails keeps its usual shape. Every agent working on the site or the shells would inherit the app's 26 KB of instructions, and the root would keep the app's `Dockerfile`, `.dockerignore`, `Gemfile`, hooks and Dependabot entry, so each tool that reads the root would need to be told to ignore the other sides. Not chosen.
- **C. Separate repositories: the site and the shells each in a repository of its own beside this one.** The strongest isolation, and the app would keep its history here. A change that crosses sides (a path the shells rely on, a page the site links to) would need pull requests in two repositories, and each new repository would repeat the CI, Dependabot, labels, hooks and agent setup. Moving the app itself to a new repository would also lose its issues, pull requests, tags, stars and package link. Not chosen.
- **D. A Git submodule for `deploy/`.** A submodule puts the private repository's address in `.gitmodules` and its commit in this repository's tree, which is public. A clone, a CI checkout or an image build that recurses into submodules would try to reach a repository it can't read, and the app's releases would depend on the state of the ops repository. Not chosen: `deploy/` is a plain clone that this repository never tracks.

## Decision

1. **The repository becomes a monorepo in place.** `plainprogrammer/wyrmshoard` keeps its issues, pull requests, tags, stars and package link. No new repository is made.
2. **The sides are `app/`, `site/` and `mobile/`.** `app/` is the Rails app, which is everything the repository holds today. `site/` is the site for wyrmshoard.com. `mobile/` is for the native shells and is created when that work starts, not before. A side has its own workflow and Dependabot entry, and its own instructions where it needs them.
3. **The root is thin.** It holds only what more than one side shares: the Ruby version (`.ruby-version`), the workflows and Dependabot configuration (`.github/`), the Git hooks (`.githooks/`), the project's north star and roadmap, the layout document, the licence and its map, and short side-neutral instructions, together with the files a tool reads only from the repository root (`orca.yaml`, `.worktreeinclude`, `.git-blame-ignore-revs`, the README) and the root `.gitignore` and `.dockerignore`, which cover root paths such as `deploy/`. A file used by one side that a tool can read from the side's folder belongs in that side; the app's own `.gitignore` and `.dockerignore` are two of them. The tree, and which part exists today, is in `docs/repository-layout.md`, which is the one home of the layout; this ADR does not repeat it.
4. **`deploy/` is the maintainer's clone of the private ops repository, ignored and never tracked.** It is in `.gitignore` and in the root `.dockerignore`, it is never a submodule, it is never added with `git add -f`, it is never in `.worktreeinclude`, and it is never part of a build context. Two guards, a pre-commit hook in `.githooks/` and a root CI job, fail a commit or a pull request that tracks a path under `deploy/` or adds a gitlink ([#481](https://github.com/plainprogrammer/wyrmshoard/issues/481)).
5. **Release tags stay `vX.Y.Z` while only `app/` releases.** The image workflow, the release procedure and the upgrade proof keep their tag shapes. If a second side ever releases, a new ADR decides how its tags are told apart from the app's.
6. **Where the decisions and specs live** (the maintainer's ruling, 2026-12-17). The north star, the roadmap and the layout document live in the root `docs/`. The app's ADRs and its specs, which are kept and frozen (spec 027), live in `app/docs/`. A repository-level ADR lives in the root `docs/adr/`, and an ADR about one side lives in that side's `docs/adr/`. **One counter serves both folders:** a number is used once, whichever folder the ADR is in, so a writer checks both folders, `origin/main` and open branches before numbering. The test for the folder: a decision about the repository's layout, the root files, shared CI or how the sides relate is repository-level; anything about one side is that side's. This ADR is the first of the root's, and the move leaves it in place.
7. **The cost of the name `app/`.** After the move Rails paths read `app/app/models`. The name stays: each side is named for what it is, and a different name for the Rails side alone would break that rule to save one repeated word. Nothing else in the repository works around it.
8. **Nothing moves in this decision.** The pull request that records it adds this ADR, its line in `docs/adr/README.md` and `docs/repository-layout.md`, and changes no other file. The move is [#480](https://github.com/plainprogrammer/wyrmshoard/issues/480) (the app), [#481](https://github.com/plainprogrammer/wyrmshoard/issues/481) (the root and the `deploy/` guard), [#482](https://github.com/plainprogrammer/wyrmshoard/issues/482) (path references in documents and agent memory) and [#483](https://github.com/plainprogrammer/wyrmshoard/issues/483) (`site/`).

## Consequences

- **Good:** an agent started in `app/` loads the root's short instructions and the app's, and never the other sides'; the same holds for the site.
- **Good:** CI, Dependabot and labels are per side, so a change to one side runs only that side's checks.
- **Good:** the repository's history, issues and package link stay as they are, and a pure rename commit keeps `git log --follow` working on every moved file.
- **Good:** the ops repository's address and commits never enter the public tree, and two guards fail an attempt to add them.
- **Cost:** every path of the app changes once. Specs, ADRs and agent memory name paths that the move breaks, and [#482](https://github.com/plainprogrammer/wyrmshoard/issues/482) sweeps them; links pinned to a commit stay as written.
- **Cost:** the name `app/` (decision 7).
- **Cost:** two ADR folders and two indexes after the move. The root `docs/adr/README.md` lists the repository-level ADRs and `app/docs/adr/README.md` the app's, each points to the other and states the shared counter. Today there is one index, with this ADR's line under its own heading, "Repository", so that #480 can split the file cleanly; this pull request doesn't split it.
- **Cost:** after the move the YARD build, which reads the app's ADRs, no longer renders a root ADR as a page. Until then it does, so this ADR links to nothing that the move will relocate: documents and ADRs are named in plain text or backticks, and only issue addresses are links.
- **Cost:** `.ruby-version` stays at the root, outside the app's build context, so the `Dockerfile` keeps its own `RUBY_VERSION` in step with it by hand, as its comment already says.
- **Cost:** the root `LICENSE` is outside the app's build context. How the image keeps the licence text is for #480.
- **Cost:** a workflow filtered to `app/**` doesn't report on a pull request that touches no app file. `main` has no required status check today, so nothing waits for one; a required path-filtered check would need an always-run summary job first.
- **Limit:** a Git move carries tracked files only. A checkout's ignored files (`config/master.key`, `tmp/local_secret.txt`, `storage/`, `vendor/ocr/`, `log/`) are moved by hand once, as `docs/repository-layout.md` lists.
- **Limit:** this ADR doesn't rule on per-folder licences (the question is [#401](https://github.com/plainprogrammer/wyrmshoard/issues/401)), the site's hosting, or the structure of `mobile/`.
- **Follow-up:** the maintainer clones the ops repository into `deploy/` and points Orca and editors at `app/` (a step of #485).

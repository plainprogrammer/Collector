# Repository layout

How this repository is organized, and where each kind of work lives. Written 17 December 2026 for [#477](https://github.com/plainprogrammer/wyrmshoard/issues/477). The decision behind it is ADR 0034, `docs/adr/0034-the-repository-is-a-monorepo-in-place.md`, which stays there after the move ("Documents"). This document and the ADR are written before anything moves, so a later worker follows one map.

## Target and present

**This document describes the layout the move will produce, not the layout today.** Today the Rails app fills the root. The move is four issues, each its own pull request, merged in this order: [#480](https://github.com/plainprogrammer/wyrmshoard/issues/480) moves the app into `app/` and fixes every path; then [#481](https://github.com/plainprogrammer/wyrmshoard/issues/481) (the thin root and the `deploy/` guard, spec 096), [#482](https://github.com/plainprogrammer/wyrmshoard/issues/482) (path references in documents and agent memory) and [#483](https://github.com/plainprogrammer/wyrmshoard/issues/483) (`site/`) follow in parallel. #481 has merged with the pull request that removed its tags from this document (spec 096); #482 and #483 are still to come. The tracking issue is [#485](https://github.com/plainprogrammer/wyrmshoard/issues/485).

How to tell the two apart: in the tree below, a path with no tag exists today at that path. A tag names the issue that creates it (this document and ADR 0034 are made by the pull request that records the decision, so they carry none):

- A tag in the path column (`[#480]`, `[#483]`) marks a path that issue makes: for #480, today's path with `app/` in front, a renamed workflow, or a new file such as `.git-blame-ignore-revs`.
- A tag inside a comment marks a change that issue makes to a path that exists today; it sits next to the clause it marks.
- `[maintainer]` is a step the maintainer takes by hand, outside any pull request.
- `[later]` is a folder that doesn't exist until its work starts.

A path under a tagged folder carries that folder's tag. Until #480 has merged, the paths in the rest of this repository's documents are today's paths; [#482](https://github.com/plainprogrammer/wyrmshoard/issues/482) updates them once the move has happened, and the root `docs/roadmap.md` and `docs/north-star.md` link into folders that move (`specs/`, `adr/`, `superpowers/`, `design-system/`, `export-format/`) and to `.claude/memory/`, so their links need the same sweep, which goes beyond the folders under `app/` that #482's body names.

## Intent

The repository holds the Wyrm's Hoard project: the Rails app people self-host, the site at wyrmshoard.com, and later the native shells. An agent should be able to work on one of them without loading what the others need. The one side that exists today, the app, is also the only one that releases.

## Goals

- Each side has its own workflow and Dependabot entry and its own instructions where it needs them, and an agent working on one side doesn't load another's instructions.
- The root holds only what more than one side shares.
- The repository keeps its identity: issues, pull requests, tags, stars and the link to the container package stay.
- The maintainer's private ops repository can sit beside the work without any path to committing it.

## Non-goals

- Extracting a side into its own repository.
- Deciding per-folder licences (pending the ruling in [#401](https://github.com/plainprogrammer/wyrmshoard/issues/401); see "Licences").
- Choosing where the site is hosted, or how `mobile/` is built.

## Approaches considered

| Approach | Trade-off | Outcome |
|---|---|---|
| **A monorepo in place: sides in folders under a thin root** | One more folder level for the app | **Chosen.** Each agent gets its own instructions, and the repository keeps its history |
| Rails at the root, other sides in subfolders | No move, but the other sides inherit the app's 26 KB of instructions and every root-level tool config is the app's | Rejected |
| Separate repositories (the site and the shells beside this one) | Strongest isolation, but a change across sides needs pull requests in two repositories and each repeats the CI, Dependabot and agent setup; moving the app would also leave its issues, pull requests, tags, stars and package link behind | Rejected |
| A Git submodule for `deploy/` | Puts the private repository's address and commit in the public tree | Rejected: `deploy/` is a plain ignored clone |

The reasons are in ADR 0034.

## Layout

```
wyrmshoard/
├── AGENTS.md                    short, side-neutral rules for every agent; says deploy configuration lives in deploy/ (spec 096)
├── CLAUDE.md                    a symbolic link to AGENTS.md, which Claude Code reads and loads for a session in app/ (the app's own instructions are app/CLAUDE.md [#480])
├── README.md                    for a visitor: what the project is, a table of the sides, where contributors start; the app's README is app/README.md [#480]
├── LICENSE                      AGPL-3.0, today at the root; app/LICENSE is a byte-identical copy for the image [#480]
├── NOTICE                       the licence map by folder; decides nothing until #401 is ruled ("Licences")
├── .ruby-version                the Ruby every Ruby side uses; stays here
├── .gitignore                   the root's own: a permanent block (/deploy/, /.claude/worktrees/, /.claude/settings.local.json, /.superpowers/, /.sdd/, /.env*) and a transitional block that keeps an unmoved checkout's leftovers and secrets ignored until the maintainer has moved it (spec 096 decision 4); the app's own is app/.gitignore [#480]; an app spec reads its `/.claude/worktrees/` pattern, so a change to this file runs the app's CI
├── .dockerignore                the root's own, for any build whose context is the root (none today): deploy/, .git/, .claude/, secrets and the unmoved leftovers; the app's is app/.dockerignore [#480]
├── .git-blame-ignore-revs [#480]  the SHA of the pure-move commit
├── .claude/                     the root's own settings.json: deny rules on the secrets and `ask` rules for workflow and settings edits and for getting past the guard, for a session started at the root or by `claude --worktree`; no hooks (spec 096 decision 7)
├── .worktreeinclude             gitignored files copied into a new worktree; entries sit under app/ [#480]
├── orca.yaml                    Orca's worktree setup; runs the app's setup from app/ [#480]
├── docs/                        what more than one side relies on
│   ├── north-star.md            the goal, the 1.0 test, the rules each spec is checked against
│   ├── roadmap.md               the order of work
│   ├── repository-layout.md     this document
│   └── adr/                     the repository-level ADRs: 0034 stays here; [#480] moves 0001 to 0033 out and splits the index
├── deploy/              [maintainer]  the clone of the private ops repository: ignored, never tracked
├── .githooks/                   Git hooks, for every side (core.hooksPath is per repository); post-checkout runs the app's setup from app/ [#480]; pre-commit, pre-push and deploy-guard are the deploy/ guard ("`deploy/`")
├── .github/
│   ├── dependabot.yml           one entry per manifest ("Dependency updates"); [#480] moves its Bundler entry to /app and labels both entries; [#483] adds the site's
│   └── workflows/
│       ├── app.yml      [#480]  today's ci.yml: the app's CI, image and release publishing
│       ├── serial.yml           the weekly serial run of the app's suite; works in app/ [#480]
│       ├── advisory-audit.yml   the daily advisory audit; works in app/ [#480]
│       ├── ghcr-cleanup.yml     the weekly package cleanup; works in app/ [#480]
│       ├── site.yml     [#483]  builds the site
│       └── root.yml             the root job: fails on a tracked path under deploy/, a .gitmodules or any gitlink; no path filter
├── app/                 [#480]  the Rails app: everything the repository held at its root before the move
│   ├── CLAUDE.md  README.md  Gemfile  Gemfile.lock  Rakefile  config.ru
│   ├── Dockerfile  compose.yaml  .dockerignore  .kamal/  config/deploy.yml
│   ├── .claude/                 settings, hooks, rules, skills and memory
│   ├── app/  config/  db/  lib/  public/  spec/  vendor/
│   ├── bin/  script/            development, CI, release and smoke-test scripts
│   ├── spikes/card_scanner/     loads the app, so it moves with it
│   ├── .gitignore               the app's ignores, anchored to app/
│   ├── .rubocop.yml  .rspec  .yardopts  .gitattributes
│   └── docs/                    the app's documents ("Documents")
│       ├── adr/  [#480]  the app's ADRs, 0001 to 0033, and their index
│       ├── specs/  architecture/  design-system/  export-format/
│       ├── lessons/  superpowers/  screenshots/
│       └── git-convention.md  releasing.md  backup-restore.md
├── site/                [#483]  the site for wyrmshoard.com: Jekyll, plain CSS, placeholder pages
└── mobile/              [later] the native shells, when that work starts
```

The app's `.claude/` moves to `app/.claude/`, so **a session started at the repository root loads none of the app's settings, hooks, rules or skills**; it loads only the root's own small `.claude/settings.json` (deny rules on the secrets, no hooks) and the root `AGENTS.md` through `CLAUDE.md`. The app's work starts in `app/`. Orca and the editors are pointed there (a step of #485, the maintainer's). Claude Code loads instruction files from the working folder up to the root, so a session started in `app/` sees the root's `AGENTS.md` and the app's `CLAUDE.md`, and a session started in `site/` sees the root's and the site's own, and not the app's unless it reads files there.

## What belongs at the root

Only what more than one side uses:

- The Ruby version, `.ruby-version`. The `Dockerfile` can't read it (its build context is `app/`), so it keeps its own `RUBY_VERSION` in step by hand, as it does today.
- Workflows and Dependabot configuration: GitHub reads them only from the root `.github/`.
- The Git hooks in `.githooks/`: Git's hook path is one setting per repository.
- `docs/` for the north star, the roadmap and this document.
- Short agent instructions, the README, the licence and its map.
- The files a tool reads only from the repository root: `orca.yaml`, `.worktreeinclude` and `.git-blame-ignore-revs`, and the root's `.claude/settings.json`, which Claude Code reads only for a session started at the root (spec 096 decision 7). The root `.gitignore` and `.dockerignore` cover root paths such as `deploy/`; the app has its own of each.

Anything else belongs in the side that uses it. A file at the root that only one side reads, and that a tool could read from the side's folder, is in the wrong place.

## Work and releases

- **One side per pull request** (the maintainer's ruling, 2026-12-17). A pull request touches `app/`, `site/` or `mobile/`, not several, and a change to root files is a pull request of its own. The move itself, #480 to #483, is an exception, a pull request may carry the document updates its own change requires, and a pull request whose change needs both a root file and a side is another (the maintainer's ruling, 2026-12-17): a Ruby upgrade changes the root `.ruby-version`, the app's `Dockerfile` `RUBY_VERSION` and the app's `Gemfile.lock` together, and splitting it would leave `main` out of step between two merges.
- **Releases.** Only `app/` releases. A release is a tag `vX.Y.Z`, as before; the procedure is the app's `releasing.md` ("Documents"). If a second side ever releases, a new ADR decides how its tags differ from the app's.
- **The `edge` image** still comes from `main`, and after the move it must report the right version and source: that is the tracking issue's own done-when.

## Documents

| Where | What |
|---|---|
| root `docs/` | `north-star.md`, `roadmap.md`, this document and `adr/`: what more than one side relies on |
| root `docs/adr/` | the **repository-level** ADRs (ADR 0034 is the first and stays here when #480 moves the others). The index, `docs/adr/README.md`, lists them |
| `app/docs/adr/` | the **app's** ADRs, 0001 to 0033 and later ones about the app, with their own index |
| `app/docs/specs/` | the feature specs. Specs are **kept and frozen** once area docs cover them (spec 027 and the specs index, `app/docs/specs/README.md`), not deleted when a feature ships |
| `app/docs/architecture/` | the area docs: the current rules of each subsystem of the app |
| `app/docs/` besides | `design-system/`, `export-format/`, `lessons/`, `superpowers/`, `screenshots/`, `git-convention.md` (the branch and commit names every side follows; it sits where the spec-driven skills read it), `releasing.md` and `backup-restore.md` |

**Which ADR folder** (the maintainer's ruling, 2026-12-17): a decision about the repository's layout, the root files, shared CI or how the sides relate is repository-level and goes in the root `docs/adr/`; anything about one side goes in that side's `docs/adr/`. **One counter serves both folders**: a number is used once, whichever folder holds the ADR, so check both folders, `origin/main` and open branches before numbering. After the move the two indexes each point to the other and state the counter. The YARD build reads the app's ADRs only, so a root ADR is not a page of the app's API documentation.

`git-convention.md` is in `app/docs/` because the spec-driven skills read it from the working folder, but it governs every side; the root `AGENTS.md` says so.

The layout is described here and nowhere else: an area doc or `CLAUDE.md` that needs it points at this document in one line and doesn't restate it.

## `deploy/`

`deploy/` is the maintainer's clone of the private operations repository. Its contents are that repository's business; this repository only keeps it out of reach. The rules:

- **Ignored, never tracked.** It is in `.gitignore`. A search that honours `.gitignore` skips it, and the root `AGENTS.md` says so.
- **Never `git add -f`.** One script, `.githooks/deploy-guard`, refuses any tracked path under `deploy/` (any case), any tracked `.gitmodules` and any gitlink, and three things call it: the pre-commit hook (the index), the pre-push hook (the commits a push adds) and the root CI job (`root.yml`: the tip and every commit of a pull request, merge commits and unrelated history included). The script reads Git's listing and never opens a file under `deploy/` (spec 096 decision 5).
- **Never a submodule.** A submodule would put the private repository's address and commit in the public tree, which is why the guard also refuses `.gitmodules`.
- **Never in `.worktreeinclude`.** A new worktree doesn't get a copy of it.
- **Never in a build context.** The app's image is built with the context `app/`, which doesn't contain it; the root `.dockerignore` lists `deploy/` for any build whose context is the root.
- **Nothing here reads it.** No workflow, script or document in the public repository depends on its being there.

What the guard does not do (spec 096 decision 5, "Limits"):

- **A push publishes before CI runs, and GitHub keeps `refs/pull/<n>/head` after a branch is deleted.** The pre-push hook is the guard that acts before publication; it is skipped by `--no-verify` or an unset `core.hooksPath` (`bin/setup` sets it). CI detects; it doesn't un-publish. After a branch is rewritten to drop an offending commit CI goes green, but GitHub can still serve the old commits by SHA.
- **`pre-commit` doesn't run for `git merge`, `git cherry-pick`, `git rebase` or `git am`**; the pre-push hook and CI catch what those produced.
- **A pull request that edits `.githooks/deploy-guard` is checked by its own edited copy**, and a path already in `main`'s history stays there.
- **GitHub runs no `pull_request` workflow for a pull request with merge conflicts**, so the root job is silent on one until it is resolved.
- **The five `ask` rules against getting past the guard are a tripwire, not a lock** (spec 096 decision 7, rider 2): Git accepts a unique option prefix (`--no-veri`) and a config key in any case (`core.hookspath`), which they don't match, and they prompt on a harmless command that names `hooksPath`, ` -n` or `--no-verify`.

## CI

- **App.** `.github/workflows/app.yml` (today's `ci.yml`, renamed by #480). It runs for a pull request or a push to `main` that changes a path in its filter, which is `WyrmsHoard::PushScope::APP_TRIGGERS` (a spec holds the workflow's `paths` equal to it): `app/**`, `.ruby-version`, `LICENSE`, the root `.gitignore` and `.dockerignore`, `AGENTS.md`, `CLAUDE.md`, `orca.yaml`, `.worktreeinclude`, `.githooks/**`, the root's `.claude/settings.json`, `.github/dependabot.yml`, the four app workflows, `.github/workflows/root.yml`, `docs/north-star.md` and `docs/roadmap.md`. The five paths of spec 096 (`.github/workflows/root.yml`, `.claude/settings.json`, `.dockerignore`, `AGENTS.md`, `CLAUDE.md`) are root files an app spec or a `bin/ci checks` step reads, so a change to one runs the app's CI; `README.md` and `NOTICE` are read by nothing and run only the root job. It runs the Ruby steps with `working-directory: app`, reads the Ruby version from the root `.ruby-version`, and builds the image with `context: app`. A release tag runs it whole whatever the filter says: GitHub doesn't evaluate path filters for pushes of tags (github/docs, `data/reusables/actions/workflows/triggering-a-workflow-paths1.md`). Its jobs are today's: the checks, the RSpec shards, the image, the smoke tests and the release publishing. The scheduled workflows `serial.yml`, `advisory-audit.yml` and `ghcr-cleanup.yml` work in `app/` and have no path filter.
- **Site.** `.github/workflows/site.yml` ([#483](https://github.com/plainprogrammer/wyrmshoard/issues/483)). It runs when `site/**` or the workflow changes, and builds the site.
- **Root.** `.github/workflows/root.yml` ([#481](https://github.com/plainprogrammer/wyrmshoard/issues/481), spec 096), one job, `deploy-guard`, with **no path filter**: it runs for every pull request and every push to `main`, and fails on a tracked path under `deploy/`, a tracked `.gitmodules` and any gitlink, in the tip and in every commit of a pull request (`.githooks/deploy-guard`).
- **Required checks.** `main` is protected with no required status check today, so a pull request that touches no path of the app's filter (`app/**` and the few root files it reads) simply has no app check, and no summary job is needed. If a path-filtered check is ever made required, an always-run summary job has to come first, or the pull requests that skip the filter would wait for a check that never reports.
- **Hooks.** Claude Code's pre-push hook (`app/.claude/hooks/pre_push_ci.rb` after the move) runs the app's `bin/ci` only when a path of the app's filter changed (`bin/ci checks` alone for a documentation-only branch).

## Dependency updates

Version updates come from `.github/dependabot.yml`, one entry per manifest, so each Dependabot pull request touches one manifest, which belongs to one side.

| Side | Entry | After the change |
|---|---|---|
| `app/` | Bundler at `/app`, labelled `app` (today at `/`, with its security group) | #480 |
| `site/` | Bundler at `/site`, labelled `site` | #483 |
| the workflows | GitHub Actions at `/`, labelled `repo` | #480 adds the label |
| the app's container base image | Docker at `/app`, labelled `app` (it edits `app/Dockerfile`) | #481 |

The labels `app`, `repo` and `site` exist on the repository (the maintainer's ruling, 2026-12-17). `mobile/` gets an entry when it has a manifest. Ruby has no entry: `.ruby-version` is the pin, and the `Dockerfile` follows it by hand. The Docker entry probably sees nothing today: the `Dockerfile`'s base image is a tag built from an `ARG` (`ruby:$RUBY_VERSION-slim`), which Dependabot's parser, on the reading in spec 096 decision 9, doesn't substitute, so it sees no literal tag until a `FROM` carries one ([#508](https://github.com/plainprogrammer/wyrmshoard/issues/508)). A bump of the image would be red against the guard that holds `RUBY_VERSION` equal to `.ruby-version`, so a Ruby upgrade stays a coordinated change.

## Licences

The root `LICENSE` is the AGPL-3.0 text and stays at the root. `NOTICE` is a licence map: which folder is under which licence, as far as that is decided today. **Whether a side carries a licence of its own is pending the ruling in #401**, which is still open; `NOTICE` says so and this document decides nothing. The image is built from `app/` and can't see the root `LICENSE`, so #480 keeps a byte-identical copy at `app/LICENSE` (a spec holds the two equal) and `bin/image-smoke` fails an image without `/rails/LICENSE`.

## Moving an existing checkout

A `git mv` carries tracked files only. After the move merges, a checkout that already exists has to carry its ignored files down by hand, from the repository root into `app/`:

- `config/master.key`
- `tmp/local_secret.txt`
- `storage/` (the development databases)
- `vendor/ocr/` (the OCR engine; `bin/fetch-ocr-engine` fetches it again)
- `log/`
- `.claude/settings.local.json` and any `.env*` file, if the checkout has them

Finish or remove the worktrees under `.claude/worktrees/` before the move: once the app's ignore rules move into `app/`, they would show as untracked at the root.

Once the main checkout has its files in place, a new worktree needs none of this: `bin/setup` in `app/` copies the files `.worktreeinclude` lists from the main checkout and fetches the OCR engine. A fresh clone has never had `config/master.key`, and gets it as it does today. The exact steps are in the app's `README.md`, "Moving an existing checkout" (#480).

## What #480 decided

The questions the move left open, answered by [#480](https://github.com/plainprogrammer/wyrmshoard/issues/480) (spec 095):

- **The root `.ruby-version`.** Each workflow job reads it in a step from the checkout's root and gives it to `ruby/setup-ruby`, which also gets `working-directory: app` for the bundle; the `Dockerfile` keeps its own `RUBY_VERSION` and a spec holds it equal to the root file; `session-start.sh` looks in the session's folder and then each parent up to the first one with a `.git`.
- **The licence text.** See "Licences".
- **A release tag and the path filter.** `app.yml` keeps its two tag patterns beside the filter; GitHub's documentation says path filters aren't evaluated for tag pushes (see "CI"), and a throwaway probe showed a pushed tag running a workflow whose `paths` filter matched nothing it changed (spec 095 verification).
- **Links to the root documents.** The ten links from ADRs 0016 to 0019, `prices.md` and `tenancy-and-accounts.md` point at `../../../docs/…`, and `script/yard/links.rb` turns a link that leaves YARD's root into the file's GitHub address when it exists under the repository root.
- **Code that assumed the root is the app.** `WorktreeSetup` and `DevPort` find the repository root (`.worktreeinclude` is read from there), and `.githooks/post-checkout` runs `app/bin/setup` from `app/` (and the old root `bin/setup` for a checkout from before the move). The guards that compare with a merge base or a release tag (the comment ratchet, the migration guard, `asset_growth.rb`) read either layout, and the old-name check reads the root's workflows, hooks, `orca.yaml` and `.worktreeinclude` as well.

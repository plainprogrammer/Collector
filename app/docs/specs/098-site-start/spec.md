# Feature 098: Start `site/` for wyrmshoard.com

**Type:** bounded
**Status:** Approved
**Version:** 1.0.1
**Created:** 2026-12-18
**Last Updated:** 2026-12-18
**Branch:** `098-site-start`
**Issue:** [#483](https://github.com/plainprogrammer/wyrmshoard/issues/483)
**Frozen:** the current rules are in [`release-and-deploy.md`](../../architecture/release-and-deploy.md) (parts: Story 2, the site's workflow, and AC-3.1, the site's Dependabot entry); see the [specs index](../README.md)

## Problem

[ADR 0034](../../../../docs/adr/0034-the-repository-is-a-monorepo-in-place.md) and the
[repository layout](../../../../docs/repository-layout.md) give the project's site a side of its own, `site/`, but the
folder doesn't exist: there is nothing to build, no workflow for it and no dependency updates. The maintainer needs a
skeleton that builds and reads as "coming soon" while the logo is designed, so that later work on the real site starts
from a side that already has its CI and its instructions. Jekyll, plain CSS and the placeholder pages are the layout
document's decision, not this spec's.

## Acceptance Criteria

### Story 1: a skeleton site that builds

- [ ] **AC-1.1** Given a clean checkout with the Ruby of the root `.ruby-version` and the site's gems installed When
  the build check (Contracts) runs in `site/` Then it exits 0, and `site/_site/` holds exactly four files:
  `index.html`, `self-hosting/index.html`, `licence/index.html` and `assets/site.css`.
- [ ] **AC-1.2** Given a page that names a layout that doesn't exist, a page with a Liquid syntax error, a page that
  uses an undefined Liquid variable or filter, or a page with invalid front matter When the build check runs Then it
  exits non-zero for each of the four.
- [ ] **AC-1.3** Given the built site When `index.html` is read Then it says what Wyrm's Hoard is (a self-hostable web
  app for tracking collectibles, starting with Magic: The Gathering), says that the site is coming soon, and links to
  the other two pages.
- [ ] **AC-1.4** Given the built site When `self-hosting/index.html` is read Then it links to
  `https://github.com/plainprogrammer/wyrmshoard/blob/main/app/README.md` as the place to start, and repeats none of
  that document's instructions.
- [ ] **AC-1.5** Given the built site When `licence/index.html` is read Then it says the app is licensed under the GNU
  AGPL v3, links to `https://github.com/plainprogrammer/wyrmshoard/blob/main/LICENSE`, and makes no statement about the
  licence of the site's own content.
- [ ] **AC-1.6** Given the built site When each of the three pages is read Then it comes from one shared layout, links
  `assets/site.css` by a `<link rel="stylesheet">`, and loads nothing from another host (no script, font, image or
  stylesheet with an absolute URL); the links between pages and to the stylesheet are written in the sources with
  Jekyll's `relative_url` filter.
- [ ] **AC-1.7** Given the site's sources When `site/Gemfile`, `site/Gemfile.lock` and `site/_config.yml` are read
  Then Jekyll is the only gem the `Gemfile` names, beside `bigdecimal` (v1.0.1: Liquid 4 requires it without declaring
  it and Ruby 4.0 doesn't ship it, so Jekyll fails to load without the line; the `Gemfile` says so); the lockfile is
  tracked and lists the `x86_64-linux` platform beside the maintainer's; and the configuration names no theme and no
  plugin, sets `url: https://wyrmshoard.com` and `baseurl: ""`, and sets Liquid's `error_mode`, `strict_filters` and
  `strict_variables` to strict.
- [ ] **AC-1.8** Given a build has run in `site/` When `git status` runs Then it lists nothing under `site/_site/`,
  `site/.jekyll-cache/`, `site/vendor/` or `site/.bundle/`, because `site/.gitignore` names them; the root
  `.gitignore` is unchanged.

### Story 2: the site's own workflow

- [ ] **AC-2.1** Given a pull request, or a push to `main`, that changes a path under `site/**`, the root
  `.ruby-version` or `.github/workflows/site.yml` When GitHub evaluates the workflows Then `site.yml` runs one job that
  installs the site's gems with the Ruby of the root `.ruby-version` and runs the build check, and the job fails when
  the build check exits non-zero.
- [ ] **AC-2.2** Given a draft pull request whose base is `098-site-start` and whose diff is only under `site/` When its
  checks finish Then `site.yml` ran and is green, `root.yml` ran, and `app.yml` did not run. The probe is recorded in
  `verification.md` with its number and is merged into the branch or closed. (This is the issue's "done when".)
- [ ] **AC-2.3** Given `site.yml` and `app.yml` When their path filters are read Then no path of `app.yml`'s filter is
  under `site/` or is `site.yml`, and no path of `site.yml`'s filter is under `app/`.
- [ ] **AC-2.4** Given `site.yml` When it is read Then every `uses:` line is pinned to the same full commit SHA and
  version comment that `app.yml` uses for that action; the checkout has `persist-credentials: false`; the Ruby version
  comes from the same "Read the Ruby version" step the other workflows use, with the gems installed and cached for
  `site/`; the workflow's `permissions` are `contents: read` and no job widens them; and the job has a
  `timeout-minutes`.
- [ ] **AC-2.5** Given this spec's pull request When its checks finish Then the `site.yml` job is green on the head
  commit.

### Story 3: dependency updates and true documents

- [ ] **AC-3.1** Given `.github/dependabot.yml` When it is read Then it has a `bundler` entry with `directory: "/site"`,
  `labels: ["site"]`, a weekly schedule and `open-pull-requests-limit: 10`, placed after the `bundler` entry for
  `/app`; the keys of the other entries are unchanged, the comment above the `/app` entry no longer implies it holds
  every gem, and `app/spec/advisory_response_spec.rb` passes.
- [ ] **AC-3.2** Given `docs/repository-layout.md` When it is read Then:
  - no `[#483]` tag remains on a path or in a comment, and the Dependabot table's `site/` row no longer names #483 as
    still to do;
  - the "Target and present" paragraph and the tag legend below it no longer say the document describes a layout the
    move will produce, that the Rails app fills the root, or that #482 and #483 are still to come;
  - no sentence says the app is the one side that exists (the app is still the only side that releases);
  - the Site workflow's description names `.ruby-version` among the paths that start it.
- [ ] **AC-3.3** Given the root `README.md`, `AGENTS.md` and `NOTICE` When they are read Then none says `site/` is
  coming, doesn't exist, or that the app is the only side: `README.md`'s `site/` row no longer reads "Coming" and its
  "Today's side" wording covers both sides; `AGENTS.md` no longer says "the only side today" of the app or "when it
  starts" of the site; and `NOTICE` says `site/` exists and that its licence awaits the ruling in
  [#401](https://github.com/plainprogrammer/wyrmshoard/issues/401), with its sentence about `mobile/` kept.
- [ ] **AC-3.4** Given `app/docs/architecture/release-and-deploy.md` When it is read Then its count and list of the
  workflows include `site.yml` with its path filter, and its Dependabot paragraph names the site's Bundler entry and
  says that version updates reach only the gems a `Gemfile` names.
- [ ] **AC-3.5** Given `app/docs/specs/README.md` When it is read Then it has a row for spec 098 whose Areas cell names
  Release and deploy and the repository layout.
- [ ] **AC-3.6** Given a session started in `site/` When its instruction files load Then `site/CLAUDE.md` imports
  `site/AGENTS.md`, which says what the side is, that it has no theme, no plugins and one plain stylesheet, the build
  check's command, and that a file added to `site/` that is not a page or an asset goes in the configuration's
  `exclude` list; `site/README.md` gives the same command for a person.

## Contracts

- **Build check:** one command, `bin/build`, run in `site/`. It runs `bundle exec jekyll build --strict_front_matter`
  and exits non-zero when Jekyll does, or when Jekyll's output has a line Jekyll marks as a warning or an error (a
  missing layout is only a warning to Jekyll). Output that isn't Jekyll's, such as a Ruby deprecation notice from a
  gem, doesn't fail it. Output goes to `site/_site/`. The workflow and a person run the same command.
- **Public paths:** `/`, `/self-hosting/`, `/licence/` and `/assets/site.css`. Nothing else in `site/` is published; a
  file added to `site/` that is not a page or an asset is added to the configuration's `exclude` list (`bin/`,
  `AGENTS.md`, `CLAUDE.md` and `README.md` are there from the start).
- **Links:** internal links and the stylesheet link go through `relative_url`, so a host that serves the site under a
  sub-path needs only `baseurl`.
- **Workflow triggers:** `pull_request` and `push` to `main`, each filtered to `site/**`, `.ruby-version` and
  `.github/workflows/site.yml`. A push to `main` runs the same one job. The workflow has no deploy step, publishes
  nothing and sets no `concurrency` (no workflow of the repository does).
- **Ruby:** the root `.ruby-version` is the one pin; the site declares no Ruby version of its own.
- **Dependabot:** the `/site` entry carries no `groups` block. Its position after the `/app` entry is part of the
  contract, because `app/spec/advisory_response_spec.rb` reads the first `bundler` entry.
- **This pull request's reach:** it touches `site/`, root files and two documents under `app/docs/`. The layout
  document's "Work and releases" section makes #480 to #483 an exception to one side per pull request.
  `.github/dependabot.yml`, `AGENTS.md` and the files under `app/docs/` are paths the app's CI reads, so `app.yml` and
  the local push gate's full `bin/ci` run for this pull request.
- **Evidence:** AC-2.2's probe shows the issue's "done when". The push half of AC-2.1 is shown by the `site.yml` run
  on `main` after the merge, linked from the issue. Document criteria are verified by reading and recorded in
  `verification.md` (`.claude/rules/testing.md`).
- **Area doc changed:** `app/docs/architecture/release-and-deploy.md`. Nothing in an earlier spec is superseded.

## Out of Scope

- Hosting, deployment, DNS, a `CNAME` file or a `baseurl` chosen for a host.
- Real copy, the logo, brand assets, fonts, a favicon and a 404 page.
- Checks of the built pages (an RSpec suite, a link check, HTML validation); the workflow proves the build only.
- The licence of the site's own content ([#401](https://github.com/plainprogrammer/wyrmshoard/issues/401)).
- Making `site.yml` a required status check, or adding a summary job.
- A `site/.claude/settings.json`: a session started in `site/` has no deny or ask rules of its own until
  [#514](https://github.com/plainprogrammer/wyrmshoard/issues/514) adds them.
- Extending the old-name check (`script/old_name/check.rb`) to read `site/`
  ([#515](https://github.com/plainprogrammer/wyrmshoard/issues/515)).
- A Dependabot group or security group for the site's gems.
- New specs under `app/spec/`, and any change to the app's code.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.1 | 2026-12-18 | PATCH, found when the site was first built: AC-1.7 allows `bigdecimal` in the `Gemfile` beside Jekyll. Liquid 4.0.4, the newest Liquid that Jekyll 4.4.1 accepts, requires `bigdecimal` without declaring it; Ruby stopped shipping it as a default gem in 3.4; and `google-protobuf` 4.37 no longer brings it in, as 4.36 did for the model site. With Jekyll alone the build stops at a load error |

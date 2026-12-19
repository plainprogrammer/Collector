# Feature 100: The Old-Name Check Reads `site/`

**Type:** bounded
**Status:** Approved (by the worker on 2026-12-18: the coordinator stopped without answering Gate A and said to decide; both recommendations taken, to be confirmed or changed by a PATCH at the pull request)
**Version:** 1.0.2
**Created:** 2026-12-18
**Branch:** `100-old-name-site`
**Issue:** [#515](https://github.com/plainprogrammer/wyrmshoard/issues/515)
**Frozen:** the current rules are in [`release-and-deploy.md`](../../architecture/release-and-deploy.md) (whole spec); see the [specs index](../README.md)

## Problem

The old-name check (`ruby script/old_name/check.rb`, spec 092) fails when a form of the application's old name, Collector,
appears in the code, the configuration or the agent's instructions. Its second pass reads the repository root's
`.github/`, `.githooks/`, `orca.yaml`, `.worktreeinclude`, `AGENTS.md` and `CLAUDE.md`, and nothing of `site/`. Since
spec 098 the site holds agent instructions of its own (`site/AGENTS.md`, and `site/CLAUDE.md`, a file that imports it) and
the pages a visitor reads, so the old name can return there with every check green. The check also runs only in `bin/ci
checks`, which `app.yml` starts for a path of `WyrmsHoard::PushScope::APP_TRIGGERS`, and no path of `site/` is one
(spec 098 AC-2.3), so a change to the site alone would not run it even if it read the site.

## Decisions

Both were put to the coordinator at Gate A, who stopped without answering; the worker took the recommendation written here, and the maintainer can change either with a PATCH.

1. **What of `site/` the check reads: every tracked file under `site/`, with no exclusion.** Options: (A) the two
   instruction files only; (B) the instruction files and the published sources (pages, layout, stylesheet,
   `_config.yml`); (C) everything tracked under `site/`. Chosen: C. Spec 092 decision 11 left prose documents out because
   the app's specs, ADRs and lessons legitimately name the old name as history; `site/` has no such file, its pages are
   what the project says publicly, and the rename is about that name. C is the simplest rule to state and to keep true (a
   folder, as `.github/` is). Cost, accepted: the site's `README.md`, `Gemfile.lock` and ignore file are read too, and the
   capitalised form also catches ordinary title-case prose a collecting site may use ("Collector Booster", "Collector's
   Edition") and a directory-like "collector/". The site pass has no exclusion list (as the root pass has none), so such
   a page fails until the maintainer decides how; an exclusion list for the site pass is a small later addition. Because
   today's failure message tells the author to add an exclusion in `check.rb`, which cannot help a root or site file,
   the message is corrected here (AC-1.7).
2. **Where the check runs for a site-only change: a step in `site.yml`.** Options: (a) add `site/**` to
   `APP_TRIGGERS` and both `paths` lists of `app.yml`, so the app's whole pipeline (image build, RSpec shards, a full
   `bin/ci` in the pre-push hook) runs for a page edit, and spec 098 AC-2.3 and its reason are undone; (b) a step in the
   site's own workflow, which already starts for exactly the paths of `site/`; (c) a step in `root.yml`, which has no path
   filter but is the thin root's dependency-free guard and would need Ruby set up for a script of the app; (d) running it
   from `site/bin/build`, which makes the site's build depend on a file of the app's side. Chosen: (b). `site.yml` has the
   Ruby set up from the root's `.ruby-version` already, the script needs only Ruby's standard library and `git`, and the
   check takes under a second. The step runs the script as `bin/ci checks` does, so it judges the app and the root too;
   that is redundant for a site-only change and harmless.
   Consequences, accepted and written into the documents (AC-3.1, AC-3.2, AC-3.6): the local pre-push hook runs nothing
   for a site-only push, so the failure shows on the pull request's `Site` workflow; `main` has no required status check,
   so a site pull request merged with a red `Site` check makes the next app pull request fail `bin/ci checks` (and the
   spec "finds nothing in the real repository root's files") on a file it did not touch, which is the failure spec 096
   decision 5 closed for root files; the red `Site` check is the only guard, and a later change to `site.yml` could drop
   the step with nothing noticing, since a guard spec cannot read a workflow that is not an app trigger. Alternatives
   not taken: a required `Site` check (spec 098 put it out of scope), or a `--site` argument so that `bin/ci` leaves
   `site/` to the site's workflow (an app pull request that adds a form there would then not be re-judged).

## Acceptance Criteria

### Story 1: the check reads `site/`

- [ ] **AC-1.1** Given a tracked file under `site/` (a page, the layout, the stylesheet or an instruction file) with a
  form of the old name on a line When `OldName.check_all` judges the repository Then it returns a finding whose path is
  that file with the `site/` prefix, the line, and the form's name.
- [ ] **AC-1.2** Given a path under `site/` that is itself a form of the old name (for example `site/collector-mark.svg`)
  When the check runs Then it returns a finding for the path.
- [ ] **AC-1.3** Given site files that hold only what spec 092 decision 10 keeps (a collector as a person, a collector
  number, `collector-export`) When the check runs Then it returns no finding for them.
- [ ] **AC-1.4** Given `OldName.check_all` with an `exclusions:` list that would excuse a form in the app When it
  judges a repository whose `site/` file holds the same form on the same line Then the site's finding stands: the
  exclusions apply to the app's pass only, and a stale exclusion is raised for that list only.
- [ ] **AC-1.5** Given `OldName.read?` with the second pass's lists When it is asked about `site/index.md`,
  `site/AGENTS.md`, `site/_layouts/default.html` and `site/assets/site.css` Then it answers true for each, and false for
  `mobile/x.rb`, `README.md` and `docs/roadmap.md`; asked about `site/index.md` with the app's lists it answers false.
- [ ] **AC-1.6** Given the repository as it is When the check runs Then it finds nothing under `site/`; and given the old
  name in a tracked file of `site/`, the script run as a command from `app/` prints that file's path, line and form and
  exits 1.
- [ ] **AC-1.7** Given a finding in the root's or the site's files When the script prints its failure summary Then the
  summary still says to use the new name, and says that where the old name must stay an exclusion can be added for an
  app file only, and that a root or site file has none (ask the maintainer); the summary of a finding in the app's files
  is unchanged.

### Story 2: the check runs for a change that touches only `site/`

- [ ] **AC-2.1** Given `.github/workflows/site.yml` When it is read Then a step named for the old-name check follows the
  build step, runs `ruby script/old_name/check.rb` with `working-directory: app`, and has `if: ${{ !cancelled() }}` so a
  failed build still shows the check's result; the workflow's filters, pinned actions, permissions and `timeout-minutes`
  are as spec 098 AC-2.1, AC-2.3 and AC-2.4 left them, and its header comment no longer says it builds the site "and
  nothing else". No guard spec holds this criterion; it is checked by reading, and the probe of AC-2.3 shows it works.
- [ ] **AC-2.2** Given `WyrmsHoard::PushScope::APP_TRIGGERS` and the two `paths` lists of `app.yml` When they are read
  Then they are unchanged, no path of them is under `site/`, and `spec/image_publishing_spec.rb` and
  `spec/lib/wyrms_hoard/push_scope_spec.rb` pass.
- [ ] **AC-2.3** Given a commit whose diff is `COLLECTOR_X` in a page under `site/` and nothing else When `bin/ci`
  runs on it (the pre-push hook's run) Then the old-name step fails and names the page and line, and the real-tree
  example of `spec/script/old_name/check_spec.rb` fails with it, with every other step passing; and given the `Site`
  workflow's run on this pull request's head, the step "Check that the old name stays out" ran after the build and
  passed on the clean tree. (A probe pull request on GitHub, whose `Site` step fails on the page, was the first form of
  this criterion; it could not be pushed, because the pre-push hook refuses exactly that commit, and the maintainer
  alone may bypass the hook. PATCH 1.0.2.)
- [ ] **AC-2.4** Given this spec's pull request When its checks finish Then the `Site` workflow is green on the head
  commit, and `bin/ci checks` is green with the check reading `site/`.

### Story 3: the documents say what the check reads, where it runs and what it costs

- [ ] **AC-3.1** Given `app/docs/architecture/release-and-deploy.md` When it is read Then:
  - its old-name paragraph (the one saying "`README.md`, `NOTICE` and the ignore files stay out: they are not
    instructions") lists `site/` (every tracked file, no exclusion) among what the second pass reads, says that rule is for
    the app and the root and that the site's `README.md` and ignore file are read as part of the folder, and cites spec 100;
  - its site-workflow paragraph (now "one job `build`, and it only builds") says the job also runs the old-name check, and
    its path-filter paragraph says a change of `site/` alone does not start `app.yml`;
  - its paragraph that says the root files the app's checks read run the app's CI carries the exception: `site/` is read
    by the check and by `bin/ci checks`, and is covered by `site.yml`, not by `app.yml`, so a site pull request merged on a
    red `Site` check fails the next app pull request;
  - its Sources and revision list name spec 100 and #515.
- [ ] **AC-3.2** Given `../docs/repository-layout.md` When it is read Then its tree comment for `site.yml`, its Site
  workflow bullet, its App workflow bullet's statement that the root files the app's specs and checks read are in the
  path filter, and its sentence on what the old-name check reads, are each true of this change.
- [ ] **AC-3.3** Given the header comment of `lib/wyrms_hoard/push_scope.rb`'s `APP_TRIGGERS` and the comments of
  `script/old_name/check.rb` (the file header, `ROOT_DIRECTORIES`, `check_all`) When they are read Then each says what the
  second pass reads now and that `site/` is covered by the site's workflow; no other line of `push_scope.rb` changes.
- [ ] **AC-3.4** Given `app/.claude/rules/testing.md` When it is read Then the old-name check's exception names the
  site's `AGENTS.md` and `CLAUDE.md` beside the root's and the app's.
- [ ] **AC-3.5** Given `app/docs/specs/README.md` When it is read Then it has a row for spec 100 whose Areas cell names
  Release and deploy and the repository layout, and whose supersedes cell says: spec 092 decision 11, spec 095 decision 11
  and spec 096 decision 8, in part (the old-name check reads `site/` too); spec 095 decision 7 and spec 096 decision 5, in
  part (a root-or-side file the check reads runs the app's CI: not `site/`); spec 098's area-doc rule that the site's job
  only builds. The rows of those specs are not edited (one row per worker; their supersession is recorded in this row).
- [ ] **AC-3.6** Given `site/AGENTS.md` When it is read Then it says that the old-name check reads every tracked file under
  `site/`, that CI runs it in the `Site` workflow, how to run it locally (`ruby script/old_name/check.rb` from `app/`, which
  a site change may run though it changes nothing outside `site/`), and that the application's old name, which spec 092 describes
  and the script lists, is not to be written in the site; it does not spell the forms, because the check would fail on
  the file that spells them. Its other content is unchanged.

## Contracts

- **`OldName::ROOT_DIRECTORIES`** gains `site/` (the second pass: files at the repository's root outside the app, judged
  with no exclusion, tracked files only, `git ls-files` from the repository's root). The constant keeps its name. `OldName.read?`,
  `Check`, the findings' format and the command's exit status are unchanged; the failure summary changes as AC-1.7 says.
- **A finding in `site/`** is reported as `site/<path>:<line>: <form>`, a path from the repository's root, as the root pass
  reports `.github/…`. `site/CLAUDE.md` is a plain file holding `@AGENTS.md`; a form in `site/AGENTS.md` is one finding.
- **Binary files** under `site/` are judged by their path only, as everywhere.
- **The workflow step:** `run: ruby script/old_name/check.rb` in `app`, with no `bundle exec`: the script requires only
  `open3` and `pathname` and shells out to `git`. The job's checkout needs no history.
- **Area doc changed:** `app/docs/architecture/release-and-deploy.md` (spec 092's rules on the check are distilled there;
  the spec is retired) and `docs/repository-layout.md`.
- **Evidence:** AC-2.3's probe is the issue's "done when" on GitHub; the examples of `spec/script/old_name/check_spec.rb`
  are its proof in the suite. Document criteria are verified by reading and recorded in `verification.md`.
- **This pull request's reach:** it changes `app/` (the script, its spec, documents and a rule), `site/AGENTS.md`, a root
  document and one workflow file. That is the layout document's exception for a change that needs both a root file and a
  side ("One side per pull request", the maintainer's ruling of 2026-12-17): the check is the app's, the site is its
  subject and the workflow is shared. `app.yml` and the pre-push hook's full `bin/ci` run for it. The `site.yml` edit is
  a prompt the maintainer answers, so its exact diff goes to the coordinator first.

## Out of Scope

- Changing what the check reads in the app or the root, or its forms (spec 092 decisions 9 and 10).
- Adding `site/` or any other path to `APP_TRIGGERS` or `app.yml`'s filters.
- An exclusion list for the site pass (built when a page needs one).
- A local hook that runs the check for a site-only push, a required `Site` check, and a guard that holds the workflow step.
- Reading `mobile/`, which does not exist yet; a side added later extends the list in its own change.
- Any change to the site's pages, `site/bin/build`, `site/README.md` or `_config.yml`.
- A Dependabot, licence or branch-protection change.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.2 | 2026-12-19 | PATCH, found when the probe was pushed: AC-2.3's probe pull request cannot be pushed through the pre-push hook, which fails on the very commit that proves the check (that failure is itself the proof, recorded in `verification.md`); the criterion asks for the local run and the `Site` step's green run, and the GitHub-side failing probe is left to the maintainer, who may bypass the hook |
| 1.0.1 | 2026-12-18 | PATCH, found while writing `site/AGENTS.md`: AC-3.6 asked the file to spell the old name's forms, but the check now reads that file and would fail on them; it names the old name and where the forms are listed, and spells none |
| 1.0.0 | 2026-12-18 | Approved by the worker after the Opus review's two blocking and four major findings were fixed |

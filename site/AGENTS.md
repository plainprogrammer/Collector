# The Wyrm's Hoard site: instructions for agents

You are working on the site for wyrmshoard.com. Today it is a placeholder: three short pages that say what Wyrm's Hoard
is, where to start self-hosting it, and what licence the app is under, and that the real site is coming soon. It is
built with Jekyll. The root `AGENTS.md` loads with this file; its rules apply here and are not repeated.

## What lives here

| Path | What it is |
|---|---|
| `index.md`, `self-hosting.md`, `licence.md` | The three pages, published as `/`, `/self-hosting/` and `/licence/`. |
| `_layouts/default.html` | The one layout: the head, the header with its links, the page's content. Every page uses it. |
| `assets/site.css` | The one stylesheet. Plain CSS. |
| `_config.yml` | Jekyll's settings, with the list of files that are never published. |
| `bin/build` | The build check. |
| `Gemfile`, `Gemfile.lock` | Jekyll, and `bigdecimal`, which Jekyll's Liquid needs to load (the `Gemfile` says why). |

## Rules

- **Jekyll with no theme and no plugins, and one plain stylesheet.** No Sass, no JavaScript build, no Node. Adding a gem
  or a build step needs the maintainer's ruling.
- **Nothing loads from another host.** No script, font, image or stylesheet from an outside address. A link a visitor
  follows to another site is fine.
- **Write internal links with `relative_url`**, as the layout does (`{{ '/licence/' | relative_url }}`), so the site
  still works if a host serves it under a sub-path.
- **A file that is not a page or an asset goes in `exclude`.** Jekyll publishes every file it is not told to leave out.
  When you add one (a document, a script, a folder of notes), add it to `exclude` in `_config.yml` in the same change.
- **Every page sets `layout` and `title`.** The templates are strict: an undefined variable, an unknown filter, a
  syntax error or a missing layout fails the build check. Strict means a template can't read a front matter key that
  some page doesn't set, not even as `{% if page.description %}` or with `| default:`. A key the layout reads is set
  on every page, or the layout doesn't read it.
- Hosting and deployment are not decided. Don't add a deploy step, a `CNAME` or a host's settings.
- Change files in `site/` only. If the site needs something from the app or the root, open an issue.

## Building

Run `bin/build` from `site/` (once: `bundle install`). It builds the site into `_site/` and fails when Jekyll fails,
or logs a warning or an error. `.github/workflows/site.yml` runs the same command for a change under `site/`. To look
at the pages while you work, run `bundle exec jekyll serve`. `_site/` and `.jekyll-cache/` are ignored; never commit
them.

## The old name stays out

The app's old name is not written anywhere in `site/`: a check reads every tracked file under `site/` (these instruction
files too) and fails on any form of it (spec 092 describes the name and its forms; `app/script/old_name/check.rb` lists
them and is the one place that spells them). This file doesn't spell them either, or the check would fail on it. CI runs
the check in the `Site` workflow, after the build. To run it before you push, run `ruby script/old_name/check.rb` from
`app/`; it only reads files, so it is fine to run from a session in `site/`. A finding in `site/` has no exclusion:
if a page truly needs the old name, open an issue and ask the maintainer.

The Ruby version is the repository root's `.ruby-version`; the site has none of its own.

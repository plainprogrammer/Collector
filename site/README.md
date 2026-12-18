# The Wyrm's Hoard site

The site for wyrmshoard.com. Today it is a placeholder: three short pages that say what Wyrm's Hoard is, where to start
self-hosting it and what licence the app is under, while the real site waits for its design. It is built with
[Jekyll](https://jekyllrb.com), with no theme, no plugins and one plain stylesheet.

## Build it

You need the Ruby named in the repository root's `.ruby-version`.

```sh
cd site
bundle install   # once
bin/build
```

`bin/build` writes the site to `_site/`. It fails when Jekyll fails, and also when Jekyll only warns, for example about
a page whose layout doesn't exist. GitHub runs the same command for every change under `site/`
(`.github/workflows/site.yml`).

To look at the pages while you work, run `bundle exec jekyll serve` and open the address it prints.

## Where things are

- `index.md`, `self-hosting.md`, `licence.md`: the pages, written in Markdown, which Jekyll turns into HTML.
- `_layouts/default.html`: the one layout every page uses.
- `assets/site.css`: the one stylesheet.
- `_config.yml`: Jekyll's settings. A new file that is not a page or an asset must be added to its `exclude` list, or
  Jekyll publishes it.

Where the site is hosted is not decided yet, so nothing here deploys it.

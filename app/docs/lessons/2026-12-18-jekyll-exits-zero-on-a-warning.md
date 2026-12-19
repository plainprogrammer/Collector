---
date: 2026-12-18
spec: "098"
tags: [site, jekyll, ci, build]
---

# Lesson: Jekyll exits 0 after a warning, so a build check must count warnings itself

## Context

Spec 098's draft said the site's workflow proves the build with `jekyll build --strict_front_matter`. A read-only review before approval questioned what that flag catches.

## What happened

`--strict_front_matter` fails only on invalid front matter. A page that names a layout that doesn't exist logs "Build Warning: Layout … does not exist" and the build exits 0, with a page that has no layout and no stylesheet. Liquid errors fail the build only with `liquid.error_mode: strict`, `strict_filters` and `strict_variables` set. Jekyll's log lines carry no level in their text (only a colour), and its warnings share stderr with Ruby's and gems' notices, so a shell filter can't pick them out. `site/bin/build` loads the `jekyll` program in-process and counts calls to `Jekyll::LogAdapter#warn` and `#error`, then fails at exit if any were made. A throwaway probe script with one broken page per case showed each case red for its own reason.

## What to do next time

When CI "proves the build" of a static site, list the broken inputs that must fail and run each one before trusting the command's exit status. Count warnings at the tool's logger, not in its output. Note that `strict_variables` also forbids `{% if page.x %}` and `| default:` on a key a page doesn't set; say so in the side's instructions.

## Signals to watch for

A check whose only assertion is an exit status; a build tool that separates "warning" from "error"; a flag with "strict" in its name that nobody has seen fail.

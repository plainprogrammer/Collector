---
date: 2026-12-18
spec: "098"
tags: [site, jekyll, ruby, dependencies]
---

# Lesson: Jekyll 4.4 on Ruby 4.0 needs `bigdecimal` named in the Gemfile

## Context

Building the skeleton site in `site/` (spec 098) with a `Gemfile` that named only Jekyll, on Ruby 4.0.10, with a freshly resolved lockfile.

## What happened

`bundle exec jekyll build` stopped at `cannot load such file -- bigdecimal`. Liquid 4.0.4, the newest Liquid that Jekyll 4.4.1 accepts, requires `bigdecimal` without declaring it, and Ruby has not shipped it as a default gem since 3.4. The model site (Truce Bearer's) builds on the same Ruby only because its older lockfile has `google-protobuf` 4.36, which depends on `bigdecimal`; 4.37 dropped that dependency, so a fresh resolution loses it. The spec said "Jekyll is the only gem the Gemfile names" and needed a PATCH (1.0.1).

## What to do next time

Before a spec promises a dependency list, resolve and run the thing once on the project's Ruby. For a Jekyll 4 site on Ruby 3.4 or later, name `bigdecimal` in the `Gemfile` with a comment that says why and when to drop it. Expect Truce Bearer's site to fail the same way on its next `google-protobuf` update.

## Signals to watch for

A "warning: X used to be loaded from the standard library" line followed by a `LoadError`; a model project whose lockfile is older than yours; a gem arriving only as another gem's dependency.

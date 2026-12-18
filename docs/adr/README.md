# Architecture Decision Records: the repository

This folder holds the **repository-level** decisions: how the repository is laid out, the root files, shared CI and how the sides relate (`docs/repository-layout.md`, "Documents"). A decision about one side belongs in that side's own folder: the app's are in `app/docs/adr/`, with [their own index](../../app/docs/adr/README.md), which also says how an ADR is written (its sections and statuses).

**One counter serves both folders**: a number is used once, whichever folder holds the ADR, so check both folders, `origin/main` and open branches before numbering. The next free number is 0035.

The test for the folder: would the decision still be true if the app were replaced by another side? If yes, it is a repository decision and goes here.

## Index

All are Accepted unless the line says otherwise.

### Repository

- [0034](0034-the-repository-is-a-monorepo-in-place.md): The repository becomes a monorepo in place: `app/`, `site/` and later `mobile/` under a thin root, with the private ops repository cloned into an ignored `deploy/`, never a submodule (Proposed)

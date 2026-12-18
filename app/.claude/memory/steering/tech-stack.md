---
scope: tech-stack
loaded-by: sdd-brainstorm, sdd-specify, sdd-plan, sdd-execute, sdd-review
---

# Tech Stack

## Languages
Ruby 4.0.10, pinned via `../.ruby-version`. Minimal JavaScript via Stimulus.

## Frameworks
- Ruby on Rails 8.1.4
- Hotwire: Turbo (Drive/Frames/Streams, morphing) + Stimulus
- Asset pipeline: Propshaft + importmap (no Node toolchain)
- Solid Queue (jobs), Solid Cache (cache), Solid Cable (Action Cable) — chosen to keep moving parts to a minimum

## Data
- SQLite for all environments, including production; separate DB files for primary, prices, queue, cache, cable under `storage/` (the test environment has primary and prices; spec 081)
- External catalog data: Scryfall (bulk data, cached locally) for Magic: The Gathering

## Infrastructure
Self-hostable; both paths run the published image `ghcr.io/plainprogrammer/wyrmshoard` (built by CI from the Rails-generated `Dockerfile` for amd64 and arm64, Thruster in front of Puma, non-root uid 1000, `db:prepare` on boot) and run Solid Queue inside Puma (`SOLID_QUEUE_IN_PUMA=true`):
- **Docker Compose** (`compose.yaml`, service `web`): `image:` defaults to the published `ghcr.io/plainprogrammer/wyrmshoard:latest` (`WYRMS_HOARD_IMAGE` overrides; no `build:`); requires `SECRET_KEY_BASE`; optional `WYRMS_HOARD_PORT` (host port, default 3000 → container 8080); named volume `wyrms_hoard_storage` at `/rails/storage` holds all five production SQLite DBs; healthcheck on `/up`; no TLS (reverse proxy in front). Works with `docker compose` and `podman compose`.
- **Kamal 2.12.0** (`config/deploy.yml`, registry `ghcr.io`, placeholder server; deploy a release with `bin/kamal deploy --skip-push --version X.Y.Z`): secrets via `.kamal/secrets` (`RAILS_MASTER_KEY` from `config/master.key`, `KAMAL_REGISTRY_PASSWORD` from env); same `wyrms_hoard_storage:/rails/storage` volume.
- Local containers: Docker (the dev machine has no Podman); files stay Podman-compatible, as the README promises self-hosters.
- CI: GitHub Actions runs `bin/ci`, then builds, smoke-tests and (on `main` and `vX.Y.Z` tags) publishes the image; Dependabot for bundler and github-actions. Releases: `docs/releasing.md`.

## Package Manager
Bundler (`Gemfile` / `Gemfile.lock` checked in); importmap for JS pins.

## Tooling
RSpec, FactoryBot, WebMock/VCR, RuboCop (`rubocop-rails-omakase` + `rubocop-rspec`), Brakeman, bundler-audit, `bin/ci` as the local CI entrypoint.

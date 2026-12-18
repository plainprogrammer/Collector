# Wyrm's Hoard

Wyrm's Hoard is a self-hostable, multi-tenant web app for tracking collectibles, starting with
Magic: The Gathering. Each person signs in to their own account and keeps their own collection.
Cards come from a catalog fed from Scryfall's bulk data (see [Card catalog](#card-catalog)): you
find a card by searching the catalog, or by reading it with the [card scanner](#card-scanner) on
a phone, and add it to your collection. An admin manages users and sign-up (see
[Accounts](#accounts)), starts and watches the catalog's refreshes, and sees, retries and
discards background jobs. Wyrm's Hoard is pre-1.0; the [roadmap](../docs/roadmap.md) says what is
built next.

Built with Rails 8.1, SQLite, and Hotwire (Turbo + Stimulus via importmap and Propshaft; no
Node.js). Background jobs, caching, and Action Cable use Solid Queue, Solid Cache, and Solid
Cable, all backed by SQLite.

## Requirements

- Ruby 4.0.10 (see `.ruby-version`, at the repository root)
- SQLite is provided by the `sqlite3` gem; no separate database server is needed
- Firefox, for the system specs (run headless)
- libvips, for Active Storage image variants (ADR 0013): `sudo dnf install vips` on Fedora,
  `sudo apt install libvips` on Debian or Ubuntu. `bin/setup` says so when it's missing
- ImageMagick, for the card scanner's art index build (ADR 0012): `sudo dnf install ImageMagick`
  on Fedora, `sudo apt install imagemagick` on Debian or Ubuntu

## Development

The Rails app is in `app/` of the repository (the layout is in [docs/repository-layout.md](../docs/repository-layout.md)); run every command in this README from there, after `cd app`.

```sh
bin/setup   # install gems, prepare the database, then start the server
bin/dev     # start the server on http://localhost:3000 (another port in a worktree)
```

`bin/setup --skip-server` prepares everything without starting the server. `bin/setup` is
idempotent; run it again after pulling changes.

Development mirrors production: the app uses separate SQLite databases in `storage/`
(`development`, `development_cache`, `development_queue`, `development_cable`), and Solid Queue
runs inside Puma. `bin/dev` (or `bin/rails server`) therefore already processes background
jobs. Do not also run `bin/jobs`, as that starts a second supervisor on the same queue database.

### Worktrees

`bin/setup` also prepares git worktrees, so several branches can run side by side. Run it
once in your clone: it points `core.hooksPath` at the versioned `.githooks/` directory (at the repository root), and
from then on every new worktree runs `bin/setup --skip-server` from `app/` automatically. This covers
plain `git worktree add`, `claude --worktree`, and Orca worktrees (local or remote); Orca
also runs the same command through `orca.yaml`, which is also at the repository root. The hook ignores ordinary branch switches,
file checkouts, and the main checkout (including `git clone`), and concurrent runs in one
worktree are serialized (`tmp/setup.lock`), so running it twice is safe.

Enabling this replaces the clone's default `.git/hooks/` directory: setup lists any active
hooks there that stop running. `core.hooksPath=.githooks` also turns on the `deploy/` guard: a
pre-commit and a pre-push hook that refuse a tracked path under `deploy/`, a `.gitmodules` or
a gitlink. An existing custom `core.hooksPath` is left alone, and automatic setup and the
guard stay off (setup's note says so); run `bin/setup` in each new worktree yourself. With the
guard off, the root CI job is the guard that fires.

- **Copied from the main checkout:** the files listed in `.worktreeinclude`, which is at the repository root
  (`app/config/master.key` and `app/tmp/local_secret.txt`), only when missing in the worktree and
  with mode 0600. Existing files are never overwritten. If Orca's `ORCA_ROOT_PATH` disagrees
  with git about where the main checkout is, setup prints a notice and uses git's answer.
- **Regenerated per worktree:** the development databases (primary, queue, cache, cable),
  the test database, caches, logs, and pids. Nothing is shared between worktrees.
- **Ports:** the main checkout serves on 3000; each worktree gets a stable port in
  3001–3999, derived from its path and printed by `bin/setup`. Set `PORT` to override it,
  for example if two worktrees happen to get the same port.
- **Credentials:** a remote Orca runtime has no copy of your local `config/master.key`, so
  setup warns and continues; development and the specs work without it. Copy the key there,
  or set `RAILS_MASTER_KEY`, if you need credentials. A missing key only warns, but a wrong
  key makes the app fail to boot.
- **Failures:** if automatic setup fails, the worktree is still created; run `bin/setup` in
  it to finish.

### Moving an existing checkout

The Rails app moved from the repository's root into `app/` in one commit of renames, so `git log --follow` and `git blame` still reach back before it. A checkout that exists already keeps its ignored files (the secret key, the development databases, the OCR engine) at the old places, which Git doesn't move. Follow these steps in order, from the main checkout's root; a fresh clone needs only `cd app && bin/setup`.

1. Finish or remove every linked worktree. A worktree on a branch from before the move keeps working with the old layout, and one made after the merge starts clean.
2. `git pull` (or merge `main`). Git removes the tracked files and moves them into `app/`; ignored files stay behind at the root.
3. After the pull, `app/storage/`, `app/log/` and `app/tmp/` exist (they hold tracked `.keep` files), so move the contents of the folders, not the folders: `config/master.key` to `app/config/`, `tmp/local_secret.txt` (and any other file in `tmp/` worth keeping; the rest is cache) to `app/tmp/`, the files of `storage/` (the development databases) to `app/storage/`, `vendor/ocr/` to `app/vendor/` (or run `bin/fetch-ocr-engine` in `app/`), `log/*` to `app/log/`, `.claude/settings.local.json` to `app/.claude/`, and any `.env*` file to `app/`. Then remove whatever `git status --ignored` still lists at the root (`config/`, `vendor/`, `tmp/`, `log/`, `storage/`, `.claude/`, `doc/`, `.yardoc/`, `.bundle/`, `coverage/`, `public/`, `.superpowers/`, and files like `spec/examples.txt`, which the repository's ignore rules don't name). The root's transitional `.gitignore` hides the leftovers until then, and doesn't hide a mistake after.
4. `cd app && bin/setup --skip-server` (it re-copies nothing for the main checkout).
5. `git config blame.ignoreRevsFile .git-blame-ignore-revs`, so `git blame` looks through the move commit (GitHub reads the file by name).
6. Point Orca and your editor at `app/` (#485).

A linked worktree made after the merge gets its files from the main checkout's `app/`, as `.worktreeinclude` lists them, so the main checkout has to be moved first.

### Card scanner on a phone

`bin/setup` also runs `bin/fetch-ocr-engine`, which downloads the card scanner's OCR engine (about 15 MB) from
`registry.npmjs.org`, checks every file against a pinned SHA-256 and keeps it in `vendor/ocr/` (ignored by git).

The scanner is at `/scanner` ("Scan" in the navigation). Browsers only allow a live camera on HTTPS (or on
`localhost`), so to use it from a phone on your network, serve the dev server over HTTPS with a self-signed
certificate that the phone trusts:

```sh
bin/dev-certificate          # creates or reuses the certificate; prints the next command for your worktree's port
bin/dev -b "ssl://0.0.0.0:3000?key=$HOME/.local/share/wyrms-hoard-dev-https/dev.key&cert=$HOME/.local/share/wyrms-hoard-dev-https/dev.crt"
bin/dev-certificate --serve  # in another terminal: serves only the certificate on port 3579 until you press Ctrl-C
```

Then, once per certificate, on the iPhone:

1. In Safari, open the download URL that `bin/dev-certificate --serve` prints (`http://<your address>:3579/`) and allow the profile.
2. Settings → General → VPN & Device Management: install the profile.
3. Settings → General → About → Certificate Trust Settings: turn on full trust for the certificate.
4. Open `https://<your address>:<port>/scanner` in any browser.

- The key and certificate stay outside the repository, in `~/.local/share/wyrms-hoard-dev-https/`
  (`WYRMS_HOARD_DEV_CERT_DIR` overrides it). Only the certificate is ever served; the key never leaves your machine.
- The certificate names your machine's local network addresses (or the ones you pass as arguments). Run
  `bin/dev-certificate` again after the address changes; it makes a new certificate, which the phone must trust again.
- Puma ends TLS itself, so Rails sees real HTTPS and needs no other setting.
- An HTTPS tunnel of your choice also works: set `RAILS_DEVELOPMENT_HOSTS` to the tunnel's host names
  (comma-separated) and `WYRMS_HOARD_HTTPS=true` (the tunnel ended TLS), then run `bin/dev`.
- Over plain HTTP from another device, the page offers a photo instead.

**Measurement mode** (development only) records live captures of known cards for the scanner's findings, at
`/scanner/measurement`. It reads the manifest at `WYRMS_HOARD_SCANNER_MANIFEST` (default
`~/card-scanner-corpus/manifest.csv`, columns `file,set,number,foil[,era]`) and stores each capture's text and
strip images under `WYRMS_HOARD_SCANNER_RUN_DIR` (default `~/card-scanner-corpus/runs/live`), outside the
repository. `bin/rails scanner:findings` scores a run; `bundle exec ruby script/scanner/replay.rb <label>`
re-reads its strips on the desktop (`SCANNER_URL=https://127.0.0.1:<port>` points it at an HTTPS server).
`SCANNER_EMAIL=… SCANNER_PASSWORD=… bundle exec ruby script/scanner/photo_run.rb` replays the photos beside the
manifest through the scanner's photo picker, storing each as a capture. For a sitting scanned and added in
measurement mode, `SCANNER_EMAIL=… GROUND_TRUTH=… bin/rails scanner:sitting_findings` scores what each card ended as
(run it before pressing Done).
`WYRMS_HOARD_REQUEST_LOG=1` logs each response's size to `log/requests.jsonl`.

## Testing and CI

```sh
bin/ci                                          # everything CI checks, with the suite in parallel workers
bin/ci fast                                     # every spec but the system specs, for development loops
bin/rspec spec/requests/health_check_spec.rb:5  # a single file or example
```

The suite uses RSpec, FactoryBot, and Capybara. System specs run in headless Firefox; on the
first run Selenium Manager downloads geckodriver, which needs network access. WebMock and VCR
block all real HTTP from specs (cassettes live in `spec/cassettes`).

`bin/ci` is the single CI definition (`config/ci.rb`). It runs every step and exits non-zero,
naming the steps that failed:

1. Setup (`bin/setup --skip-server --ci`)
2. Upgrade: released migrations are unchanged
3. Style: `bin/rubocop` (rubocop-rails-omakase + rubocop-rspec)
4. Docs: `bin/yard doc`, and a comment on new and changed public code
5. Security: `bin/brakeman`, `bin/bundler-audit` and `bin/importmap audit`
6. Licences: `bin/rails licences:check`
7. Names: the project's old name stays out
8. Tests: the worker databases, then RSpec in parallel workers

The workers number half your processors, from 1 to 4; `PARALLEL_TEST_PROCESSORS` (1 to 16) sets another number. A
failed worker prints a command that replays it. `bin/ci checks` runs everything but the tests, `bin/ci rspec` only
the tests, and `bin/ci rspec serial` the tests in one process. Don't run `bin/rspec` beside a `bin/ci` in the same
checkout: they share a database. The rules are in `docs/architecture/release-and-deploy.md`.

GitHub Actions (`.github/workflows/app.yml`, at the repository root, which runs for changes to the app and for release tags) runs the same `bin/ci` groups first, the tests split over four jobs; it then
builds the container image for amd64 and arm64 and, on `main` and release tags, publishes it (see
[Self-hosting](#self-hosting) and `docs/releasing.md`). Dependabot keeps gems and GitHub Actions up to date.

## Self-hosting

Two deployment paths are supported: Docker Compose for a single machine, and Kamal for
deploying to your own servers. Both run the published image `ghcr.io/plainprogrammer/wyrmshoard`
(built from the `Dockerfile` in `app/` for amd64 and arm64) and keep all data in SQLite
on a persistent volume. `latest` is the newest release; `edge` follows `main`. Releases and their
tags are described in `docs/releasing.md`.

Every page's footer shows the running version and the commit it was built from, for example
"Wyrm's Hoard 0.3.0 (a9f6de7)". Quote it when you report a problem, and check it after an upgrade to see that
the new release is the one running.

> **Before you expose Wyrm's Hoard:** the first person to reach a new or freshly upgraded instance becomes its admin. Either sign up straight away while the instance is only reachable on your private network, or create the admin from the command line first (see [Accounts](#accounts)).

### Docker Compose

`compose.yaml` works with both `docker compose` and `podman compose`, and needs no checkout: download
the file and start it.

| Variable                    | Required | Default               | Purpose                                                                                                                               |
| --------------------------- | -------- | --------------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| `SECRET_KEY_BASE`           | yes      | none                  | Secret used to sign and encrypt sessions and cookies                                                                                  |
| `WYRMS_HOARD_PORT`            | no       | `3000`                | Host port the app is published on                                                                                                     |
| `WYRMS_HOARD_IMAGE`           | no       | `ghcr.io/plainprogrammer/wyrmshoard:latest` | Image to run; set it to a tag such as `ghcr.io/plainprogrammer/wyrmshoard:0.4` to pin a release, or to a locally built image |
| `WYRMS_HOARD_MTG_LANGUAGES`   | no       | English only          | Extra card languages, e.g. `ja,de` (see [Card catalog](#card-catalog))                                                                |
| `WYRMS_HOARD_MTG_ART_MATCHING` | no       | off                   | `true` turns on art matching for the card scanner (see [Card catalog](#card-catalog))                                                 |
| `WYRMS_HOARD_PUBLIC_CATALOG`  | no       | off                   | `true` lets people who aren't signed in search the catalog and open card pages (see [Open catalog](#open-catalog))                   |
| `WYRMS_HOARD_CURRENCY`        | no       | `USD`                 | The currency a new account starts with for the price you paid: USD, CAD, AUD, NZD, EUR, GBP, CHF, SEK, NOK, DKK, PLN, CZK, JPY, CNY, KRW, SGD, HKD, BRL, MXN or ZAR |
| `WYRMS_HOARD_HTTPS`           | no       | `false`               | Set to `true` when Wyrm's Hoard is served over HTTPS (secure cookies, redirect to HTTPS)                                                 |
| `WYRMS_HOARD_TRUSTED_PROXIES` | no       | Rails' private ranges | Extra reverse proxies (IPs or CIDRs, comma-separated) whose `X-Forwarded-For` is trusted                                              |

Each collector chooses their own currency from More → Currency (or Currency in the account menu); `WYRMS_HOARD_CURRENCY` is only where a new account starts, and changing it later changes no existing account. Changing a currency converts nothing: prices keep their amounts and are shown with the new symbol. An unsupported code stops the app at boot, naming the setting.

Compose refuses to start without `SECRET_KEY_BASE`. Generate one with:

```sh
openssl rand -hex 64
# or, without openssl:
ruby -rsecurerandom -e 'puts SecureRandom.hex(64)'
```

Set the variables in your shell or in a `.env` file next to `compose.yaml`, then start it:

```sh
docker compose up -d     # or: podman compose up -d
```

The app is then available at `http://localhost:3000` (or your `WYRMS_HOARD_PORT`).

- **Data:** all five production SQLite databases live in the named volume
  `wyrms_hoard_storage`, mounted at `/rails/storage`. Back it up with Wyrm's Hoard's own command, not by copying
  the files of a running instance: see [Backup and restore](#backup-and-restore).
- **Jobs:** Solid Queue runs inside the web process; no separate worker is needed.
- **Health:** the container has a healthcheck on `/up`, and runs as a non-root user (uid 1000).
- **Upgrades:** `docker compose pull && docker compose up -d`. Database migrations run automatically
  when the container starts.
- **Stopping:** `docker compose stop` ends the app within a second or two. A stop in the first second or
  two after the app is ready (when `/up` first answers; longer on a slow machine) can hang until the engine's
  grace period ends (10 seconds for Compose unless you set `stop_grace_period`) and the container is then
  killed, with exit status 137: Solid Queue's integration with the web server loses a stop that arrives before
  its background processes have started. No committed write is lost, because SQLite recovers its write-ahead
  log on the next start; a job that was running at that moment can be retried at `/admin/jobs`. A stop a few
  seconds after the app is ready is graceful.
- **Building from source:** build the image from `app/` of a checkout (the build context is `app/`), passing the build facts the footer shows, then start
  Compose with `WYRMS_HOARD_IMAGE=wyrms-hoard:local`:

  ```sh
  docker build -t wyrms-hoard:local \
    --build-arg WYRMS_HOARD_VERSION=0.4.0-local \
    --build-arg WYRMS_HOARD_REVISION="$(git rev-parse HEAD)" \
    --build-arg WYRMS_HOARD_SOURCE_URL="https://github.com/you/wyrmshoard/tree/$(git rev-parse HEAD)" .
  ```

  `WYRMS_HOARD_VERSION` is the version you choose to call the build. `WYRMS_HOARD_REVISION` is the full 40-character
  SHA of the commit you build from. `WYRMS_HOARD_SOURCE_URL` is the `https` address where that commit's source can
  be read; a fork passes its own repository's address, not `plainprogrammer`'s, so the footer's "source code"
  link offers the code that runs. An image built without them still runs, but its footer reads "unknown
  version" and `bin/image-smoke` fails it.
- **Third-party licences:** the footer's licence line ends "Read the third-party licences.", a link to `/licences`,
  which anyone who can reach the instance can open, signed in or not. It lists the gems, the OCR engine, the
  JavaScript, the fonts and the icons in the image with each one's licence text. The gems are read from the
  running image and the rest from `config/third_party_licences.yml`, so the list follows what the image holds.
- **HTTPS:** the Compose setup serves plain HTTP. Signing in over plain HTTP sends your password unencrypted, which is only acceptable on a trusted private network. Put an HTTPS reverse proxy (for example Caddy, nginx, or Traefik) in front of it and set `WYRMS_HOARD_HTTPS=true`.
- **Upload limit:** the app refuses a request body over 40 MB (Puma and Thruster), which is more than the largest export file it imports (32 MB). A reverse proxy in front may set a lower limit of its own; keep it at 40 MB or more.

### Kamal

Kamal (`bin/kamal`) deploys the same image to servers you control over SSH.

1. Edit `config/deploy.yml`: replace the placeholder server (`192.168.0.1`) with your own. The
   registry is already `ghcr.io` with the published image.
2. Secrets come from `.kamal/secrets`, which reads `RAILS_MASTER_KEY` from `config/master.key`
   and the registry password from the `KAMAL_REGISTRY_PASSWORD` environment variable. Kamal
   needs registry credentials even to pull a public image: use a GitHub token with `read:packages`.
3. Check the configuration with `bin/kamal config`.
4. Run `bin/kamal setup --skip-push --version X.Y.Z` for the first deployment, and
   `bin/kamal deploy --skip-push --version X.Y.Z` after that, naming the release to deploy. Kamal
   pulls that tag; nothing is built or pushed.

`config/deploy.yml`'s `proxy:` sets `buffering: max_request_body: 40_000_000`, so kamal-proxy refuses request bodies over 40 MB, as the app does, instead of buffering up to 1 GB to disk.

To deploy an image you build yourself, change `image` and `registry` in `config/deploy.yml` to
a registry you own, then run `bin/kamal deploy`. Never run a plain `bin/kamal deploy` with the
registry set to `ghcr.io/plainprogrammer/wyrmshoard`: it would push a single-architecture `latest`
over the published image. Kamal builds that image through `builder:`, so give it the same build facts as
"Building from source" does (`config/deploy.yml` is read through ERB; the stock file has a commented `args:`
there), with your own repository's address:

```yaml
args:
  WYRMS_HOARD_VERSION: 0.4.0-yourname
  WYRMS_HOARD_REVISION: "<%= %x(git rev-parse HEAD).strip %>"
  WYRMS_HOARD_SOURCE_URL: "https://github.com/you/wyrmshoard/tree/<%= %x(git rev-parse HEAD).strip %>"
```

`config/deploy.yml` sets no `builder: context`, because it builds nothing here (a deploy names a published version and uses `--skip-push`); if you build your own image through Kamal, set `builder: context` for the app's folder, `app/`, yourself.

Data is stored in the `wyrms_hoard_storage` volume (mounted at `/rails/storage`), and Solid
Queue runs inside Puma (`SOLID_QUEUE_IN_PUMA`). How to back it up and restore it is in [Backup and restore](#backup-and-restore).

### Card scanner

The card scanner ("Scan" in the navigation, at `/scanner`) reads a card with the camera of the phone it runs on, or
from a photo, which it finds and straightens first. You confirm the printing and finish and add the card to your
collection with one tap; the sitting's adds are listed with Undo until you press Done. Photos never leave the phone:
only the text read from the card (and, with art matching on, the ids and distances of the closest artworks) and your add, Undo and printing choices are sent to your instance.
The image build downloads the scanner's OCR engine from `registry.npmjs.org` and checks each file against a pinned
SHA-256; your instance serves it from `/ocr/v7.0.0/`, so phones fetch it from you, not from a third party.
The published image already contains it.

Browsers only allow a live camera on HTTPS; that is the only part that needs it. Without HTTPS,
only the photo picker works, and adding cards from photos works the same way.

- **Docker Compose:** put an HTTPS reverse proxy in front of the app (see **HTTPS** under Docker Compose) and set
  `WYRMS_HOARD_HTTPS=true`.
- **Kamal:** enable the proxy's certificate in `config/deploy.yml` (uncomment `ssl: true` under `proxy:` and set
  your `host:`), and uncomment `WYRMS_HOARD_HTTPS: true` under `env: clear:`.

### Open catalog

By default the catalog needs sign-in, like the rest of the app. Set `WYRMS_HOARD_PUBLIC_CATALOG` to `true` (or `1`,
`yes`, `on`) and people who aren't signed in can search the catalog, open a card's page and see all of a card's
printings ("Show all N printings").
Everything else still needs sign-in: collections, the card scanner, admin pages, and every add or change. A visitor's
catalog pages show no owned counts, no "Not owned" markers and no add buttons, and nothing from anyone's collection.
The header offers "Sign in", which brings them back to the page they were on.

It's off by default, and a hosted instance turns it on: for a paid hosted service, Scryfall's terms ask that the card
data it shows be publicly accessible, with search open to people who aren't signed in (research 016, ruling 27 in
`../docs/roadmap.md`).

- **Docker Compose:** set `WYRMS_HOARD_PUBLIC_CATALOG=true` in the environment you start Compose with.
- **Kamal:** uncomment `WYRMS_HOARD_PUBLIC_CATALOG: true` under `env: clear:` in `config/deploy.yml`.

The setting is read at boot, so restart the app after changing it. Every search runs a name match against the whole
catalog, limited only by the query's length (100 characters), so when you open the catalog, rate-limit requests at
your reverse proxy.

### Accounts

Each person has their own account and collection. The first account is the admin: whoever signs up first, or whoever you create with the user command. The admin opens or closes sign-up and manages users under **Users and sign-up** in the avatar menu (or **More** on a phone).

The user command sets a user's password, or creates an admin if no user has that email. It takes the password from `WYRMS_HOARD_PASSWORD`, or asks for it when run in a terminal, or generates one and prints it once. Setting a password signs that user out everywhere.

```sh
bin/rails "wyrms_hoard:user[you@example.com]"                                                    # locally
docker compose exec -e WYRMS_HOARD_PASSWORD='…' web bin/rails "wyrms_hoard:user[you@example.com]"  # Docker Compose
bin/kamal app exec -i "bin/rails 'wyrms_hoard:user[you@example.com]'"                           # Kamal
```

### Upgrading to accounts

**Read this before you upgrade.** An instance upgraded from a version without accounts has no users, and the first person to reach it becomes its admin. If others can reach your instance, stop exposing it (for example, take it off your reverse proxy) before you upgrade, or run the user command straight after the upgrade to create your admin. Then sign in, and only then expose it again.

1. Pull the new image (`docker compose pull`, or pick the release for Kamal).
2. Run `docker compose up -d` (or `bin/kamal deploy --skip-push --version X.Y.Z`). Migrations run when the container starts.
3. Create or claim the admin account as described above.

## Card catalog

Card data comes from [Scryfall](https://scryfall.com)'s bulk data files, which the app
downloads in a background job and caches in its own database. Pages are rendered only from
that local copy; the app never calls Scryfall while rendering a page.

**The catalog is empty until the first refresh.** After the first deployment, sign in as an
admin and open **Catalog** (in the account menu, or under More on a phone). Press
**Refresh now** and the page shows the download and the sync as they go, without reloading.
Until then, search and the scanner say that the catalog hasn't been loaded. Nothing downloads
until you start it or the weekly schedule first runs, so set the languages below first if you want more than English.

You can also queue the refresh from a shell:

```sh
bin/rails "catalog:refresh[mtg]"                          # locally
docker compose exec web bin/rails "catalog:refresh[mtg]"  # Docker Compose (or podman compose)
bin/kamal catalog-refresh                                 # Kamal
```

The command returns straight away; the refresh runs in the background (Solid Queue inside
Puma). To see how it went, list the 10 most recent runs, newest first, with their counts and
any error message:

```sh
bin/rails "catalog:status[mtg]"   # Kamal: bin/kamal catalog-status
```

- **Catalog page:** `/admin/catalog` shows each catalog's cards, its last applied refresh, when
  the next one is scheduled, the running refresh's stage and progress, and its recent runs. A
  refresh whose job has failed or left the queue without ending the run (after a crash, for
  example) is shown as interrupted once it has made no progress for 2 minutes, and so is one
  that stops making progress for 15 minutes; pressing **Refresh now** then starts it again.
- **Jobs page:** `/admin/jobs` lists the app's background jobs that failed, are running, are
  queued or are scheduled. A failed job shows its error and backtrace, and can be retried or
  discarded there. Both pages are for admins only.

- **Schedule:** in production the catalog refreshes weekly, on Mondays at 03:15 UTC
  (`config/recurring.yml`). A scheduled run is skipped when the same Scryfall file and
  language set were already applied (except once, after an upgrade that adds artwork ids); a manual run always applies. Only one refresh per
  collectible type runs at a time.
- **Languages:** set `WYRMS_HOARD_MTG_LANGUAGES` to a comma-separated, case-insensitive list of
  extra languages (for example `ja,de`). The default is English only, and English is always
  included. Accepted codes: `en es fr de it pt ja ko ru zhs zht he la grc ar sa ph qya`.
  Changes take effect at the next refresh. Printings in a language you remove are retired,
  not deleted. An unsupported code fails the refresh before anything is downloaded.
- **Art matching (optional):** set `WYRMS_HOARD_MTG_ART_MATCHING=true` and the card scanner also
  recognises a card by its artwork on live captures. It's off by default because the first
  build costs about 708 MB of downloads (one small image per artwork from Scryfall),
  about 2.6 hours of throttled fetching and then fingerprinting, and leaves an index of
  about 7.3 MB. The build runs in the background after a catalog refresh; to start it now, press
  **Build art index** on the Catalog page, which also shows its progress, or run
  `bin/rails "catalog:refresh[mtg]"` (Kamal: `bin/kamal catalog-refresh`), and follow it with
  `bin/rails "catalog:status[mtg]"`. Later refreshes fetch only new artworks. Until the first
  build finishes, and whenever art matching is off, the scanner works on text alone. Images
  are cached in `storage/catalog/mtg/art`; after turning art matching off you can delete that
  folder to reclaim the space.
- **Disk:** downloads are kept in `storage/catalog/mtg/` on the persistent volume, and only the
  two newest are kept. English only uses Scryfall's `default_cards` file (about 80 MB each);
  any other language needs the `all_cards` file (about 400 MB each). They can always be
  downloaded again, so they don't need backing up.
- **Attribution:** card data and images are © Wizards of the Coast and are provided by
  Scryfall. Wyrm's Hoard follows Scryfall's API guidelines.

## Your data

A collector's data has a documented, versioned format: one JSON file that holds their profile,
the currency of their prices, their locations (the named places a collection is kept, managed at
`/locations` from the header or More) and every lot in their collection, keyed by the catalog
source's own ids and never by this instance's. It is defined in
[docs/export-format/README.md](docs/export-format/README.md), with a JSON Schema and example
files beside it. Export is built against it: a collector downloads their collection as one file
from the account menu or More. A collector can preview importing a file from the account menu or
More: the app says what applying it would do and which rows it can't apply, and changes nothing in
the collection. A file that can be applied is kept privately for an hour, so a collector applies it
with one click: the collection then holds exactly the file's lots and, for a version 2 or 3 file, exactly its locations, all or nothing, with no undo, so
the page leads to a download of the current collection first. A removal needs a confirmation, and an
apply whose collection changed since the preview is shown again instead of applied. Applying writes in one short transaction (under 4 seconds for 50,000 lots on the development machine); on slow hardware a very large import may briefly hold other writes (a scanner add, a lot edit), so import while nothing else is writing. Exports are format version 3, which says which location each lot is in; an instance older than this release reads one as newer than it can read, while this release reads files of versions 1 to 3 (a version 1 file leaves the locations alone, and the lots of a version 1 or 2 file are in no location). A location that holds copies can't be removed: move them first.

A collector's export is not a backup of the instance, and a backup is not a collector's export: [Backup and restore](#backup-and-restore) says which to use for what and how to restore an instance.

## Backup and restore

Everything a collector owns, and the card catalog, is in one SQLite file on your instance's `storage/` volume, and market prices with their history are in a second one. Price history can't be downloaded again. A **backup** is one file, made while Wyrm's Hoard keeps running, that holds both databases, each as it was at one moment: every account, user, lot and setting, the catalog, and the prices. A **restore** puts it onto a new, empty volume before Wyrm's Hoard's first start. The backup is yours to keep wherever you like. Wyrm's Hoard doesn't schedule, rotate or upload it.

### Export or backup?

| | Export (a collector, in the app) | Backup (you, the operator) |
|---|---|---|
| Whose | One collector's collection | The whole instance: every account, user and setting, the catalog and the prices |
| Made by | The collector, from the account menu or More | The operator, with a command on the host |
| Holds | Profile, currency, locations and lots, keyed by the card source's ids | The primary and prices databases as they are |
| Restores into | Any instance of a release that reads the file's format version (this one reads versions 1 to 3), even one with another catalog build; replaces that collector's lots and, for a version 2 file, locations | A new, empty instance of the same release or a newer one |
| Doesn't hold | Passwords, other users, settings, the catalog | Secrets, `WYRMS_HOARD_*` settings, queued jobs, the art index file, downloads |
| Use it for | Moving a collection between instances, a collector's own safety copy, a file they can read ([Your data](#your-data)) | Recovering the instance after a failed disk, moving it to new hardware, a copy before an upgrade |

### What to keep outside the backup

The backup holds no secret, so keep these yourself, apart from the backup file: `SECRET_KEY_BASE` (and, under Kamal, `RAILS_MASTER_KEY`), your `WYRMS_HOARD_*` settings (each account's currency is in the database and restores with it; `WYRMS_HOARD_CURRENCY` only sets where new accounts start), and your `compose.yaml` or `config/deploy.yml`. Nothing in the database is encrypted with the secrets, so **a lost or changed secret costs only the signed-in sessions**: everyone signs in again with their password.

The file is **sensitive**: it holds every user's password hash and every collection. Wyrm's Hoard writes it readable by its owner only; store it privately.

### Back up

Run the command in the running container, with a directory the container's user (uid 1000) can write. Quote the argument for your shell (it can't contain a comma). It prints the file, its size, the schema versions, the counts of accounts, users and lots and of current prices and price changes, and how long it took; it stops with a plain message when the directory is missing, isn't writable, has less than twice the two databases' size free, there is no prices database (start Wyrm's Hoard once on the release first), or a database fails its checks.

**Docker Compose** (the stock `compose.yaml`; `/tmp` is writable in the container):

```sh
docker compose exec web bin/rails "backup:create[/tmp]"
docker compose cp web:/tmp/wyrms-hoard-backup-20261021T142100Z.tar.gz .     # use the name the command printed
docker compose exec web rm /tmp/wyrms-hoard-backup-20261021T142100Z.tar.gz
```

**Podman** (`podman compose` has no `cp`; the container's name differs by tool, so look it up):

```sh
podman compose exec web bin/rails "backup:create[/tmp]"
podman ps --format '{{.Names}}'                    # for example wyrmshoard_web_1 under podman-compose, wyrmshoard-web-1 under Compose v2
podman cp wyrmshoard_web_1:/tmp/wyrms-hoard-backup-20261021T142100Z.tar.gz .
podman compose exec web rm /tmp/wyrms-hoard-backup-20261021T142100Z.tar.gz
```

**With a host directory instead** (Compose; no copy out): make the directory belong to uid 1000 once, then mount it for a one-off run. Rootless Podman shows a bind mount to the container as root-owned unless the mount has `:U` (`-v "$PWD/backups:/backups:U"`) or the container has `--userns=keep-id`.

```sh
mkdir backups && sudo chown 1000:1000 backups
docker compose run --rm -v "$PWD/backups:/backups" web bin/rails "backup:create[/backups]"
```

**Kamal:** the `backup` alias is already in `config/deploy.yml`; the directory it writes to is a volume you add once. First create the directory on the server, owned by uid 1000; only then uncomment the `/srv/wyrms-hoard-backups:/backups` line under `volumes:` and deploy. The line is commented out in the stock file because Docker creates a missing bind-mount directory owned by root, which the container's user (uid 1000) could not write to, and the alias would then refuse.

```sh
ssh root@192.168.0.1 'install -d -o 1000 -g 1000 /srv/wyrms-hoard-backups'
# now uncomment the /srv/wyrms-hoard-backups:/backups line in config/deploy.yml, then:
bin/kamal deploy --skip-push --version 0.4.0     # mounts the directory
bin/kamal backup                                 # backup:create[/backups] in the running container
scp root@192.168.0.1:/srv/wyrms-hoard-backups/wyrms-hoard-backup-20261021T142100Z.tar.gz .
```

The file is mode 0600 and owned by uid 1000 on the server; Kamal logs in as root by default (`ssh:` in `config/deploy.yml`), which can read it. Any other login needs `sudo`.

**When to back up:** before every upgrade, and at least daily for a collection that changes daily. From a host's cron, for example (02:17 every day, clear of Monday 03:00 to 05:00 in the container's time zone, UTC unless you set one, when the weekly catalog refresh writes the most and a backup would hold the database's write-ahead log back, and clear of 11:30 in the same time zone, when the daily price refresh starts writing the prices database, which a backup's read transaction holds back in the same way):

```cron
17 2 * * * cd /srv/wyrms-hoard && docker compose run --rm -T -v /srv/wyrms-hoard-backups:/backups web bin/rails "backup:create[/backups]" >> /var/log/wyrms-hoard-backup.log 2>&1
```

Keep several, and delete old ones yourself.

### Restore

A restore needs a **new, empty volume** and runs **before the instance's first start**, as a one-off command in a container of the image you will run. It refuses a volume that already holds a Wyrm's Hoard database (or the `-wal`, `-shm` or `-journal` file of one, or the prices, queue, cache or cable database) and changes nothing: to restore over a running instance, restore onto a new volume and switch to it. It restores a backup taken by the same release or an older one, which the first start then migrates as any upgrade does; a backup from a newer release is refused. A backup made before prices existed restores too; the first start then creates an empty prices database. Use the image tag you run (`WYRMS_HOARD_IMAGE`), and a release that has `backup:restore`.

**If a restore was interrupted** (a power loss, a killed container), the volume may hold `production_prices.sqlite3` and no `production.sqlite3`. The next restore refuses it and says so, and **so does a start of Wyrm's Hoard** (spec 086, issue [#375](https://github.com/plainprogrammer/Collector/issues/375)): the container exits with status 1 before it creates anything, and its log says what it found (the prices file and no primary database), why it stops (a start would create a blank primary and keep stale prices that no longer match its cards) and what to do. Remove the prices file and its `-wal`, `-shm` and `-journal` files (and any empty or broken `production.sqlite3`, or sidecar of it, that the message names), then restore again onto a volume that holds no other Wyrm's Hoard database, or start blank, and run nothing else on the volume meanwhile.

A restore ends every session (everyone signs in again) and drops pending bulk-removal Undos and selections; no collection is lost. It leaves the art index file behind: with art matching on, press **Build art index** on the admin catalog page afterwards, which needs no downloads. Until you do, that page reads "Index file missing" and `catalog:status` "Art matching: index file missing".

**Docker Compose.** Create the volume without starting Wyrm's Hoard, and find its real name (Compose prefixes the project's name; a different project name is a different, empty volume):

```sh
docker compose up --no-start
docker volume ls | grep wyrms_hoard_storage          # for example wyrmshoard_wyrms_hoard_storage
```

Then get the file in readable by uid 1000, the preferred way (a host directory that belongs to uid 1000, mounted read-only):

```sh
sudo install -d -o 1000 -g 1000 backups-in
sudo cp wyrms-hoard-backup-20261021T142100Z.tar.gz backups-in/ && sudo chown 1000:1000 backups-in/wyrms-hoard-backup-20261021T142100Z.tar.gz
docker run --rm -u 1000 -v wyrmshoard_wyrms_hoard_storage:/rails/storage -v "$PWD/backups-in:/backups:ro" \
  -e SECRET_KEY_BASE_DUMMY=1 ghcr.io/plainprogrammer/wyrmshoard:0.4.0 \
  bin/rails "backup:restore[/backups/wyrms-hoard-backup-20261021T142100Z.tar.gz]"
```

or, without a host directory (`docker cp` makes root-owned files, and uid 1000 can't give a file to itself, so one root one-off fixes the owner):

```sh
docker create --name wyrms-hoard-restore -v wyrmshoard_wyrms_hoard_storage:/rails/storage ghcr.io/plainprogrammer/wyrmshoard:0.4.0
docker cp wyrms-hoard-backup-20261021T142100Z.tar.gz wyrms-hoard-restore:/rails/storage/
docker rm wyrms-hoard-restore
docker run --rm -u 0 -v wyrmshoard_wyrms_hoard_storage:/rails/storage ghcr.io/plainprogrammer/wyrmshoard:0.4.0 \
  chown 1000:1000 /rails/storage/wyrms-hoard-backup-20261021T142100Z.tar.gz
docker run --rm -u 1000 -v wyrmshoard_wyrms_hoard_storage:/rails/storage -e SECRET_KEY_BASE_DUMMY=1 ghcr.io/plainprogrammer/wyrmshoard:0.4.0 \
  bin/rails "backup:restore[/rails/storage/wyrms-hoard-backup-20261021T142100Z.tar.gz]"
```

(The restore never moves or deletes the file you give it; delete it from the volume yourself afterwards.) Then `docker compose up -d`. `SECRET_KEY_BASE_DUMMY=1` stands in for a secret: the restore reads none.

**Podman** is the same with `podman` for `docker` and `podman compose up --no-start`, the root `chown` one-off included. Under rootless Podman give the host directory `:U` (or run with `--userns=keep-id`) as above.

**Kamal.** A restore can't use `kamal app exec` before the first boot: its one-off container needs the role's env file, which only an app boot writes, and the `kamal` network, which only the proxy boot creates. So restore with a plain `docker run` of the exact release over SSH, then deploy that same release:

```sh
bin/kamal server bootstrap
ssh root@192.168.0.1 'install -d -o 1000 -g 1000 /srv/wyrms-hoard-backups'    # a freshly bootstrapped server doesn't have it
scp wyrms-hoard-backup-20261021T142100Z.tar.gz root@192.168.0.1:/srv/wyrms-hoard-backups/
ssh root@192.168.0.1 'chown 1000:1000 /srv/wyrms-hoard-backups/wyrms-hoard-backup-20261021T142100Z.tar.gz && docker run --rm -u 1000 \
  -v wyrms_hoard_storage:/rails/storage -v /srv/wyrms-hoard-backups:/backups:ro -e SECRET_KEY_BASE_DUMMY=1 \
  ghcr.io/plainprogrammer/wyrmshoard:0.4.0 bin/rails "backup:restore[/backups/wyrms-hoard-backup-20261021T142100Z.tar.gz]"'
bin/kamal setup --skip-push --version 0.4.0
```

Give the exact release as the tag: releases deploy by version, so no `latest` tag is on the server. This path is documented and its container command is tested in CI, but it hasn't been run through Kamal itself.

**After a restore**, before you hand the instance back: compare the counts the command printed (accounts, users, lots) with what you expect; start it; sign in; with art matching on press **Build art index** (until then the admin catalog page reads "Index file missing" and `catalog:status` "Art matching: index file missing"); check your settings (`WYRMS_HOARD_*`) and your secret.

**A damaged, cut-short or wrong file is refused** with a plain message and the volume is left as it was: a file still being copied, a file from another tool, a collector's export (use **Import collection** for that), a backup of a newer release, a snapshot that fails SQLite's integrity or foreign-key check.

### What Wyrm's Hoard doesn't do

It doesn't back up for you (no schedule, no retention, no upload), encrypt the file, restore one account out of a backup, merge a backup into an instance, or restore onto an older release. Other ways to protect the volume exist and Wyrm's Hoard doesn't test them: stopping the app and copying the volume, Litestream, and ZFS, LVM or btrfs snapshots. The file's layout, and how to open it with `tar` and `sqlite3` without Wyrm's Hoard, are in [docs/backup-restore.md](docs/backup-restore.md#manual-recovery-with-tar-and-sqlite3).

## License

Wyrm's Hoard is licensed under the GNU Affero General Public License v3.0. See [LICENSE](LICENSE). Every page's footer says so, with a link to the source of the running build.

# Releasing Wyrm's Hoard

A release is a git tag. CI builds the image for amd64 and arm64, smoke-tests it, and publishes it to
`ghcr.io/plainprogrammer/wyrmshoard` once `bin/ci` has passed on the tagged commit (spec 012, ADRs 0008–0010).
The workflow is `.github/workflows/app.yml` at the repository root (it was `ci.yml` before the Rails app moved into `app/`, spec 095, ADR 0034), and every command in this document runs from `app/`, the folder the app is in: `bin/image-smoke`, `bin/upgrade-smoke`, `bin/kamal` and the `script/upgrade/` paths are `app/`'s (spec 095 decision 12). The tag procedure is unchanged.

## What each trigger publishes

| Trigger | Tags published | Version the image reports |
|---|---|---|
| Pull request | none (both architectures are built and smoke-tested) | `pr-N` |
| Push to `main` | `edge`, `sha-<7-character sha>` | `edge` |
| Tag `vX.Y.Z` | `X.Y.Z`, `X.Y`, `latest`, and `X` when X ≥ 1 (no bare `0` for `0.y.z`) | `X.Y.Z` |
| Tag `vX.Y.Z-<suffix>` (pre-release, suffix `[0-9A-Za-z.-]+`) | `X.Y.Z-<suffix>` only; `latest` does not move | `X.Y.Z-<suffix>` |

The workflow publishes on any tag push matching those two patterns, whatever the tagged commit changed: its path filter applies to pull requests and to pushes to `main`, and GitHub doesn't evaluate path filters for tags (`docs/architecture/release-and-deploy.md`, Triggers). Any other tag (`v1.2`, `release-1`) runs
nothing. The workflow does not check that the tag is annotated or on `main`; that is procedure (step 2 below).
A pre-release suffix must be valid semver: a tag such as `v1.2.3-rc_1` matches the trigger but publishes
nothing and fails the run. Every published image carries OCI labels for its source, version, revision, licence
and description.

Every image CI builds, published or not, also carries the build facts the app shows in its footer (spec 084): the
version in the table's last column, the full SHA of the commit it was built from, and the address of that commit's
source in the repository that ran the workflow. The workflow passes them as the `WYRMS_HOARD_VERSION`,
`WYRMS_HOARD_REVISION` and `WYRMS_HOARD_SOURCE_URL` build arguments to both of the image job's builds. A pull request's
version is `pr-N`, passed by the workflow itself because `docker/metadata-action` gives a pull request no version.
`bin/image-smoke` fails an image that doesn't report them, so none is published without them.

## Cutting a release

1. Make sure `main` is green and contains everything the release needs.

   **Prepare the upgrade proof for the release after this one (spec 031).** The proof compares each build with the previous release using that release's seed, `script/upgrade/seeds/<version>.rb`, so the seed for the release you are about to cut must exist under its version before you tag it. On `main`: `git mv script/upgrade/seeds/next.rb script/upgrade/seeds/0.3.0.rb` (the version you are cutting); rename the `next` key of `script/upgrade/seed_exceptions.yml` to `"0.3.0"`; add a new `script/upgrade/seeds/next.rb` (start from the file you renamed, and add what the following release will add) and a `next` key where it needs exceptions. The tagged commit's own run still uses the previous release's seed (it upgrades from the release before), and every later run applies the coverage rule to the new `next.rb`. Commit and push these before tagging.

2. Tag it, annotated, on `main`, and push the tag. The first release is `v0.1.0`.

   ```sh
   git switch main && git pull
   git tag -a v0.1.0 -m "Wyrm's Hoard 0.1.0"
   git push origin v0.1.0
   ```

3. Watch the run (`gh run watch`) until `Publish manifest list` is green, then check:

   ```sh
   podman manifest inspect ghcr.io/plainprogrammer/wyrmshoard:0.1.0 | grep -E '"(architecture|os)"'
   ```

   Both `amd64` and `arm64` appear, with `linux`.

   Also read the `Upgrade smoke test` step of both `Image` jobs in the same run: it booted the previous release's image, upgraded its seeded database with this build and compared the two, before anything was pushed. If it failed, nothing was published; fix the cause and cut the next patch (or pre-release) version, and never move, reuse or delete the failed tag by hand to get past it (a tag is published history; `docs/architecture/release-and-deploy.md`, Re-runs).

4. Before announcing a release that touches import or export, restore the maintainer's own real collection from its export into a fresh instance (their NAS) through the pages and compare the new export with the old (spec 028 AC-6.5; the suite and `verification.md` only show it on one instance with a seeded catalog).
5. Before announcing a release that changes the schema, the backup or the restore, restore the maintainer's own real backup onto the new image (spec 030 AC-5.7); from spec 081 on, take that backup on the new release too and restore it, so that a version 2 file with both databases is restored by hand at least once per such release. CI already proves that a seeded database of the previous release upgrades on the new image and, once a release has the backup commands, that a backup it took restores on the next (spec 031); this step is only what no seed imitates, the shape and size of real data. Take a backup of the NAS instance on the previous release, restore it onto a fresh Compose project of the new image (`docs/backup-restore.md` and the README's "Backup and restore"), start it, sign in, and compare the printed counts and an export of each with the source's. Record the steps, counts and timings in the feature's `verification.md`.
6. Deploy with Kamal by version: `bin/kamal deploy --skip-push --version 0.1.0`. Never run a plain
   `bin/kamal deploy` against the public image. Then open the instance and check that its footer reads
   `Wyrm's Hoard X.Y.Z (<first 7 characters of the tag's commit>)` (spec 084).
7. After the tag, delete the entries of `script/upgrade/expected_changes.yml` whose migration the tag contains (the proof ignores them from now on and prints them as retired).

**Re-runs.** Only the newest release's workflow may be re-run: a re-run moves `latest`, `X` and `X.Y` to the
commit it builds, so re-running an older release would point them backwards. A re-run of the newest release
is safe and is how `latest` is restored if something else overwrote it.

## Upgrade notes

Notes an operator needs when upgrading, newest first. `bin/docker-entrypoint` runs `bin/rails db:prepare` on boot, so every migration listed here runs unattended.

### 0.4.0

- **Every user gets a household (spec 090, ADR 0030, #380).** Three migrations run on boot, each without a transaction: `CreateHouseholdsAndMemberships` (two tables and two columns on `accounts`), `BackfillHouseholds` (a household of one for every user, named "<name>'s household", with the user as its manager) and `MakeAccountHouseholdRequired` (`accounts.household_id` becomes `NOT NULL`, which SQLite does by copying the `accounts` table with foreign keys switched off, inside one transaction of its own). Nothing visible changes: no page, no word, nobody is signed out, and no row of any old table is changed (the backfill sets `accounts.household_id` and nothing else). Nothing is required of a healthy instance. **Take a backup before this upgrade, as always, because going back is not an undo:**
  - **An older image can't create a user once the third migration has run,** because it doesn't know the new required column. Going back means restoring the backup taken before the upgrade onto a new volume under the older image and losing what was written since; Wyrm's Hoard documents no other downgrade.
  - **A failed third migration changes nothing and stops the boot.** Its backfill of stragglers, the copy and the restore of the id sequence are one transaction, so the next start runs it whole. With Compose the app stays down until it is fixed; with Kamal the old container keeps serving.
  - **During a Kamal deploy, the old container's sign-up or add-a-user fails (a 500) for the seconds between the third migration and the switch to the new container.** A user an old container made between the second and the third migration is given a household by the third. An old container's delete of a user after the third migration has run leaves a household with no member, and nothing removes it (only the third migration removes such households, and only once); the households issue #381 or an operator removes it.
  - **An instance that holds an account with no user will not start** until it is removed, and the third migration names the ids (the first five) and changes nothing. Such an account exists only if the database was edited by hand, since an account is made with its user and deleted with it. Remove it with `bin/rails runner 'Account.find(ID).destroy'`, which deletes what it owns; run it in a one-off container of the new release, such as `docker compose run --rm web bin/rails runner 'Account.find(ID).destroy'` (`bin/docker-entrypoint` runs `db:prepare` only for the server command, so it doesn't meet the failing migration first). Don't delete the row with the `sqlite3` command: it doesn't enforce foreign keys and leaves what the account owned behind. Then start again.
- **A start refuses a volume with a prices database and no primary (spec 086, #375).** No migration. `bin/docker-entrypoint` now runs `bin/rails start:check` before `db:prepare` on a server start. A volume that holds `production_prices.sqlite3` (or one of its `-wal`, `-shm` or `-journal` files) and no primary database, which a `backup:restore` killed between its two placings leaves, no longer starts a blank instance on stale prices: the container exits with status 1 and says what it found, why it stops and what to do. Every other volume starts as before. If you see it, remove the prices file and its three sidecar files, then restore again onto a volume that holds no other Wyrm's Hoard database, or start blank. Nothing is required of a healthy instance.
- **A prices database, held by the backup (spec 081).** The start creates a fifth SQLite file, `production_prices.sqlite3`, on the same volume, and its one migration, `CreatePriceTables`, runs on boot; it holds no row yet and the primary database is unchanged. Backups taken by this release are backup format version 2 (`manifest.json`, `primary.sqlite3`, `prices.sqlite3`), which the release before can't restore: restore them on this release or a newer one. A version 1 backup from an earlier release restores here, and the first start creates an empty prices database. `backup:create` refuses an instance with no prices database, so take backups after the upgraded instance has started once. Nothing is required of the operator.
#### Collector is now Wyrm's Hoard (spec 092)

This release renames the application, its settings, its command, its volume, its Kamal service and its image. Nothing
reads the old names, so an instance needs these steps once. Your data moves by a backup and a restore; the old volume is
left as it is until you remove it.

1. **Older than 0.3.0?** Upgrade to 0.3.0 first, following the notes below, and start it once.
2. **Rename your settings.** Each keeps its suffix:

   | Before | After |
   |---|---|
   | `COLLECTOR_CURRENCY` | `WYRMS_HOARD_CURRENCY` |
   | `COLLECTOR_HTTPS` | `WYRMS_HOARD_HTTPS` |
   | `COLLECTOR_MTG_LANGUAGES` | `WYRMS_HOARD_MTG_LANGUAGES` |
   | `COLLECTOR_MTG_ART_MATCHING` | `WYRMS_HOARD_MTG_ART_MATCHING` |
   | `COLLECTOR_PUBLIC_CATALOG` | `WYRMS_HOARD_PUBLIC_CATALOG` |
   | `COLLECTOR_TRUSTED_PROXIES` | `WYRMS_HOARD_TRUSTED_PROXIES` |
   | `COLLECTOR_PASSWORD` | `WYRMS_HOARD_PASSWORD` |
   | `COLLECTOR_IMAGE` (Compose) | `WYRMS_HOARD_IMAGE` |
   | `COLLECTOR_PORT` (Compose) | `WYRMS_HOARD_PORT` |
3. **The image** is `ghcr.io/plainprogrammer/wyrmshoard`. `ghcr.io/plainprogrammer/collector` keeps 0.3.0 and earlier
   and gets nothing new.
4. **The user command** is `bin/rails "wyrms_hoard:user[EMAIL]"`.
5. **Move the data, with Compose,** from the directory that holds your old `compose.yaml`:

   ```sh
   docker compose stop web
   mkdir -p backups && sudo chown 1000:1000 backups
   docker compose run --rm --no-deps -v "$PWD/backups:/backups" web bin/rails "backup:create[/backups]"
   ```

   The backup is written to `./backups/collector-backup-<time>.tar.gz`. Then take the new `compose.yaml`, set the
   renamed settings, and restore onto the new, empty volume before the first start:

   ```sh
   docker compose run --rm --no-deps -v "$PWD/backups:/backups" web bin/rails "backup:restore[/backups/collector-backup-<time>.tar.gz]"
   docker compose up -d
   ```

6. **Move the data, with Kamal.** Stop the old service while `config/deploy.yml` still says `service: collector`,
   then back up the stopped instance from the host:

   ```sh
   bin/kamal app stop
   ssh <host> 'sudo install -d -o 1000 -g 1000 /srv/wyrms-hoard-backups && docker run --rm -v collector_storage:/rails/storage -v /srv/wyrms-hoard-backups:/backups -e SECRET_KEY_BASE_DUMMY=1 ghcr.io/plainprogrammer/collector:0.3.0 bin/rails "backup:create[/backups]"'
   ```

   Keep a copy of the old file (`cp config/deploy.yml config/deploy.collector.yml`), then change `config/deploy.yml` to the new service, image and volume, and restore before the first deploy:

   ```sh
   ssh <host> 'docker run --rm -u 1000 -v wyrms_hoard_storage:/rails/storage -v /srv/wyrms-hoard-backups:/backups -e SECRET_KEY_BASE_DUMMY=1 ghcr.io/plainprogrammer/wyrmshoard:0.4.0 bin/rails "backup:restore[/backups/collector-backup-<time>.tar.gz]"'
   bin/kamal deploy --skip-push --version 0.4.0
   bin/kamal app remove -c config/deploy.collector.yml   # removes the stopped collector containers
   ```

7. **What the move doesn't carry** (a volume copy would have): everyone signs in again; pending Undos and bulk
   selections are gone; queued jobs and a previewed import are not carried; catalog downloads are fetched again at the
   next refresh; with art matching on, rebuild the art index from Admin, then Catalog.
8. **Started 0.4.0 before moving the data?** It opened on an empty volume and shows first-run setup. Remove its
   containers and the new volume: with Compose, `docker compose down` then `docker volume rm <project>_wyrms_hoard_storage`;
   with Kamal, `bin/kamal app remove` then `ssh <host> docker volume rm wyrms_hoard_storage`. Start 0.3.0 again on the
   old volume with the old files, and follow steps 5 or 6. The old volume was never touched.
9. **Building the image yourself?** Its build arguments are `WYRMS_HOARD_VERSION`, `WYRMS_HOARD_REVISION` and
   `WYRMS_HOARD_SOURCE_URL`.

### 0.3.0 and earlier

- **Proxies (spec 068).** One migration, `CreateDeckProxies`, runs on boot; it creates the `deck_proxies` table and changes nothing else. A collector records the cards a deck's zone needs and they don't own as proxies; an export now carries them as `proxies` in format version 4, which no release had shipped before, so a version 4 file written by a development build before this change (an `edge` image) has no `proxies` and is refused as not well-formed. Nothing is required of the operator; the backup includes the table with the primary database.
- **Decks (spec 062).** One migration, `AddDecks`, runs on boot. It adds `kind`, `parent_id` and `zone` to `locations`, where every existing location becomes a place. It replaces the unique index on a location's name with one for top-level locations and one for a deck's zones, and creates the `decks` table. Exports written by this release are export format version 4 (with `decks`, a lot's zone and `proxies`). This release reads versions 1 to 4, and v0.2.x has no import, so restore a 0.3.0 export only on 0.3.0 or later. Nothing is required of the operator.
- **Mana value (spec 058).** One migration, `AddManaValueToMTGCards`, runs on boot; it adds a nullable `mana_value` column to `mtg_cards` and changes nothing else. Existing cards have no mana value until the next catalog refresh, which applies even if Scryfall's file hasn't changed since the last one (the weekly refresh, or **Refresh now** on the admin catalog page, or `bin/rails "catalog:refresh[mtg]"`); nothing reads it yet. Nothing is required of the operator, and the export format is unchanged (version 3).
- **Instance settings hold one row (#229).** Two migrations run on boot. If the `instance_settings` table holds more than one row, the first keeps the oldest and deletes the rest. The second adds a check that only one row can exist. Nothing is required of the operator.
- **Session idle expiry (spec 049).** Three migrations run on boot. They add `last_used_at` to `sessions`, set it to the time of the upgrade for every existing session, then drop the sessions' stored IP address and user agent. That drop is on purpose, and the upgrade proof expects it. A session unused for 30 days now ends, and a nightly job deletes it; nobody is signed out by the upgrade itself. Nothing is required of the operator.
- **Each account's currency (spec 038).** Two migrations run on boot. They add `currency` to `accounts`, then give every existing account the instance's `COLLECTOR_CURRENCY` as set at upgrade time (`USD` when unset). **Set `COLLECTOR_CURRENCY` to your instance's currency before upgrading** if it isn't USD. An unsupported code fails the migration, and the app doesn't start until it's fixed. After the upgrade, each collector changes their own currency from More → Currency, and the setting only decides where new accounts start.
- **Smaller additions.** These migrations only add tables or nullable columns and change no existing data: catalog refresh progress (`catalog_refresh_runs`, spec 015), Add by number (`number_entries`, `number_entry_lines`, spec 026), a lot's location (`lots.location_id`, spec 032), the scanner sitting's place and condition (`scanner_sittings`, specs 040 and 042), and the bulk mode location filter (`bulk_selections.location_filter`, spec 037). Nothing is required of the operator.
- **Upgrade proof (spec 031).** No migration, nothing required of the operator. CI now boots the previous release's published image, fills it through its own code, starts each build on that volume and fails unless the database upgraded unattended, lost nothing and the app served the collection as it was; a release tag whose build fails it publishes no image. `bin/ci` also fails when a released migration is edited, deleted or renamed. The proof's seeds, its list of expected changes and the release steps that keep them current are in "Cutting a release".
- **Backup and restore (spec 030).** No migration. Two new commands, `bin/rails "backup:create[DIRECTORY]"` and `bin/rails "backup:restore[FILE]"`, back up a running instance into one file and restore it onto a new, empty volume; see the README's "Backup and restore". `config/deploy.yml` gains a `backup` alias and a commented backup-directory volume; `compose.yaml` is unchanged. Nothing is required of the operator, but take a backup before this upgrade and keep your `SECRET_KEY_BASE` and `COLLECTOR_*` settings somewhere apart from it.
- **Locations (spec 029).** One new migration, `locations`, runs on boot; it adds a table and changes nothing else. Exports written by this release are export format version 2 (they carry the collector's `locations`), and an earlier release refuses one as written by a newer version of Collector, so upgrade every instance an export is restored on before restoring. This release reads export files of version 1 and version 2 (a version 1 file leaves the account's locations as they are). Nothing is required of the operator.
- **Applying an import (spec 028).** Two migrations run on boot: Active Storage's tables and `import_uploads`. The app now keeps a previewed import file under `storage/` (on the persistent volume) for at most an hour, one per account and at most 32 MB, and a recurring job (`config/recurring.yml`, every 15 minutes) removes expired ones; an orphaned file is removed within 25 minutes. Nothing is required of the operator. Active Storage's routes are now gated behind sign-in, and its direct-upload routes answer 404 (ADR 0022). The write transaction of an import is under 4 seconds for 50,000 lots on the development machine; on slower hardware a very large import may briefly hold other writes, so import while nothing else is writing.

## Going public (one time)

The package `ghcr.io/plainprogrammer/wyrmshoard` is new with spec 092, so these steps are run once more for it; #439 tracks that. The old package, `ghcr.io/plainprogrammer/collector`, is frozen (ADR 0033).

Images are public although the repository is still private (ADR 0008). The package is created private by the
first push and is made public by hand, in this order. Changing a package to public **cannot be undone**; the
only way back is deleting the package. Do not merge to `main` from step 1 until step 5 is done: a merge
republishes `edge`, so later steps would check a different image from the one verified earlier.

1. Push the first image: merge to `main` so the workflow publishes `edge`. Confirm with
   `gh api /user/packages/container/wyrmshoard --jq .visibility` (prints `private`).
2. Verify an authenticated pull on the development machine:

   ```sh
   gh auth token | podman login ghcr.io -u plainprogrammer --password-stdin
   podman pull ghcr.io/plainprogrammer/wyrmshoard:edge
   bin/image-smoke ghcr.io/plainprogrammer/wyrmshoard:edge
   ```

3. Confirm the package is linked to the repository: open
   https://github.com/users/plainprogrammer/packages/container/package/wyrmshoard and check that the
   repository appears under the package name (the `org.opencontainers.image.source` label links it). Check
   that the package's description and licence read as the labels set them.
4. Change the visibility to public: on that page, **Package settings** → **Danger zone** →
   **Change visibility** → **Public**, and type the package name to confirm.
5. Verify an anonymous pull, with no credentials:

   ```sh
   podman logout ghcr.io
   podman pull ghcr.io/plainprogrammer/wyrmshoard:edge
   ```

   The GitHub packages API needs `gh auth` even for a public package (anonymous requests get a 401); with
   any account, `gh api /users/plainprogrammer/packages/container/wyrmshoard --jq .visibility` prints
   `public`. The registry itself answers anonymously:

   ```sh
   token=$(curl -s "https://ghcr.io/token?scope=repository:plainprogrammer/wyrmshoard:pull" | jq -r .token)
   curl -s -H "Authorization: Bearer $token" https://ghcr.io/v2/plainprogrammer/wyrmshoard/tags/list
   ```

Then cut `v0.1.0` as above so that `latest` exists for the README's instructions.

## Cleaning up untagged versions

Every publish leaves untagged versions in the package: the two per-architecture images behind each tagged
manifest list and, after a re-run, the previous manifest list with its images. The **GHCR cleanup** workflow
(`.github/workflows/ghcr-cleanup.yml`, spec 013) runs `bin/ghcr-cleanup` to remove the ones nothing needs.

- **Deleted:** untagged versions that no tagged manifest list references, once their orphan unit is more than
  7 days old. A unit is an untagged manifest list with its unreferenced images, or a lone untagged image; it is
  deleted together, manifest lists first.
- **Never deleted:** a tagged version (`latest`, `X.Y.Z`, `X.Y`, `edge`, `sha-*`), or an image that a tagged
  manifest list references, whatever its age.
- **Schedule:** Sundays at 06:00 UTC, deleting. After deleting, the run checks that every tag still lists
  `linux/amd64` and `linux/arm64` and that each of their images is still in the registry.

**Running it by hand:** Actions → **GHCR cleanup** → **Run workflow**. The `dry_run` box is ticked by default:
the run lists what it would delete and deletes nothing. Untick it to delete.

**Local dry run** (with `gh` logged in):

```sh
GH_TOKEN="$(gh auth token)" bin/ghcr-cleanup
```

It prints each version it would delete (`select`) or keeps for now (`too young`) with its unit's age, then
the counts of tagged, referenced, too young and selected versions. Leave `--delete` to the workflow.

**A failed run failed closed:** it deleted nothing, or nothing after the failure, and its log names the tag,
digest or request that stopped it: a tag that is not a two-architecture manifest list, a manifest it could
not read, a refused delete, or a tag whose image went missing. Investigate the cause before re-running, and
never delete versions by hand to get past it.

**Token:** the workflow uses its own `GITHUB_TOKEN`, which may delete versions of a package that the
repository's workflow published (GitHub documents this as a public preview). If a delete is refused with
`answered 401` or `answered 403`, create a personal access token (classic; GitHub Packages does not accept
fine-grained tokens) with `read:packages` and `delete:packages`, store it as the repository secret
`GHCR_CLEANUP_TOKEN`, and change both `GH_TOKEN:` lines in the workflow to
`${{ secrets.GHCR_CLEANUP_TOKEN }}`. Rotate it before it expires by replacing the secret.


# Wyrm's Hoard

Wyrm's Hoard is a self-hostable, multi-tenant web app for tracking collectibles, starting with Magic: The Gathering.
Each person signs in to their own account and keeps their own collection, with cards from a catalog fed from Scryfall's
bulk data. It is pre-1.0; the [roadmap](docs/roadmap.md) says what is built next and the [north star](docs/north-star.md)
says where it is going.

**To run your own copy, start with [`app/README.md`](app/README.md)**: it covers self-hosting with Docker Compose or
Kamal, backups, upgrades and building from source.

## What is in this repository

| Folder | What it is | State |
|---|---|---|
| [`app/`](app/) | The Rails app people self-host, with its image, specs and documents | Here; the only side that releases |
| [`site/`](site/) | The project's site for wyrmshoard.com | Here, as a placeholder that says the site is coming soon |
| `mobile/` | Native shells | Coming |

The root holds only what more than one side shares: this file, the licence, the shared documents in [`docs/`](docs/),
the Git hooks, the workflows and the instructions for agents. The layout, and where each kind of work lives, is in
[`docs/repository-layout.md`](docs/repository-layout.md).

## Contributing

Start with [`AGENTS.md`](AGENTS.md) for the rules every side shares, and with the instructions of the side you change
(for the app, [`app/CLAUDE.md`](app/CLAUDE.md) and [`app/README.md`](app/README.md); for the site,
[`site/AGENTS.md`](site/AGENTS.md) and [`site/README.md`](site/README.md)). Branch and commit names follow
[`app/docs/git-convention.md`](app/docs/git-convention.md) on every side.

## Licence

Wyrm's Hoard is under the GNU Affero General Public License v3.0: see [`LICENSE`](LICENSE). [`NOTICE`](NOTICE) maps the
licences by folder.

# Feature 094: A Wish List

**Status:** Draft. The maintainer ruled decisions 1 to 6 on 2026-12-17, each as recommended; no review round has run yet
**Version:** 0.1.0
**Created:** 2026-12-17
**Last Updated:** 2026-12-17
**Branch:** `094-wish-list`
**Issue:** [#357](https://github.com/plainprogrammer/wyrmshoard/issues/357) (the 1.0 milestone), refined by [#484](https://github.com/plainprogrammer/wyrmshoard/issues/484); built by the issues listed under [Build issues](#build-issues)
**Builds on:** [`collection-and-lots.md`](../../architecture/collection-and-lots.md) (lots, number entry, the card page), [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) and [ADR 0030](../../adr/0030-a-household-is-a-group-of-accounts.md) (the account owns collector data), [`data-portability.md`](../../architecture/data-portability.md) (the format's versions and Coverage tables), [`prices.md`](../../architecture/prices.md) and the [price data design](../../superpowers/specs/2026-11-13-price-data-design.md) (#368, #369), the [deck builder design](../../superpowers/specs/2026-11-12-deck-builder-design.md) (decisions 14 to 24, "To get"), the [design system](../../design-system/README.md) (Wishlist as a planned section, `UnownedTile`)
**Supersedes:** nothing yet. The roadmap's rows that keep wishlists until after 1.0 change in the pull request of build issue 2

---

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.1.0 | 2026-12-17 | First draft from #357 and #484. The six scope questions went to the maintainer, who ruled each as recommended on 2026-12-17 |

## Problem Statement

A collector has no place in Wyrm's Hoard to keep the cards they want and don't have, unless the card is for a deck. They keep that list somewhere else, where it can't see what they own or what a card costs today. Market prices come in 1.0 (#369), and the list of cards a collector wants is where a price matters most before they buy.

> **Terms.** *Wish*: one row of the wish list, a card the collector wants, with how many more they want. *Any printing*: a wish that names the card and no printing. *Price you'd pay*: the most the collector says they would pay for one copy. *Got it*: the action that turns a wish into owned copies.

## Goals

- A collector keeps a list of cards they want, by card or by exact printing and finish, with how many more they want.
- Each wish shows how many matching copies they already own and today's market price.
- A wish can hold the price the collector would pay, and the row says when the market is at or under it.
- Got it adds the copies to the collection and lowers the wish in one write.
- A set's missing cards go onto the list quickly through Add by number.
- The list belongs to the account, travels in the export, and is never behind payment.

## Non-Goals

- Price alerts, charts, history on the wish row, and a total cost to complete.
- A wish that shrinks by itself when copies arrive by the scanner, number entry, import or Move (2.0, the deck builder's decision 16).
- The deck builder's "To get" section from planned cards (2.0, after #354).
- A set checklist page.
- Required condition or language on a wish, priorities, more than one named list.
- Sharing a wish list outside the account, publicly, or for trade matching.
- Importing a wish list from another tool.

## Users and Context

**Primary users:** a collector completing a set, who wants exact printings; a player, who wants the card in any printing.
**Secondary users:** the household's members, whose lists stay their own (decision 5); the agents who build the issues below.

## Decisions

### 1. A wish names a card, and optionally one printing and one finish (ruled by the maintainer, 2026-12-17)

A wish always names a card (`Catalog::Identity`). It may also name one printing (`Catalog::Entry`) and one finish. "Any printing" and "any finish" are the defaults when adding. Set completers want an exact printing, players want the card, and one table holds both.

### 2. The quantity is "how many more I want", and Got it is the only thing that lowers it (ruled, 2026-12-17)

The quantity changes only by hand or through the wish row's Got it, which adds the copies and lowers the wish in one write. Other ways of adding copies don't touch a wish; the row shows "You own N" beside it. Shrinking a wish from every way of adding is the deck builder's decision 16 in 2.0, and costs a hook on each route.

### 3. A wish can hold the price the collector would pay (ruled, 2026-12-17)

Optional, in the account's currency. The row shows today's market price beside it, and an "At or under your price" tag when the market price is at or under it. No alerts and no totals: this stays inside the price design's basic display for 1.0.

### 4. A set's missing cards come through Add by number (ruled, 2026-12-17)

The Add by number page gains a destination, Collection (as today) or Wishlist. With Wishlist, each line becomes a wish on that printing and finish, merged as decision 7 says, with the same per-line Undo. There is no set checklist page in 1.0.

### 5. One wish list per account (ruled, 2026-12-17)

Each member's account has its own list. The household's shared account gets its own when #384 makes that account, with nothing extra built. ADR 0030 makes the account the unit of ownership and privacy, so a child's wishes stay theirs.

### 6. "To get" stays in 2.0 (ruled, 2026-12-17)

#354 and planned cards are on the 2.0 milestone, so there is nothing to fold in at 1.0. In 2.0, "To get" becomes a second section of the Wishlist page, worked out from planned cards and never copied into wishes. That keeps the deck builder's decision 24 without a stored copy of a deck's planned cards.

### 7. The table

One table, `wishes`, in the primary database, owned by an account like `lots` and `deck_proxies`.

| Column | Type | Rule |
|---|---|---|
| `account_id` | integer, not null | Tenancy, as every collector-owned table (ADR 0017, ADR 0030) |
| `catalog_identity_id` | integer, not null | The card |
| `catalog_entry_id` | integer, null | One printing, or null for any printing. Must belong to the identity |
| `finish` | string, null | One finish, or null for any. With a printing, must be one of its finishes |
| `quantity` | integer, not null | 1 to 9,999, as lots |
| `max_price_cents` | integer, null | The price the collector would pay, in the account's currency; 0 or more |
| `note` | string, null | Up to 200 characters |
| `created_at`, `updated_at` | datetime, not null | |

- **Unique:** account, identity, `COALESCE(catalog_entry_id, 0)` and `COALESCE(finish, '')`. Adding a wish that matches one already listed raises its quantity and says so ("You now want 3").
- **Names:** `Wish` and `wishes`. Core code names no collectible: a wish points at `Catalog::Identity` and `Catalog::Entry`, and a guard spec like `spec/deck_core_spec.rb` keeps the files clean.
- **Account delete:** cascades, like lots; `Account` declares it with its other children.
- **Retired printings:** a wish on a printing that the catalog retires stays, tagged "Retired", as owned copies do.
- **Owned count:** worked out each time and never stored. It counts the account's copies of the identity (or the printing, or the printing and finish), in decks or not, and never counts proxies.
- **Plan limits:** a wish is not an owned copy, so it doesn't count toward the free plan's 500 distinct entries (#394).
- **Backup:** nothing new; the table is in the primary database.

### 8. The export rises to version 5

Wishes are collector-owned data, so the format rises to version 5 with a `wishes` array keyed by external keys: the card's `oracle_id`, the printing's Scryfall id or null, finish or null, quantity, max price, note. The Coverage tables list the table. Preview and apply read versions 1 to 5; a version 4 file reads as before and touches no wishes. An ADR records version 5, as ADRs 0023, 0025 and 0028 did for versions 2 to 4. Planned cards (2.0) then take version 6.

### 9. Prices on a wish

Prices are read through the reader that #369 builds; the wish list adds no price storage of its own.

- **One printing and finish:** that price.
- **One printing, any finish:** the lowest of its finishes, shown as "from".
- **Any printing:** the lowest current price among the card's searchable printings (in the wish's finish, if it names one), shown as "from".
- **Source and date:** as #369 shows them, once per page in the footer line rather than on each row.
- **Currency:** the account's. When it is neither USD nor EUR, the row shows what #369 rules for that account; the tag shows only when both numbers are in one currency.
- **No price:** "No market price", and no tag.
- **History (#368):** under "tracked", a wished printing's history is kept from the day it is first wished for; an any-printing wish covers all of the card's searchable printings. Whichever of #368 and build issue 6 lands second wires the two together.
- **Never behind payment:** ruling 27 and the price design's decision 2 hold.

### 10. Screens

- **Navigation:** Wishlist goes after Locations in the wide header. On phones the tab bar is full, so it starts in More, as the design system says a new section does.
- **The Wishlist page (`/wishlist`):** one row per wish with the card's image, name, printing and finish (or "Any printing", "Any finish"), "Want N", "You own N", the market price and the price they'd pay, the tag, and the note. Sort by name (default), market price or newest; a name filter like the collection's. Each row opens the card's page; its menu holds Got it, Edit and Remove. Tiles for a card not owned use `UnownedTile`. The empty state is one sentence on what the list is and where to add from.
- **Adding:** the card page's "More actions" menu gains "Add to wishlist" (the ItemPage previews already show it), and so does the printings page. The form: Printing (this one or any), Finish (any, or one the printing has), Quantity (1), Price you'd pay (optional), Note (optional). The card page shows "On your wishlist: want N" near its stats, linking to the Wishlist.
- **Got it:** from a row, a form like Add a copy: quantity (up to the wish's), printing and finish (required here; the wish's if it names them), condition, place and price paid. One write adds the copies and lowers the wish; at zero the wish goes. Undo puts both back.

```
Wishlist                                   12 cards
[Filter by name]                  Sort: Name ▾

[img] Lightning Bolt     Any printing · Any finish
      Want 4 · You own 1      Market from $1.42 · You'd pay $1.00
[img] Sol Ring           C21 #263 · Foil
      Want 1 · You own 0      Market $3.10 · You'd pay $4.00  [At or under your price]
      Note: for the cube
```

## User Stories

### Story 1: Keep a wish list

**As** a collector **I want** to list the cards I want **So that** I stop keeping that list somewhere else

- [ ] **AC-1.1** Given a collector on a card's page When they choose Add to wishlist with any printing and quantity 2 Then the Wishlist lists the card with "Any printing", "Want 2" and the number they own.
- [ ] **AC-1.2** Given a wish for a printing and finish When the collector adds the same printing and finish again with quantity 1 Then one wish remains with quantity 3 and the notice says so.
- [ ] **AC-1.3** Given a wish that names a printing When the collector picks a finish that printing doesn't have Then the form refuses it with a message.
- [ ] **AC-1.4** Given another account's wish When a collector requests it by id Then the answer is 404.
- [ ] **AC-1.5** Given the core's wish files When the guard spec reads them Then they name no collectible, format or zone key.
- [ ] **AC-1.6** Given a phone width When the Wishlist opens from More Then every row's name, want, own and price read without sideways scrolling.

### Story 2: See what a wish costs

**As** a collector **I want** today's price beside the price I'd pay **So that** I know when to buy

- [ ] **AC-2.1** Given a wish with a market price of $3.10 and a price they'd pay of $4.00 in the same currency When the Wishlist renders Then the row shows both and the "At or under your price" tag; with $2.00 it shows no tag.
- [ ] **AC-2.2** Given an any-printing wish When the Wishlist renders Then the market price is the lowest current price among the card's searchable printings, marked "from".

### Story 3: Got it

**As** a collector **I want** to turn a wish into owned copies **So that** the list and the collection agree

- [ ] **AC-3.1** Given a wish for 3 When the collector uses Got it for 2 copies with a condition and place Then the collection gains a lot of 2 in that place and the wish reads "Want 1", in one write; Undo restores both.
- [ ] **AC-3.2** Given a wish for 1 When Got it adds 1 copy Then the wish is gone.

### Story 4: Wishes travel in the export

**As** a collector **I want** my wishes in my export **So that** a move to another instance keeps them

- [ ] **AC-4.1** Given an account with wishes When it exports Then the file is version 5 and lists each wish by external keys; importing it into an empty account recreates the same wishes.
- [ ] **AC-4.2** Given a version 4 file When it is previewed and applied Then it reads as before and touches no wishes.

### Story 5: Tracked history covers wishes

**As** an operator on the "tracked" level **I want** wished printings' history kept **So that** a later chart has data

- [ ] **AC-5.1** Given the instance's history level is tracked When a printing is wished for and owned by nobody Then the next price refresh records its history.

### Story 6: A set's missing cards

**As** a set completer **I want** to type a set and its numbers into the wish list **So that** I don't add each card by hand

- [ ] **AC-6.1** Given the Add by number page with Wishlist chosen When the collector types a set and three numbers Then three wishes are added, each with Undo.

## Functional Requirements

### FR-1: The table and model

**Must:** decision 7's table with a migration of its own, its constraints in the database as well as the model, and the cascade on account delete. The Coverage tables list `wishes` (decision 8).
**Must not:** name a collectible in a core file, count a wish as an owned copy, or count proxies as owned.

### FR-2: Pages and actions

**Must:** decision 10's navigation, page, add form, card page line, edit, remove, merge and Got it, all scoped to `Current.account`.
**Must not:** change what the scanner, number entry to the collection, import or Move do to a wish.

### FR-3: Prices

**Must:** decision 9, through #369's reader.
**Must not:** store a price on a wish other than the price the collector would pay, or put any price behind payment.

### FR-4: The export

**Must:** decision 8, with its ADR.

## Non-Functional Requirements

### Performance

- The Wishlist page loads its owned counts and prices for the page's rows in a fixed number of queries, not one per row.

### Security

- Every query is scoped to `Current.account`; another account's wish answers 404 (ADR 0017).

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| The printing chosen doesn't belong to the card | The form refuses it |
| The finish isn't one the printing has | The form refuses it with a message (AC-1.3) |
| Quantity outside 1 to 9,999 | The form refuses it |
| Got it for more copies than the wish holds | The form refuses it |
| The catalog retires a wished printing | The wish stays, tagged "Retired" |
| No market price for the wish | "No market price", and no tag |
| The account's currency is neither USD nor EUR | As #369 rules; no tag unless both numbers are in one currency |

## Open Questions

None are open. The maintainer ruled decisions 1 to 6 on 2026-12-17, each as recommended. Decisions 7 to 10 follow from them and are a review round's to confirm.

## Out of Scope (Future Considerations)

- The Non-Goals above.
- "To get" as a section of this page (2.0, #354).
- A wish that shrinks from every way of adding copies (2.0, deck builder decision 16).

## Build issues

Each is one outcome and one pull request. Issue 2 runs first. After it, 3, 4 (once #369 merges), 5 and 7 can run in parallel; 6 waits for #368.

1. **Design system: the wish list** ([#488](https://github.com/plainprogrammer/wyrmshoard/issues/488)). The section in navigation, the wish row, the tag, the add form and Got it, at phone and wide widths in both themes.
2. **Keep a wish list** ([#489](https://github.com/plainprogrammer/wyrmshoard/issues/489)). Depends on 1. The table, add from the card and printings pages, the Wishlist page, edit, remove, merge, the card page's line, the tenancy and core guards. Story 1.
3. **Wishes in the export and import** ([#490](https://github.com/plainprogrammer/wyrmshoard/issues/490)). Depends on 2. Format version 5 and its ADR. Story 4.
4. **Prices on the wish list** ([#491](https://github.com/plainprogrammer/wyrmshoard/issues/491)). Depends on 2 and #369. Story 2.
5. **Got it** ([#492](https://github.com/plainprogrammer/wyrmshoard/issues/492)). Depends on 2. Story 3.
6. **Tracked history covers wishes** ([#493](https://github.com/plainprogrammer/wyrmshoard/issues/493)). Depends on 2 and #368. Story 5.
7. **Add by number to the wish list** ([#494](https://github.com/plainprogrammer/wyrmshoard/issues/494)). Depends on 2. Story 6.

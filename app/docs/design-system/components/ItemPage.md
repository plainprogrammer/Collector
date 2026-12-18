# ItemPage

One card in your collection, at desktop width: the card image, its rules text, what you own, every printing, the decks using it and where it is legal. Shown here for a Magic: The Gathering card.

**What the page provides**: the card's data (name, type line, mana cost, rules text, printings, legality; from your card data source, e.g. MTGJSON), the collector's copies grouped into lots, the decks that use it, and the image of the printing being shown.

```html
<body class="c-shell">
  <header class="c-appbar c-appbar--detail">…back link, brand, nav, avatar…</header>
  <main class="c-main c-page">
    <ol class="c-crumbs">…Collection / Trading cards / Lightning Bolt…</ol>
    <div class="c-item">
      <div class="c-item__media"><div class="c-item__image"><img …></div><p class="c-item__caption">Showing your 2X2 · 117 foil</p></div>
      <div class="c-item__body">
        <div class="c-item__head">…c-item__title, c-item__type (category chip, type line, ManaCost), c-item__actions: Add to deck (secondary, the decks icon), Add a copy (primary), the … menu…</div>
        <p class="c-rules">…rules text…</p>
        <dl class="c-stats c-stats--three">…Owned, In decks, Free to use…</dl>
        <section>…Your copies (c-table in .c-collection)…</section>
        <section>…Printings…</section>
        <section>…In decks (c-table in .c-collection: Deck, Zone, Owned, Proxy)…</section>
        <section>…Format legality (c-legality)…</section>
      </div>
    </div>
  </main>
</body>
```

**Order of sections** (most-used first): stats, your copies, printings, in decks, format legality. Keep this order for every card game; a game without formats simply drops the legality section.

- **Head actions.** For a signed-in collector: `Add to deck` (a secondary link to `AddToDeck`, class `c-item__adddeck`, shown when the printing can be added to a deck), `Add a copy` (primary) and, with a Scryfall link, the `…` menu. A visitor sees none of the first two. The stats strip, Your copies and In decks are the page's body and the actions take no room from them (spec 071 decision 1). Below 640px of the page container the `Add to deck` link drops its icon and the row's gap is `var(--space-1)`, so the three controls stay on one line at 360px (spec 071 AC-1.5; the rule is in `additions.css`).
- **Stats** answer the player's question first, three across at every width (`c-stats c-stats--three`): Owned ("N printings"), In decks ("in N decks") and Free to use ("not in a deck"). Free to use is the copies you own minus the copies in any deck zone, Considering included. A proxy never counts in Owned, In decks or Free to use (the README's Decks section). Est. value waits for prices: when it returns, the strip is the plain four-up `c-stats` again (spec 057 decisions 7, 8). The three numbers are always shown, 0 included; In decks counts the decks that hold at least one owned copy, so a deck with only a proxy is not counted (spec 073 decision 3).
- **Your copies** are lots: one row per printing + finish + condition + language + location. A deck is a location, so copies in a deck appear here, the place written Deck › Zone (the README's Decks section). Each row has its own "…" menu (edit, move, remove); `Edit many` goes to bulk mode for this card's lots.
- **Printings** lists every known printing. Ones you don't own are muted with an `Add` ghost button, which makes this the fastest way to add a specific printing. The printing shown in the image is tagged `Shown`; clicking a row shows that printing's image.
- **In decks** is a full-width section after Printings, with Format legality below it. It is `CollectionTable`'s pattern (a `c-table` in `.c-collection`, numeric cells `is-num`): columns Deck (the deck's name as `TableItemLink` documents, its format muted beside it), Zone, Owned and Proxy. Owned counts the copies of the card in that zone and Proxy the proxies of the card in it, each across every printing, finish and condition; the Proxy column is always shown, with a muted dash for none; a zone with only a proxy has Owned 0 (spec 073 decisions 4 and 6). The count beside the heading reads "4 copies in 2 decks · 2 proxy" ("proxy" has no plural, as the deck pages say it; proxies only "2 proxy"; none, no count), and a card in no deck shows "This card isn't in any of your decks." with an "Add to deck" link when the printing can be added (spec 073 decision 5). When the section is narrower than 640px (a phone, or a laptop window with a narrow page column: the table's own container query) Zone folds under the deck name with the format (`c-table__sub`, "Modern · Main"), as in the other tables. The section adds three rules to `additions.css`, each scoped to `#in-decks` under the `(spec 073)` heading (spec 073 decision 10): a deck's name wraps at every width (`td:first-child`, `white-space:normal` and `overflow-wrap:anywhere`); below 640px of the page container the head wraps and the head count takes its own line (`.c-section__head` `flex-wrap:wrap`, `.c-section__count` `flex-basis:100%` and `white-space:normal`), as the deck pages' zone heads do, because the count's ellipsis cut "2 copies in 1 deck · 1 pr…" at 360px (AC-5.5); and the empty state's "Add to deck" link doesn't break across lines (`.c-empty a`, `white-space:nowrap`, AC-5.6). "Your copies" adds no rule: its Location cell takes the existing `c-table__place` class on a placed lot and its `c-table__place-name` span on every lot, spec 048's rules, so a 60-character zone label wraps there too (spec 073 decision 10).
- **Format legality**: `Legal` in `success` with a check; `Not legal` in `ink-muted` with a cross, never red, because not being legal in a format is information, not an error.
- The image column is sticky on desktop so the card stays in view while you scroll its data.

**Magic-specific rules**

- Mana cost uses the `ManaCost` pips (Wyrm's Hoard's own coloured circles with letters), never Wizards' mana symbols.
- Rarity is a word (Common, Uncommon, Rare, Mythic), never a set symbol or a rarity colour.
- Set codes and collector numbers are always `SET · number` in mono.
- The category chip reads "Magic: The Gathering", not just "Trading cards", on a card's own page.
- The image in this mock is a flat placeholder; prices and printings are illustrative.

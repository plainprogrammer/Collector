# AppHeader

The top bar on every page: logo, main navigation and the account menu; on phones, the logo mark, an add button and the account menu.

**Markup** — the consumer provides the nav links (with `aria-current="page"` on the current section), the collector's initial for the avatar, and the add link shown on phones.

```html
<header class="c-appbar" id="appbar" data-turbo-permanent>
  <a class="c-appbar__brand" href="/" aria-label="Wyrm's Hoard home">
    <span class="c-appbar__wordmark"><img class="c-logo--light" src="wyrms-hoard-mark.svg" alt=""><img class="c-logo--dark" src="wyrms-hoard-mark-reversed.svg" alt=""><span class="c-appbar__name">Wyrm's Hoard</span></span>
    <span class="c-appbar__mark"><img class="c-logo--light" src="wyrms-hoard-mark.svg" alt=""><img class="c-logo--dark" src="wyrms-hoard-mark-reversed.svg" alt=""></span>
  </a>
  <nav class="c-appbar__nav" aria-label="Main"><a href="/collection" aria-current="page">Collection</a>…</nav>
  <div class="c-appbar__actions">
    <a class="c-btn c-btn--primary c-btn--sm c-btn--icon c-appbar__add" href="/items/new" aria-label="Add items">…</a>
    <details class="c-menu"><summary class="c-avatar" aria-label="Account: James">J</summary>…</details>
  </div>
</header>
```

- Sections, in order for a collector: Collection, Decks, Search, Scan, Locations (spec 057 decision 6). Collectors will be able to choose and reorder them later; whatever they pick appears in the same order in the `TabBar` on phones, so the app has one navigation model at every width. Wishlist is planned.
- A collector's header links Collection, Decks, Search, Scan and Locations, in that order (spec 062 AC-4.1; Locations joined in spec 029). Decks is `link_to "Decks", decks_path`, current on the Decks, New deck, Rename and removal pages. At 640px, where the nav first appears, the five links share one line with the account menu, and `spec/system/design_system_deck_rules_spec.rb` measures the app's real header, not a clone of Collection's link, and still fails on a sixth link (spec 062 AC-4.2). A visitor's header on an open catalog has Search only, so no Decks link (spec 062 AC-4.9).
- The text wordmark (`TextWordmark`) needs more room than the old image: five links first fit beside it at a 737px viewport, and even four links don't fit at 640px. So the logo mark replaces it from 640px to 761px while the nav holds two or more links, and the text shows from 762px (spec 057 decision 19, changed by spec 092 decision 14, which supersedes spec 057 AC-1.6). The rule is `.c-appbar:has(.c-appbar__nav > :nth-child(2))`, so a collector's header shows the mark from 640px to 761px, and a visitor's one-link header keeps the text.
- The current section gets a 2px `brand` underline and `ink` text; the others are `ink-muted`.
- Profile, settings, import/export and sign-out live in the avatar menu, never in the main nav.
- The logo swaps light/dark with `data-theme`; the wordmark shows on wide screens, the mark alone on phones, and the mark also stands in from 640px to 761px while the nav holds two or more links (above).
- Below 640px (viewport) the nav hides, the mark replaces the wordmark and the icon-only `+` (`c-appbar__add`) appears; the page head's own buttons hide (except the Decks page's New deck, spec 060 decision 24).
- On a shared instance the avatar shows whose collection you are in.
- It is sticky at the top, 56px tall; anything else sticky sits below it.
- On detail pages (`c-appbar--detail`) phones show a back arrow (`c-appbar__back`) instead of the logo, and the `+` is left out because the page has its own primary action.

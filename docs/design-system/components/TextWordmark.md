# TextWordmark

The application's name in the header: the logo mark beside "Wyrm's Hoard" set as live text in the display face, so the name is real text that scales, translates and is read by assistive technology, not a picture of letters (spec 092 decisions 6 and 14).

**Markup** — shared by `AppHeader`, `VisitorHeader` and `AuthPage` through `layouts/appbar_logos` and `layouts/brand_appbar`. The second span is the mark alone, shown where the text has no room.

```html
<span class="c-appbar__wordmark"><img class="c-logo--light" src="wyrms-hoard-mark.svg" alt=""><img class="c-logo--dark" src="wyrms-hoard-mark-reversed.svg" alt=""><span class="c-appbar__name">Wyrm's Hoard</span></span>
<span class="c-appbar__mark"><img class="c-logo--light" src="wyrms-hoard-mark.svg" alt=""><img class="c-logo--dark" src="wyrms-hoard-mark-reversed.svg" alt=""></span>
```

**Classes** — in `additions.css`:

- `c-appbar__wordmark`: an inline flex row, the mark and the name `space-2` apart.
- `c-appbar__name`: the name, `font:600 20px/28px var(--font-display)` (`.type-heading`'s step, the closest to the 32px mark), in the `ink` token, which switches with the theme, so no reversed variant exists; it never wraps.

**Swap points** — the text shows on wide screens and the mark alone replaces it below them:

- Below 640px the phone rule (`components.css`) hides the text for every header.
- From 640px to 761px a header whose nav holds two or more links shows the mark alone (`additions.css`). The text first fits beside five links at a 737px viewport and is 180.6px wide with its mark; 762px leaves 25px of room. Even four links don't fit with the text at 640px, so the rule doesn't count links beyond the second.
- The brand app bar (sign-in, first run, the licences page) has no nav, and the visitor's header has one link, so both show the text from 640px.

**Accessibility** — the header's link carries the accessible name ("Wyrm's Hoard home", or "Wyrm's Hoard search" for a visitor), so every image's `alt` is empty and the text isn't read twice. The brand app bar has no link: the text names the brand, and the mark alone carries the name in its `alt` ("Wyrm's Hoard") where the text is hidden. `spec/system/design_system_deck_rules_spec.rb` and `spec/system/app_bar_headers_spec.rb` measure the swap points and that no header overflows at 320px and 360px.

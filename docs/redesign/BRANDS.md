# Two products, one design (D-1810)

The redesign is shared code. What differs between the two products is **data**: the theme the server sends
(`GET /api/v1/theme/{platform}`), the theme defaults in the app, and the platform settings (country, currency, payment
gateway, time zone). Widgets read roles from `context.colors` and the area tokens; they never name a product.

## NextBrain palette: petrol + orange (D-1910)

The owner's palette "P1 Petrol + orange" (2026-11-29) replaced the green + gold one of D-1810 (the logo is redrawn in
the same two colours). The seeds are petrol `#0E5E6B` and orange `#FF8A2B`; the roles below are set by hand or derived
by `tool/redesign/kit_palette.py` (`--check`: 0 under the floor). Mapping onto the design's roles (DESIGN_SYSTEM.md §1.4):

| Kit role (`kit.brand.*`) | NextBrain | Use |
|---|---|---|
| `primary` | `#0E5E6B` (tint `#DDE8EA`, ink `#0E5E6B`; white 7.4:1) | links, primary, the field's start |
| `ink` | `#0A4652` | text on light, the field's middle stop, the phone top bar, the sidebar's end |
| `deep` | `#052A33` | hero / field end stop, the forward button's text |
| `partner` | `#0A4652` | gradient partner and focus ring |
| `warm` | `#FF8A2B` (tint `#FFEFE1`, ink `#A4591C`) | next step, warm highlight; white never sits on it |
| `hot` | `#B1601E`; button `hot_a` `#FFA45A` → `hot_b` `#FF8A2B`, text `#052A33` (6.4:1) | the forward button (orange with deep petrol text) |
| `warm_on_dark` | `#FFBD7A` (from `#FFB870`, lifted to 4.5:1 on the `#0E5E6B` stop) | the kicker and the squiggle on the home, me and admin heroes, light and dark (the teacher's purple hero draws them in the on-hero ink) |
| home, me and admin heroes | `#0E5E6B` → `#0A4652` → `#052A33` (radial, the field's own stops) | dark mode: `hero_dark_a` `#0B4B56` → `hero_dark_mid` `#083A43` → `deep_dark` `#042228` (`KitColors.field`) |
| `page` / card / `text` / `muted` | `#F4F8F8` / `#FFFFFF` / `#0D2328` (15:1) / `#4F6468` (5.8:1) | 60 % neutral |
| on-hero | `#FFFFFF` / `#E3F0F1` | 4.5:1 or more on every hero stop |
| dark page / card / text | `#071417` / `#0F2125` / `#EAF3F4` | the petrol night (D-650's neutral grey before) |
| `primary_ink_dark` | `#5FB3C0` (6.9:1 on the dark card) | rings, bars and brand marks on a dark card: a petrol under 3:1 there gives way to it (`KitSet.mark`) |
| `status.live` | `#C94F14` (`live_fill` `#C74E14`) | the live card (white text, the action pill's text in the primary ink) |
| role `parent` | `#2F6FD0` / `#3DA5FF` | blue: its old teal read as the petrol brand |

These are copied into `lib/config/theme/kit_palette_defaults.dart`, `AppTheme` (`app_theme.dart`) and the back's
`features/platform/theme_kit_defaults.py` / `theme_presets.py` (`kit_default`); back migration `0191` moves a server
whose green default was never edited. **Mint:** the shared `#19C29B` again (D-1810 had moved it to hue 174 beside the
green; at 174 it now sat next to the petrol).

Shared in both products (functional colours, not brand): the six student area accents (sun, mint, grape, pink, lime,
sky), the subject colours, and the status colours (live coral, success mint, warning sun, locked, error). Where an
area accent clashes with NextBrain's brand colour, the kit may shift it, recording the choice here.

## Downstream product palette

The reference design's own values (DESIGN_SYSTEM.md §1.4). They live only in the downstream repository's theme
defaults and server seed, applied by its sync identity step. Never written here.

## Market data

| | NextBrain default | Downstream default |
|---|---|---|
| Country | Egypt | Saudi Arabia |
| Time zone | Africa/Cairo | Asia/Riyadh |
| Currency | EGP | SAR |
| Gateway | Paymob | Moyasar |

Both accept users from any country (RULES.md §3). Saudi-only items (مدى, STC Pay, قدرات / تحصيلي, ١٥٪ VAT) show
when the country is Saudi Arabia, in either product.

## Copy

The approved Arabic copy is used as written in both products. Owner question (open, REPORT.md): should NextBrain get
an Egyptian-dialect variant? Until answered, the approved copy stands, and dialect-heavy strings are listed in
`docs/redesign/strings/dialect.md` so a variant can be added later without hunting.

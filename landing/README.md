# Alfaheem landing site

The public, static landing site of https://alfheemacademy.com (Arabic first, English too). It is
**not** Flutter: Astro with static output, no client framework, one small vanilla TypeScript script.
The Flutter web app lives under `/app/`.

## Run

```bash
cd landing
npm ci
npm run dev        # http://localhost:4321/ar/
npm run build      # -> dist/
npm run preview
npm run assets     # regenerates the committed logo / favicon / og.png from ../assets/images (needs sharp)
```

Production build (atomic swap, keeps `dist-prev/` for rollback, uses Docker when node is missing):
`scripts/build_landing.sh`. `LANDING_API_ORIGIN=https://alfheemacademy.com` bakes the public stats and
subject options in at build time (optional; a failed fetch never fails the build). Without it the
page fetches them in the browser and shows "—" until they arrive.

## URL map (nginx)

| URL | Source |
| --- | --- |
| `/` | `dist/index.html`: language chooser. First forwards legacy app URLs (`#/…` hash, installed PWA) to `/app/`, then redirects to `/ar/` or `/en/` (saved choice, else browser language, else Arabic) |
| `/ar/`, `/en/` | the main landing (landing v2): `src/components/Landing.astro` draws `PersonaPage` with `who="all"` (course showcase, the four entry cards incl. institutions, the course finder over `/options` + `/match`, numbers, features, the institutions band, steps, subjects, reviews, FAQ + FAQPage JSON-LD); the `#/` hash forward is also in their `<head>` |
| `/privacy/`, `/terms/` | the Privacy policy / Terms of service in English (`src/components/LegalPage.astro`, D-308): the URLs given to Google's OAuth verification and the stores, real HTML |
| `/ar/privacy/`, `/en/privacy/`, `/ar/terms/`, `/en/terms/` | the same pages per language. Text: `src/content/legal/*.json`, a copy of the backend's `data/legal/` (`back/scripts/contract/export_legal.py --front <front>`); with `LANDING_API_ORIGIN` the build reads the live, possibly edited text |
| `/ar/students/`, `/ar/parents/`, `/ar/teachers/` and the `/en/` twins | the persona pages of the redesign (phase 7, `src/components/PersonaPage.astro` + `src/scripts/persona.ts`, copy in `src/i18n/personas.ts`, notes in `docs/redesign/strings/landing.md`): course showcase from `/highlights`, grades and subjects from `/options`, counts from `/stats`, the teacher demand card from `/api/api/v1/public/teacher-demand` (hidden unless it answers `available: true`). No invented number is ever shown |
| `/ar/download/`, `/en/download/` | the downloads page (`src/components/DownloadPage.astro` + `src/scripts/download.ts`): reads `/releases/releases.json` (the manifest the app reads, D-137) in the browser, recommends this device's file, lists version / size / date / SHA-256 per file, "coming soon" for a platform with no entry, an "unavailable" state when the manifest cannot be read; install guides are static HTML |
| `/sitemap.xml`, `/robots.txt`, `/og.png`, icons | `public/` |
| `/app/…` | the Flutter web build (login, explore, register, start/institution) |
| `/api/api/v1/public/landing/{stats,options,match,highlights,teachers,content}` | backend, same origin, plain `fetch`, 4 s timeout, fails soft. On another host (Firebase Hosting) set `PUBLIC_LANDING_API_BASE=https://alfheemacademy.com` at build time (absolute origin, no trailing slash) so every landing call goes there; `/app/...` links stay relative |

## Where content lives

- Text: `src/i18n/personas.ts` (the main page `persona.all` and the three persona pages, polite standard Arabic + English, `enP` typed against `arP`); `src/i18n/ar.ts` / `en.ts` keep the site title, description and the root chooser.
- Site origin, app path, API prefix: `src/config.ts`. The sitemap is `public/sitemap.xml` (edit by hand if a URL is added).
- Colors: ONE file, `src/styles/brand.css` (the theme defaults and the brand kit `--k-*`: hero field, buttons, accents, the always-light mock-ups), over which `src/theme/ActiveTheme.astro` paints the live theme (D-949, defaults in `src/theme/theme-default.json`). Logo: `src/assets/logo_mark.png` + the icons in `public/` (`npm run assets`). A downstream product swaps exactly these files (plus the name strings). Logical properties only, so one stylesheet serves RTL and LTR.
- Fonts are self-hosted through `@fontsource` (IBM Plex Sans Arabic on `/ar/`, Inter on `/en/`), no third-party request.
- Showcase, numbers, finder, grade / demand pickers, subjects marquee, reviews: `src/scripts/persona.ts` (every call through `src/scripts/api.ts`: 4 s timeout, fails soft, 429 back-off).

## The super admin's landing editor

`/ar/` and `/en/` read `GET /public/landing/content` (`src/content/landing-content.js`, inlined): the hero's title, text,
button and where it leads, the order of `numbers, teachers, subjects, reviews, faq, app` and which of them show. The
page is held back for at most 1.2 s while it asks, so no other words flash; on a failure the last known content, else
the built-in words, show. An untouched server default keeps the page's own words and order.

## Testimonials

`src/content/testimonials.json` ships as `[]` and the section is not rendered while it is empty.
Shape of an entry: `{ "name", "role_ar", "role_en", "quote_ar", "quote_en" }`. Add only real,
permitted quotes. See `src/content/README.md`.

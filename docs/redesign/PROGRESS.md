# Redesign progress

Statuses: todo / doing / done / verified. On a resume, continue from the first line that is not done.

| # | Task | Status |
|---|---|---|
| 0.1 | PARITY_TABLE.md built from routes, features, features guide, kill switches and SCREENS.md | done |
| 0.2 | Design screens mapped to Flutter files and routes (SCREEN_MAP.md; groups and order in PHASE_PLAN.md) | done |
| 0.3 | BACKEND.md items checked against ../back (BACKEND_STATUS.md) | done |
| 0.4 | Sync decision: built in NextBrain, synced downstream, palette per product (D-1810 here, and in the downstream repository) | done |
| 0.6 | Phase 0 docs ported to NextBrain (brand-neutral), BRANDS.md (NextBrain palette from the logo) | done |
| 0.5 | Reference screenshots (D:/platform/redesign-ref/ref/, 1140 PNGs, 0 failures; rerun: tool/redesign/ref_shots.mjs) | done |
| 1a | Kit spec (KIT_SPEC.md, palette from the logo, contrast table) | done |
| 1b | Kit build (rd/kit + rd/kit-shell + rd/kit-back 0135: tokens, theme seed, motion M1-M16, components, shells, gallery, tests) | done (merged) |
| B1 | Backend WP5 international + WP7 child code (0130, 0131) | done (merged back feature/redesign) |
| B2 | Backend WP6 booking/groups + WP12 centres (0140) | done (merged) |
| B3 | Backend WP1-3 privacy (live room, payloads, course chat; D-1950) | done (merged) |
| B4 | Backend WP4 nicknames, WP10 notebook, WP11 meetings/bot (0150, 0151) | done (merged) |
| B5 | Backend WP8 payments per country + WP9 teacher demand (0160-0162) | done (merged; head 0162; 6 suites = 688 checks green) |
| B6 | Demand card subject keys + front contract snapshot refresh (rd/demand-key) | done |
| 2 | Student | done: S-A, S-B, S-C, S-D merged. Owed: S-A bodies of categories/journey/recs/guest search/guest live/legal; back `price_label`/`outcomes` on /public/share; guide entry n_notebook (course.notebook) |
| 3 | Booking and subject flow | done (rd/bk merged). Owner Qs: a booking does not enrol in the course; bank transfer hidden in booking; no map picker; no OTP sign-in in 4ب |
| 4 | Parent (incl. child code login) | done (rd/pa merged). Owed: WP13 parent payments/invoices per child (backend), parent booking for a child (owner Q), calendar filter by child |
| 5 | Teacher | done (T1, T2, T2b merged). Owner Qs: QR scan by students; "أضف مواد للحصة" route; no assistant-add API |
| 6 | Admin and super admin | done (A1, A2 merged). Owner Qs: publish queue, audit log, roles editor (no backend) |
| 7 | Landing (persona pages; rd/landing merged) | done (visual verify in phase 9) |
| 8 | International pass | done (rd/intl + back rd/be-fix merged) |
| 9 | Final check and REPORT.md | doing: audit fixes merged, REPORT.md written; CI test fixes on rd/fx-tests (_wt/rd-int); then Alfaheem sync |

## Resume point (2026-11-28)

- NextBrain: everything merged on `feature/redesign` = `test` (front 19c852cd, back 714259e5); test env https://nextbrain.site/app-test/ updated to that.
- Alfaheem: synced to those heads and pushed on its `feature/redesign` (front da782e95, back 23901403); its seed switches the live theme to the blue kit once at the next deploy (marker `alfaheem.kit_theme_applied`).
- Nothing running. Next only on owner request: merge to production + deploy (both products), or more changes.
- Nothing on production/main, nothing deployed to production. Owner questions left: REPORT.md section 4 "Still open".

## 2026-11-29/30 — D-1900 v6–v8 + D-1910 rebrand (on feature/redesign, deployed to test only)
- v6/v7: open head keeps the bar's A3 edge; personal home edge to edge; top-bar tools full size (search ≥ 150 px).
- v8: card pages' green heads run edge to edge (AppPageBleedRoom); subject book half-width on phones, ≤ 400 on web, opens in place; floating phone bar that hides/shows on scroll (YouTube).
- D-1910: palette petrol #0E5E6B + orange #FF8A2B (kit generator tool/redesign/kit_palette.py), live #C94F14, parent blue, dark primary ink light petrol + primaryFill; new logo nb∞y (assets, icons, splash, web, landing, og card); backend kit defaults + exports + migration 0191 (rd-back).
- Test env: front d673d5ef, back f1c74ee8; the test DB theme was moved from the 0191 draft to the final values by hand (test only).
- Owed: production merge + deploy on the owner's explicit OK (runs 0191 and deploys the landing); store listings + Firebase console icon (owner).

### D-1920: flat heroes (2026-11-30)
- Owner chose option 3 (solid #13707E) over the gradient.
- Status: done, on the test env (front 8cc3591d, back c1f5b7d6, migration 0192); production waits for the owner.
- Field, heroes, dark cards and buttons are flat.
- Area heroes sit on their own colour at 6:1.
- Glass thins to keep AA.

- 2026-11-30 D-1921..1923 (owner round after prod): white band on tab pages fixed, kid code moved to register, login
  tidied, faster sign-in. Front only, no migration. On feature/redesign + test; production push waits for the owner.
- 2026-11-30 D-1928 (owner round): inward phone bar, coloured advanced rows, org account subscription on the course
  page, profile cards' semantics tap. Owner said "ارفع على الحقيقي": production merge + deploy in this round.
- 2026-12-01 D-1929 (owner round): login warm-up removed, course cards open the course, 3D book turn on the left,
  rated courses open again (live bug). Owner asked for production in the round before; this round deploys to test first.
- 2026-12-01 D-1930: home-first gate + one home for org students; owner asked for production.
- 2026-12-01 D-1931: head loops parked (idle home was ~2 fps at 4x CPU) + own profile without username; owner asked for production.

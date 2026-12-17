# Gov-org Phase 9 — B3 Procurement and Warehouses (notes)

Branch `feature/gov-org-p9` in both repositories (`_wt/gov-p9`). Alembic `0246` (down `0243`). Decisions D-2640 – D-2646
(back `docs/DECISIONS.md`). Strings: one `gov.pw_*` block at the end of `assets/translation.json`.

## Done

- **Back**
  - 22 `govorg_prw_*` tables (`data/govorg_prw_models.py`, migration 0246 with RLS). There was no owner for stock, custody, procurement or assets before this phase.
  - Pure rules in `features/org/govorg/prw/rules.py`: thresholds, the method advisor, committees, the low-value room, the matrix, offer ranking, deductions, the fiscal year, shelf level, stagnant items, waivers, the loss checklist, the ack stage and handover dates.
  - `prw/stock.py`:
    - warehouses and shelves;
    - a moves-only ledger with reversal;
    - yearly voucher serials;
    - receipts with inspection;
    - issues (partial issue allowed);
    - custody with acknowledgement, transfers, handovers, stocktakes (client-id dedupe), losses, disposals and stagnant items;
    - assets with a public QR card;
    - the home and KPIs.
  - `prw/procure.py`:
    - needs with the stores-first check;
    - the basket, plans, cases, the budget light and method approval with a rule snapshot;
    - committees and sessions;
    - suppliers, offers, award, complaints, the order, and receipt back into the case.
  - Router `/api/v1/org/orgs/{id}/govorg/prw/*`, plus the public `GET /api/v1/public/govorg/assets/{org}/{token}`.
  - 10 request types (`data/govorg_seed/prw.json`), 14 `b3.*` settings, confirm items B3-12-1…11, and the feature guide entry `gov_org_warehouses`.
- **Front**
  - `go_prw_models.dart`, `go_prw_api.dart` and `go_prw_pages.dart`: home, issue queue, shelves, custody tabs, «عهدتي», asset card, public asset card, stocktakes, receipts, disposals and stagnant items, the needs basket, and the case stepper with the method advisor and offers.
  - Unit cards on the Warehouses and Procurement units, «عهدتي» on the gov home, and the public route `/gov/asset/<org>/<token>` in `main.dart`.
- **Tests**
  - Back `tests/org_v2/e2e_govorg_prw.py` (SQLite): pure rules, PRW-AC1 – AC22, E2E-6, E2E-7 and E2E-12, Person 360, the tick, authorization and register rows.
  - Front `test/org/govorg_phase9_test.dart`.

## Decisions

D-2640 tables and the Space as location · D-2641 moves-only ledger + reversal · D-2642 opening count gate + handover
count · D-2643 effective-dated thresholds with a snapshot on the case · D-2644 Finance / HR seams · D-2645 committees as
member lists · D-2646 the clearance, Person 360 and submit-hook registries.

## Deviations

- Committees are member lists on the case and receipt (not `adhoc_committee` Units with Council sessions), see Q-P9-2.
- An `in_stock` asset has no Space: the warehouse is its location. A Space item is created when the asset goes into custody in a room.
- The low-value yearly cap counts only the cases that carry the `low_value_purchase` method.
- The front is partial in these places; the server routes behind them exist and pass the e2e:
  - the receive wizard (committee decision, deductions) and the offline device storage for counts;
  - the thresholds, matrix and controllers settings screen;
  - the KPI report page (the home hides the «التقارير» tile);
  - committee sessions, supplier management, and the award / complaint / order actions on a case.
- Tile labels and the "today" lines are drawn from the front strings: the server sends Arabic only.

## Seams for other phases

- `procure.FINANCE_PROVIDERS` (open_spend / commitment / release) and `stock.PAYMENT_PROVIDERS` belong to Phase 8 (Finance). Until it lands, the commitment number is typed by hand.
- `stock.HR_EVENT_PROVIDERS` belongs to Phase 8 (HR events: leave, transfer, end of service).
- `engine.CLEARANCE_PROVIDERS["warehouses_custody"]` answers the custody line. The library line stays manual until Phase 10 (E2E-12 passes with it manual).
- `people.EXTRA_SECTIONS["custody"]` puts the custody section in Person 360.

## Questions

- Q-P9-1: an approved `equipment_need` does not create a `need_request` by itself, because the engine has no completion hook. Should it?
- Q-P9-2: should committees become `adhoc_committee` Units with Council sessions, instead of member lists?
- Q-P9-3: the Phase 6 Q-39 "missing item" flag is still not turned into a Warehouses request.

## Review (2026-12-16, back D-2647 – D-2653)

Fixed in back:
- High: a receipt checked only posted quantities, so two provisional receipts could together exceed the order, and inspection could accept more than was delivered. Now checked against what is still owed, with a re-check on posting under a row lock (D-2648).
- High: `fulfil` took any quantity, which could exceed the request or be negative. An award took any `offer_id`, which could belong to another case or org, and the order then failed with a 500. The order's own lines could exceed the awarded offer. Duplicate `line_ids` summed the estimate twice. All refused now (D-2648).
- Medium: migration 0246's downgrade dropped tables that hold rows. It now refuses (D-2647).
- Medium: PRW-R20 says the purchaser may not chair the inspection. Now refused as `buyer_is_chair` (D-2649).
- Medium: malformed numbers returned a 500. They now return 422 `invalid_input` (D-2652). The public QR card was not rate limited. It now allows 60 a minute per caller (D-2653).
- Q-P9-1: `engine.COMPLETION_HOOKS`. An approved `equipment_need` opens a DRAFT `need_request` (D-2650).
- Q-P9-3: a missing or unlisted flag opens a DRAFT `loss_damage_report` or `asset_correction`, linked to the Space (D-2651).
- Q-P9-2: committees stay member lists. Left for integration.

For the front:
- `PUT …/sp/items/{id}` now returns `draft_request_id`. Open that draft.
- Show the new codes: `invalid_input`, `buyer_is_chair`, `accepted_above_delivered`, `qty_above_request`, `qty_above_award`, `offer_invalid`, `asset_qr_rate_limited`.

Open (integration):
- Submitting a draft `need_request` through the generic engine does not create a `GovPrwNeed`.
- Reversing an addition voucher does not lower the order's `received`.

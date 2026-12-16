# Gov-org Phase 8 — B1 Staff affairs + B2 Financial affairs (notes)

Branch `feature/gov-org-p8`. Back: migration `0245` (down `0243`), 26 `govorg_*` tables (`data/govorg_hr_fin_models.py`), decisions D-2620 – D-2639 in back `docs/DECISIONS.md`, contract in back `FLUTTER_API_CHANGES.md` («Gov-org Phase 8»).

## Done

- Back B1 (`features/org/govorg/staff/`, router `/govorg/hr`): staff records (status only by decision), CareerDecisions (append-only, correction supersedes), leave cards, the leave checks and request on the engine (balance on `STATUS_HOOKS`, substitute → A2 Substitute + Position absence), start / return declarations, overstay → absence → end-of-service case, promotion cases with the ring and stages, the external-file board (`EXTERNAL_REPLY_HOOKS`, follow-up every 15 working days), deadline radar (degree clocks, retirement, emeritus 90 days before, promotion), status statement as an OfficialDocument, perf reports, sanctions with erasure, attendance sheets, team calendar, ledger and carry-over, 36 request types (`staff.json`).
- Back B2 (`features/org/govorg/finance/`, router `/govorg/fin`): desks, fiscal years and tree import, wallets with shares and receipts, lines with derived layers and the light, adjustments by decision only (reversal to correct), authority limits, the spend-file journey (commit → approve → review → accounting unit with the 15-day clock → order → paid with the official reference; return / resubmit, refuse / override), advances (one open, overdue blocks, settlement), entitlement cards and sheets (caps across sheets), pay profile (logged), fees (schedules, charges, the financial Hold, plans, reliefs, refunds), reconciliation, year close + rollover, overview, jars, journey, Dean's money page, my dues, 13 request types (`finance.json`).
- Engine: `STATUS_HOOKS`, `EXTERNAL_REPLY_HOOKS`, `FEE_HOOKS`; `people.SECTION_PROVIDERS` (Person 360 «المسار الوظيفي», «الموقف المالي»); the `financial_affairs` clearance line now asks finance (`provider: finance`).
- Settings: 46 `b1.*` / `b2.*`, confirm items B1-12-1 … 11 and B2-12-1 … 8.
- Front (`lib/features/org/govorg/go_hr_*`, `go_fin_*`): «خدماتي الوظيفية» with leave cards and declarations, the leave wizard (check then send), Career Road, staff registry, the desk (files at the university + radar); finance overview, jars, journey, spend file with the server's actions, advances, my dues, reconciliations, the Dean's money page. Entries on the home (all staff; Dean page for leaders) and on the unit pages. 137 `gov.hr_*` / `gov.fin_*` strings (one block).
- Tests: back `tests/org_v2/e2e_govorg_staff.py` (263 checks) and `e2e_govorg_finance.py` (358 checks), SQLite; regressions requests 257, students 271, spaces 381, structure 263 all pass. Front `test/org/govorg_phase8_test.dart`.

## Acceptance covered

HR-AC1 – AC22, FIN-AC1 – AC16, E2E-4 (annual leave with the substitute handshake → balance, A2 Substitute, timetable leave provider, Control seam, Position absence), E2E-5 (promotion file → granted with the decision, rank and Career Road).

## Deviations (conservative readings)

- D-2623: `on_leave` is set by the start declaration of a leave of 30 days or more, not by a separate CareerDecision.
- D-2624: a second sabbatical of a department and year is blocked (409) at the move to approved; the request waits.
- D-2625: promotion stages are the case's own state machine; referral numbers live in the history refs.
- D-2626: a department head's own step H goes to the Dean.
- D-2635: `approve` → `approved`; `to_review` from `approved` or `executing` (nothing procured skips execution).
- D-2637: the financial Hold blocks only `late_registration`.
- D-2639: large amount settings are text (the int setting caps at 10000).

## Seams left for other phases

- Phase 7 (Control): `features.org.govorg.staff.service.on_leave(db, org, uid, day)`; `finance.service.CONTROL_DAYS_PROVIDERS` feeds the exam-work card (manual rows until then).
- Phase 9 (Procurement): the spend file's `execute` action (refs order / invoice / inspection / addition) is the hook; by hand until then (D1.6 b).
- Phase 10 (Postgraduate): `finance.service.DEFENCE_PROVIDERS` feeds the supervision and examination sheets.
- Any request type may set `fees_required` + `fee_item` to raise a charge through `FEE_HOOKS`; no seeded type does yet.

## Questions

- Q-P8-1: Should the `financial` Hold also block other request types (enrolment certificates, transcripts)? Built: only `late_registration`.
- Q-P8-2: Is `on_leave` meant to need its own CareerDecision for long leaves? Built: the start declaration sets it.
- Q-P8-3: The advance MoF threshold (16000 EGP) and the 30-day settlement period are seeded defaults awaiting confirmation (B2-12-3).

## Gaps

- Front: no screens yet for wallets, entitlement cards / sheets, fee schedules and charges, limits, decisions entry, promotion case moves, perf reports, attendance sheets and the ledger; the back routes exist and are covered by the e2e. The overview tiles without a page show a notice.
- Overstay / overdue / clock alerts run on `POST /hr/tick` and `POST /fin/tick`; no scheduler is wired yet (same as earlier phases).
- No Postgres check was run (per the brief); the migration follows the 0243 pattern (create + RLS on Postgres).

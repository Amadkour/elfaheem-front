# Gov-org Phase 11 — notes (B9: student life, clinic, alumni, training, community, green office, crisis, protected support)

Branch `feature/gov-org-p11` (front `_wt/gov-p11`, back `_wt/gov-p11`), cut after Phase 6. Run in parallel with Phases
7, 8, 9, 10, 12; the integrator re-chains the Alembic revision and merges the shared seed files.

## Done

| Step | What |
|---|---|
| 11.1 | Back models `data/govorg_slc_models.py` (19 `govorg_slc_*` tables) + revision **`0248`** (down `0243`, RLS like 0243) |
| 11.2 | Back `features/org/govorg/student_life/rules.py` (pure: elections, candidacy art. 324, absences, sign-up blockers, pre-check, research diff, union fee, device split, training grade, alumni aggregates, green scoreboard, risk score, merge window, arrangements text) |
| 11.3 | Back `student_life/service.py` + `api/govorg_slc_router.py` (`/govorg/slc`) + `api/govorg_slc_public_router.py` (`/public/govorg/slc/{org}`); `main.py` includes both |
| 11.4 | Bundle `data/govorg_seed/student_life.json` (24 B9 request types + guide text; `rtypes.UNIT_BUNDLES` gains it); 18 `b9.*` settings + confirm items B9-12-1 … 10 in `settings.json` |
| 11.5 | `engine.VAULT_DOC_READERS` + `_docs_for`: a `vault` document of a request is masked for all but the applicant and the clinic (closes Q-30, E2E-9) |
| 11.6 | Real providers: clinic exam result → the Phase 4 student-file `medical` flag (`medical_source: clinic`, E2E-2); the active EmergencyPlan answers Phase 6 `EMERGENCY_PROVIDERS` |
| 11.7 | e2e `tests/org_v2/e2e_govorg_student_life.py`: **389 checks pass** (SQLite). Regression: `e2e_govorg_students.py` 271, `e2e_govorg_requests.py` 257 pass |
| 11.8 | Docs: back `docs/DECISIONS.md` D-2680 – D-2688, `FLUTTER_API_CHANGES.md`, `data/app_features_guide.json` (`gov_org_student_life`); front `test/contract/api_paths.json` regenerated |
| 11.9 | Front `go_slc_models.dart`, `go_slc_api.dart`, `go_slc_pages.dart`; home (`GoSlcHomeCards`: red «بلاغ طارئ» tile, Health Card, activities, confidential report + follow-up) and unit tiles (`goSlcUnitCards`); 224 `gov.slc_*` strings (one block); `test/org/govorg_phase11_test.dart` |

## Acceptance covered (back e2e)

SLC-AC1 – AC18 all; E2E-2 (clinic step real: fitness flag reaches Student Affairs; the fee step is Phase 8's), E2E-9
(the report masked for Student Affairs, read by the clinic, only `supported` written; Control gets outcome / exams /
decision number), E2E-13 (anonymous report + code, vault 404 for the Org Admin and the Dean, no break-glass on the
case; Dean break-glass on a clinic record: reason, 24 h, clinic head + DPO + student told, in the access log). Flag
off (403 / public 404), other organization, outsider refusals.

## Decisions (back `docs/DECISIONS.md`)

D-2680 one module · D-2681 `vault` units by direct membership only (`strict_in`, not `engine.is_head`, which answers
for the Dean's org-wide bundle) · D-2682 clinic break-glass = Dean only, never on a ConfidentialCase · D-2683 masked
vault documents · D-2684 confidential cases and incidents have no engine request · D-2685 solidarity decision needs a
session reference · D-2686 training weights 30/30/20/20 · D-2687 providers · D-2688 left for later.

## Deviations

- The community plan is stored as a Phase 6 `GovPlan` (kind `community`) with initiative rows (D1.1: one plan owner).
- Exam accommodation evidence is kept in the protected profile, not attached to the `exam_accommodation` request (the
  request carries no document, so no handler can read it).
- Solidarity Session is a typed reference, not yet a Phase 3 council Session (Q-P11-2).

## Seams / stubs for other phases

| Interface | Provider phase | Fallback in use |
|---|---|---|
| `student_life.service.FEE_OFFSET_PROVIDERS` fn(db, org, user_id, amount, ref) → order ref | 8 (Finance) | the student file `fees_relief` flag with proof «دعم تكافل …» + an order row in `settings.gov_org.slc.fee_orders`, Financial Affairs head told |
| `RESULT_FACT_PROVIDERS` fn(db, org, user_id) → {failed_courses, credit_hours} | 7 (Control) | failed-courses condition `skipped` unless credit hours; the signed declaration covers the rest |
| `SEATING_PRINTED_PROVIDERS` fn(db, org) → bool | 7 (Examinations) | `POST /slc/support/seating_printed` by Examinations / Control |
| `MEDICAL_FITNESS_HOOKS` fn(db, org, user_id, fit) | any consumer | — (the Phase 4 flag is written directly) |
| `/slc/excuses/{id}/outcome` (Control's view of an excuse) | 7 consumes it | — |
| `/slc/support/arrangements` (Examinations' arrangements list + urgent tasks) | 7 consumes it | — |
| Agreements `kind = academic` | 10 (Cultural Relations) uses the same entity | — |

## Questions (non-blocking, conservative reading taken)

- **Q-P11-1** B9 gives clinic break-glass to the Dean only; A2 also allows Vice Deans and the DPO. Implemented: Dean
  (acting Dean included) only. Confirm.
- **Q-P11-2** The solidarity committee should be a `committee` Unit under Youth Welfare with Phase 3 Sessions (quorum,
  minutes); today the decision requires a session reference only.
- **Q-P11-3** Training grade weights are fixed in code (30/30/20/20); a TrainingCycle editor is not built.
- **Q-P11-4** The public confidential-report intake reuses the guest device limit of the request engine (it counts
  guest requests, not cases); a per-device case limit may be wanted.
- **Q-P11-5** Union fee split (SLC-R6) is a pure rule + settings only; feeding ActivityBudget waits for Phase 8.

## Gaps (not in any SLC acceptance criterion)

Job postings, survey campaigns (Quality, Phase 12), the evidence pack, the printable documents of B9 §9, the
solidarity session screen «one application at a time» (the name-hidden list is there), event wizard UI (create is API
only), election objections workflow (`election_objection` type is seeded), drill log UI, risk matrix UI, partner
admin UI. Front: no browser run; layout harness only.

## Review (2026-12-16, back a899a2e2, D-2689 – D-2695)

| Sev | Finding | Fixed |
|---|---|---|
| High | 0248 downgrade dropped tables with rows | yes, D-2689 (`refuse_downgrade_if_rows`) |
| High | `/public/govorg/slc` not rate-limited: GET/reply/host link unlimited; the case intake's `guest_limits` counted guest requests, never cases | yes, D-2694 (60/h per address, 5 reports/h per address+device, shared `auth_attempts`) |
| High | the exam-excuse medical report reached anyone through the older governance item routes / export (`items.py` `attachments`) | yes, D-2695 (masked) |
| Med | Q-P11-1: break-glass Dean only | yes, D-2691 (Dean, Vice Deans, DPO; reason; `expires_at`, 1 – 72 h) |
| Med | clinic card/exam/record accepted any user id (created cards for outsiders) | yes, D-2692 (404) |
| Med | `int()`/`float()` on bodies → 500 (11 places, public host link too) | yes, D-2690 (422 `number_invalid`) |
| Low | Q-P11-3 weights in code | yes, D-2693 (`b9.training_weight_*`) |

Checked, fine: case/accommodation ACL lists, 404 for hidden vault records, neutral notifications, Dean/admin see clinic counts only, student-file flag = fitness only, RLS policies on all 19 tables, flag gating via `gov_org_ctx`/`_org`.

Front owed: show 429 `rate_limited` on the public report/follow pages; `can_break_glass` now true for Vice Deans and the DPO; handle 422 `number_invalid {field}`.

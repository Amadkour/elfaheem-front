# Gov-org Phase 12 — quality, legal, data protection and leadership views (notes for the integrator)

Branch `feature/gov-org-p12` in both repositories (cut from `feature/gov-org` after Phase 6). Run in parallel with
Phases 7–11; nothing here is in `PROGRESS.md` / `OPEN_QUESTIONS.md` yet — fold these notes in at the merge.

## Done

| Step | Back | Front |
|---|---|---|
| Tables (additive, RLS) | `data/govorg_ov_models.py`, revision **`0249`** (down `0243`: re-chain after 7–11) | — |
| Pure rules | `features/org/govorg/quality/rules.py` (course-file / action / case / breach chains, survey threshold, REQ-R29/R30 gate, clocks, retention, buckets, percentiles) | — |
| Quality (A2 §4.9, screen 17) | `quality/service.py`: standards import (+ starter `data/govorg_seed/quality.json`), shelf, pin / upload / approve evidence, EvidenceRules + `collect`, course files, surveys over `OrgForm(kind=survey)`, audits, improvement board | `GoQualityPage`, `GoShelfBody`, `GoCourseFilesPage`, `GoQaBoardPage` |
| Legal (A2 §4.8, screen 16) | `legal/service.py`: vault register, REQ-R29 «رفع لرئيس الجامعة» (outgoing letter), REQ-R30 assignment, chain, sessions, break-glass | `GoLegalPage`, `GoCasePage` |
| DPO (A2 §4.10, screen 18) | `dpo/service.py`: console (access log, consents, DSRs from the engine, breaches, retention), breach chain + 72 h / 3 wd clocks, retention rules | `GoDpoPage`; «الإبلاغ عن خرق بيانات» card for staff |
| Leadership (UX-R3, screen 13, §9) | `leadership.py`: `/lead/home`, bottleneck map + cell + nudge, KPIs | role-home zone «مطلوب مني» (`GoLeadZone`), leadership cards, five «إدارة الكلية» tiles, `GoBottleneckPage`, `GoStuckPage`, `GoKpisPage` |
| Settings | 7 rows in `govorg_seed/settings.json` after `a2.holidays` (`a2.survey_min_responses`, `a2.dsr_days`, `a2.breach_authority_hours`, `a2.breach_subjects_days`, `a2.correspondence_retention_years`, `a2.investigation_block_assistants`, `a2.academic_year_start_month`) | — |
| Docs | `FLUTTER_API_CHANGES.md` (Phase 12 section), `docs/DECISIONS.md` D-2700 – D-2712, `data/app_features_guide.json` `gov_org_oversight` | strings `gov.ov_*` (one block after `gov.sp_prio_low`); counts through `countText` / `daysText`; contract snapshot `test/contract/api_paths.json` regenerated (+37 routes) |

Router: `features/org/govorg/api/govorg_oversight_router.py` (prefix `/api/v1/org/orgs/{id}/govorg`, paths
`/qa`, `/legal`, `/dpo`, `/lead`, `/ov/tick`), included in `main.py` after the Phase 6 router.

## Tests

- back `tests/org_v2/e2e_govorg_oversight.py` (SQLite): **262 checks** — pure rules (seeded + changed value), E2E-15,
  E2E-16, REQ-R28/R29/R30/R31/R33/R35/R36, authorization (outsider, other unit's head, other organization, flag off,
  technical admin refused break-glass). `e2e_govorg_structure.py` and `e2e_govorg_requests.py` re-run green after the
  settings rows.
- front `test/org/govorg_phase12_test.dart` (8 tests, green): readers, every `gov.ov_*` key (incl. dynamic ones) in ar + en without
  «كورس», every body through `expectNoLayoutErrors`.

## Acceptance covered

E2E-15, E2E-16 (back API level; the browser journey is Phase 13). Remaining REQ rules with a test named by ID:
REQ-R28, R29, R30, R31 (legal records), R33, R34 (vault reads logged), R35, R36.

## Decisions (back `docs/DECISIONS.md`)

D-2700 owners (surveys = OrgForm, DSRs = engine requests) · D-2701 frozen snapshots, rules on demand / clock, no
engine hook · D-2702 course-file approval = head + council ref, then Quality check flag · D-2703 standards as data with
editions, starter set · D-2706 legal vault by ACL, access-log rows without subject · D-2707 R29 / R30 gates · D-2709
breach clocks + retention · D-2712 leadership seam, no new dashboard template. (D-2704/05/08/10/11, D-2713 – D-2719
unused.)

## Deviations

1. Attachments (evidence, specification, report, memo) are links, not uploads (as deviation 11).
2. The destruction-minute wizard of the archive (screen 15) and legal hold on correspondence are not built; only
   «مستحق المراجعة» (Q-P12-4).
3. Bottleneck ages are calendar days with the current holder, not working days.
4. Printables of A2 §9 (course specification / report, quality annual report, improvement plan, legal memo, personal
   data statement) are not generated; the data is on screen (as deviation 21).
5. The role home's leadership content is the zone «مطلوب مني» + cards; the Dean's money page and war-room cards are
   `pending` until Phases 8 / 7 register them.

## Seams / stubs for the other phases

| Interface | Provider phase | Fallback in use |
|---|---|---|
| `leadership.LEAD_CARDS["money"](db, org, access) -> dict` | 8 (B2 Dean's money page + jars) | card `pending`, phase 8 |
| `leadership.LEAD_CARDS["war_room"](…)` | 7 (B6 war-room board) | card `pending`, phase 7 |
| `leadership.KPI_PROVIDERS["B1" | "B2" | "B3" | "B6" | "B7" | "B9"](db, org, year) -> [kpi]` | 7–11 | chapter `pending` with its phase |
| EvidenceRule sources for other chapters (B8 tickets, B9 surveys, B6 exam analysis) | 6, 7, 11 | only request types, minutes, course files, surveys, unit stats |

B4 / B5 / B8 already exist but register no KPI provider yet (cheap follow-up: `KPI_PROVIDERS["B8"] = …`).

## Questions (conservative reading in force)

- **Q-P12-1** Official NAQAAE standards text and edition: a short starter set ships; the faculty imports the official
  one as data.
- **Q-P12-2** Course-file approval path: the department council is represented by its decision number on the head's
  approval; no agenda item is created. Confirm, or route through the Councils module like the memo hand-off.
- **Q-P12-3** Should a person under investigation see a legal case's break-glass under «من اطّلع على ملفي»? Read: no
  (rows stored without subject).
- **Q-P12-4** Correspondence destruction (archives-committee minute) and legal hold: not built in this phase.
- **Q-P12-5** Who sees KPIs: leadership and `reports.view` holders org-wide, unit heads for their units only.

## Gaps

- No Flutter `integration_test` journey for E2E-15 / E2E-16 (Phase 13 runs all sixteen).
- No Postgres round trip of 0249 (integrator).
- Survey creation stays in the existing forms screens; the quality page lists results only through the API
  (`/qa/surveys`), no front list yet.
- Audits: API + tests only; the front shows the improvement board (`GoQaBoardPage`) read-only — creating audits and
  moving actions is API-only for now.

## Review (2026-12-16, back 91dc3bd0)

Fixed (back): 0249 downgrade now refuses while any oversight table holds rows (D-1697, like 0238/0239); legal
break-glass checks the permission before the case lookup (the 403/404 split revealed a case id); `lead/nudge` refuses
a request outside a unit head's `reports.view` scope; `ov/tick` alerts a breach once per state (danger, overdue) via an
audit marker instead of on every tick; DPO retention «due for review» hides the subject of restricted/vault letters
(the «رفع لرئيس الجامعة» letter carries an investigation subject). e2e_govorg_oversight: 262/262 on SQLite.

Round 2 (coordinator's decisions): `GET /qa/shelf` is staff only (403 for students and guests); `_pin_source` refuses
restricted requests too; `bottleneck_cell` shows only the number of a restricted request to an org-wide reader who
cannot open it; legal `acl_user_ids` must be org members (422 `acl_not_member`); a malformed `detected_at` is 422
`detected_at_invalid`. e2e_govorg_oversight: 275/275. Front: `due_for_review[].subject` and a bottleneck item's `title`
may be null (show the number and «سري»); the shelf entry must hide for non-staff.

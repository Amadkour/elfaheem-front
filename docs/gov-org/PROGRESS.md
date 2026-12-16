# Gov-org — progress (source of truth for state)

Spec: `docs/gov-org/MASTER_SPEC.md`. Session start protocol: this file → Part 0, Part D1, the Parts of the current
phase (spec E2 table) → `DISCOVERY.md` → `OPEN_QUESTIONS.md` → check both repositories → run the tests around the step.

## Where we are

| | |
|---|---|
| Branch | `feature/gov-org` in both repositories, cut from `origin/production` |
| Worktrees | front `D:/platform/nextbrain/nextbrain-front/_wt/gov-front` · back `D:/platform/nextbrain/back/_wt/gov-back` |
| Current phase | **2 — Foundation: request engine** — done, at Checkpoint 2 (waiting for the lead) |
| Current step | 2.12 done; next: Phase 3 after the lead's Checkpoint 2 review |
| Last commit that closed a step | front: "Gov-org Phase 2 (front) …" (`git log -1 --format=%h -- docs/gov-org/PROGRESS.md`); back: `21987d18` + the clearance `unit_name` follow-up |
| Feature flag | per organization `settings.gov_org.enabled` (default off, `PUT …/govorg/enabled`, platform admins) AND kill switch `org.gov_org`; nothing is switched on anywhere |
| Decision numbers | **D-2500 – D-2599 reserved for gov-org in both repositories** (front max was D-2413, back D-2454 on 2026-12-16) |
| Next core Alembic revision | `0240` (gov-org took `0238_govorg_structure` and `0239_govorg_requests`) — re-check after any rebase |

## Phase 1 plan (step 1.1, 2026-12-16)

| Step | What | Status |
|---|---|---|
| 1.1 | Re-read A1, C, D1, D4; worktrees synced with `origin/production` (front merge `8b9606ccb`, back fast-forward); plan | done |
| 1.2 | Back: flag `settings.gov_org.enabled` + `gov_org_ctx` (403 `gov_org_off`) + catalog key `org.gov_org`; super-admin switch | done `e8969c18` |
| 1.3 | Back: revision 0238 (nullable columns on `org_departments`, `org_dept_members`, `org_councils`, `org_audit_log`; new `govorg_*` tables) + models | done `e8969c18` |
| 1.4 | Back: unit-template catalog data (A1 §5, every key) + bundle loader (names, kinds, lanes, head titles, roles) + legacy alias map | done `e8969c18` |
| 1.5 | Back: wizard (seven steps, resume), units (create from template, multi-instance, Controls bound, custom, on/off, move), structure (lanes), unit shell tabs (UX-R5) | done `e8969c18` |
| 1.6 | Back: positions + assignments + absences; holding a position writes `OrgRoleAssignment` / `OrgDeptMember.is_head` | done `e8969c18` |
| 1.7 | Back: memberships (start / end, deputy), council profiles + ex-officio seats | done `e8969c18` |
| 1.8 | Back: handler matrix «من يستقبل ماذا» (grid + presets) | done `e8969c18` |
| 1.9 | Back: settings store (`source_confidence`) + register «ما يحتاج تأكيد الكلية» (A1 §12 rows) + effective access + audit list | done `e8969c18` |
| 1.10 | Back: demo seed + wipe; e2e `tests/org_v2/e2e_govorg_structure.py` (GOV-AC1–AC4, AC18, flag off, personas); docs, catalog, feature guide, help, snapshots | done `e8969c18` `b3fdfa2f` `2d6c5d01` |
| 1.11 | Front: `go_api` / `go_models`, gate, `gov.*` strings, `lib/design/gov/` blocks | done (front Phase 1 commit) |
| 1.12 | Front: shell entry «الكلية», role home, organization hub, «إدارة الكلية» hub | done (front Phase 1 commit) |
| 1.13 | Front: setup wizard (Flow) | done (front Phase 1 commit) |
| 1.14 | Front: unit shell (eight tabs, designed empty states), members & permissions (members + grid), positions, catalog, register | done, catalog page left for Phase 2 (front Phase 1 commit) |
| 1.15 | Front tests (layout harness 320 / 1366 / 1400, strings, widgets), E2E-1 up to the unit shell | done: widget level; E2E-1 by the back e2e (front Phase 1 commit) |
| 1.16 | Phase report (Checkpoint 1) | done (below) |

## Phase 2 plan (2026-12-16)

| Step | What | Status |
|---|---|---|
| 2.1 | Re-read A2 §§1–8, 10, C, D1; plan | done |
| 2.2 | Back: revision 0239 (v2 columns on `org_work_items`; 11 `govorg_*` tables with RLS) + models | done `21987d18` |
| 2.3 | Back: request types bundle (12 A2 §5 types + guide texts), `rtypes` (ensure, versions, owner unit, builder) | done `21987d18` |
| 2.4 | Back: engine — lifecycle (14 statuses, every transition), holder resolution (vacancy, acting, substitute), working-day SLA with pauses, returns + expiry + one reactivation, appeals, referrals (5 purposes), clearance with provider registry, tick | done `21987d18` |
| 2.5 | Back: services — holds, wallet, official documents + public QR, AccessLog, break-glass, consent, secure links, substitutes | done `21987d18` |
| 2.6 | Back: Regulation & Guide (automatic blocks + prose), People served, Person 360 | done `21987d18` |
| 2.7 | Back: GOV-AC5 successor on suspension, GOV-AC6 merge, grid rows = the unit's request types | done `21987d18` |
| 2.8 | Back: routers (requests 50 routes, public 7), notifications after commit, anonymous / guest intake with limits | done `21987d18` |
| 2.9 | Back: e2e `e2e_govorg_requests.py` (257 checks), Phase 1 e2e made data-driven, docs, feature guide, snapshots, Postgres check | done `21987d18` |
| 2.10 | Front: `go_req_models`, API, services page, apply wizard, «طلباتي», request page with the sticky bar of allowed actions, referral sheet, clearance lines | done (front Phase 2 commit) |
| 2.11 | Front: unit tabs — guide (edit + publish), services, inbox (4 views, overdue), people served → Person 360; settings: successor on switch-off, merge; home: services card + «طلباتي» zone | done (front Phase 2 commit) |
| 2.12 | Front tests + Phase report (Checkpoint 2) | done (below) |

## Done

| Phase | Step | What | Commit |
|---|---|---|---|
| 2 | 2.2 – 2.9 | Back: request engine, services, people, routers, migration 0239, e2e (257 checks), docs, snapshots | back `21987d18` |
| 2 | 2.10 – 2.12 | Front: services, apply, «طلباتي», request page, unit tabs, Person 360, 136 `gov.*` strings, tests | front Phase 2 commit |
| 1 | 1.2 – 1.10 | Back: flag + `gov_org_ctx`, revision 0238, models, catalog + loader, wizard, units, positions, memberships, councils' ex-officio seats, grid, settings + register, access, audit, seed, e2e (263 checks), docs, snapshots | back `e8969c18`, `b3fdfa2f`, `2d6c5d01` |
| 1 | 1.11 – 1.15 | Front: `go_api` / `go_models` / `go_common`, `lib/design/gov/`, entry «الكلية», role home, hub, «إدارة الكلية», wizard, unit shell, members + grid, positions, register, 141 `gov.*` strings, tests | front Phase 1 commit |
| 0 | Discovery | `DISCOVERY.md` (stack + baseline, domain map, Monitoring & Review deep-dive, UI inventory, concept mapping, risks, adapted plan), `OPEN_QUESTIONS.md`, this file; spec saved as `MASTER_SPEC.md` | front, see above |

### Phase 0 report (Checkpoint 0)

- **Read:** Part 0, A1 §4, A2 §4, B5 §8, B6 §8, Part C §§1–4, D1, E (and A1 §5's catalog table, Part C UX-R30–R35, for the mapping).
- **Finding:** Part A overlaps production features almost entity for entity — Governance (D-057: unified work item, routes, chains, SLA, delegation, forwarding, councils, sessions, agenda, weighted votes, minutes), Institutions S1–S5 + v2 (department catalog of 17 templates, minimum set, core units, heads and acting heads, wizard, health), dean / vice-dean system roles, registrar, timetables, advising, student file, onboarding with documents, append-only audit log, RLS. The job is extension, not a new module beside them.
- **Monitoring & Review** = the Data Lab gradebook (the only marks store) + Exam Engine mark sessions (camera review / import of one column) + Grade Cam (on-device «رصد» / «مراجعة», no gradebook write) + the registrar's final grade. Ten contract items mapped to gaps and additive extensions (DISCOVERY §3.3).
- **Blocking conflicts:** none.
- **Baseline:** DISCOVERY §1.2–1.3.
- **Tests added:** none (documents only). **Acceptance IDs covered:** none.
- **Known limitation:** the back baseline is a representative subset (Q-20).

### Phase 1 report (Checkpoint 1)

- **Built (back):** `features/org/govorg/` (flag, catalog, access, positions, units, wizard, matrix, settings store, router with 33 routes under `/api/v1/org/orgs/{id}/govorg`), `data/govorg_models.py` (six `govorg_*` tables), additive columns on `org_departments`, `org_dept_members`, `org_councils`, `org_audit_log`, revision `0238`, seed data `data/govorg_seed/` (≈ 70 templates, 5 lanes, 13 settings, 15 register rows), demo seed `scripts/dev/seed_gov_org.py` (`--wipe`), `gov_org` in the organization dict.
- **Built (front):** `lib/features/org/govorg/` (`go_api`, `go_models`, `go_common`, `go_wiring`, `go_home_page`: role home with the five fixed zones + hub in bands with search + «إدارة الكلية»; `go_wizard_page`: seven steps on the start rail, saved on leaving, primary button names the next step; `go_unit_page`: the eight fixed tabs as the server allows, overview, members + deputy + end, «من يستقبل ماذا» grid with presets, settings with switch-off answers; `go_people_pages`: positions, register), `lib/design/gov/gov_blocks.dart` (UX-R20 chip, UX-R16 tile + grid, band). Entry «الكلية» in the org dashboard's Services, only while the organization has gov-org on.
- **Tests:** back `tests/org_v2/e2e_govorg_structure.py` ALL 263 CHECKS PASSED (GOV-AC1–AC4, AC18, flag off → 403 `gov_org_off`, personas, wizard idempotent, GOV-R10/R13/R21, grid, register); no regression in `e2e_org_v2` (72), `e2e_institutions_v2_p1`, `e2e_institutions_s1`, `e2e_councils`, `e2e_governance`, `e2e_feature_guide`; Postgres: empty → head, `0238 ⇄ 0237` clean with 6 RLS policies. Front `test/org/govorg_phase1_test.dart` (readers, strings, UX-R16 columns, blocks on 320 / 1400 × ar / en × 1.3) + contract snapshots.
- **Acceptance covered:** GOV-AC1–AC4, AC18 (back e2e); UX-AC for tabs hidden never disabled (server `tabs`), tile anatomy, chip icon + text; E2E-1 as far as the faculty building and the unit shell — server side by the e2e, screens at widget level only (no browser run in this phase).
- **Known gaps:** zones ① ② ③ ⑤ and tabs ② ③ ④ ⑤ ⑦ show designed empty states (their content is Phase 2+); the «كتالوج الوحدات» page, «لماذا يملك هذه الصلاحية؟» and audit pages exist on the server only; the wizard's «دمج مع…» and head-title per row are not in the UI yet; the layout harness has no 1366 size (columns checked by a unit test); no help ids wired (`HelpInfoButton` not used yet).
- **Blockers:** none. Q-21 (full migration round trip fails on the base, not gov-org) and Q-20 (full back baseline) are for the lead.

### Phase 2 report (Checkpoint 2)

- **Built (back):** `features/org/govorg/` `engine.py` (lifecycle, holders, SLA, referrals, clearance, appeals, tick), `rtypes.py` (bundle + builder), `services.py` (holds, wallet, documents + QR, access log, break-glass, consent, secure links, substitutes), `people.py` (guide, people served, Person 360), routers `govorg_requests_router.py` (prefix `…/govorg`) and `govorg_public_router.py` (`/api/v1/public/govorg`: verify, track, guest, link); revision `0239`; seeds `request_types.json`, 14 `a2.*` settings + 6 register rows. D-2520 – D-2532 in `../back/docs/DECISIONS.md`.
- **Built (front):** `go_req_models.dart`, `go_requests_pages.dart` (services, apply, «طلباتي», request page: path, «المطلوب منك الآن», timeline, referrals, clearance, sticky allowed actions), `go_unit_tabs.dart` (guide, services, inbox, people served, Person 360); unit settings gain the successor picker and merge; the role home gains the services card and the «طلباتي» zone.
- **Tests:** back `e2e_govorg_requests.py` ALL 257 CHECKS PASSED; `e2e_govorg_structure` 263, `e2e_org_v2` 72, `e2e_governance` 324, `e2e_councils` 234, `e2e_feature_guide` 38 — no regression; ruff clean; Postgres: empty → head, `0239 ⇄ 0238` clean, 17 `govorg_*` RLS policies. Front `test/org/govorg_phase2_test.dart` + Phase 1 test + contract snapshots; analyzer exit 0.
- **Acceptance covered (back e2e):** REQ-AC1, AC2, AC3, AC4, AC6, AC7, AC9, AC10, AC11, AC12 (custody line = test provider `custody_test`), AC13, AC14, AC15; GOV-AC5, AC6, AC11; flag off; public QR (valid / revoked without personal data); guest intake with the device limit; secure link once; SLA alerts. E2E-1: server side complete (wizard → units → pre-filled guide → register); screens at widget level, no browser run.
- **Known gaps / deviations:** council referrals stop at `awaiting_council` (`council-result` is the hook; agenda items are Phase 3); child units still block suspension; legacy Governance routes do not refuse v2 items; fees and third-party acceptance not built; file attachments are links (the upload picker is a later polish); notifications are in-app via `notify_users` (no SMS / email templates); the scheduler does not yet call `tick` (platform route + function ready).
- **Blockers:** none. Q-20 / Q-21 still for the lead.

## Decisions taken (with reasons)

| # | Decision | Reason |
|---|---|---|
| P0-1 | Extend the existing Governance / Institutions tables; new tables (prefix `govorg_`) only for concepts with no owner | spec 0.3.2 and D1.2.7; other production features read those tables |
| P0-2 | New code lives in `back/features/org/govorg/` and `front/lib/features/org/govorg/` (files `go_*`), routes under `…/govorg/…` | `governance/` and `gov_*` names are taken by D-057; a separate folder keeps the flag boundary visible |
| P0-3 | `gov_org_enabled` = per-organization opt-in in `Organization.settings.gov_org.enabled` (default false) + catalog kill switch `org.gov_org` | the platform's flags can only hide; the spec needs default OFF (Q-01) |
| P0-4 | Requests of gov-org organizations are `org_work_items` with `engine = v2`; the legacy `status` is written as a projection of the fourteen statuses | existing lists, badges, inbox and tests keep working (DISCOVERY §5.5) |
| P0-5 | Unit kinds stay `scientific` / `service` in storage; spec names are an API / UI mapping; new short kinds `special_unit`, `committee`, `control` | the column is `VARCHAR(16)` and may not be retyped (Q-04) |
| P0-6 | Positions are new tables whose effect is written through the existing `OrgRoleAssignment` / `OrgDeptMember.is_head` | permission resolution stays in `org_ctx`; no role changes meaning |
| P0-7 | The «الكلية» role home is a new entry in the organization shell; it does not replace the host home | UX-R3 leaves the choice to discovery; least change |
| P0-8 | Gov-org strings are `gov.*` keys in `assets/translation.json` | checkable "every key has Arabic"; one term base for the glossary (Q-03) |
| P0-9 | Journeys: Flutter `integration_test` on Chrome (not CI yet) + a back e2e script + a widget-level test per journey | no E2E framework exists in the project (DISCOVERY §1.5, Q-12) |
| D-2500 – D-2507 | back: flag + ctx, migration, kind column, roles only in gov orgs, positions through role assignments, wizard materialises at finish, settings confidence, ex-officio seats (`../back/docs/DECISIONS.md`) | see there |
| D-2510 | front: `gov.*` strings (Q-03) | `docs/DECISIONS.md` |
| D-2511 | front: Part C blocks over the kit, violet → brand tone | no purple in the product |
| D-2520 – D-2532 | back: request engine (v2 work items, versioned types, holders, grid caps, working-day SLA, anonymous codes, appeals, referrals, clearance registry, successor + merge, holds / wallet / documents, vault + break-glass, guide) | `../back/docs/DECISIONS.md` |
| P0-10 | Marks never leave the Data Lab; Control extensions are tables keyed by the Data Lab column with guards inactive for unclaimed columns | B6 §8 mandatory instruction |

## Deviations from the spec (with reasons)

| # | Spec says | Done instead | Reason |
|---|---|---|---|
| 1 | Q-04: storage kinds gain `special_unit`, `committee`, `control` | `kind` untouched; new column `gov_kind VARCHAR(20)` with the spec name | narrower, no existing reader sees a new value |
| 2 | Q-08: two new system roles | `faculty_secretary`, `dpo`, `council_clerk` created only in gov-org organizations | no other organization gains roles |
| 3 | A1: a committee is its own entity | committees are `OrgCouncil` rows with level committee / board | existing councils code serves both |
| 4 | Councils have a head position | the chair is a seat, no `head:` position | the council already owns its chair |
| 5 | Lane supervisor as a position id | `gov_lane` string; supervisor resolved from the lane's position | simpler, same effect |
| 6 | GOV-R15 transfer when switching a unit off | 409 `unit_has_work` with the consequence sheet; transfer is Phase 2 | requests arrive in Phase 2 |
| 7 | Wizard creates units as it goes | units are created at «التشغيل» (finish), idempotent | a half-done wizard leaves no units |
| 8 | Restricted units hidden from org admins | technical org admins see them during setup | someone must set them up |
| 9 | Spec's violet chip | brand tone | no purple |
| 10 | A council referral creates an agenda item | the request waits in `awaiting_council`; `POST …/council-result` records the outcome | sessions and agendas are Phase 3 |
| 11 | Attachments are uploaded files | Phase 2 screens take a link per document | the upload pipeline is shared; wiring it is UI polish, the engine stores `{key, url}` either way |
| 12 | Break-glass by «Org Admins» | Org Admins **by position** (Dean, Vice Deans, Faculty Secretary) and the DPO; a technical org admin is refused | REQ-R31 wording |

## Open questions

`docs/gov-org/OPEN_QUESTIONS.md` — Q-01 … Q-20 from Phase 0, all with a conservative reading in force; none blocks.

## Stubs (provider interfaces of D1.6)

| Interface | Consumer phase | Provider phase | Fallback in use |
|---|---|---|---|
| `engine.CLEARANCE_PROVIDERS[key](db, org, user_id)` → cleared / has_dues | 2 (clearance steps) | 9 (custody), others later | none registered: lines without a provider are set by hand; the e2e registers `custody_test` |
| fee paid / exempt | 2 (`awaiting_payment`) | later (finance) | status exists, no type uses it yet |

## Exact next action

**Checkpoint 2 — wait for the lead's review of the Phase 2 report above.** Then Phase 3:

1. Read the Parts the E2 table lists for Phase 3 only (councils: sessions, agenda, decisions, Delegations).
2. Re-check both worktrees against `origin/production` and the Alembic head (gov-org's next is `0240`).
3. Wire `for_council` referrals to agenda items (`engine.council_result` is the return hook) and guard the legacy Governance routes against `engine = v2` items.
4. Write the Phase 3 plan here as numbered steps.

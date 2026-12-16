# Gov-org — progress (source of truth for state)

Spec: `docs/gov-org/MASTER_SPEC.md`. Session start protocol: this file → Part 0, Part D1, the Parts of the current
phase (spec E2 table) → `DISCOVERY.md` → `OPEN_QUESTIONS.md` → check both repositories → run the tests around the step.

## Where we are

| | |
|---|---|
| Branch | `feature/gov-org` in both repositories, cut from `origin/production` |
| Worktrees | front `D:/platform/nextbrain/nextbrain-front/_wt/gov-front` · back `D:/platform/nextbrain/back/_wt/gov-back` |
| Current phase | **7 — Controls and examinations (B6)** — Checkpoint 7 (waiting for the lead's review) |
| Current step | Checkpoint 7 |
| Last commit that closed a step | front: "Gov-org Phase 7 (front) …" (`git log -1 --format=%h -- docs/gov-org/PROGRESS.md`); back: `48d2ba25` |
| Feature flag | per organization `settings.gov_org.enabled` (default off, `PUT …/govorg/enabled`, platform admins) AND kill switch `org.gov_org`; nothing is switched on anywhere |
| Decision numbers | **D-2500 – D-2599 used up; gov-org continues at D-2600 (Phase 7 = D-2600 – D-2609, Q-41)**; originally D-2500 – D-2599 reserved for gov-org in both repositories (front max was D-2413, back D-2454 on 2026-12-16) |
| Next core Alembic revision | `0245` (gov-org took `0238_govorg_structure`, `0239_govorg_requests`, `0240_govorg_councils`, `0241_govorg_student_affairs`, `0242_govorg_academic`, `0243_govorg_spaces`, `0244_govorg_control`) — next is `0245`; re-check after any rebase |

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

## Phase 7 plan (2026-12-16)

| Step | What | Status |
|---|---|---|
| 7.1 | Re-read B6, D1, DISCOVERY §3.3; both worktrees contain `origin/production` (no drift); Alembic head `0243` → next `0244`; plan | done |
| 7.2 | Back: revision 0244 — `govorg_*` tables (`data/govorg_ctl_models.py`): exam sessions, Control scopes (coverage, grid state, clerks, formation decision), conflict declarations, presence, work grid, claimed sheets (one per Data Lab column), secret numbers, student exam status, sheet events, round entries, discrepancies, adjustment layers, envelopes + append-only custody events, grading batches, mercy rule sets, result books, roster snapshots, seat numbers, exam committees, invigilation duties, exam papers, cheating reports, exam incidents, exam-timetable state over `OrgExamSchedule`; RLS | done back `48d2ba25` |
| 7.3 | Back: `control/claims.py` — the Monitoring & Review seam (DISCOVERY §3.3): one `claim(column_id)` lookup, guarded hooks in `api/data_lab.py` (grid masking, cell write → round entry, lock toggle 409 `control_locked`, import 409 `control_claimed`) and `internal_gradebook.py` (values masked, cells → round entry); unclaimed columns run the old path | done back `48d2ba25` |
| 7.4 | Back: `control/rules.py` + `control/service.py` + router `/govorg/ctl`: sessions, Controls wizard + coverage map (CTL-AC1), declarations (AC2), presence (AC5), grid (AC3, AC4), sheets + windows, entry / review rounds + discrepancies (AC7), statuses (AC12, AC13), secret numbers + two-key vault (CTL-R18, R25), envelopes + custody (AC6), batches, war room, mercy (AC8), book + approvals, handoff to IT over the Phase 5 ResultSet / CustodyTransfer (AC9, AC10, AC11, REG-AC12, AC13), grievances + amendments (AC14, REG-AC15), OMR import exceptions (AC17) | done back `48d2ba25` |
| 7.5 | Back: `exams/service.py` + router `/govorg/ex`: roster snapshot + seat numbers, exam timetable over `OrgExamSchedule` with clashes (AC15), committees, rota with fairness (AC16), paper checklist (CTL-R2, R33), accommodations from `adv_accommodations`, exam day (attendance, incident, cheating report), student «امتحاناتي»; `EXAM_BLOCK_PROVIDERS` registered (replaces the Phase 6 fallback) | done back `48d2ba25` |
| 7.6 | Back: seed `control.json` (7 B6 request types, guides) + `b6.*` settings + register items B6-12-1 … 10; e2e `e2e_govorg_control.py` (CTL-AC1 … AC18, REG-AC12/13/15, E2E-8, E2E-9 with the clinic stubbed, flag off, authorization); the existing Data Lab / mark-session / grade-cam / registrar e2e re-run; Postgres up / down; decisions, feature guide, API changes, snapshots | done back `48d2ba25` |
| 7.7 | Front: `go_ctl_*.dart` (Controls setup, Control home in three bands, war room, grid, presence, envelopes, secret numbers + vault, sheets, mercy, book, handoff, grievances) and `go_exam_*.dart` (Examinations home, timetable, committees + seats, rota, paper desk, exam day, «امتحاناتي»); entries; `gov.ct_*` / `gov.ex_*` strings | done (front Phase 7 commit + desk pages commit: `go_ctl_desk_*` duties-grid editor, presence roster editor, envelopes + custody, grievances (re-tally), committees, paper desk, exam day; gaps: paper committee ids and blueprint typed as text, cheating reports can only be created + signed (no list route)) |
| 7.8 | Front tests `govorg_phase7_test.dart`, contract snapshots, analyzer gate; Checkpoint 7 report | done (below) |

## Phase 6 plan (2026-12-16)

| Step | What | Status |
|---|---|---|
| 6.0 | Phase 5 leftover: student «رغبات التخصص» (`GET /acad/me/spec`, `GoSpecPrefsPage`, home card) | done back `5b301702`, front `583d03cc1` |
| 6.1 | Re-read B8 and D1; both worktrees contain `origin/production`; Alembic head `0242` → next `0243`; plan | done |
| 6.2 | Back: revision 0243 — `govorg_*` tables over the owners: Space = `OrgRoom` + `govorg_spaces` (extension keyed by `room_id`), buildings, imported space items, bookings, tickets, readiness checks, timetable versions (over `OrgSchedule`; placements are `OrgScheduleSlot`), activities, time profiles, plans + plan items; RLS | done back `d53ae43e` |
| 6.3 | Back: seed `spaces.json` (12 B8 request types, guides) + `b8.*` settings + register items B8-12-1 … 7; planning quota table (FAC-R3) becomes the one quota REG-R5 reads | done back `d53ae43e` |
| 6.4 | Back: `spaces/rules.py` (fit, norms, hard / soft conflicts, priority SLA, me-too window, no-show, close-after-silence, late initiative, time-profile remap, load table) | done back `d53ae43e` |
| 6.5 | Back: `spaces/service.py` + router: register, My Spaces, buildings, items, readiness, find-a-room, bookings, tickets + QR guest intake + me-too, maintenance board, timetable (versions, activities, place / lock / suggest / auto-place / undo, review, approve, publish, room change), time profiles, load table, plans road, tick; providers (exam blocks, leave, emergency plan, contents) with fallbacks | done back `d53ae43e` |
| 6.6 | Back: e2e `e2e_govorg_spaces.py` (FAC-AC1 … AC15, REG-AC16, E2E-7 with the warehouse step stubbed, flag off, authorization), Postgres up / down, D-2590 – D-2599, feature guide, API changes, snapshots | done back `d53ae43e` |
| 6.7 | Front: `go_space_*.dart` models / api / pages (Spaces home, My Spaces, Space page, find-a-room, bookings inbox, report-a-fault, maintenance board, ticket page, timetable builder, review & publish with the load table, plan road), entries, `gov.sp_*` strings | done front Phase 6 commit |
| 6.8 | Front tests `govorg_phase6_test.dart`, contract snapshots, analyzer gate; Checkpoint 6 report | done front Phase 6 commit |

## Phase 5 plan (2026-12-16)

| Step | What | Status |
|---|---|---|
| 5.0 | Q-27 (lead's decision): `/app/gov/activate/<code>` deep link + quiet «تفعيل حساب طالب مرشّح» entry on the login screen; public lookup `GET /public/govorg/activation/{code}` | done back `9044c686`, front `d072b7980` |
| 5.1 | Re-read B5 and D1; plan | done |
| 5.2 | Back: revision 0242 — 10 `govorg_*` tables (bylaws, bindings, registrations, advisor pools, offerings, teaching assignments, spec rounds, spec prefs, result sets, custody transfers) with RLS | done `d3aa47b9` |
| 5.3 | Back: seed `academic.json` (16 B5 request types, guides for the three units) + 8 `b5.*` settings and register items B5-12-1 … 8; handler rule `advisor` | done `d3aa47b9` |
| 5.4 | Back: `academic/rules.py` (Bylaw params → registrar rules, explain with rule + article, clean test, proposed plan, distribution, allocation) + `service.py`; hooks: registrar `STUDENT_RULES`, engine `RULE_HOOKS` / `OWNER_HOOKS` / `SUBMIT_HOOKS` (advisor-opinion step), SA `ENROLLED_HOOKS`, `LIFT_HOOKS` | done `d3aa47b9` |
| 5.5 | Back: router `govorg_academic_router.py` (terms, bylaws, student, counter, advisor, pool, departments, offerings, assignments, rounds, vault, IT browser, overview, tick) | done `d3aa47b9` |
| 5.6 | Back: e2e `e2e_govorg_academic.py`, regressions, Postgres check, D-2580 – D-2589, feature guide `gov_org_academic`, API changes, snapshots | done `d3aa47b9` |
| 5.7 | Front: `go_acad_models.dart`, `go_acad_api.dart`, `go_acad_pages.dart` (registration, counter, «طلابي», decision, distribution, department workspace, rounds, vault, IT browser) | done (front Phase 5 commit) |
| 5.8 | Front: entry cards (unit Overview of department / advising / IT / Student Affairs; home «التسجيل» and «طلابي»), 140 `gov.acad_*` strings | done (front Phase 5 commit) |
| 5.9 | Front tests `govorg_phase5_test.dart`, contract snapshots, analyzer gate; Checkpoint 5 report | done (front Phase 5 commit) |

## Phase 4 plan (2026-12-16)

| Step | What | Status |
|---|---|---|
| 4.1 | Re-read B4 (Student Affairs) and the A2 hooks it uses; plan | done |
| 4.2 | Back: revision 0241 — 12 `govorg_*` tables (admission cycle, nomination batch, student file, file item, enrollment record, status decision, rollover run, military record, transfer, discipline case, appointment, task) with RLS | done `0909afa3` |
| 4.3 | Back: seed `data/govorg_seed/student_affairs.json` (field sources, 16-line checklist with `when` rules, return reasons, attempts policy, penalties 1 – 13 and authorities, stations, 20 request types, guide) + 19 `b4.*` settings and register items B4-12-1 … 8; `rtypes.UNIT_BUNDLES` | done `0909afa3` |
| 4.4 | Back: `student_affairs/rules.py` (pure: NID derive, checklist, readiness chips, military dates, penalty check, rollover, excuse steps) + `service.py` (cycles, import preview / confirm, files, activation, journey, queue, desk, flags, enrollment, decisions, rollover, radar, transfers + tasks, originals release, discipline vault, holds, home, Person 360 section) | done `0909afa3` |
| 4.5 | Back: router `govorg_students_router.py` (staff + student + public activate); engine `SUBMIT_HOOKS` + per-item steps (exam excuse adds the university step) | done `0909afa3` |
| 4.6 | Back: e2e `e2e_govorg_students.py` (262 checks), regressions, Postgres check, D-2560 – D-2569, feature guide `gov_org_students`, demo seed, snapshots | done `0909afa3` |
| 4.7 | Front: `go_sa_models`, `go_sa_api`, `go_sa_pages` (unit home, board + cycles, CSV import wizard, files, file, queue, desk, decisions + rollover, radar, transfers + tasks, discipline vault, journey, activation); the unit Overview card and the home journey card | done (front Phase 4 commit) |
| 4.8 | Front: 203 `gov.sa_*` strings, `test/org/govorg_phase4_test.dart` | done (front Phase 4 commit) |
| 4.9 | Phase report (Checkpoint 4) | done (below) |

## Phase 3 plan (2026-12-16)

| Step | What | Status |
|---|---|---|
| 3.1 | Re-read A1 (delegation, councils), A2 (council memo, external referral, correspondence); plan | done |
| 3.2 | Back: revision 0240 — columns on `org_work_delegations`, `org_council_sessions`, `org_council_agenda_items`, `org_dept_members` (rank); 5 `govorg_*` tables (attendance, decisions, memos, rotations, correspondence) with RLS | done `38947434` |
| 3.3 | Back: access — acting periods «قائم بعمل» (absence window), live delegations scoped to the unit subtree; audit stamp `acting_ref` / `delegation_id` | done `38947434` |
| 3.4 | Back: `councils.py` — delegations (create / revoke / suspend on assignment end), sittings (number per year, phases, agenda, attendance, quorum, rank exclusions, decisions with the chair's casting vote, minutes, signing write-back, follow-up), memos, rotation, correspondence | done `38947434` |
| 3.5 | Back: router `govorg_councils_router.py` (25 routes), hooks in engine (`for_council` drafts the memo), positions (`end` suspends), tick (`minutes_overdue`) | done `38947434` |
| 3.6 | Back: e2e `e2e_govorg_councils.py` (264 checks), regressions, Postgres check, docs D-2540 – D-2551, feature guide `gov_org_councils`, snapshots | done `38947434` |
| 3.7 | Front: `go_council_models`, API, delegations page, councils / council / sitting pages, memo strip on the request page, correspondence page; home cards + «قائم بعمل» badge; the referral sheet picks the council for `for_council` | done (front Phase 3 commit) |
| 3.8 | Front: 98 `gov.*` strings, `test/org/govorg_phase3_test.dart` | done (front Phase 3 commit) |
| 3.9 | Phase report (Checkpoint 3) | done (below) |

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
| 7 | 7.2 – 7.6 | Back: control tables (0244), claims seam on Data Lab / engine gradebook, rules, service, routers `/govorg/ctl` + `/govorg/ex`, seed + settings, e2e (297 checks), docs, snapshots | back `48d2ba25` |
| 7 | 7.7 – 7.8 | Front: `go_ctl_api` / `go_ctl_models` / `go_ctl_pages` (sessions, setup + coverage map, Control home in three bands, sheet, timetable, rota, «امتحاناتي»), entries, 107 `gov.ct_*` / `gov.ex_*` strings, `govorg_phase7_test.dart` | front Phase 7 commit |
| 6 | 6.0 | Phase 5 leftover: «رغبات التخصص» student screen | back `5b301702`, front `583d03cc1` |
| 6 | 6.2 – 6.6 | Back: spaces tables (0243), seed + settings, rules, service, router, public QR intake, e2e (381 checks), docs, snapshots | back `d53ae43e` |
| 6 | 6.7 – 6.8 | Front: spaces, My Spaces, space page, readiness, find-a-room, bookings, QR report, maintenance board, ticket, timetable versions / builder / loads, plans road, entries, ≈ 210 `gov.sp_* / tt_* / pl_*` strings, tests | front Phase 6 commit |
| 5 | 5.0 | Q-27 activation deep link + login entry | back `9044c686`, front `d072b7980` |
| 5 | 5.2 – 5.6 | Back: academic tables (0242), seed + settings, rules, service, hooks, router, e2e (281 checks), docs, snapshots | back `d3aa47b9` |
| 5 | 5.7 – 5.9 | Front: registration, counter, advisor, distribution, department, rounds, vault, IT browser, entry cards, 140 `gov.acad_*` strings, tests | front Phase 5 commit |
| 4 | 4.2 – 4.6 | Back: Student Affairs tables (0241), seed + settings, rules, service, router, engine submit hooks, e2e (262 checks), docs, demo seed, snapshots | back `0909afa3` |
| 4 | 4.7 – 4.9 | Front: Student Affairs staff pages, journey, activation, entry cards, 203 `gov.sa_*` strings, tests | front Phase 4 commit |
| 3 | 3.2 – 3.6 | Back: delegations, acting, councils, memos, rotation, correspondence, migration 0240, e2e (264 checks), docs, snapshots | back `38947434` |
| 3 | 3.7 – 3.9 | Front: delegations, councils, sitting, memo strip, correspondence, 98 `gov.*` strings, tests | front Phase 3 commit |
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

### Phase 7 report (Checkpoint 7)

- **Built (back):** `data/govorg_ctl_models.py` (25 tables) + revision `0244`; `control/claims.py` (a Control claims a Data Lab column; hooks in `api/data_lab.py`, `data_lab_service.teacher_course`, `data_lab_import`, `internal_gradebook` are inert for unclaimed columns); `control/rules.py`, `control/service.py`, `exams/service.py`, `api/govorg_control_router.py` (`…/govorg/ctl`, `…/govorg/ex`); Phase 5 custody now refuses a mismatched receive and the vault has a read-only `GET`; publication hook → registrar grades + amendments + `prereq_failed`; seed `control.json` (7 types) + 11 `b6.*` settings + register B6-12-1 … 10. D-2600 – D-2609.
- **Built (front):** `go_ctl_api.dart`, `go_ctl_models.dart`, `go_ctl_pages.dart`; unit Overview card for Controls / Examinations, «امتحاناتي» card on the home.
- **Tests:** back `e2e_govorg_control.py` 297 checks; academic 287 (one assertion follows D-2606), spaces 381, structure 263, students 271, requests 257, data_lab_org_access 4/4, grade_cam 71, registrar 85, mark_sessions 12, exam_hub_identifiers ok; `e2e_grade_visibility.py` fails on an exam-policy `proctoring` key outside this branch's diff (pre-existing). Postgres `0244` up / down / up clean (55 → 80 → 55 → 80 `govorg_*` policies). Front `govorg_phase7_test.dart`; analyzer gate last.
- **Acceptance covered (back e2e):** CTL-AC1 – AC18, REG-AC12, AC13, AC15, E2E-8, E2E-9 (clinic step stubbed, Q-46), unclaimed course unchanged, flag off, authorization.
- **Known gaps:** front has no duties-grid editor, presence roster editor, envelope / custody screens, grievances, committees, paper desk or exam-day pages (the server routes exist); no browser run. Q-41 – Q-46 new; Q-34 closed. **Open for Phase 13 hardening:** the masked grid and sheets still use `row_id` as the write key, so anyone who saw the grid before the claim can map a row id to a name while the vault is closed; needs an opaque per-sheet key (review of back 48d2ba25).
- **Blockers:** none.

### Phase 6 report (Checkpoint 6)

- **Built (back):** `features/org/govorg/spaces/` (`rules.py`, `service.py`) + `api/govorg_spaces_router.py` (`…/govorg/sp`), public `GET/POST /api/v1/public/govorg/spaces/{org}/{token}[/fault]` (guest limits shared with the guest request); `data/govorg_space_models.py` (11 tables over `OrgRoom` / `OrgSchedule`); revision `0243`; seed `spaces.json` (12 types) + 10 `b8.*` settings + register B8-12-1 … 7; the quota table is planning's (REG-R5 reads it, D-2593). D-2590 – D-2599.
- **Built (front):** `go_space_models.dart`, `go_space_api.dart`, `go_space_pages.dart`; unit Overview cards (spaces / maintenance / planning units), home cards, public route `/gov/space/<org>/<token>` in `main.dart`.
- **Tests:** back `e2e_govorg_spaces.py` 381 checks; `academic` 287, `requests` 257, `structure` 263 after the change (students 271, councils 264, feature guide 38, registrar 85, advising 388 earlier this phase) — no regression; ruff clean; Postgres `0243` up / down / up clean (55 → 44 → 55 `govorg_*` policies). Front `govorg_phase6_test.dart` + Phase 5 + contract; analyzer gate last.
- **Acceptance covered (back e2e):** FAC-AC1 – AC15, REG-AC16, E2E-7 (warehouse step stubbed), rate limit, flag off, authorization, FAC-R23 / R25.
- **Known gaps / deviations:** deviations 28 – 32; no browser run.
- **Blockers:** none. Q-36 – Q-40 new.

### Phase 5 report (Checkpoint 5)

- **Built (back):** `features/org/govorg/academic/` (`rules.py`, `service.py`) + `api/govorg_academic_router.py`; `data/govorg_acad_models.py`; revision `0242`; seed `academic.json`; hooks in the registrar (`STUDENT_RULES`), the engine (`RULE_HOOKS`, `OWNER_HOOKS`), Student Affairs (`ENROLLED_HOOKS`) and holds (`LIFT_HOOKS`). D-2580 – D-2589 in `../back/docs/DECISIONS.md`.
- **Built (front):** `go_acad_models.dart`, `go_acad_api.dart`, `go_acad_pages.dart`; cards on the Overview of department / advising / IT / Student Affairs units; «التسجيل» and «طلابي» cards on the gov-org home.
- **Tests:** back `e2e_govorg_academic.py` 281 checks; `e2e_govorg_students` 271, `e2e_govorg_requests` 257, `e2e_govorg_councils` 264, `e2e_govorg_structure` 263, `e2e_feature_guide` 38, `e2e_registrar` 85, `e2e_advising_assign` 388 — no regression; ruff clean; Postgres empty → `0242` (44 `govorg_*` policies), `0242 ⇄ 0241` clean (44 → 34 → 44). Front `govorg_phase5_test.dart` + Phase 1 / 4 tests + contract (132 passed); analyzer gate last.
- **Acceptance covered (back e2e):** REG-AC1 – AC11, AC14, AC17 – AC19; E2E-3 (enrollment_suspension with the advisor-opinion step → decision written back → suspended); E2E-2 compact (the enrolled hook, proposed plan, advisor approval, rooms from the timetable; the Phase 4 e2e covers the Student Affairs half).
- **Not in Phase 5 (spec):** REG-AC12, AC13, AC15 (Phase 7), AC16 (Phase 6).
- **Known gaps / deviations:** deviations 23 – 27; the counter's student picker is the member search; no browser run; specialization preferences have no student screen yet (API only); offering «cancel» and teaching-assignment screens beyond the load bars are API only.
- **Blockers:** none. Q-31 – Q-35 new. Engine change worth a look: a person who handled an earlier step keeps read access (`role_of` → reader, D-2585).

### Phase 4 report (Checkpoint 4)

- **Built (back):** `features/org/govorg/student_affairs/` (`rules.py`, `service.py`) + `api/govorg_students_router.py`; `data/govorg_sa_models.py`; revision `0241`; seed `student_affairs.json`; engine `SUBMIT_HOOKS`. D-2560 – D-2569 in `../back/docs/DECISIONS.md`.
- **Built (front):** `go_sa_models.dart`, `go_sa_api.dart`, `go_sa_pages.dart`; a «شؤون الطلاب» card on the Overview of a unit made from the `student_affairs` template; a «رحلة القبول» card on the gov-org home when `/sa/me` has a file.
- **Tests:** back `e2e_govorg_students.py` 262 checks; `e2e_govorg_structure` 263, `e2e_govorg_requests` 257, `e2e_govorg_councils` 264, `e2e_feature_guide` 38 — no regression; ruff clean; Postgres empty → `0241` (34 `govorg_*` policies), `0241 ⇄ 0240` clean (34 → 22 → 34). Front `govorg_phase4_test.dart`, Phase 1 – 3 tests, contract snapshots; analyzer gate last.
- **Acceptance covered (back e2e):** STU-AC1 – AC12; STU-R1, R3, R6, R10, R11, R24, R25.
- **Known gaps / deviations:** deviations 18 – 22; printables (status statement, receipts, military forms) are JSON, not PDFs; no browser run.
- **Blockers:** none. Q-20 / Q-21 still for the lead; Q-26 – Q-30 new.

### Phase 3 report (Checkpoint 3)

- **Built (back):** `features/org/govorg/councils.py` + `api/govorg_councils_router.py`; access gains acting periods and delegations, core `audit()` reads the stamp; revision `0240`. D-2540 – D-2551 in `../back/docs/DECISIONS.md`.
- **Built (front):** `go_council_models.dart`, `go_councils_pages.dart` (delegations given / received with «تفويض جديد» only when `can_create`, councils, council with follow-up, sitting with one next step, attendance, quorum, rank exclusions, decide sheet with the chair's vote on a tie, memo strip, correspondence registers); home cards and the «قائم بعمل» badge; the referral sheet now asks which council.
- **Tests:** back `e2e_govorg_councils.py` 264 checks; `e2e_govorg_requests` 257, `e2e_govorg_structure` 263, `e2e_org_v2` 72, `e2e_governance` 324, `e2e_councils` 234, `e2e_feature_guide` 38 — no regression; ruff clean; Postgres `0240 ⇄ 0239` clean (22 → 17 → 22 `govorg_*` RLS policies). Front `govorg_phase3_test.dart` + Phase 2 test + contract snapshots; analyzer exit 0 on the changed paths.
- **Acceptance covered (back e2e):** GOV-AC7, AC8, AC9, AC10, AC12, AC13, AC14, AC15, AC16 (Faculty day 9, Department day 4), AC17; REQ-AC5, AC8; E2E-3 (with `request_general` as the demo type), E2E-14.
- **Known gaps / deviations:** see deviations 13 – 17; ranks are a manual field until Phase 8; no PDF of the minutes yet (the minutes are JSON on the sitting); legacy D-057 sessions are untouched and not shown in the new pages; correspondence attachments are links.
- **Blockers:** none. Q-20 / Q-21 still for the lead.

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
| D-2540 – D-2551 | back: acting periods, delegations on `org_work_delegations`, no sub-delegation, suspension on assignment end, gov sittings on the D-057 tables, topic work items, quorum + casting vote, ranks, memo hand-off + write-back on signing, minutes follow-up, rotation, one correspondence table | `../back/docs/DECISIONS.md` |
| D-2580 – D-2589 | back: registrar rows as the seat reservation, versioned Bylaws through a registrar hook, the channel in gov state, distribution into `adv_assignments`, the enrolled hook, the `advisor` handler + opinion step, offerings over sections, specialization rounds, IT custody before Control, head title vs council title | `../back/docs/DECISIONS.md` |
| D-2560 – D-2569 | back: own admission tables (Q-26), the wallet as the one upload store, activation without OTP, the lifecycle projection, engine submit hooks, results / medical / fees by hand, the discipline vault, the district task for Egyptian males, originals release | `../back/docs/DECISIONS.md` |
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
| 10 | A council referral creates an agenda item | Phase 3: a memo is drafted, the sending head approves it, one agenda item is added; signing the minutes writes the decision back | done in Phase 3 |
| 11 | Attachments are uploaded files | Phase 2 screens take a link per document | the upload pipeline is shared; wiring it is UI polish, the engine stores `{key, url}` either way |
| 13 | Every agenda item has a request behind it or none | a manual topic creates a hidden `council_topic` work item | `org_council_agenda_items.item_id` is NOT NULL; schema changes stay additive |
| 14 | Correspondence: registers, circulation and archive | one `govorg_correspondence` table (circulation JSON, archive columns) | the three concepts share every field |
| 15 | Tie rule per council | gov sittings always give the tie to the chair's side | GOV-AC13 is a rule of law; the legacy `tie_rule` stays for D-057 sittings |
| 16 | «the successor» is notified when delegations are suspended | the position's substitute (`substitute_for`) is notified | there is no successor until someone is appointed |
| 17 | Delegation end date | stored as `ends_at` = end date + 1 day | the end date is inclusive |
| 18 | Activation by SMS OTP | national ID + seat number + total must match the nomination row; the account keeps its own password (D-2562) | no SMS provider in the platform (Q-28) |
| 19 | Results from Control / medical and fees from their units | entered by hand with a proof link (D-2565, D-2566) | the providers are later phases |
| 20 | Uploads are files | the student and the desk give a link per paper (as deviation 11) | same upload pipeline gap |
| 21 | Printables (status statement, receipts, military forms) | JSON on the record, shown on screen | the print template is a later phase |
| 22 | Field-level vault on the exam-excuse medical report | the request is visible to whoever handles it | field-level vault belongs to Phases 7 / 11 (Q-30) |
| 23 | A RegistrationLine with its own seat hold | the registrar's `org_registrations` rows from submission are the reservation; return / reject / expiry drop them (D-2580) | one owner of seats and capacity |
| 24 | `registration_channel` on the Term | stored in `settings.gov_org.acad.terms` (D-2582) | no column added to a registrar table |
| 25 | Control hands result sets to IT | the leadership hands them with the approval reference until Phase 7 (D-2588) | Control is Phase 7 (D1.6 manual fallback) |
| 26 | Course files tile in the department workspace | listed, not built | Quality phase (Q-35) |
| 27 | Registration activation deep link opens the app on phones | the web route `/app/gov/activate/<code>` and the login entry; no Android / iOS app-link registration | app links need store-side files (Q-27 note) |
| 28 | Timetable builder is a drag grid | a list per day with «نقل إلى…» and the tray; the server checks every move (409 `placement_conflict`) | the layout harness rule (320 px) and keyboard use; same rules server side |
| 29 | Preventive plans, contracts, usage reports, heat-map, capacity study | deferred (D-2598) | not needed by any FAC-AC of this phase |
| 30 | A missing item opens a Warehouses request | the item is flagged `missing` on the readiness/contents list only | Warehouses is a later phase (D1.6 skip) |
| 31 | Leave blocks an instructor's slots | no leave provider; a position absence is not a leave | Q-36 |
| 32 | The door QR opens the app on phones | the web route `/app/gov/space/<org>/<token>`; no Android / iOS app link | as deviation 27 |
| 12 | Break-glass by «Org Admins» | Org Admins **by position** (Dean, Vice Deans, Faculty Secretary) and the DPO; a technical org admin is refused | REQ-R31 wording |

## Open questions

`docs/gov-org/OPEN_QUESTIONS.md` — Q-01 … Q-40, all with a conservative reading in force; none blocks.

## Stubs (provider interfaces of D1.6)

| Interface | Consumer phase | Provider phase | Fallback in use |
|---|---|---|---|
| `engine.CLEARANCE_PROVIDERS[key](db, org, user_id)` → cleared / has_dues | 2 (clearance steps) | 9 (custody), others later | none registered: lines without a provider are set by hand; the e2e registers `custody_test` |
| fee paid / exempt | 2 (`awaiting_payment`) | later (finance) | status exists, no type uses it yet |
| exam result per enrollment record | 4 (rollover) | 7 (Control) | **provided in Phase 7** (published result sets, D-2606); the hand route stays |
| medical fitness, fees paid / relief | 4 (readiness) | medical unit, finance | `PUT …/sa/files/{id}/flags` with a proof link (D-2566) |
| result sets for IT custody | 5 (vault) | 7 (Control) | **provided in Phase 7** (Control hand-over); the leadership hand stays for an organization without a Control |
| course files | 5 (department workspace) | Quality phase | tile listed only |
| `EXAM_BLOCK_PROVIDERS` exam blocks on spaces | 6 (bookings, find-a-room) | 7 (Control) | **provided in Phase 7** (`exams.service.exam_block`) |
| clinic medical excuse | 7 (E2E-9) | 9 (clinic) | the Control head sets `absent_excused` with a reference (Q-46) |
| `LEAVE_PROVIDERS` instructor leave | 6 (timetable) | 8 (HR) | none (skip, Q-36) |
| `EMERGENCY_PROVIDERS` emergency plan | 6 (readiness) | safety unit | `building.emergency_plan_ref` typed by hand |
| space contents | 6 (space page, readiness) | 9 (Warehouses) | imported read-only item list |
| spare parts / missing items | 6 (tickets `wait parts`) | 9 (Warehouses) | a waiting reason only |

## Exact next action

**Checkpoint 7 — wait for the lead's review of the Phase 7 report above.** Then Phase 8:

1. Read only the Parts the E2 table lists for Phase 8 (plus D1).
2. Re-check both worktrees against `origin/production` and the Alembic head (gov-org's next is `0245`).
3. Write the Phase 8 plan here as numbered steps; the Phase 7 front gaps (grid editor, presence, envelopes, grievances, committees, papers, exam day) go first if the lead asks.

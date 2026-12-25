# Org / gov-org flow QA — plan

Branch `feature/org-flow-qa` in both worktrees. Edit ONLY these two:
- front `D:/platform/nextbrain/nextbrain-front/_wt/oqa-front`
- back `D:/platform/nextbrain/back/_wt/oqa-back`

Goal: drive the faculty ("gov-org") flows through the real API with realistic Arabic data, record every scenario as a row (pass / fail / gap / blocked), fix what can be fixed well, and produce ONE Excel report that later becomes a Word user guide. The owner decides on the merge.

## 1. Rules for every agent (token and safety)

1. Read only: this file, your WP section, and the line ranges named in it. Never read `MASTER_SPEC.md` whole: `grep -n "<AC id>"` and read about 20 lines around the hit.
2. Back code is in `features/org/**` (the `routers/organization` and `services/organization` paths in older notes are empty). Check a payload by grepping the router for the route, not by reading the service.
3. Python: `D:/platform/nextbrain/back/.venv312/Scripts/python.exe` (has `openpyxl` and `ortools`; no `xlsxwriter`, no `python-docx`). Always `PYTHONUTF8=1`. Docker is off: SQLite only.
4. Run only your own scripts. No full suites. A scenario script runs in well under 2 minutes; if not, shrink the data.
5. WP3 (timetable) runs ALONE: no other agent, no `flutter test`, no other solver while it runs.
6. A scenario that fails is a RESULT, not something to fix inside WP1–WP5. Record the row and continue. Fixes belong to section 6.
7. Final report of each agent: at most 15 lines (counts, row ids of fail / gap, files written). Evidence goes into the row, not the chat.
8. Commit with `git commit --only <paths> -m "..."`; never `git add -A`; never push.

## 2. Harness (back `tests/org_qa/`)

| File | Content |
|---|---|
| `tests/org_qa/_qa.py` | the shared helper (below) |
| `tests/org_qa/_data.py` | realistic data: Arabic name lists, `nid()` national IDs, the faculty «كلية الحاسبات والمعلومات» with 4 departments (علوم الحاسب، نظم المعلومات، تكنولوجيا المعلومات، الذكاء الاصطناعي), 4 levels, course lists with credit hours, the nomination-row maker, the named data sets of section 3 |
| `tests/org_qa/qa_*.py` | scenario scripts, one or two per WP |
| `tests/org_qa/build_report.py` | jsonl → one xlsx |
| `tests/org_qa/results/*.jsonl` | one file per script (committed) |
| `tests/org_qa/results/fixes.json` | `{row_id: {"commit", "repo": "back|front", "note"}}`, kept apart so a re-run never loses it |

### `_qa.py` API

- `setup(script, marker) -> str`: the source of `tests/org_v2/<script>` up to `marker`, prefixed with `__file__ = r"<abs path of that org_v2 script>"`; also puts `tests/org_v2` on `sys.path` (for `_c7_compat`). Use: `exec(Q.setup("e2e_govorg_students.py", "# ═════ STU-AC1"), globals())`. The org_v2 header finds `stubs/` through `os.path.dirname(__file__)`, so `__file__` must point into `tests/org_v2` during the exec. After it the script has `c`, `db`, `call`, `check`, `code`, `mk`, `nid`, the org id and the named users of that e2e.
- `case(id, flow, role, alternative, data, steps, how_ar, screen, expected, severity="S2")`: a context manager. Body passes → `pass`. `AssertionError` or any exception → `fail`, `actual` = first 400 chars of the message, `evidence` = method + URL + status + `detail.code`. On exit always `db.rollback()` and append ONE json line.
- Inside a case: `k.actual("...")`, `k.gap("what is missing, what exists instead")`, `k.blocked("needs <row id>")`.
- `need(*ids)`: raises the blocked signal when an earlier row is not `pass`.
- `soft_call(method, url, uid, body=None) -> (status, json)`: like `call` but never asserts.
- `finish()`: prints `QA <script>: pass=N fail=N gap=N blocked=N`; exits 0 unless the harness itself broke.

Row: `id, flow, role, alternative, data, steps, how_ar, screen, expected, actual, status, severity, evidence, fix_commit, wp, script, ts`.
- `steps`: the API calls in order, short.
- `how_ar`: how a user does it in the app, Arabic, numbered, 2–6 short steps (this column becomes the Word guide). Take screen names from the `screen` file's own strings (grep the `t('…'` Arabic text), never invent labels.
- `status`: `pass | fail | gap | blocked`. `severity`: S1 wrong result, data leak or silently bad timetable · S2 flow blocked · S3 misleading message or missing notice · S4 cosmetic.
- `gap` = no such flow or only part of it; `fail` = it exists and behaves wrongly.

DB: in-memory SQLite by default; the timetable build job (own thread) needs the file engine: copy lines 22–26 of `tests/org_v2/e2e_govorg_timetable.py` (temp file `DATABASE_URL` + `E2E_FILE_ENGINE=1`).

Run (Git Bash, one script):
```
cd D:/platform/nextbrain/back/_wt/oqa-back && PYTHONUTF8=1 QA_WP=WP1 D:/platform/nextbrain/back/.venv312/Scripts/python.exe tests/org_qa/qa_f1_admission.py
```

### `build_report.py`

`python tests/org_qa/build_report.py [--out <path>]`, default `tests/org_qa/results/org_qa_report.xlsx`, plus a copy to front `_wt/oqa-front/docs/org-qa/org_qa_report.xlsx`. openpyxl only.
- Reads every `results/*.jsonl`; LAST row per `id` wins; merges `fixes.json` into `fix_commit`.
- Sheet «الملخص · Summary»: counts flow × status, counts by severity, the open list (fail + gap) sorted by severity, the fixed list.
- One sheet per flow: «F1 رحلة الطالب», «F2 الإرشاد الأكاديمي», «F3 الجدول الدراسي», «F4 شؤون الكلية», «F5 الصلاحيات والعزل», «UI الواجهات»; plus «البيانات · Data sets».
- Columns (header `عربي · English`): ID · الدور Role · السيناريو Flow · البديل Alternative · البيانات Data · كيف ينفذها المستخدم How a user does it · الشاشة Screen · المتوقع Expected · الفعلي Actual · الحالة Status · الخطورة Severity · الدليل Evidence · خطوات API Steps · الإصلاح Fix commit. Guide columns first (Word takes columns 1–8).
- RTL sheets, frozen header, auto-filter, wrapped text, fixed widths, status fill (pass green, fail red, gap amber, blocked grey). Plain values. Cells starting with `= + - @` get a leading apostrophe (see `tests/org_v2/xlsx_formula_injection.py`).

## 3. Data sets

| Key | Content |
|---|---|
| DS-ADM-200 | 200 high-school nominees (seat number, total, national ID, both genders, 5 governorates) + 6 bad rows: duplicate national ID, bad check digit, missing total, foreign passport, over the military age, already in the faculty |
| DS-COHORT | 60 enrolled level-1 students in 4 departments + 12 courses with credit hours and prerequisites |
| DS-ADV-A | 300 students / 10 advisors / cap 25 |
| DS-ADV-B | 300 / 10 / cap 30 |
| DS-ADV-C | 7 students / 3 advisors |
| DS-ADV-D | 200 students / 1 advisor; and 40 students / 0 advisors |
| DS-ADV-E | 120 students in 3 departments, advisors 5 / 1 / 0 per department |
| DS-TT-BASE | 5 days × 6 periods, 12 rooms (3 labs), 20 doctors, 14 TAs, 2 levels × 4 departments, ~90 weekly meetings: comfortably feasible |
| DS-TT-TA | BASE with 4 TAs; and with 0 TAs |
| DS-TT-SEC | BASE with one 400-student section (biggest room 150); and with 12 sections of 6 students |
| DS-TT-ROOM | BASE with 4 rooms (1 lab) |
| DS-TT-PER | BASE with 3 days × 3 periods |
| DS-TT-EXT | BASE + 3 instructors on loan from another university, free one day a week; one is also a member of a second org with a published timetable |

## 4. Scenario matrix

Routes are under `/api/v1/org/orgs/{oid}/govorg` unless written otherwise. The agent fills `how_ar`, `screen`, `data`.

### F1 — student journey (WP1)

| id | role | alternative | steps | expected |
|---|---|---|---|---|
| F1-00 | high-school student | applies by himself | search for a self-apply route | none: admission starts from the nomination list → `gap` describing what exists |
| F1-01 | SA officer / head | create + open a cycle; a second open cycle; officer of another unit | `POST sa/cycles`, `…/open` | one open cycle, others refused with a code |
| F1-02 | SA officer | DS-ADM-200 clean vs 6 bad rows; re-import | `POST sa/imports` → `…/confirm` / `…/discard` | bad rows named, nothing written before confirm, no duplicates |
| F1-03 | nominee | right data; wrong seat; wrong total; already activated; not in list | `POST /org/public/{oid}/govorg/sa/activate` | linked once; clear refusals; never reveals another nominee |
| F1-04 | nominee | how he reaches activation with no membership (Q-27), OTP (Q-28) | read the front route for `GoSaActivatePage` | expected `gap`: record what link exists |
| F1-05 | student | data in three steps; items by profile (male military age, female, foreign) | `PUT sa/me/data`, `POST sa/me/items/{key}` | items fit the profile |
| F1-06 | SA officer | accept / return / waive; resubmit | `GET sa/queue/next`, `POST sa/items/{iid}/review`, `/waive` | return reason visible; waive needs a reason |
| F1-07 | SA officer | desk; batch confirm with missing originals; assisted registration | `sa/desk/lookup`, `sa/files/{fid}/desk`, `sa/cycles/{cid}/confirm-enrollment`, `sa/files/{fid}/assisted` | incomplete skipped and listed, rest enrolled |
| F1-08 | SA head | list full; cycle closes with files not activated | `…/close` | `moved_out` / `no_show`, never deleted |
| F1-09 | enrolled student | effects of enrolment | `GET sa/me`, `acad/me/reg`, advising status, `tt/me/week` | member, level 1, department or pool, an advisor (or named reason), timetable |
| F1-10 | student | credit-hour registration: normal; low CGPA cap; missing prerequisite; clash; full section | `acad/me/reg`, `/validate`, `/submit` | each refusal names the rule; full → waitlist or clear refusal |
| F1-11 | advisor | approve clean in bulk; reject with reason; student appeals; counter registration | `acad/advisor/queue`, `/approve-clean`, `acad/regs/{rid}/decide`, `acad/counter/{uid}/submit` | seats released on reject; only own advisor decides |
| F1-12 | student | add / drop inside / after the window | registrar routes (`grep -n "add_drop\|withdraw" features/org/academic/api/org_registrar_router.py`) | inside free; after refused with the date |
| F1-13 | student | withdraw: before deadline; after; under minimum load; marks already entered | same + gov request types (`grep -n withdraw features/org/govorg/rtypes.py features/org/govorg/academic/service.py`) | W, seat released, hours leave load, GPA untouched, advisor told; none → `gap` |
| F1-14 | instructor / student | attendance from the published timetable; 3 absences; denial threshold | registrar attendance; `absence_warning`, `attendance_denial` in `features/org/academic/registrar/` | warning at threshold; denial is a human decision |
| F1-15 | student | credit hours: passed, failed, withdrawn, repeated | results → `acad/me/reg` + record | earned = passed only; repeat once; cap follows CGPA |
| F1-16 | planner / student | exam timetable; one student in two exams of one slot | `ex/…`, member's exams | clash blocks publishing, lists student; student sees own exams only |
| F1-17 | student | exam excuse: first; third; after marks | request type; `ctl` absent_excused | third goes to university step; excused leaves statistics |
| F1-18 | Control | entry → review → discrepancy → book → council → handoff | `ctl/sessions`, `ctl/scopes/{id}/grid`, `ctl/sheets/{id}/entries`, `…/lock`, `ctl/books/{bid}/handoff` | open discrepancy blocks; no council decision → refused naming the step |
| F1-19 | student | results after handoff: pass, fail, barred, W | `acad/vault`, record | only after publication; held student sees the hold |
| F1-20 | student | grievance / recount changes a total | request type; `ctl/sheets/{id}/retally` | amendment, new book version, old value kept |
| F1-21 | SA head | year rollover: passed, failed, final-year | `sa/rollover/propose` → `/confirm` | nothing before confirm; failed stays |
| F1-22 | student / SA | suspension; transfer out; graduation clearance | `sa/decisions`, `sa/transfers`, `sa/files/{fid}/release-originals` | file freezes; originals only after clearance + signature |

### F2 — academic advising (WP2)

| id | role | alternative | steps | expected |
|---|---|---|---|---|
| F2-01 | advising director | enable, advisors, policy per scope | `/orgs/{oid}/advising/…` (setup in `e2e_advising_assign.py`) | settings inherited by departments |
| F2-02 | director | DS-ADV-A | preview → apply | 250 at 25 each, 50 unassigned NAMED with reason; confirm above cap refused |
| F2-03 | director | DS-ADV-B | preview → apply → apply again | 30 each, loads differ ≤1, second apply no-op |
| F2-04 | director | DS-ADV-C and D | preview → apply | 3/2/2; one advisor at cap, rest unassigned; zero advisors: clear message, never 500 |
| F2-05 | director | DS-ADV-E | preview → apply | dept with 0 advisors → pool or unassigned with reason; never silently another dept |
| F2-06 | director | advisor on leave; conflict of interest | profile dates, conflicts | excluded from new assignments |
| F2-07 | director / advisor | advisor leaves mid-term | remove membership → reassign → handovers | students move with a note, locked too; none left with a departed advisor |
| F2-08 | SA | new student while every advisor at cap | enrolled hook | least loaded + head told |
| F2-09 | director | rebalance after 2 new advisors; stale plan | rebalance; apply old plan | manual/locked never move; old plan → 409 `plan_stale` |
| F2-10 | student | problem to advisor: academic, sensitive, with a file | `/org/public/{oid}/advising/…` threads / asks | advisor notified; student sees status |
| F2-11 | student | has no advisor | same | clear message or general queue, not lost |
| F2-12 | advisor | reply; private note; appointment; no-show | threads, notes, appointments | note never visible to student |
| F2-13 | advisor | escalates as a support request | requests: draft → submit (`e2e_advising_requests.py` §3–5) | governance item: advisor → director → council / vice dean → dean |
| F2-14 | director / vice dean / dean | approve; more info; reject; absent holder with delegation | governance decisions | one holder per step; student sees outcome + reason |
| F2-15 | each role | what each sees: student, his advisor, another advisor, dept head, vice dean, dean, org admin with no position, staff of another unit | GET case, thread, 360 page as each | another advisor 403; dean counts unless routed; sensitive notes follow access list. Leak = S1 |
| F2-16 | advisor | no answer for N days | advising jobs tick with a moved clock | reminder, then director told |
| F2-17 | system | early warning: low CGPA, absences | warning rules → flags → outreach | flag for the right advisor, once |

### F3 — timetable (WP3, serial)

Every build row: `GET tt/versions/{vid}/findings` + the independent validator: zero hard findings; every unplaced activity carries a reason; locked placements unchanged. 200 with a hard clash, or a dropped activity without reason = S1.

| id | role | alternative | steps | expected |
|---|---|---|---|---|
| F3-01 | planning head | DS-TT-BASE | `sp/tt/versions` → `…/activities` → `tt/versions/{vid}/preflight` → `…/build` → poll | 100 % placed, 0 hard; record idle gaps, days per instructor, room fit |
| F3-02 | planning head | 4 TAs | same | unstaffable labs unplaced with «لا يوجد معيد متاح»; quota excess warning; no double booking |
| F3-03 | planning head | 0 TAs | preflight, build | preflight says it BEFORE the build; lectures still placed |
| F3-04 | planning head | 400-student section | `tt/versions/{vid}/group-sizes`, build | room-too-small finding + split suggestion; never silently in a 150 room |
| F3-05 | planning head | 12 tiny sections | same | all placed or the limit named; merge suggested or `gap` |
| F3-06 | planning head | DS-TT-ROOM, then add a room | build → `POST sp/spaces` + activate → build again | first: unplaced with room reason; second: placed, locked unchanged, undo works |
| F3-07 | keeper / planner | room out of service after publishing | `sp/spaces/{sid}/status` | head told, `set_room` fixes offered |
| F3-08 | planning head | on loan, free one day | staff with availability | placed on their day only, or unplaced with reason |
| F3-09 | planning head | same person teaches in another org at the same time | publish org B, build org A | no cross-org clash (`busy_elsewhere` in `features/org/schedule`; gov-org builder?). Missing → `gap`, S1 |
| F3-10 | planning head | outside instructor with no account | try to add | documented way or `gap` |
| F3-11 | planning head | DS-TT-PER | preflight → build | preflight states periods < meetings with numbers; build places max, lists rest; no 500, no endless run |
| F3-12 | planning head | max periods/day, break, unavailable day, approved leave | settings + build | respected, or only declared warnings |
| F3-13 | planner | hand moves: instructor clash, room clash, level vs own section | `tt/versions/{vid}/ops` | refused naming both |
| F3-14 | dean / vice dean / planning head / org admin / teacher / student | who may build, edit, publish | same routes as each | publish needs council ref or dean by delegation; teacher/student 403 |
| F3-15 | two planners | both edit the same version | ops with an old revision | `version_changed`, nothing lost |
| F3-16 | planner | undo, redo, diff, import dry run | `…/undo`, `/redo`, `/diff`, `/import` | exact restore |
| F3-17 | student / instructor | after publishing; draft | `tt/me/week`, registrar sections | published only; sections synced |
| F3-18 | planner | Ramadan profile; one-date substitute | `sp/tt/profiles`, occurrences | clock times change, placements stay |
| F3-19 | org admin | general org timetable (`/orgs/{oid}/schedules`, ladder) with TA-, room-, period-short data | setup of `e2e_timetable_v3.py` | clear reasons, no silent clash. Three rows only |
| F3-20 | examinations | exam timetable + invigilation: few invigilators; a relative in the level | `ex/…`, `ctl/…` | nobody double booked; conflicted never placed |

### F4 — faculty operations and F5 — permissions and isolation (WP4)

| id | role | alternative | steps | expected |
|---|---|---|---|---|
| F4-01 | platform admin / founder | switch on, wizard, positions; no dean (acting) | `PUT enabled`, `wizard/steps/{n}` | missing position named; acting holder only inside his dates |
| F4-02 | student | enrolment certificate: approved; returned; waiting payment; cancelled | request engine (`e2e_govorg_requests.py` setup) | one holder per step; document verifies by QR |
| F4-03 | guest | guest request + tracking by code | `/api/v1/public/govorg/orgs/{oid}/guest/{type}`, `/track/{code}` | no name in tracking answer |
| F4-04 | dean | absent with / without delegation | delegations | to delegate; else escalation rule, never stuck |
| F4-05 | council secretary | memo → agenda → decision; no quorum; tie | `e2e_govorg_councils.py` setup | no quorum → no decision; chair's casting vote |
| F4-06 | staff | annual leave with substitute; effect on timetable and rota | `hr/leaves` | seam reaches timetable and Control |
| F4-07 | student / keeper | fault by door QR; second report; booking vs exam block | `sp/tickets`, `sp/bookings` | me-too joins; booking refused |
| F4-08 | Control / SA | signed cheating report | `ctl`, `sa/discipline` | «محروم — محضر غش» on later exams |
| F4-09 | Financial affairs | unpaid fee → hold | `sa/holds`, `fin` | registration/results follow hold; student told why |
| F4-10 | graduate | five-line clearance | clearance request | all lines needed; custody blocks |
| F4-11 | every actor | inbox and dashboard counts after the journeys | `GET /me/inbox`, `GET …/dashboard` | counts equal open items |
| F5-01 | other org admin / outsider / other org student | every prefix `sa acad ctl ex tt sp hr fin pg prw slc`, advising, registrar, public ones with a foreign id | GET + one POST each | 403/404, never data, never 500 |
| F5-02 | student | staff routes of his own faculty | same list | 403 |
| F5-03 | teacher / officer of another unit / org admin with no position | vault, discipline, medical, another unit's queue | vault routes | 403/404; break-glass only for allowed roles, with reason, owner notified |
| F5-04 | anyone | gov-org off | same list | `gov_org_off` everywhere |
| F5-05 | anyone | malformed bodies on 25 POST/PUT routes | — | 4xx, never 500, nothing written |
| F5-06 | former member | transferred-out student, departed advisor | old routes | access ends; history kept |

## 5. Work packages

| WP | Scope | Model | Mode | Files | Reuse (read only the setup: docstring + lines up to the first `# ═════ …AC` marker) |
|---|---|---|---|---|---|
| WP0 | harness, data, report builder, smoke with 3 rows | sonnet | first, alone | `_qa.py`, `_data.py`, `build_report.py`, `qa_smoke.py` | `e2e_org_v2.py` 1–30; `e2e_govorg_students.py` 1–110; `xlsx_formula_injection.py` |
| WP1 | F1-00 … F1-22 | sonnet | parallel with WP2, WP4, WP5 | `qa_f1_admission.py` (00–09), `qa_f1_study.py` (10–22) | `e2e_govorg_students.py`, `e2e_govorg_academic.py`, `e2e_govorg_control.py`, `e2e_registrar.py` |
| WP2 | F2-01 … F2-17 | sonnet | parallel | `qa_f2_distribution.py` (01–09), `qa_f2_cases.py` (10–17) | `e2e_advising_assign.py`, `_requests.py`, `_threads.py`, `_isolation.py`, `_warning.py` |
| WP3 | F3-01 … F3-20 | sonnet | SERIAL | `qa_f3_build.py` (01–12), `qa_f3_ops.py` (13–20) | `e2e_govorg_timetable.py` 1–60, `e2e_govorg_spaces.py` setup, `tt_bigcase.py` `make()`, `tt_validator_unit.py`, `e2e_timetable_v3.py` |
| WP4 | F4-01 … F4-11, F5-01 … F5-06 | sonnet | parallel | `qa_f4_ops.py`, `qa_f5_isolation.py` | `e2e_govorg_requests.py`, `_councils.py`, `_staff.py`, `_seams.py`, `_structure.py` |
| WP5 | UI track (section 7) | sonnet | parallel with WP1/2/4, never with WP3 | front `test/visual/org_qa_golden_test.dart`, back `results/ui.jsonl` | `test/visual/adv_assign_golden_test.dart`, `test/org/govorg_phase4_test.dart` |
| WP6 | Excel, PROGRESS.md, fix queue | haiku | after WP1–WP5 | `results/org_qa_report.xlsx` + front copy | — |
| FIX | section 6, one fixer per cluster | sonnet | ≤2 at once on disjoint files; alone for timetable | — | row `evidence` |
| WP7 | re-run fixed scripts, rebuild Excel, final summary | haiku | last | — | — |

Order: WP0 → (WP1 ‖ WP2 ‖ WP4 ‖ WP5) → WP3 alone → WP6 → FIX → WP7.

Brief for a scenario WP: this file's path, its WP row, its matrix section, sections 1–3, and: "Write the script(s), run them, make every matrix id produce exactly one row. Do not fix product code. When a route or flow does not exist, write a `gap` row saying what exists instead. Report in 15 lines at most."

Size guard: ≤12 rows of setup-heavy flows per script; split past ~450 lines. One organization per script.

## 6. Fix protocol

1. Input: one `fail` row (or a cluster in one module). Start from `evidence`, grep the router, read only the function concerned.
2. Reproduce first. If the SCENARIO is wrong, fix the script and say so in `fixes.json` `note`.
3. Smallest correct change in back and/or front. A changed API contract → a line in back `FLUTTER_API_CHANGES.md`; a new server code → its text in the front code→text map.
4. Verify with ONLY: the row's QA script, the one `tests/org_v2/e2e_*.py` owning the module, and `scripts/lint/async_routes.py --strict` + `scripts/lint/naive_clock.py` when a route or date was touched. Front: `flutter analyze --no-fatal-infos --fatal-warnings <changed paths>` + the one `test/org/govorg_phaseN_test.dart` / `adv_*_test.dart` of that screen. Never a full suite.
5. Timetable fixes (`features/org/schedule/**`, `govorg/timetable/**`): alone; also `tt_validator_unit.py` and `tt_autobuild_unit.py`; never touch `schedule_validator.py` to make a row pass.
6. Commit per repo: `git commit --only <paths> -m "fix(org-qa): <row id> <what>"`; hash into `results/fixes.json`; re-run (row `pass`); commit jsonl + `fixes.json`.
7. Not fixable well in one sitting (product decision, new table/migration, new screen, new provider): leave `gap`/`fail`, `note`: why, a 3-line design, size S/M/L. No half fixes.
8. No migrations unless the owner agrees.

## 7. UI track (WP5)

Screens (front `lib/features/org/`): `govorg/go_sa_pages.dart`, `go_activation.dart`, `go_acad_pages.dart`, `org_registrar_member.dart`, `go_ctl_pages.dart`, `go_ctl_desk_pages.dart`, `org_my_exams.dart`, `govorg/timetable/go_tt_home.dart`, `go_tt_wizard.dart`, `go_tt_grid.dart`, `go_tt_build.dart`, `go_tt_findings.dart`, `go_tt_publish.dart`, `go_tt_my_week.dart`, `go_space_pages.dart`, `go_home_page.dart`, `go_unit_page.dart`, `go_requests_pages.dart`, `go_councils_pages.dart`, `advising/adv_*` (visual tests: `adv_assign_golden_test.dart`, `adv_case_golden_test.dart`, `adv_support_golden_test.dart`, `adv_setup_golden_test.dart`, `gov_requests_golden_test.dart`).

Method (no web build):
1. Re-render the 5 existing visual files: `flutter test test/visual/<file> --update-goldens`.
2. ONE new `test/visual/org_qa_golden_test.dart` shaped like `adv_assign_golden_test.dart`: ≤12 scenes of the gov-org screens from plain-value views with fixtures from `test/org/govorg_phase4..7_test.dart` and `govorg_tt_*_test.dart`; 390×844 and 1440×900, Arabic light, plus 3 dark. A page that needs the network → "not reviewed".
3. Open ≤24 PNGs and score: one primary action per screen; no button without a clear place (floating rows of unrelated buttons, same action twice); spacing on the kit scale; kit components only (`app_buttons.dart`, `app_chips.dart`, `app_header.dart`, `app_kpi.dart`, `app_data_table.dart`, `lib/design/gov/gov_blocks.dart`), `context.colors` only; no overflow / clipped Arabic; empty, loading, error states; phone layout not a squeezed desktop; same thing same name and place everywhere.
4. One row per finding in `results/ui.jsonl` (flow `UI`, id `UI-nn`, `screen`, `evidence` = PNG path, S3/S4; S2 for overflow or unreachable action).
5. Fix only mechanical findings (raw widget → kit widget, duplicate button, spacing constant, overflow), verified by `flutter analyze --no-fatal-infos --fatal-warnings <paths>` and the screen's `expectNoLayoutErrors` test (add 1366×768 for gov-org, Q-14). Flow or layout changes → a row with a proposal.
6. Commit the test file, not hundreds of PNGs (keep the ≤24 reviewed under `docs/org-qa/ui/`).

## 8. Done means

- Every matrix id has exactly one row; no `blocked` without the id it waits for.
- `org_qa_report.xlsx` in both places, opens in Excel, RTL, summary + six flow sheets.
- Every `fail` has a `fix_commit` and a passing re-run, or a note with reason and proposal.
- `docs/org-qa/PROGRESS.md` current. Nothing pushed, nothing merged.

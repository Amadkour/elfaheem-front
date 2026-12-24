# Org / gov-org flow QA — progress

Plan: `docs/org-qa/PLAN.md`. Branch `feature/org-flow-qa` (front `_wt/oqa-front`, back `D:/platform/nextbrain/back/_wt/oqa-back`). Nothing is pushed or merged; the owner decides.

To resume: take the first row that is not `done`, read only that WP's row and matrix section in PLAN.md.

| WP | Scope | Model | Mode | Status | Rows (pass / fail / gap / blocked) | Commit (back / front) | Notes |
|---|---|---|---|---|---|---|---|
| WP0 | harness `_qa.py`, `_data.py`, `build_report.py`, `qa_smoke.py` | sonnet | first, alone | done | smoke only (1/1/1/0, rows deleted) | back ffeb5b66 / – | `exec(Q.setup("e2e_govorg_students.py", "# ═════ STU-AC1"), globals())`; `Q.file_engine()` before setup for timetable builds; NID check digit not enforced (D-1206) |
| WP1 | F1 student journey | sonnet | parallel | done | 12 / 8 / 3 / 0 | back f5f62b6f / – | fails F1-01, 02, 06, 09 (student_affairs), F1-10, 12, 13 (S1), 14 (academic/registrar); gaps F1-00, 04, 19 |
| WP2 | F2 advising | sonnet | parallel | done | 13 / 1 / 3 / 0 | back acc6860b / – | fail F2-05; gaps F2-10, F2-11, F2-14; notes F2-08 (plain join hook tells nobody), F2-09 (rebalance leaves new advisors empty) |
| WP4 | F4 faculty operations + F5 isolation | sonnet | parallel | done | 8 / 7 / 2 / 0 | back 227e3619 / – | fails F5-02 (S1 council session leak), F5-05 (500s), F5-06, F4-01, F4-02, F4-09, F4-11; gaps F4-08, F4-10. Scripts: qa_f4_{ops,councils,staff,spaces,control}.py, qa_f5_{isolation,former}.py (isolation takes minutes) |
| WP5 | UI track | sonnet | parallel, never with WP3 | done | 20 rows: S3 9, S4 11 (17 fail, 3 gap) | back c25babde / front 9f142e125 | UI-01..04 fixed in front 9f142e125 (add to fixes.json in WP6); not reviewed: go_home, go_unit, go_requests, go_councils, go_ctl_desk, go_activation, go_tt_home/findings, org_registrar_member, org_my_exams, other adv pages; UI-20 check in real app |
| WP3 | F3 timetable | sonnet | SERIAL, alone | done | 11 / 5 / 4 / 0 | back e12ae0a1 / – | BASE 88/88, 0 hard, 1.1 idle/instructor, 1.9 days, 2.9 s. fails F3-03, 10, 11, 12, 20; gaps F3-05, 08, 09 (S1 cross-org double booking), 18; autobuild poll thread crash ("solve() has not been called") |
| WP6 | Excel + fix queue | haiku | after WP1–WP5 | done | report 98 rows (summary + 6 flows + data sets); fixes.json 50 entries (33 added) | back bb37b315 / – | the fixes.json map is in back `tests/org_qa/results/`; the xlsx sits in both repos |
| FIX | fix loop (PLAN §6) | sonnet | ≤2 at once; alone for the timetable | done | fix queue filled in WP6 (50 entries, fixes.json); no new product code in this step; WP7 confirmed the fixes that the scripts cover | back see fix queue / front see fix queue | fixes stay as they landed; the UI fixes are not re-run (golden track) |
| WP7 | re-runs, final Excel, final summary | haiku | last | done | final re-run of all 13 qa_* scripts (one at a time): F1 21/0/3, F2 15/0/2, F3 18/0/2, F4 11/0/0, F5 5/1/0; UI rows not re-run (golden track) | back bb37b315 / front (see commit log) | no status changed between the pre-run snapshot and the final run; F5-06 still fails (see gaps) |

Status values: `todo` · `running` · `done` · `partial` (say what is left in Notes).

## Fix queue

| Row id | Severity | Module / file | Fixer status | Commit | Note |
|---|---|---|---|---|---|
| F1-01, F1-02, F1-06, F1-09 | S2 | govorg/student_affairs | done (qa_f1_admission 8/0/2, e2e_govorg_students 279 passed) | back 5131df87, front a7879c4e5 | re-run test/org/govorg_phase4_test.dart in WP7 (did not compile mid-run because of other agents' uncommitted edits); check rollover advances academic_level |
| F1-10, F1-12, F1-13, F1-14 | S1/S2 | academic/registrar, govorg/academic | done (qa_f1_study all pass but F1-19 gap; e2e_registrar 85/85, e2e_govorg_academic 287/287) | back 45b5b5be + 78ecc69c, front 254b9acdf | F1-14: gov orgs only, denial is a pending decision (CTL-R6), other orgs stay automatic with undo. Gov timetable creates no attendance sessions (open). F1-19 design: control sheet reads OrgRegistration.denied; deprived only on a confirmed decision; DN + no seat (S/M) |
| F2-05, F2-08, F2-14 | S2 | advising | done (qa_f2 all pass but F2-10/11 gaps; algo 52, assign 388, requests 344, isolation 2903) | back 7ee6f1b2, f976ac3c, b4f2bcb3, 0a217ab1, d42e7878; front 0c6e951b4 | notes (size M): vice-dean step, F2-09, F2-10, F2-11 in fixes.json |
| F4-01, 02, 08, 09, 10, 11 | S2/S3 | govorg positions, rtypes, inbox, seeds, discipline | done (f4_ops 6/0/0, f4_control 1/0; e2e structure/requests/staff/seams/control/postgrad/finance/councils exit 0) | back 3acc87ff, front d59d19628 | F4-10 seed only for new orgs; F5-06 note (M): FK SET NULL migration or soft status='removed' |
| F5-02 (S1), F5-05 | S1/S2 | govorg councils router, sa/acad/slc bodies | done (qa_f5_isolation 5/5; e2e councils 264, students 279, academic 287, student_life 396) | back 077b2d98, rows 5d254811 | also closed GET councils/{cid} + followups; GET /councils still lists names + member counts to all members; open: POST slc/crisis/report creates incidents from junk |
| F3-03, 08, 09 (S1), 10, 11, 12, poll-thread crash | S1/S2 | govorg/timetable, spaces, staff | done (qa_f3_build 11+1 gap, qa_f3_ops 6+1 gap+F3-20; validator/autobuild/gaps units, e2e timetable 323, staff 290, spaces 437, timetable_v3 77) | back 290f1d6c, f8711fff, f8985972, 763e8de4; front 54b4ae9f4 | BASE unchanged (88/88, 2.5 s); F3-11 now 80 (optimal); notes F3-05, F3-18, F3-12 remainder (no screen for breaks / day off) |
| F3-20, F5-05b (crisis junk), F1-21b (rollover level) | S2 | govorg/exams, student_life, student_affairs | done (e2e control 326, student_life 405, students 280; qa_f3_ops 7/0/1, qa_f1_study 13/0/1) | back 0a4b6b4d, 0ecaecdf, 74668af4, e5566771 | rota publish 409 `rota_short`, no override (spec gives none) |
| UI-15, UI-19, UI-20, F3-20 (front) | S3/S4 | front advising, timetable publish, exam rota | done (govorg_phase4/7, tt_t9, adv_* tests pass) | front bb9690c11, a403f6861, 0cab55362, a0147b98c | UI-20 was the test font only (Inter has the arrow) |
| UI-01..04 | S3/S4 | front go_* pages | done | front 9f142e125 | |
| UI-05, 07–09, 11, 12, 14–18 | S3/S4 | front go_* pages | done (govorg phase4–7 + tt 86 pass, golden 12/12) | front 75104b8b9 (+ back 45b5b5be for UI-09) | partial: UI-10 pinned bar, UI-13 cohort-warning button, UI-08 next-step action, UI-15 «منشور» wraps on phone; UI-06 owner decision; UI-19/20 advising not done; UI-17 download + UI-11 chat untested in real app |

## Gaps kept for the owner (not fixed in this job)

Every row still `gap` or `fail` after the final run. Proposals come from `results/fixes.json` (back); where it has none, the row's own evidence is the source.

| Row id | What is missing | What exists instead | Proposal | Size |
|---|---|---|---|---|
| F1-00 | No self-application route for a high-school student to join the faculty | Only the nomination-list path (cycle → import → activation); `new_student_enrollment` needs faculty membership (403 org_forbidden) | Product decision first: open a self-apply form for a cycle, or keep nomination-only and say so in the guide | owner decision, then M |
| F1-04 | Activation page for nominees is reachable only from the sign-in screen; no phone OTP | Signed link and the «تفعيل حساب طالب مرشّح» entry; a person with national ID + seat + total can activate | Add the SMS OTP step (Q-28) and a public link to the activation page (Q-27) | M |
| F1-19 | Denied (DN) registrations are not read by the exam control sheet | Results and hiding after delivery work; control sheet has no `denied` signal | Control sheet reads OrgRegistration.denied; deprived only on a confirmed decision; DN + no seat (S/M) | S/M |
| F2-10 | No «sensitive» flag on an advising message; a participating advisor reads all messages | Academic message on the file works (201, advisor notified, status open) | Sensitive flag on the thread (new column + migration); read by primary advisor and director only via case_access; switch in the new-message sheet | M |
| F2-11 | No general queue for students who have no advisor; message refused 422 | Student page opens and says they have no advisor | Thread with no advisor owned by the advising directors' queue; director assigns an advisor and the thread moves (nullable advisor + director list) | M |
| F3-05 | No merge suggestion for small groups | Full distribution 88/88 with stats; room fit shown | Preflight warning `merge_suggested` for sibling sections whose sizes fit the smallest room; one-tap merge in go_tt_groups | M |
| F3-18 | No one-day substitute on a published faculty schedule (409 schedule_govorg_owned) | Ramadan timing works (08:00 → 09:30) | Allow an occurrence override (substitute, one date) on govorg-owned schedules for planner / unit head, validated against facts; button on week view and exceptions | M |
| F5-06 | Removing a member deletes their history (advisor rows 4→3, removed student 1→0) | Access ends correctly: no advising/registrar route answers them | FK SET NULL migration, or soft status `removed` | M |
| UI-05 | Next-step action is a grey line at the bottom of the page | Plain text row | Card with a «ابدأ المراجعة» button above the stages | S |
| UI-06 | One tall card per row, same icon, one per line | `govTileColumns` (UX-R16) chose one column on purpose | Compact two-column count cards from 360 px, owner decision | S, owner decision |
| UI-07 | «إغلاق الدورة» sits with daily actions and wraps alone on phones | Action exists | Move the final action apart from daily actions | S |
| UI-08 | «إعفاء من هذه الورقة» is full width on every sheet; no main action | Action exists | Move to the ⋮ menu; one primary button for the next step | S |
| UI-09 | Switch works although the row says «غير متاح لك الآن»; reason not shown | Back refuses the change | Disable the switch with the reason; back fix 45b5b5be already in place | S |
| UI-10 | Load counter in plain ink; reason below the course list, far from it | Counter exists | Sticky bar at the bottom with load, reason and button | S |
| UI-11 | Advisor's student names are one comma-separated paragraph | Names visible | Name list with tap target | S |
| UI-12 | «جدول المهام: معتمد» badge inside the button row; approve button still shown after approval | Approval works | Badge out of the buttons; hide approve after approval (check the server condition) | S |
| UI-13 | Warning «فرق لا يغطيها أي كنترول» has no button; three unrelated buttons at the foot | Warning text | Button on the warning; group the three actions | S |
| UI-14 | Lock icon alone beside undo/redo, no title or frame | Icon | Label or frame on the lock | S |
| UI-15 | Reasons under a disabled button as bullets; «منشور» wraps alone on phones | Publish flow works | Reasons as a list in the bar; shorter step labels | S |
| UI-16 | «إتاحة المكان» is a faint button wrapping alone; completion ring has no title | Actions exist | Equal-weight buttons; title and percentage on the ring | S |
| UI-17 | Door code shows only a long text link | Link | Show the code with print and copy buttons | S |
| UI-18 | One vertical list at all widths (cards 1440 px wide on desktop) | Content | Adjacent columns from 900 px | S |
| UI-19 | 17 cards in one «العمل» list on phones | Advising setup works | Group into sections with headers | S |
| UI-20 | Arrow shows as an empty box in the screenshot | Likely the test font only (Inter has the arrow) | Check on web and phone; if real, replace with an icon | S |

Notes not in the matrix (fixes.json): F2-09 (rebalance leaves new advisors empty; M: «even out» option, preview + toggle), F3-12 remainder (no break-after screen, no per-instructor day off; M, migration). The poll-thread crash of the timetable autobuild is fixed in back 763e8de4 (no row id).

Also open, not re-run in this job: the UI rows (`results/ui.jsonl`) are the WP5 golden-track results. Fixed rows (UI-01..04, 05, 07..09, 11, 12, 14..19, 20) still show `fail` / `gap` in the xlsx, with their fix commit listed beside them. A real-app check is owed for UI-11 and UI-17.

## Known before the run

- High-school → faculty admission exists only from a nomination list: cycle → import → the nominee activates with national ID + seat number + total → data and documents → desk → enrolment confirmation. No self-application. Q-27 (no link opens the activation page) and Q-28 (no SMS OTP) are open in `docs/gov-org/OPEN_QUESTIONS.md`.
- Back code is in `features/org/**`; `routers/organization` and `services/organization` are empty.
- The venv has `openpyxl` and `ortools`; no `xlsxwriter`, no `python-docx`.

## Final summary

Totals per flow, first run (WP tables) → final run (WP7). Pass / fail / gap.

- F1 student journey: 12 / 8 / 3 → 21 / 0 / 3 (24 rows; F1-21b added with its fix, pass).
- F2 advising: 13 / 1 / 3 → 15 / 0 / 2 (F2-05 fixed, F2-14 and F2-08 closed).
- F3 timetable: 11 / 5 / 4 → 18 / 0 / 2 (fails F3-03, 10, 11, 12, 20 fixed; gaps F3-05, F3-18 left).
- F4 faculty operations + F5 isolation: 8 / 7 / 2 → 16 / 1 / 0 (F4 11 / 0 / 0; F5 5 / 1 / 0; only F5-06 fails).
- UI (WP5 golden track): 0 / 17 / 3 → 0 / 17 / 3 in the xlsx; the fixes are in front commits but this track was not re-run.
- Total: 44 / 38 / 15 (97 rows) → 70 / 18 / 10 (98 rows, 0 blocked). Gaps and fails left: 28.
- No row regressed: every row's status matched the pre-run snapshot after the re-run.
- Timetable: BASE 88/88 hard 0; F3-11 now 80 (optimal); build job no longer crashes.

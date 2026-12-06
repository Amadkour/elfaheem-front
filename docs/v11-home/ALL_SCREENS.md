# v11: every screen to the design (plan for the waves after the student home)

Planner output, 2026-12-05. Wave 0 (student home + foundation) is `docs/v11-home/PLAN.md`, written by another
planner; it did not exist when this was written, so check the two against each other before wave 1 starts.

## 0. What this plan rests on

- **Source of truth**: `D:/platform/redesign-ref/design/*.dc.html` + `kit.css`; rendered states in
  `D:/platform/redesign-ref/ref/<area>/NNN_<File>_<state>.{web,phone}.png` (570 states, `ref/index.json`).
- **The earlier job already built almost every screen** (`docs/redesign/`: `SCREEN_MAP.md` has one row per state with
  its Flutter file, `KIT_SPEC.md` §5.1 maps `kit.css` to `lib/design/`). This plan does not repeat those 570 rows; a
  task reads its own rows there. Paths in `SCREEN_MAP.md` predate some new files; the table in §1 has today's.
- **How the gap was measured**: 9 pairs (ref PNG vs the committed golden) were opened: student home, exams list,
  subject page, games, teacher home, parent today, admin students, super home, and the shells. The goldens on disk
  may be older than the code, so **every task starts by re-rendering its goldens**. Ratings for screens not opened
  are inferred from those 9 and from `SCREEN_MAP.md` / `REPORT.md`, not seen.
- **Finding**: layout and content are close almost everywhere. What differs is the same on every screen (the skin):

| # | Systemic difference (seen in all 9 pairs) | Fixed in |
|---|---|---|
| 1 | Hero is flat petrol (D-1920); design is a radial gradient with blurred blobs and `.k-hero-shapes`, `28 28 96` padding, body overlaps by 66 | wave 0 |
| 2 | Headings use the editorial face at w600; design is Noto Naskh Arabic 700 everywhere, Aref Ruqaa only for the greeting line (`.k-ruqaa`) | wave 0 |
| 3 | Latin digits and mono-looking numerals in tags / tables; design is Arabic-Indic | wave 0 (`platform_settings.digits`) |
| 4 | Sidebar / top bar: design has 260 px gradient sidebar, 68 px top bar with `small` over `h1`, 42 px round tools, search 300×42. Inner pages today draw their own coloured title band + back button under the bar | wave 0 (shell) + K8 |
| 5 | Cards: design radius 24, shadow `0 20 44 -20 rgba(0,20,64,.28)`, no border; today thin border + dotted page background | wave 0 |
| 6 | Buttons flat orange; design is a 3-stop gradient per area (`--btn-a/b`), 48 high, radius 24, `sm` 38, coloured shadow | K1 |
| 7 | Stat tiles on heroes: design label under a 26 px number, optional delta / sparkline row; today icon + number inline | wave 0 (`AppHeroStat`) + K3 |
| 8 | Tags, chips, segmented pill, tiles, inputs: heights 24 / 34 / 38+4 / 42 px icon box / 48, radii 12 / 17 / 22 / 18 / 14 | K2–K4 |
| 9 | Tables: design has filter chips row, navy bulk bar, round avatars with gradient, `...` row menu | K7 |
| 10 | Copy: goldens show a mix of the design's Saudi strings and other wording | per-area string tasks |

- **Two products**: one code base. Implementers write **roles and tokens only** (`context.colors`, `kit.*`,
  `AppAreaScope`), never a hex from `kit.css`. NextBrain resolves them to petrol + orange (`docs/redesign/BRANDS.md`),
  Alfaheem to the design's own values through its `sync/kit_palette_alfaheem.py`. Geometry, type, components and
  layout are identical in both. Colour-exact comparison against the ref PNGs is done in the Alfaheem worktree after a
  sync (§5), never by putting Alfaheem values in NextBrain.
- **Earlier deviations that "100 %" reopens** (`KIT_SPEC.md` §9): D2 48 px tabs (design 44), D4 no blur on bars,
  D6 w600, D7 no script font, D8 gutter 24 (design 28), D10 Latin digits in NextBrain, flat heroes (D-1920, the owner's
  own choice for NextBrain). Wave 0 owns these calls; this plan assumes they go to the design's values. Privacy
  deviations (no seat counts, no classmates) stay.

## 1. Inventory

Gap: **close** = skin only (waves 0–1 nearly finish it) · **medium** = some blocks differ in order, content or
component · **far** = different layout · **missing** = not built. "States" = number of ref states (each has web + phone).
Paths are under `lib/features/` unless they start with `lib/` or `landing/`. Golden = the test file under
`test/visual/redesign/` that renders it.

### Student (ref `student/`, 211 states)

| Design file (ref numbers) | States | Flutter today | Golden test | Gap |
|---|---|---|---|---|
| `StuHome` (001) | 1 | `home/student/home_screen.dart`, `home_hero.dart`, `home_sections.dart`, `home_continue.dart`, `home_live.dart` | `sa/sa_home_golden_test.dart` | wave 0 |
| `Stu1Auth` (002–025) | 24 | `onboarding/join/*`, `auth/login_screen.dart`, `auth_shell.dart`, `register_screen.dart`, `kid_code/`, `forget_screen.dart`, `mfa_verify_screen.dart`, `account_approval_page.dart`, `account_fee_page.dart`, `verify_way.dart`, `username_confirm.dart` | `sa/s7a_auth_golden_test.dart`, `sa/sa_auth_golden_test.dart` | medium |
| `Stu1Public` (026–032) | 7 | `home/student/dashboard/`, `guest/*`, `share/`, `profile/legal/` | `sa2/sa2_golden_test.dart` | medium |
| `Stu1Discover` (033–041) | 9 | `courses/student/my_courses/`, `courses/category/`, `courses/student/list/`, `home_journey.dart`, `profile/student_favorite_screen.dart` | `sa/stu_discover_golden_test.dart`, `sa2/` | medium |
| `Stu1Learn` (042–055) | 14 | `sessions/material/`, `sessions/video/`, `attendance/`, `live/room/prejoin.dart`, `records/` | `sb/learn_golden_test.dart`, `sb/live_golden_test.dart` | medium |
| `Stu1Comm` (056–067) | 12 | `messaging/chat/`, `messaging/inbox/`, `messaging/notification/`, `profile/compalints/`, `rag/rag_chat_screen.dart` | `sa/stu_chat_golden_test.dart`, `sa/stu_comm_golden_test.dart` | medium |
| `Stu2Exams` (068–092) | 25 | `exams/` (list, `exam_consent_screen.dart`, `exam_taking_screen.dart`, `exam_result_screen.dart`, review, offline) | `sc/sc_exams_golden_test.dart` | close (list seen); take / result medium |
| `Stu2Store` (093–104) | 12 | `store/store_tab.dart`, `store_item_page.dart`, `store_checkout.dart`, `store_library.dart`, `store_reader.dart` | `sd/sd_screens_golden_test.dart` | medium |
| `Stu2Games` (105–124) | 20 | `games/games_tab.dart`, `games/learner/`, `games/shell/`, `games/champions/`, `games_progress.dart` | `sa/` `stu_games_*`, `test/visual/games_home_v4_golden_test.dart` | **far** (seen: today a map adventure; design is a hub with mascot hero, continue card, champions band, 3 tiles, levels / quick games) |
| `Stu2Quran` (125–135) | 11 | `quran/quran_tab.dart`, `quran_progress.dart`, `quran_record_sheet.dart`, `self_learning/` | `sa/quran_nahw_golden_test.dart`, `sa/daily_lessons_golden_test.dart` | medium |
| `Stu2Nahw` (136–143) | 8 | `nahw/nahw_tab.dart`, `nahw_lesson_page.dart`, `nahw_exercise_view.dart` | `sa/nahw_lesson_golden_test.dart` | medium |
| `Stu2Teachers` (144–154) | 11 | `teachers/teacher_discovery.dart`, `teachers_parts.dart`, `profile/course_instractor_profile.dart` | `sd/sd_screens_golden_test.dart` | medium |
| `Stu2Analysis` (155–160) | 6 | `analytics/student/*` | `sc/sc_more_golden_test.dart` | medium |
| `Stu2Schedule` (161–167) | 7 | `calendar/schedule_page.dart`, `student_schedule_parts.dart`, `calendar_meeting.dart` | `sc/sc_more_golden_test.dart` | medium |
| `Stu2Money` (168–190) | 23 | `payments/enrollment/`, `payments/subscription/`, `payments/points/`, `rewards/` | `sd/sd_money_golden_test.dart` | medium |
| `Stu2Profile` (191–211) | 21 | `profile/profile_screen.dart`, `profile_hero.dart`, `sd_area.dart`, `display/`, `study_profile/`, `about/`, `privacy_export.dart`, `downloads/`, `certificates/` verify | `sa/stu_account_pages_golden_test.dart` | medium |

### Subject page and booking (ref `subject/` 30, `booking/` 20)

| Design file | Flutter today | Golden test | Gap |
|---|---|---|---|
| `SubjM/WGuest` | `courses/student/details/course_detail_screen.dart`, `components/` | `bk/booking_golden_test.dart` (`bk_subj_guest`) | medium |
| `SubjM/WMain`, `BookM/W6` | `courses/course_space/subject_space.dart`, `subject_space_parts.dart`, `subject_panel.dart`, `lib/design/book/` | `sb/subject_golden_test.dart`, `book/subject_book_golden_test.dart` | medium (seen: hero has no design top band, book is flat and oversized, extra tiles in the side column) |
| `SubjM/WLesson`, `SubjM/WBook` | `subject_lesson_panel.dart`, `subject_lessons_page.dart` | `sb/subject_golden_test.dart` | medium |
| `SubjM/WLive`, `SubjM/WFsLive` | `live/room/*` (student private room) | `sb/live_golden_test.dart` | medium (opus: platform objects) |
| `SubjM/WFsVideo` | `sessions/video/video_player_screen.dart`, `vod_player_parts.dart` | `sb/learn_golden_test.dart` (`sb_player*`) | medium |
| `SubjM/WChat`, `SubjM/WBot`, `SubjM/WBotOff`, `SubjM/WCal`, `SubjM/WCal0` | `subject_panel.dart` + `messaging/chat/`, `rag/`, `calendar/` | `bk/` (`bk_subj_bot*`, `bk_subj_cal`) | medium |
| `SubjM/WNotes`, `NotesPen`, `NotesType` | `notebook/*` | `sb/notebook_golden_test.dart`, `sb/notebook_dock_golden_test.dart` | medium |
| `BookM/W1`–`5`, `4L` (and `BookFlow`) | `booking/booking_flow_page.dart`, `booking_parts.dart`, `booking_sign_in_sheet.dart`, `booking_transfer_sheet.dart` | `bk/booking_golden_test.dart` | close–medium |

### Teacher (ref `teacher/`, 105 states)

| Design file (ref numbers) | Flutter today | Golden test | Gap |
|---|---|---|---|
| `Tea1Home` (001–010) | `home/teacher/home_screen.dart`, `t1_home_cards.dart`, `t1_home_parts.dart`, `todo/`, `go_live*.dart` | `t1/t1_home_golden_test.dart`, `t1_home_full_golden_test.dart` | medium (seen: Go-live is a full-width bar instead of a hero button; stats lack sparkline / delta; course cards differ) |
| `Tea1Courses` (011–017) | `courses/teacher/courses_screen.dart`, `home/teacher/classroom/`, `lib/design/master_detail/` | `t1/t1_courses_golden_test.dart` | medium |
| `Tea1Wizard` (018–025) | `courses/teacher/course_form_screen.dart`, `courses/course_setup.dart` | `t1/t1_wizard_golden_test.dart` | medium |
| `Tea1Course` (026–034) | `sessions/teacher/`, `courses/course_space/course_space.dart`, `course_teacher_hero.dart` | `t1/t1_course_golden_test.dart` | medium |
| `Tea1Class` (035–045) | `attendance/`, `courses/course_profile/`, classroom pages | `t1/t1_class_golden_test.dart` | medium |
| `Tea1Live` (046–049) | `live/room/prejoin.dart`, `live/room/room.dart`, lobby, ended | `t1/t1_live_golden_test.dart` | medium (opus) |
| `Tea2Schedule` (050–054) | `calendar/schedule_page.dart`, `teacher_schedule_parts.dart`, `calendar_views.dart` | `t2b/t2b_schedule_golden_test.dart` | medium (phone week is still a time grid, REPORT §5) |
| `Tea2Analysis` (055–059) | `analytics/teacher/`, `data_lab/` | `t2/t2_analysis_golden_test.dart` | medium |
| `Tea2Account` (060–063, 067, 101–102) | `profile/profile_screen.dart`, `update_account_widget.dart`, `public_profile/`, devices, complaints | `t2b/t2b_account_golden_test.dart` | medium |
| `Tea2Money` (064–066, 087–089) | `profile/teacher/payout/`, `ads/ads_pages.dart`, `store/manage/` | `t2/t2_screens_golden_test.dart` | medium |
| `Tea2Certs` (068–077) | `certificates/` | `t2/t2_screens_golden_test.dart` | medium (designer is a studio: keep, restyle chrome only) |
| `Tea2Exams` (078–086) | `exams/hub/`, `exams/hub/create/`, grading | `t1/t1_exams_golden_test.dart`, `t1_grade_golden_test.dart` | medium |
| `Tea2Teach` (090–100) | `teachers/teacher_onboarding.dart`, `package_wizard.dart`, `quran/quran_teacher_*` | `t2/t2_screens_golden_test.dart` | medium |
| `Tea2Chat` (103–105) | `messaging/chat/` | `t2b/t2b_chat_golden_test.dart` | close after the student chat task |

### Parent (ref `parent/`, 39 states)

| Design file | Flutter today | Golden test | Gap |
|---|---|---|---|
| `Pa2Today` (001–004) | `parent/parent_overview_page.dart`, `parent_pulse*.dart`, `parent_message_teacher.dart` | `pa/pa_today_golden_test.dart` | close (seen on phone: same blocks, same order; skin only) |
| `Pa2Kids` (005–013) | `parent/parent_children_page.dart`, `pa_child_pages.dart`, `parent_consent.dart` | `pa/pa_kids_golden_test.dart` | close–medium |
| `Pa2Reports` (014–016), `Pa2Alerts` (017–018) | `parent_reports_page.dart`, `parent_alerts_page.dart` | `pa/pa_reports_golden_test.dart` | close–medium |
| `Pa2More` (019–021), `Pa2Pay` (022–024) | `pa_more_page.dart`, `parent_link_screen.dart`, `parent/pay/` | `pa/pa_more_golden_test.dart` | medium |
| `Pa2Shared` (025–030) | `pa_chat_frame.dart` + shared chat / calendar / inbox / complaints | `pa/pa_more_golden_test.dart` | follows the student tasks |
| `Pa2Gate` (031–039) | `parent/signup/`, `onboarding/join/`, `auth/account_fee_page.dart` | `sa/s7a_auth_golden_test.dart` | follows the auth task |

### Admin (ref `admin/`, 52) and super admin (ref `super/`, 107)

All in `lib/features/admin/` (+ `adm_kit.dart`); goldens in `a1/`, `a2/`, `a2x/<letter>/`.

| Design file | Flutter today | Golden test | Gap |
|---|---|---|---|
| `AdmHome` (001–004) | `admin_overview_page.dart`, `admin_home_body.dart`, `admin_global_search.dart`, `admin_more_page.dart` | `a1/a1_home_golden_test.dart` | medium |
| `AdmStudents` (005–013) | `admin_users_page.dart`, `admin_list.dart`, `admin_filters.dart`, `admin_bulk.dart`, `lib/design/master_detail/student_detail.dart` | `a2x/g/students_golden_test.dart`, `student_detail_golden_test.dart` | medium (seen: no 4 hero stats, no pending-accounts strip, no filter chips row, bulk bar and row menu differ, extra email column) |
| `AdmTeachers` (014–020) | `teachers/teacher_review_admin.dart`, `admin_entity_manage.dart`, `admin_required_documents_page.dart` | `a2x/g/teachers_golden_test.dart` | medium |
| `AdmCourses` (021–025) | `admin_courses_page.dart` | `a2x/h/courses_golden_test.dart`, `a2x/j/course_detail_golden_test.dart`, `a2x/o/` | medium |
| `AdmPeople` (026–031) | `admin_parent_linking_page.dart`, `admin_send_message_page.dart`, notices | `a1/a1_people_golden_test.dart`, `a2x/k/people_golden_test.dart`, `a2x/l/parents_golden_test.dart` | medium |
| `AdmApprovals` (032–038) | `admin_account_approval.dart`, `admin_devices_page.dart`, `payments/enrollment_request/` | `a2x/j/approvals_golden_test.dart`, `a2x/k/approvals_golden_test.dart`, `a2x/l/queues_golden_test.dart` | medium |
| `AdmContent` (039–044) | `admin_categories_page.dart`, `quran/admin/`, `games/admin/`, `store/manage/`, help | `a2x/l/content_golden_test.dart`, `a2x/p/categories_golden_test.dart` | medium |
| `AdmSupport` (045–048), `AdmData` (049–052) | complaints hub, audit, `admin_datacenter_page.dart`, `exports/` | `a2x/f/support_golden_test.dart`, `data_pages_golden_test.dart` | medium |
| `SupHome` (001–008) | `admin_overview_page.dart`, `admin_home_body.dart`, `admin_analytics_page.dart` | `a2/sup_home_golden_test.dart`, `a2x/a/analytics_golden_test.dart` | close (seen: same blocks; "live now" card shows assistant numbers instead, see §4) |
| `SupFinance` (009–023) | `admin_finance_page.dart`, `admin_payouts_page.dart`, `admin_payment_page.dart` | `a2x/a/`, `a2x/k/finance_golden_test.dart`, `payouts_golden_test.dart` | close–medium |
| `SupPricing` (024–037), `SupAdmins` (038–045) | `admin_fees_page.dart`, `admin_points_page.dart`, `admin_subscriptions_page.dart`, `admin_admins_page.dart`, `admin_view_as_page.dart` | `a2x/i/pricing_golden_test.dart`, `a2x/i/admins_golden_test.dart`, `a2x/k/admins_golden_test.dart` | close–medium |
| `SupPlatform` (046–064) | `admin_platform_settings_page.dart`, `modules/`, `admin_features_page.dart`, `admin_auth_settings_page.dart`, `edu/` | `a2x/d/*` | close–medium |
| `SupSystems` (065–074), `SupSite` (075–083), `SupReleases` (084–090), `SupAds` (091–096) | `live_settings/`, `admin_exam_policy_page.dart`, `admin_ai_controls.dart`, `admin_theme_page.dart`, `admin_legal_page.dart`, `admin_app_versions_page.dart`, `ads/ads_pages.dart` | `a2x/e/*` | close–medium |
| `SupData` (097–105), `SupAccount` (106–107) | `admin_datacenter_page.dart`, `exports/`, trash, `admin_profile_page.dart` | `a2x/f/data_pages_golden_test.dart`, `a2x/j/account_golden_test.dart` | close–medium |

### Landing (ref `landing/`, 6) and `Bot.dc.html`

| Design file | Today | Gap |
|---|---|---|
| `LandingStudentM/W`, `LandingM/W` (parents), `LandingTeacherM/W` | `landing/` (Astro, persona pages built in phase 7) | not opened here: first step of task L1 is a screenshot pass |
| `Bot.dc.html` (the floating assistant) | `rag/app_assistant.dart` | not in `ref/`; render from the HTML in task S5 |

Nothing in the design is "missing" as a screen any more (the phase-0 `missing` rows were built). What is missing is
listed per state in `REPORT.md` §5 and in §4 below.

## 2. Shared components (wave 1)

`kit.css` class → the widget to bring to the design's exact numbers. One task per row group; file sets are disjoint.
Wave 0 is assumed to own `app_hero.dart`, `AppCard` in `app_kit.dart`, `app_shell*.dart`, `app_tokens.dart`,
`app_gradients.dart`, fonts and digits; if its PLAN.md leaves one of them out, add it to the matching task here.

| Task | `kit.css` | Files (only these) | Target numbers | Model |
|---|---|---|---|---|
| K1 buttons | `.k-btn` (+ `hot`, `ghost`, `danger`, `sm`), `.k-ib`, `.k-float` | `lib/design/app_buttons.dart`, `chrome_button.dart`, `app_back_button.dart` | h 48, pad 22, radius 24, 15 px / 700, 3-stop gradient `btn_a → btn_b → btn_a` from the area set, coloured shadow; `sm` 38 / 16 / 13.5; ghost = white, 1.5 line, area ink; danger = white, `#C2410C` role; press squash `.94, 1.04` | sonnet |
| K2 pills | `.k-seg`, `.k-chip`, `.k-tag` (+ g o r p y n), `.k-cnt`, `.k-role` | `app_tabs.dart`, `app_chips.dart`, `app_badges.dart`, `attention_badge.dart` | seg: pad 4, radius 22, track role, button 38 / radius 19 / 13.5, selected white + shadow; chip 34 / radius 17 / 1.5 line, on = brand ink fill; tag 24 / radius 12 / 11.5; count 22 round, coral | sonnet |
| K3 tiles and numbers | `.k-tile`, `.k-ico`, `.k-stat.light`, `.k-bar`, ring, `.k-count`, `.k-rules`, `.k-row`, `.k-t`, `.k-sub` | `app_tiles.dart`, `app_kpi.dart`, `app_progress.dart`, `AppStatTile` part of `app_kit.dart` (coordinate with wave 0 on that file) | tile: pad 12/14, radius 18, tint fill, 1.5 line; icon box 42 / radius 13; stat: radius 18, pad 14, number 26 / 700 over a 12.5 label; title 15 / 700, sub 13 muted | sonnet |
| K4 form controls | `.k-in`, `.k-lbl`, `.k-tog`, `.k-search` | `app_inputs.dart`, `app_search_field.dart`, `app_switch.dart`, `app_number_field.dart`, `edu_pickers.dart`, `app_language_switch.dart` | field 48 / radius 14 / 1.5 `fieldEdge`; label 13.5 / 700; switch 44×26, knob 20; search 42 / radius 21 with the `Ctrl K` key cap | sonnet |
| K5 overlays | `.k-drawer`, `.k-dh` / `.k-db` / `.k-df`, `.m-sheet`, `.k-dim` | `app_side_sheet.dart`, `app_overlays.dart`, `app_sheet_header.dart`, `app_share_sheet.dart`, `app_notice.dart` | phone sheet, web drawer vs dialog as the ref's `sheet-*` states show (reopens `KIT_SPEC` D3: check 6 web `sheet-*` refs first and write the rule down) | opus |
| K6 states and live | `.k-empty`, `.k-empty-art`, `.k-success`, `.k-success-mark`, `.k-live`, `.k-pulse` | `app_states.dart`, `app_live.dart`, `app_errors.dart`, `app_async.dart` | empty: art 120×96, radius `34 34 34 10`, area tint; h4 17 / 700; p max 300; live banner = coral gradient, white pill button, ringed avatar (student home ref 001) | sonnet |
| K7 tables and lists | `.k-table`, bulk bar, filter chips, `.k-av` (+ sm, lg) | `app_data_table.dart`, `app_pagination.dart`, `app_hscroll.dart`, `lib/design/master_detail/*`, `features/admin/admin_list.dart`, `admin_bulk.dart`, `admin_filters.dart` | header muted 13, row rule line, 42 px gradient avatar, navy bulk bar with ghost-on-dark buttons, removable filter chips + "clear all", result count, `...` menu (admin ref 005) | opus |
| K8 inner page head | `.k-top h1 + small`, `.k-hero` on inner pages, `.k-body` | `app_page_header.dart`, `app_fold_head.dart`, `app_page_bleed.dart`, `app_header.dart` | inner pages lose their own coloured title band; title + breadcrumb live in the shell top bar, the hero starts under it (exams ref 068). **Runs after wave 0's shell**; needs its `PLAN.md` | opus |
| K9 role kits | wrappers only | `features/parent/pa_kit.dart`, `features/admin/adm_kit.dart`, `features/profile/sd_area.dart`, `features/home/teacher/t1_home_parts.dart`, `lib/design/home_kit.dart`, `home_a2.dart` | remove every local radius / shadow / style that now duplicates K1–K6; they must only compose kit widgets | sonnet, after K1–K6 |
| K10 pairing tool | none | `tool/redesign/pair.mjs` (new), `docs/guides/testing.md` | given a ref PNG and a golden, write one side-by-side PNG to a scratch folder; every later task uses it | haiku |

Verify wave 1: `flutter test test/visual/redesign/kit_sections_golden_test.dart test/visual/redesign/kit_hero_golden_test.dart test/visual/redesign/kit_shell_golden_test.dart test/visual/kit_controls_golden_test.dart test/visual/kit_cards_golden_test.dart test/visual/kit_overlays_golden_test.dart --update-goldens`,
compare with the same component cropped from any ref (buttons and tags: `student/068`; table: `admin/005`; tiles and
stats: `super/001`; empty: `student/034`, `student/165`; sheets: `student/037`, `super/010`). Then
`flutter test test/ui/` (layout harness, a11y, RTL icons) and the analyzer on `lib/design`. After K1–K8 merge, the
lead re-renders **all** `test/visual/redesign` goldens once and re-rates §1 before starting wave 2: many "medium"
rows should drop to "close" and their tasks shrink.

## 3. Waves 2–8

Rules for every task:
- Reads its rows in `docs/redesign/SCREEN_MAP.md`, opens the `.dc.html` for exact text and sizes, and the ref PNGs
  named below. Touches only its listed folders; no edits in `lib/design/` (ask the lead: kit changes are serial).
- Verify = re-render its golden test (`flutter test <file> --update-goldens [--plain-name <scene>]`), pair each
  golden with its ref (K10) at 390 and 1360, list what still differs. Ref web shots include the shell, most goldens
  do not: compare the page body; the shell is `kit_shell_golden_test.dart`. Add a scene for any ref state with no
  golden. Then the analyzer on its paths and the tests next to its code only.
- **Strings**: `assets/translation.json` is shared, so no task edits it. Each task writes
  `docs/v11-home/strings/<task>.json` (`key → {ar_design (Saudi, verbatim from the HTML), ar_nextbrain (فصحى لبقة), en}`);
  the lead folds them through wave 0's per-product override layer at merge.
- Shared screens have one owner (marked "owns"); other roles' tasks only restyle their own wrapper.
- Waves 2–8 touch disjoint folders, so they can overlap in time once wave 1 is merged; inside a wave all tasks are parallel.

### Wave 2: student

| Task | Screens (ref `student/`) | Files | Model | Golden to render |
|---|---|---|---|---|
| S1 auth and join | 002–025 (`Stu1Auth`); also `parent/031–039` (`Pa2Gate`) | `auth/`, `onboarding/join/`, `parent/signup/` | sonnet | `sa/s7a_auth_golden_test.dart`, `sa/sa_auth_golden_test.dart` |
| S2 guest and discover | 026–041 | `guest/`, `share/`, `courses/student/my_courses/`, `courses/student/list/`, `courses/category/`, `courses/course_list_card.dart`, `profile/student_favorite_screen.dart`, `home/student/home_journey.dart` (if wave 0 does not hold it) | sonnet | `sa/stu_discover_golden_test.dart`, `sa2/sa2_golden_test.dart` |
| S3 learn | 042–055 | `sessions/`, `attendance/`, `records/`, `live/room/prejoin*.dart` (owns prejoin) | sonnet; opus for the player (045–047) | `sb/learn_golden_test.dart`, `sb/live_golden_test.dart` |
| S4 messages (owns chat, inbox, notifications, complaints for every role) | 056–064 | `messaging/`, `profile/compalints/` | sonnet | `sa/stu_chat_golden_test.dart`, `sa/stu_comm_golden_test.dart` |
| S5 assistant | 065–067, `Bot.dc.html`, `subject/013–016` | `rag/` | sonnet | `sa/stu_comm_golden_test.dart` (`stu_assistant_*`), `bk/` (`bk_subj_bot*`) |
| S6 exams | 068–092 | `exams/` student side only: list, `exam_consent_screen.dart`, `exam_taking*.dart`, `exam_result_screen.dart`, review, offline | sonnet; opus for take q0–q7 | `sc/sc_exams_golden_test.dart` |
| S7 store | 093–104 | `store/` except `store/manage/` | sonnet | `sd/sd_screens_golden_test.dart` (`stu_store*`, `stu_library*`, `stu_checkout_*`) |
| S8 games hub | 105–108, 117–124 | `games/games_tab.dart`, `games/learner/`, `games/champions/`, `games_progress.dart`, `game_leaderboard.dart` | **opus** (far: rebuild the hub to the design; the map adventure becomes the "levels" pane) | `sa/` `stu_games`, `test/visual/games_home_v4_golden_test.dart`, `games_challenges_golden_test.dart`, `games_wardrobe_golden_test.dart` |
| S9 game play chrome | 109–116 | `games/shell/`, `games/game_play_page.dart`, `games/core/age_theme.dart` (the 4 themes, feedback, pause, result, board sheet); engines and templates are not touched | sonnet | `test/visual/games_stage_golden_test.dart` |
| S10 Quran and Nahw | 125–143 | `quran/` (not `admin/`, not teacher files), `self_learning/` (not `admin/`), `nahw/` (not `admin/`) | sonnet | `sa/quran_nahw_golden_test.dart`, `sa/daily_lessons_golden_test.dart`, `sa/nahw_lesson_golden_test.dart` |
| S11 teachers and analysis | 144–160 | `teachers/teacher_discovery.dart`, `teachers_parts.dart`, `profile/course_instractor_profile.dart`, `analytics/student/` | sonnet | `sd/sd_screens_golden_test.dart`, `sc/sc_more_golden_test.dart` |
| S12 schedule (owns `schedule_page.dart`, `calendar_views.dart`, `calendar_meeting.dart`) | 161–167, `subject/019–022` | `calendar/` except `teacher_schedule_parts.dart` | opus | `sc/sc_more_golden_test.dart`, `test/visual/schedule_golden_test.dart` |
| S13 money (owns enrolment and checkout for every role) | 168–190 | `payments/`, `rewards/` | sonnet | `sd/sd_money_golden_test.dart` |
| S14 profile | 191–211 | `profile/` except `compalints/`, `teacher/`, `course_instractor_profile.dart`; `downloads/` | sonnet | `sa/stu_account_pages_golden_test.dart`, `sd/sd_screens_golden_test.dart` (`sd_profile`) |

### Wave 3: subject page and booking

| Task | Screens | Files | Model | Golden |
|---|---|---|---|---|
| B1 subject page and book | `subject/001–008`, `booking/019–020` | `courses/course_space/subject_*.dart`, `courses/student/details/`, `lib/design/book/` | opus (the 3D book, hero band, panel launcher) | `sb/subject_golden_test.dart`, `book/subject_book_golden_test.dart`, `bk/` (`bk_subj_guest`) |
| B2 subject panels: live and full screen | `subject/009–010, 023–026` | `live/room/` student private room and focus chrome (not prejoin) | opus | `sb/live_golden_test.dart`, `sb/learn_golden_test.dart` |
| B3 notebook | `subject/017–018, 027–030` | `notebook/` | sonnet | `sb/notebook_golden_test.dart`, `sb/notebook_dock_golden_test.dart` |
| B4 booking flow | `booking/001–018` | `booking/` | sonnet | `bk/booking_golden_test.dart` |

Subject chat, assistant and calendar panels (`subject/011–016, 019–022`) are restyled by S4, S5 and S12; B1 only
checks the panel frame around them.

### Wave 4: teacher

| Task | Screens (ref `teacher/`) | Files | Model | Golden |
|---|---|---|---|---|
| T1 home | 001–010 | `home/teacher/` (not `classroom/`) | opus (hero actions, stat tiles with sparkline / delta, task cards, today list) | `t1/t1_home_golden_test.dart`, `t1_home_full_golden_test.dart` |
| T2 courses and wizard | 011–025 | `courses/teacher/`, `courses/course_setup.dart`, `home/teacher/classroom/` | sonnet | `t1/t1_courses_golden_test.dart`, `t1_wizard_golden_test.dart` |
| T3 course page and class | 026–045 | `sessions/teacher/`, `courses/course_space/course_space*.dart`, `course_teacher_hero.dart`, `course_overview.dart`, `course_sessions.dart`, `courses/course_profile/`, teacher files of `attendance/` (agree the split with S3 by file name before starting) | sonnet ×2 (026–034, 035–045) | `t1/t1_course_golden_test.dart`, `t1_class_golden_test.dart` |
| T4 live | 046–049 | `live/` teacher room, lobby, ended (not prejoin, not the student room) | opus | `t1/t1_live_golden_test.dart`, `test/visual/live_*_golden_test.dart` |
| T5 schedule and analysis | 050–059 | `calendar/teacher_schedule_parts.dart`, `analytics/teacher/`, `data_lab/`, `attendance/analysis/` | sonnet | `t2b/t2b_schedule_golden_test.dart`, `t2/t2_analysis_golden_test.dart` |
| T6 account and money | 060–067, 087–089, 101–102 | `profile/teacher/`, `profile/update_account_widget.dart`, `profile/public_profile/`, `ads/` teacher pages, `store/manage/` | sonnet | `t2b/t2b_account_golden_test.dart`, `t2/t2_screens_golden_test.dart` |
| T7 certificates | 068–077 | `certificates/` | sonnet | `t2/t2_screens_golden_test.dart`, `test/visual/cert_designer_golden_test.dart` |
| T8 exams | 078–086 | `exams/hub/`, `exams/` teacher side (wizard, deliver, grading, results, papers) | opus | `t1/t1_exams_golden_test.dart`, `t1_grade_golden_test.dart`, `test/visual/exam_hub_simple_golden_test.dart` |
| T9 teaching | 090–100 | `teachers/teacher_onboarding.dart`, `package_wizard.dart`, `teacher_dashboard.dart`, `quran/quran_teacher_*.dart` | sonnet | `t2/t2_screens_golden_test.dart` |

`Tea2Chat` (103–105) is S4's; T6 only checks it under the teacher role accent.

### Wave 5: parent

| Task | Screens (ref `parent/`) | Files | Model | Golden |
|---|---|---|---|---|
| P1 today, reports, alerts | 001–004, 014–018 | `parent_overview*.dart`, `parent_pulse*.dart`, `parent_reports_page.dart`, `parent_report_widgets.dart`, `parent_alerts_page.dart`, `parent_message_teacher.dart` | sonnet | `pa/pa_today_golden_test.dart`, `pa/pa_reports_golden_test.dart` |
| P2 children, more, pay | 005–013, 019–024 | `parent_children_page.dart`, `pa_child_pages.dart`, `parent_child_marks.dart`, `parent_consent.dart`, `pa_more_page.dart`, `parent_link_screen.dart`, `student_link_code_screen.dart`, `parent/pay/` | sonnet | `pa/pa_kids_golden_test.dart`, `pa/pa_more_golden_test.dart` |

`Pa2Shared` (025–030) follows S4 / S12; P2 checks `pa_chat_frame.dart` and the child filter chips on top of them.

### Wave 6: admin (all in `lib/features/admin/`; K7 must be merged)

| Task | Screens (ref `admin/`) | Files | Model | Golden |
|---|---|---|---|---|
| A1 home | 001–004 | `admin_overview_page.dart`, `admin_home_body.dart`, `admin_home_data.dart`, `admin_global_search.dart`, `admin_more_page.dart`, `admin_recents.dart` (shared with U1: A1 owns the files, U1 only reports super-admin differences to it) | sonnet | `a1/a1_home_golden_test.dart`, `a2/sup_home_golden_test.dart` |
| A2 students and teachers | 005–020 | `admin_users_page.dart`, `admin_student_manage.dart`, `admin_entity_manage.dart`, `admin_required_documents_page.dart`, `teachers/teacher_review_admin.dart`, `admin_doc_viewer.dart` | opus (hero stats, pending strip, filters, bulk, detail tabs) | `a2x/g/*`, `a2x/k/people_golden_test.dart` |
| A3 courses and content | 021–025, 039–044 | `admin_courses_page.dart`, `admin_categories_page.dart`, `quran/admin/`, `games/admin/`, `nahw/admin/`, `self_learning/admin/`, help admin page | sonnet | `a2x/h/`, `a2x/j/course_detail_golden_test.dart`, `a2x/o/`, `a2x/l/content_golden_test.dart`, `a2x/p/` |
| A4 people and approvals | 026–038 | `admin_parent_linking_page.dart`, `admin_parent_requests_page.dart`, `admin_send_message_page.dart`, `admin_account_approval.dart`, `admin_devices_page.dart`, `payments/enrollment_request/` | sonnet | `a1/a1_people_golden_test.dart`, `a2x/j/approvals_golden_test.dart`, `a2x/k/approvals_golden_test.dart`, `a2x/l/parents_golden_test.dart`, `queues_golden_test.dart` |
| A5 support and data | 045–052, `super/097–105` | audit / support pages, `admin_datacenter_page.dart`, `admin_data_lab_page.dart`, `exports/`, trash page | sonnet | `a2x/f/*` |

### Wave 7: super admin

| Task | Screens (ref `super/`) | Files | Model | Golden |
|---|---|---|---|---|
| U1 home and analytics | 001–008 | `admin_analytics_page.dart`, `admin_income_breakdown.dart`, `admin_money_p8.dart`, `admin_recs_page.dart` | sonnet | `a2/sup_home_golden_test.dart`, `a2x/a/analytics_golden_test.dart` |
| U2 finance | 009–023 | `admin_finance_page.dart`, `admin_finance_provider.dart`, `admin_payouts_page.dart`, `admin_payment_page.dart`, store review pages | sonnet | `a2x/a/money_golden_test.dart`, `payments_golden_test.dart`, `payouts_golden_test.dart`, `a2x/k/finance_golden_test.dart`, `payouts_golden_test.dart` |
| U3 pricing and admins | 024–045 | `admin_fees_page.dart`, `admin_fee_rates.dart`, `admin_account_fee_widgets.dart`, `admin_points_page.dart`, `admin_subscriptions_page.dart`, `admin_admins_page.dart`, `admin_mfa_page.dart`, `admin_view_as_page.dart`, roles page | sonnet | `a2x/i/*`, `a2x/k/admins_golden_test.dart` |
| U4 platform | 046–064 | `admin_platform_settings_page.dart`, `modules/`, `admin_features_page.dart`, `admin_feature_guide.dart`, `admin_flags_settings_page.dart`, `admin_auth_settings_page.dart`, `edu/` | sonnet | `a2x/d/*` |
| U5 systems, site, releases, ads, account | 065–096, 106–107 | `live_settings/`, `admin_exam_policy_page.dart`, `admin_feedback_settings.dart`, `admin_ai_controls.dart`, `models/`, `admin_theme_page.dart`, `admin_legal_page.dart`, `admin_content_page.dart`, `admin_app_versions_page.dart`, `admin_versions_page.dart`, `admin_update_policy.dart`, `ads/` admin pages, `admin_profile_page.dart`, `admin_services_hub.dart` | sonnet ×2 (065–083, 084–107) | `a2x/e/*`, `a2x/j/account_golden_test.dart` |

### Wave 8: landing and closing

| Task | What | Files | Model | Verify |
|---|---|---|---|---|
| L1 landing | `landing/001–006` | `landing/src/**` | sonnet | `scripts/build_landing.sh`, screenshot `dist` at 390 and 1360 (playwright) vs `ref/landing/*`; NextBrain copy and logo, Alfaheem through its `sync/hooks.py` colour check |
| X1 strings fold | every `docs/v11-home/strings/*.json` into the translation layer of wave 0; NextBrain polite Arabic review; missing `en` | `assets/translation.json` + the override file | haiku to fold, sonnet to review wording | `test/ui/` string tests; grep the goldens' fixtures for leftover dialect in NextBrain |
| X2 dark mode and English pass | every golden test has `_en` and (where the kit has it) `_dark` scenes; the design has no dark or English ref, so the check is contrast + no overflow | tests only | sonnet | `flutter test test/ui/a11y_guidelines_test.dart`, layout harness |
| X3 Alfaheem sync and pixel check | in `D:/platform/elfaheem/_wt/sync1205b-front`: `sync/sync.sh`, then render the same golden tests there and pair with the refs: here colours must match too (palette from `sync/kit_palette_alfaheem.py`, digits Arabic-Indic, Saudi strings) | Alfaheem `sync/` only | opus | per area, 10 sampled states each at both widths; `check_identity.py` = 0 problems |
| X4 real app check | the 9 pairs of §0 plus one sheet per area in the real web build on the test env (goldens miss real-data bugs) | none | sonnet | playwright on `/app-test/` |

## 4. Screens that need data or backend work (flag only)

Drawn in the design, not sent by the server today (from `REPORT.md` §5 / §6, `docs/redesign/BACKEND_STATUS.md`, and the pairs
opened). Until the server sends them, the block is hidden, not faked; each needs an owner decision or a backend task.

| Screen | Missing data |
|---|---|
| Student home (001) | streak "أيام ورا بعض", exam countdown in the hero, attention items with typed actions (wave 0 should confirm against `/me/home`) |
| Teacher home (001) | rating count, earnings change vs last month, students sparkline, "lessons this week" strip per day, students-needing-follow-up chips |
| Super home (001–004) | "live now" card: live sessions count, users online with device split, connected-users series; Tabby / Tamara income (those gateways have no checkout flow) |
| Super analytics (005–008) | funnels, cohorts, cities |
| Admin students (005, 010) | hero counts (new this month, subscription pending, awaiting deletion), saved filter chips such as "last sign-in: 30 days", "subscribed" status tag |
| Admin support (047) | live session list for admins |
| Devices (teacher 067, admin 036) | per-user device list |
| Rewards / champions (student 118–121, 188) | ranking points, coupon count |
| Teacher class team (041) | add-assistant API |
| Material / captions (teacher 031) | transcript preview |
| Schedule (all roles) | week start from the server; calendar filter by child for parents |
| Booking (001–012) | map picker for centres, OTP sign-in in 4ب, monthly renewal; seat counts stay hidden on purpose (privacy) |
| Notebook (subject 017) | "photo from the board" upload route |
| Quran (131–135) | daily lessons inside Quran (owner question still open) |
| Recommendations (super 008) | "hidden courses" |
| Payments (student 168–175, super 028) | STC Pay / Tabby / Tamara / Egypt wallets have no checkout flow |
| Share page (029) | `price_label` / `outcomes` on `/public/share` |

A new server field follows `../back/CLAUDE.md` (contract note, regenerate `test/contract` snapshots, payload fixtures).

## 5. Order and gates

1. Wave 0 (other plan) → merge. 2. Wave 1: K1–K7 + K10 in parallel, K8 after the shell, K9 last → merge, re-render
all redesign goldens, re-rate §1, shrink tasks. 3. Waves 2–7 in parallel (about 40 tasks; shared-file owners as
marked), wave 8 L1 any time. 4. X1–X4. The lead runs the full CI gate once per merge; agents run only their own tests.
Decisions that change a documented rule (D-1920 flat heroes, `KIT_SPEC` D2–D10) get new D-numbers in
`docs/DECISIONS.md` in the wave that changes them.

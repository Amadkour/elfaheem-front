# PLAN.md — Teacher home, colours, video numbers, merge link, price seal

Branch `feature/teacher-home` in both worktrees. Front: `D:/platform/nextbrain/nextbrain-front/_wt/teacher-home`. Back: `D:/platform/nextbrain/back/_wt/teacher-home`.

## 1. Findings

### 1.1 Purple
- `tool/redesign/kit_palette.py:92`: `ROLE_V11["teacher"] = ("#5F3DC4", "#8B6CF0", …)`, set by hand (D-1910). Line 110-111: the teacher hero is excluded from `GOLD_KICKER_HEROES` because of the purple.
- `lib/config/theme/kit_palette_defaults.dart:302-314` is generated from `tool/redesign/kit_palette.json` (file header); `test/ui/redesign/kit_palette_defaults_test.dart` checks the copy.
- Back `features/platform/theme_kit_defaults.py:125` holds the same set; `tests/org_v2/theme_kit_unit.py` compares it with `tests/org_v2/fixtures/kit_palette.json`.
- The live rows carry it: migration `0207_v11_one_palette.py` wrote `theme.kit` and `overrides.purple = "#6F58C9"` into every `app_theme_configs` row and the `kit_default` preset.
- Applied by `lib/design/app_area.dart:85-91` (`appRoleAccentFor('teacher')`) and `lib/design/app_shell.dart:677-685`.
- Explicit teacher scopes: `profile/teacher/t2_frame.dart:30`, `messaging/chat/chat_page.dart:140`, `analytics/student/student_analytics_profile_screen.dart:196`, `attendance/attendance_live_screen.dart:166`, `calendar/schedule_page.dart:423`, `calendar/schedule_parts.dart:77-90`, `design/app_chips.dart:80`. All read the set, so they follow the palette with no edit.
- Legacy slot: `lib/config/theme/app_theme.dart:53` (`purple`), `:160` (`purpleGradient`), `theme_config_provider.dart:373,385,436`.
- Back: `theme_presets.py:85,104,123,142,161,182,220` (every built-in preset has a `purple`), `theme_config_service.py:75,242`.
- `c.purple` is read in 64 front files, e.g. `course_sessions.dart:723` (Section kind), `course_profile_parts.dart:416,505,886`, `course_student_screen.dart:992`, `session_material_grid.dart:114`, `studio_timeline.dart:1136,1316`, `chat_bubble.dart:284,839-840`, `app_sheet_header.dart:204` (info tone).
- Precedent: charts already never use the purple role (D-632, `lib/design/README.md:111`).
- Left alone (student side, the owner's reference): `areas.exam`, `areas.games`, accent `grape`, subject `physics`, `areas.me.b` (`kit_palette_defaults.dart:86,174,188,288,365`).

### 1.2 Teacher home
- `lib/features/home/teacher/home_screen.dart:733-1166`: `TeacherHomeBody` takes plain values. Today it draws `T1HomeHero` (figures, chips), `T1LiveCard`, then `T2Columns` with tasks / courses tiles / ads beside today / inbox / money / profile review.
- Data: `teacher_home_provider.dart` loads `/teacher/dashboard` and `/me/home` together. Budget `test/perf/home_requests_harness.dart:54`: `(open: 11, duplicates: 0, depth: 2, refresh: 3, refreshDepth: 1)`.
- Back `features/home/home_service.py:171-200` (`_teacher_block`) returns `pending_transfers`, `profile_review`, `teaching_today`, `pending`, `teaching_courses` (a count) and `earnings`; `:343-344` adds `todo`.
- The back query budgets have no teacher row (`tests/org_v2/e2e_query_budgets.py:241-242,267-269`: student and manager only).
- Student pieces to reuse:
  - `StudentShelfCard` / `StudentShelfBook` / `StudentShelfWall` (`home/student/home_sections.dart:122-203,1066`). The game slot and the add slot already hide when their callback is null (`:253-286`).
  - `library_cabinet_page.dart`.
  - `StudentHeroPanels` and its private `_HeroPanel` (`home_hero_panels.dart:29,236`).
  - `AppFoldHead` (`lib/design/app_fold_head.dart:548`).
  - `HomeRoadmapCard` (`home_roadmap.dart:74`).
- Teacher books: `StoreItem.owner_id`, `status`, `sales_count` (`data/store_models.py:57,81,91`); `store_service.manage_list` (`:470`).

### 1.3 Video numbers
- Teacher grid: `MaterialIndexBadge` shows "01, 02…" over ALL materials, not videos (`session_material_grid.dart:287,546`; `material_tile_parts.dart:70-93`, uses `padLeft`, not `appDigits`).
- Student lesson page: `_studentView` takes `.firstOrNull` video for the one `LessonVideoCard`; the rest become file tiles (`session_material_grid.dart:199-262`; `lesson_material_view.dart:46-60,569-631`). This is the real gap.
- Already numbered: subject lesson panel `_Chapter(n:)` (`subject_lesson_panel.dart:239-300`) and the player's list (`vod_lesson_page.dart:31-42,315`, fed at `video_player_screen.dart:~1868`). Not verified whether those numbers are per module or per playlist.
- Merge pick: `MergeVideoTile(order:)` shows the pick order only, grouped by `sessionName` (`course_merge_parts.dart:25,144-153`).
- "Module" in this app is the session ("حصة"); materials are ordered by `reorderMaterials` (`session_material_grid.dart:342`).

### 1.4 Merge and share link
- Front: `lib/features/records/course_merge_api.dart` (routes in the header), `course_merge_page.dart` (`openCourseMerge:40`, `CourseMergePickPage:54`, `CourseMergeStudioPage:144`, `showMergeSaveSheet:313`, `MergeSaveSheet:328`), `course_merge_parts.dart:312` (`enum MergeDest { course, device, drive }`).
- Entry: `course_teacher_sessions.dart:105-113` (`course_sessions.merge_videos`), wired at `sessions_section.dart:157`.
- Back: `features/live/material_merge.py` (pick, merge, studio, save); routes `features/live/api/material_studio_router.py:318-346`; draft model `MaterialEdit` (`data/live_recording_models.py:142-178`); `discard` (`material_studio.py:1009-1021`).
- Guest link: `features/live/material_guests.py`.
  - Token `v_` + `secrets.token_urlsafe(24)` (`:117-121`).
  - `_target` re-checks row, material, course, creator and kill switch on every request (`:155-172`).
  - Fernet stream token, 2 h, bound to link id + bucket/key (`:209-240`).
  - Every failure is the same 404 `link_not_found`.
- Model `MaterialGuestLink` (`live_recording_models.py:198-218`); `material_id` is NOT NULL today.
- Public routes `features/live/api/material_guest_router.py:48-72`; rate limit `video_guest` 120 per 10 min per IP (`features/auth/auth_security.py:99`).
- Stream headers: `Content-Disposition: inline`, `Cache-Control: private, no-store` (`features/sessions/api/stream.py:195-199`).
- Front guest page: `lib/features/records/record_guest_page.dart` (`ScreenSecurity.protect` at `:59`; routes `/s/record/g_…` and `/s/video/v_…`), plain view `GuestRecordView` (`records_guests_parts.dart:232`), API `RemoteGuestVideoApi` (`material_guest_links_api.dart:135`), owner sheet `material_guest_links_sheet.dart:31,360`.
- No web watermark or context-menu guard was found in those files.
- Existing keys: `materials.studio`, `materials.merge`, `materials.guest_link` (`feature_catalog.py:434-440`).

### 1.5 Price and the wizard
- `Course` has `fees`, `price_monthly`, `price_six_months`, `currency`, `default_price_plan_index`, discount fields and `program_kind` (`data/models.py:439-513`). No visibility field.
- Schemas: `data/schemas.py:291` (`CourseBase`), `:340` (`CourseUpdate`), `:445,503,520` (outputs).
- Service: `features/courses/course_service.py:213-258` (create, the subject-needs-a-grade rule), `:360-371` (`program_kind_locked`).
- Student home rows:
  - `HomeExploreGrid` is fed from `HomeProvider.otherCourses` (`home/student/home_screen.dart:1197-1208`); `HomeExploreItem` has no price (`home_market.dart:618-621`).
  - `HomeLevelSubjects` is fed from `/me/home` `grade_subjects` (`home_screen.dart:1218-1228`; card built at `features/home/grade_subjects.py:128-134`).
- Course hero: `CourseSpaceHeroData.cta` via `courseBuyCta` (`course_detail_parts.dart:158`, called at `course_detail_screen.dart:540`). The rule "price appears once per page" is in `docs/guides/course-pages.md`.
- Price text is always `coursePriceLabel` (`lib/features/courses/course_price_tag.dart:289`).
- Wizard: `lib/features/courses/teacher/course_form_screen.dart`, `course_form_provider.dart` (`programKind:175`, lock `:228-234`, payload `:326`, `initCreate:498`), `wizard/wizard_steps.dart:21-28` (seven steps), `step_panels.dart:69` (`WizardStepBody`), `form_sections.dart` (`CfTypeFields:107`, `CfAudienceFields:159`, `CfDiscountFields:244`, `CfPrivacyField:435`), `wizard_frame.dart` (`WzPreviewCard:408`, `WzReadyCard:553`, `WzFoot:611`), `course_form_draft.dart` (autosave).
- `TeacherCourse` lives in `lib/features/home/teacher/teacher_models.dart`; `CourseModel` in `lib/features/home/student/models.dart`.

### 1.6 Shared conventions
- Strings: one file, `assets/translation.json`. Per-task sidecars are folded by `py -3.12 tool/redesign/fold_strings.py <sidecar.json> …`.
- `assets/translation.json` has no "كورس" today. `feature_catalog.py:181,183` still say "كورسات".
- Latest decision id in `docs/DECISIONS.md` is D-2310; new entries start at D-2311.

## 2. Decisions (one line of reason each)

| # | Decision | Why |
|---|---|---|
| 1 | `roles.teacher` = the 11 values of `roles.admin`: a `#0E5E6B`, b `#FF8A2B`, hero_a `#0D7585`, hero_mid `#0B5460`, tint `#DDF1F4`, ink `#0E5E6B`, tint_dark `#0F2D32`, ink_dark `#64CDD8`, btn_a `#0E6C7A`, btn_b `#108291`, btn_fg `#FFFFFF`. Teacher joins `GOLD_KICKER_HEROES`. | It is exactly the student home's petrol field with the orange light. |
| 2 | The slot named `purple` stays in the API and code but its value becomes `#0F5CA8` (kit `sky.ink`), gradient `[#0F5CA8, #3DA5FF]`. | One central change removes the hue from 64 files without touching them, and "second kind" marks (section vs lecture) stay distinguishable. |
| 3 | The teacher home is one column: hero with two glass panels (needs you · today), live now, figures, "My library" bookcase, requests and money, inbox, review / application, ads, organizations. | Same reading order as the student's new home; every teacher task is kept and each count is drawn once. |
| 4 | The bookcase replaces the "My courses" tile row. The old row stays as the fallback when `shelf` is absent (older server) or `teacher_home.library` is off. | Consolidates without deleting. |
| 5 | Shelf data rides `/me/home` as `shelf`; `/teacher/dashboard` is untouched. | No new request; front budget unchanged. |
| 6 | Spines are reused through two additive fields on `StudentShelfBook` (`foot`, `ribbon`); the student call sites do not pass them. | The student render stays pixel-identical. |
| 7 | Video numbers count videos only, per module, in material order, from one pure helper. Digits go through `appDigits`. | One answer for grid, lesson page, player and merge pick. |
| 8 | "Merge this module" is a row action that opens the existing pick with that module's videos pre-picked in order. | The teacher can still reorder or drop one before the join. |
| 9 | Quick link = the existing `v_` link on a draft (`draft_id`), same `/s/video/` page and same public routes. The draft's file stays on the server while a link lives. | No new public surface to secure; the existing page already has no download and screen protection. |
| 10 | Web protection: no native controls, context menu off on the player, a moving watermark, the existing inline no-store stream. State plainly in the sheet that a browser cannot block screenshots. | Honest about what the web allows. |
| 11 | `show_price_home` server default false; the wizard sends true for a new course. | Existing courses do not change; a new teacher sees the switch on and can turn it off. |
| 12 | `CoursePriceSeal`: a round paper medallion with a ring, on the top-end corner of the card head / hero cover; "مجاني" for a free course, the old price struck above when discounted. | Reads like a profile-picture badge, as asked. |
| 13 | Wizard = 4 steps: Type and basics · Audience · Price · Review and publish. Privacy, weekly schedule and extras become folded "More options" cards on the review step. | Four required things to publish; no field is removed. |

## 3. Server shapes (fixed here so front and back run in parallel)

**`/me/home` (teacher) adds `shelf`** (null when `teacher_home.library` is off):
```
"shelf": {
  "courses": [{"id", "name_ar", "name_en", "program_kind", "is_published", "students", "subject_id", "image_url"}],  // <= 30, published first, then newest
  "courses_total": int,
  "books": [{"id", "kind", "title_ar", "title_en", "status", "sales_count", "cover_url"}],  // <= 30, newest first; [] with the store off
  "books_total": int,
  "store_enabled": bool
}
```
Courses follow `scope` like the other course blocks. Books are the caller's own (`owner_id`), personal scope only.

**Course:** `show_price_home: bool` on create, update and every course output. `grade_subjects` cards add `"price": {"amount", "original", "currency", "free"}` only when the flag is true.

**Draft guest links** (auth, teacher):
- `GET /api/v1/studio/drafts/{did}/guest-links` → `{draft_id, links[], enabled}`
- `POST /api/v1/studio/drafts/{did}/guest-links {expires_days: 1|7|30|null}` → same + `created`
- `DELETE /api/v1/studio/drafts/{did}/guest-links/{link_id}` → same

Link rows are unchanged (`id, token, link, expires_at, expired, views, …`). The public card adds `"watermark": "<teacher public name>"`. `draft_item` adds `"guest_links": n`.

Errors: 403 `feature_disabled`, 409 `material_draft_not_ready` (the draft has no file yet), 422 `too_many_links`, 409 `material_draft_shared` on discard while a live link exists.

## 4. Tasks

Each task writes its new strings to `docs/teacher-home/strings/<id>.json` (front only); D1 folds them. No task edits `assets/translation.json`, `test/contract/*.json`, `test/ui/kit_rules_baseline.json`, `docs/DECISIONS.md` or `back/FLUTTER_API_CHANGES.md` except the owner named below.

Back test command form: `PYTHONUTF8=1 DATABASE_URL="sqlite:///<scratch>/x.db" .venv312/Scripts/python tests/org_v2/<file>.py`.

### A1 — back: palette (sonnet)
Files:
- `features/platform/theme_kit_defaults.py`
- `features/platform/theme_presets.py`
- `features/platform/theme_config_service.py`
- `tests/org_v2/fixtures/kit_palette.json`
- `tests/org_v2/theme_kit_unit.py`
- `tests/org_v2/theme_contrast_unit.py` (only if a count changes)
- new `migrations/versions/0228_teacher_petrol_no_purple.py` (revises 0227)

Work:
- Set `roles.teacher` to decision 1.
- Set every built-in preset's `purple` and the service defaults (`:75`, `:242`) to decision 2.
- Migration, data only, idempotent, downgrade no-op, modelled on 0207:
  - in each `app_theme_configs` row and each preset row, replace `kit.roles.teacher` only when it equals the old set;
  - replace `overrides.purple` / `gradient_purple` only when they equal a known old built-in value;
  - a custom super-admin value is left alone.

Accept: both unit tests pass; the migration runs twice with no change the second time; a row with a custom teacher set is untouched.

Tests: `tests/org_v2/theme_kit_unit.py`, `theme_contrast_unit.py`, `theme_warm_editorial_unit.py`, `python -m data.migrate` on a fresh SQLite.

### A2 — front: palette (sonnet)
Files:
- `tool/redesign/kit_palette.py`, `tool/redesign/kit_palette.json`
- `lib/config/theme/kit_palette_defaults.dart`
- `lib/config/theme/app_theme.dart`
- `docs/redesign/KIT_SPEC.md` (role table)
- `lib/design/README.md` (one line)
- `test/ui/redesign/kit_palette_defaults_test.dart`, `kit_palette_contrast_test.dart`
- `test/ui/kit_hex_baseline.json` (only if the gate counts change)

Work:
- Change `ROLE_V11["teacher"]` and `GOLD_KICKER_HEROES`; regenerate the JSON; copy to the Dart defaults.
- `AppTheme.purple` → `#0F5CA8`, `purpleGradient` second stop `#3DA5FF`.

Accept: no `5F3DC4`, `8B6CF0`, `7E62DA`, `6F58C9` or `9A87DE` left in `lib/` or `tool/redesign/`; contrast tests pass in light and dark.

Tests: `flutter test test/ui/redesign/ test/ui/theme_contrast_test.dart test/ui/theme_kit_wins_test.dart test/ui/kit_rules_test.dart test/ui/brand_gradient_test.dart`.

### B1 — back: `shelf` (sonnet)
Files:
- new `features/home/teacher_shelf.py`
- `features/home/home_service.py` (docstring + one guarded call in `_teacher_block`)
- new `tests/org_v2/e2e_teacher_home_shelf.py`
- `tests/org_v2/e2e_query_budgets.py`, `tests/org_v2/_query_budget_digests.json` (add a `me/home teacher` row, recorded with `QB_RECORD=1`)

Work:
- At most three statements: courses with a grouped student count, books, the store switch.
- Best-effort like the other blocks: log, rollback, `shelf = None`.

Accept: shape as §3; another teacher's courses and books never appear; org scope filters courses; a store-off server returns `books: []`; the student and manager budgets are unchanged.

Tests: the new e2e, `e2e_query_budgets.py`, `e2e_teacher_todo.py`, `tests/learning_hub/e2e_home_v2.py`.

### B2 — back: `show_price_home` (sonnet)
Files:
- `data/models.py`, `data/schemas.py`
- `features/courses/course_service.py`
- `features/home/grade_subjects.py`
- new `migrations/versions/0229_course_show_price_home.py` (revises 0228: Boolean, NOT NULL, server default false)
- new `tests/org_v2/e2e_course_price_home.py`

Accept: create and update round-trip the flag; an update without the field changes nothing; `grade_subjects` carries `price` only when true; a private course's card is unchanged; the `program_kind` and subject-grade rules still answer as before.

Tests: the new e2e, `tests/learning_hub/e2e_home_v2.py`, `tests/org_v2/e2e_course_scope_v2.py`.

### B3 — back: draft guest link (opus)
Files:
- `data/live_recording_models.py` (`material_id` nullable, new `draft_id` FK `material_edits.id` ON DELETE CASCADE, indexed)
- new `migrations/versions/0230_draft_guest_links.py` (revises 0229; batch alter for SQLite)
- `features/live/material_guests.py`
- `features/live/api/material_guest_router.py`
- `features/live/material_studio.py` (`discard` guard, `draft_item.guest_links`)
- new `tests/org_v2/e2e_draft_guest_link.py`

Work:
- `_target` resolves either a material or a draft. For a draft: state `draft`, status `done`, has a file, course not archived, creator still `may_edit`, and both `materials.guest_link` and the new `materials.merge_link` on.
- A link whose draft was later published keeps working only through a new link on the material (the draft link answers 404).
- The stream token keeps binding link id + bucket/key, and its `exp` is capped at the link's `expires_at`.
- Add `watermark` to the card.
- Keep the same 404 for every failure and the `video_guest` limiter on card and play.

Accept (security):
- token is 32 url-safe characters from `secrets`;
- a draft id alone opens nothing;
- revoke, expiry, discard, course archive, creator losing the right and either kill switch each stop card, play and an already-issued stream;
- a stream token of link A never serves link B's file;
- no response names another material, a student or a storage key;
- the limiter answers 429 after the limit;
- `MAX_ACTIVE` applies per draft.

Tests: the new e2e, `e2e_guest_share.py`, `e2e_material_merge.py`, `e2e_material_studio.py`, `e2e_auth_security.py`, `bandit` as in CI.

### B4 — back: catalog and guide (haiku)
Files:
- `features/platform/feature_catalog.py`
- `data/app_features_guide.json`
- `FLUTTER_API_CHANGES.md` (section "Teacher home: shelf, price on home, draft guest links", shapes from §3)

Work:
- Keys: `teacher_home.library`, `course.price_on_home`, `materials.merge_link`.
- Guide entries (ar + en, roles, place, steps, keys) for the three features and for module merge.
- Fix "كورسات" → "دورات" at `feature_catalog.py:181,183`.

Accept: `tests/org_v2` feature-guide checks pass; `ruff check .` clean.

### C1 — front: teacher home (opus)
Files:
- `lib/features/home/teacher/home_screen.dart`, `teacher_home_extra.dart`, `t1_home_parts.dart`, `t1_home_cards.dart`
- new `lib/features/home/teacher/teacher_home_shelf.dart`
- new `lib/features/home/teacher/teacher_library_page.dart`
- `lib/features/home/student/home_sections.dart` (additive `foot`, `ribbon` only)
- `lib/features/home/student/home_hero_panels.dart` (make the panel shell public, no visual change)
- `test/ui/teacher_home_layout_test.dart`
- `test/visual/teacher_home_golden_test.dart`
- new `test/ui/teacher_home_shelf_test.dart`
- `test/support/fake_api.dart` (teacher `/me/home` gains `shelf`)
- `docs/guides/home-screens.md`
- sidecar `docs/teacher-home/strings/C1.json`

Not this task's files: `teacher_models.dart` (C4), `home_market.dart`, `models.dart`, student `home_screen.dart` (C5).

Work:
- Parse `shelf` in `TeacherHomeExtra` (and in `withLiveNow`).
- `TeacherHomeBody` gains the hero panels: needs you = the to-do top 3 or the pending counts or "all caught up"; today = sessions with Enter room and its long-press guest link.
- Top shelf = courses and study subjects: `foot` = students via `countText`, `ribbon` = "مسودة" for an unpublished one, `onAdd` → the wizard.
- Bottom shelf = my books: `foot` = sales; `onStore` → my store items, hidden when `store_enabled` is false.
- The knob opens `TeacherLibraryPage` on `StudentShelfWall`.
- `onGame` is null.
- Wrap in `ParentComponent(featureKey: 'teacher_home.library')`; fallback = today's `coursesCard`.
- One hero-move entrance; the wave parks under Reduce motion (already in the card).

Accept:
- `expectNoLayoutErrors` on body, shelf and library page (320×640, 1400×900, ar/en, 1.3);
- a first-visit teacher (no courses) still gets the three first steps;
- every count appears once;
- student home goldens are unchanged;
- no new request.

Tests: `flutter test test/ui/teacher_home_layout_test.dart test/ui/teacher_home_shelf_test.dart test/ui/student_home_layout_test.dart test/ui/store_shelf_layout_test.dart test/ui/teacher_todo_test.dart test/ui/home_live_layout_test.dart test/org/home_live_now_test.dart test/org/me_home_test.dart test/perf/home_requests_teacher_test.dart test/perf/idle_frames_test.dart test/ui/a11y_guidelines_test.dart test/ui/rtl_icons_test.dart test/ui/kit_rules_test.dart`.

### C2 — front: video numbers (sonnet)
Files:
- new `lib/features/sessions/material/video_numbers.dart`
- `lib/features/sessions/material/components/session_material_grid.dart`, `lesson_material_view.dart`, `material_tile_parts.dart`
- `lib/features/courses/course_space/subject_lesson_panel.dart`
- `lib/features/sessions/video/video_player_screen.dart` (only where `VodLessonEntry.number` is set, about `:1868`)
- `test/ui/material_tile_layout_test.dart`
- new `test/ui/video_numbers_test.dart`
- `docs/guides/course-pages.md` (sessions paragraph)
- sidecar `docs/teacher-home/strings/C2.json`

Work:
- `videoNumbers(List<SessionMaterialModel>) → Map<int,int>`: video and recorded only, in list order; an in-progress recording gets none.
- Teacher card: a video shows its number chip ("١", no zero padding); other kinds lose the "01" index.
- Student lesson page: `LessonMaterialView` takes `videos`. The first stays the large card with its number; the rest are numbered rows above the files, each opening the player with the module's videos as the playlist.
- The subject panel and the player list read the same helper.

Accept: a module with 3 videos, 2 files and 1 link shows 1, 2, 3 on the videos in every place; a reorder renumbers; Arabic-Indic digits in Arabic; layout harness passes.

Tests: the two tests above plus `flutter test test/ui/course_material_open_test.dart test/ui/session_material_title_test.dart test/ui/course_detail_layout_test.dart test/ui/teacher_course_layout_test.dart test/ui/course_space_layout_test.dart`.

### C3 — front: module merge and quick link (opus)
Files:
- `lib/features/records/course_merge_api.dart`, `course_merge_page.dart`, `course_merge_parts.dart`
- new `lib/features/records/merge_share_link.dart` (API over §3 + the plain-values section)
- `lib/features/sessions/teacher/components/session_options_sheet.dart`, `sessions_section.dart`
- `lib/features/records/record_guest_page.dart`, `records_guests_parts.dart`
- new `lib/features/records/guest_video_guard_stub.dart` and `guest_video_guard_web.dart` (conditional import)
- `test/ui/course_merge_test.dart`, `test/ui/guest_share_layout_test.dart`, `test/ui/records_guests_layout_test.dart`
- new `test/org/merge_share_link_api_test.dart`
- sidecar `docs/teacher-home/strings/C3.json`

Before starting, grep the single caller of the session options sheet. If it is a file owned by C2, hand the one-line wiring to C2 instead.

Work:
- `openCourseMerge(..., sessionId:)` pre-picks that module's videos in order; the pick tile shows each video's module number.
- `MergeDest.link`: the fourth destination, "رابط مشاركة سريع" — expiry choice, Create, then the link with Copy / Share, a views count and Revoke. It keeps the draft (never publishes).
- Hidden when `materials.merge_link` or `materials.guest_link` is off.
- One line of honest copy: "no download; screenshots are blocked on the phone app, not in a browser".
- Guest page: draw `watermark` over the player, drifting, parked under Reduce motion via `syncMotionLoop`.
- On web: context menu off on the player area and no native controls.
- The guest page still calls only `auth: false` routes.

Accept: each destination runs on its own and a failed one never undoes the others; reopening the sheet shows an existing link; a discarded draft with a live link shows the server's reason; layout harness passes on the sheet section and the guest view.

Tests: the files above plus `flutter test test/ui/material_studio_nav_test.dart test/org/records_guests_api_test.dart test/ui/course_meetings_test.dart`.

### C4 — front: wizard and toggle (opus)
Files:
- `lib/features/courses/teacher/course_form_screen.dart`, `course_form_provider.dart`
- `lib/features/courses/teacher/wizard/wizard_steps.dart`, `step_panels.dart`, `form_sections.dart`, `form_parts.dart`, `wizard_frame.dart`, `wizard_kit.dart`, `course_form_draft.dart`
- `lib/features/home/teacher/teacher_models.dart` (`TeacherCourse.showPriceHome`)
- `test/ui/t1_wizard_layout_test.dart`
- sidecar `docs/teacher-home/strings/C4.json`

Work:
- Four steps (decision 13).
- Step 1 opens with the kind as two large cards (دورة · مادة دراسية; Quran only when the hub opened the form). The `programKindLocked` rule is unchanged.
- Step 2 keeps the stage + grade rules (`subjectTargetsValid`, `courseSubjectTargetRequiredText`).
- Step 3: the plans, the discount, `AppSwitchTile` "إظهار السعر في الصفحة الرئيسية" (hidden by `course.price_on_home`), and the live preview card showing the seal exactly as a student sees it. If C5's `CoursePriceSeal` has not landed, use a local preview and switch to it in D1.
- Review: the ready card plus the folded "More options".
- The payload sends `show_price_home`; an edit loads it.
- The personal-course rule "never send `next_course_ids`" stays.

Accept: a new course publishes after four steps with the same payload keys as before plus the flag; the draft autosave restores the step and the flag; Enter moves to the next field (the global keyboard support); layout harness passes at 320 wide with 1.3 text.

Tests: `flutter test test/ui/t1_wizard_layout_test.dart test/ui/teacher_course_layout_test.dart test/ui/course_list_card_layout_test.dart test/contract/`.

### C5 — front: price seal (sonnet)
Files:
- new `lib/features/courses/course_price_seal.dart`
- `lib/features/home/student/home_market.dart`, `models.dart`, `home_screen.dart`
- `lib/features/courses/course_space/course_space_parts.dart` (hero cover slot)
- `lib/features/courses/student/details/course_detail_screen.dart`
- `lib/features/courses/student/details/components/course_detail_parts.dart`
- `test/ui/course_header_layout_test.dart`, `test/ui/student_home_layout_test.dart`
- new `test/ui/course_price_seal_test.dart`
- sidecar `docs/teacher-home/strings/C5.json`

Work:
- Seal sizes from tokens, colours from `context.colors.kit` (paper, ring in the warm tone), text from `coursePriceLabel`.
- Home: `HomeExploreItem.price` and the subject card's `price` are set only when the course says `show_price_home`, and hidden by `course.price_on_home`.
- Hero: the seal on the cover's top-end corner for a visitor; `courseBuyCta` then says Enroll without the price. Record this as a D entry — it keeps "price once per page".

Accept: a course with the flag off looks exactly as today on the home; free shows "مجاني"; a long price ("12,450 ج.م") fits at 320 wide with 1.3 text; the seal has a screen-reader label.

Tests: the three above plus `flutter test test/ui/course_detail_layout_test.dart test/ui/guest_home_layout_test.dart test/ui/a11y_guidelines_test.dart`.

### D1 — integration (sonnet, serial)
1. Fold: `py -3.12 tool/redesign/fold_strings.py docs/teacher-home/strings/C1.json C2.json C3.json C4.json C5.json`. Check that no value contains "كورس".
2. Back: `python -m data.migrate` on a fresh database (0228 → 0229 → 0230, single head), then `ruff check .`, `lint-imports --config pyproject.toml`, `scripts/lint/async_routes.py --strict`, `scripts/lint/naive_clock.py`.
3. Contract snapshots, from back: `PYTHONUTF8=1 .venv312/Scripts/python scripts/contract/export_api_paths.py --front ../../nextbrain-front/_wt/teacher-home` (adjust the relative path to the worktree), then `tests/contract/dump_payloads.py` for the teacher `/me/home`, the course and the guest-card payloads.
4. Front: `dart run tool/kit_rules.dart --write` only if a count went down.
5. Front: `flutter analyze --no-fatal-infos --fatal-warnings`.
6. Front: the CI suites — `flutter test test/org/ test/export/ test/ui/ test/auth/ test/access/ test/admin/ test/perf/ test/contract/ test/chat/ test/sync/ test/games/`.
7. Docs: `docs/DECISIONS.md` (D-2311 onward: teacher palette, purple slot, teacher home v2, shelf block, video numbers, draft links, price seal and the hero CTA, wizard 4 steps), `docs/guides/video-player.md` if the player list changed, new `docs/teacher-home/PROGRESS.md`.

Accept: all green; `homeBudgets['teacher']` unchanged; `feature_keys_test` knows the three keys.

### E1 — sweep and review (sonnet, serial)
- Grep `lib/` for violet literals (hue 250–300) and remaining `AppTheme.purple`-era constants in teacher-facing folders: `home/teacher`, `courses/teacher`, `sessions`, `records`, `profile/teacher`, `analytics`, `ads`. Fix what is found.
- Render `flutter test test/visual --update-goldens --plain-name teacher`, and the course, wizard and student home goldens, for the owner's eye.

## 5. Migrations
| Revision | Revises | Task | Content |
|---|---|---|---|
| 0228 | 0227 | A1 | data: teacher kit set and the `purple` override in theme rows and built-in presets |
| 0229 | 0228 | B2 | `courses.show_price_home` |
| 0230 | 0229 | B3 | `material_guest_links.draft_id`, `material_id` nullable |

The numbers are fixed here so three parallel tasks produce one chain.

## 6. Live check list
1. Teacher on web and Android, light and dark: shell, home hero, buttons, chips, schedule and chat are petrol with orange; no violet anywhere. Section marks in a course are sky blue.
2. Super admin theme page: the active preset still shows; a custom preset was not rewritten.
3. Teacher home, Arabic, phone and desktop:
   - one skeleton, then the body;
   - the bookcase shows courses on top and books below;
   - a draft carries its ribbon; "+" opens the wizard; the knob opens the library;
   - a teacher with zero courses sees the first steps;
   - Go live and Enter room work;
   - the network tab shows no request beyond today's.
4. Turn `teacher_home.library` off: the old courses row returns.
5. A module with several videos: 1, 2, 3 in the teacher grid, the student lesson page, the player list and the merge pick; reorder and re-check.
6. Merge a module → Studio → Save: in the module, Drive, device, quick link.
7. Open the link in a private window with no account:
   - it plays;
   - there is no download control and no context menu on the player;
   - the watermark shows;
   - Android shows a black screenshot;
   - revoke stops a playing video;
   - an expired link and a wrong token give the same "not available";
   - hammering the card route gets 429.
8. New course in four steps with the switch on: the seal appears on the student home card and on the course hero corner; switch it off and it leaves the home only. A free course says "مجاني".
9. New study subject: the stage and grade are still required.
10. English: every new string is translated; RTL icons are correct.

## 7. Lead's answers to the open questions (2026-12-13)
- Purple leaves the WHOLE app, student areas too (owner: "قم بإزالة لون الموف نهائيا"): `areas.exam`, `areas.games`, accent `grape`, subject `physics`, `areas.me.b` and any other violet (hue 250-300) move to existing non-violet kit hues (sky / teal / warm / green), keeping contrast tests green. Same rule in the back defaults and the 0228 data migration (only values equal to the old built-ins).
- Price seal: always on the course hero for a visitor; the toggle governs the home only.
- Quick link default lifetime: 7 days (choices 1 / 7 / 30 / never).

# V5 plan — colours, course book, games, engagement, teachers and packages

Owner request 2026-12-01 ("Claude Code Master Prompt v2"). Planner: Fable. Base: front e7623445, back 9e9d92d3,
branch `feature/v5-games-teachers` (worktrees `_wt/v5-front`, `_wt/v5-back`). Alembic head 0192 → new from 0193.
Decisions from D-1930 (re-check docs/DECISIONS.md before each commit: peer sessions take numbers too).

## Corrections to the brief (found in code)
- "Take a break and play" = `lib/features/games/breaks/*` (`PlayNowCard` on the course page + `StudyTracker` notice / local notification 750075), back `GET /games/breaks/config`, `GET /games/suggest`, key `games.breaks`.
- Teacher applications = Learning Hub v2 (`teacher_cards`, `features/teachers/`), not org `onboarding_applicant`.
- `space_rocket` exists as a calm lane game → the shooter is a NEW template `rocket_shooter`.
- D-1920 made heroes flat → gradients only as 1–2 px rings and hover/focus glows.
- The course book (`SubjectBookStage`, D-1929) lives on the enrolled course page; the profile gets a shelf of course books.

## Owner decisions (defaults adopted by the lead, owner delegates UX)
1. Heroes/buttons stay flat; gradient = 1–2 px ring on selected card + hover/focus glow.
2. Upgrade the book on the course page (B2) + shelf of course books on the student profile (B3).
3. Selected nav fill = orange lightened by the palette script to ≥3:1 on every side surface; deep petrol `#052A33` text; keep the edge bar.
4. `rocket_shooter` added; `space_rocket` kept.
5. Shooter and Soldier never take Quran/Hadith (locked in code).
6. Recite = record, play back beside the reciter, self-check; no auto judging. New package `record` only if pubspec.lock gains only it (no downgrades); else self-check only.
7. Arcade questions from the approved game bank of the course's linked subject.
8. `/games/breaks/config` kept, answers all-off.
9. Nudges: 3 inactive days, quiet 21:00–09:00 user zone, max 2/week, push + in-app, opt-out in notification settings.
10. Milestones 50 % and 100 %; 10 % coupon, 72 h, single use, one per course milestone, 2/month/user, admin month budget.
11. Editing an approved package: approved copy stays live, edit waits in `pending_changes`.
12. Existing published packages = approved (null `review_status`).
13. Teachers approved by admin + super admin; packages by super admin only.
14. Package earnings: one `TeacherEarning` per paid seat, same commission rule as courses.
15. Extras: daily challenge, Islamic badge seeds, a11y fixes, lazy-loaded new games, surah download button. Skip lesson Q&A / new ratings.
16. Alfaheem sync base: the branch that is on Alfaheem's origin/production (lead verifies before syncing).

## Existing vs gap (paths)
Colours: palette data `tool/redesign/kit_palette.py` → `kit_palette.json` → `lib/config/theme/kit_palette_defaults.dart`; back `features/platform/theme_kit_defaults.py`, `theme_presets.py`, `theme_kit.py` (`merge_kit`, `_check`). Shell selection `lib/design/app_shell.dart` `_SidebarTile` 1620–1711, `_RailTile` 2214+, `_GroupRow` 2746+, `_activeGlyph` 1592, `_EdgeBar` 1599 (RTL-aware). On-hero roles in `theme_config_provider.dart` 636–664. Tabs/badges/progress/headers (`app_tabs.dart`, `app_badges.dart`, `app_progress.dart`, `app_header.dart`) use primary only. Contrast gates: `kit_palette.py --check`, back `tests/org_v2/theme_contrast_unit.py`, front `test/ui/a11y_guidelines_test.dart`. Raw `#FF8A2B` on `#13707E` ≈ 2.45:1.

Course book: `SubjectBookStage` in `lib/features/courses/course_space/subject_space_parts.dart` 601–711 (3D hinge, RTL, reduced motion, tap `_tapBook` subject_space.dart 174). Missing: hover open (MouseRegion, 150 ms intent), fully-visible open on touch via scroll position (no new package), course image on inside page, whole bookmark page (last done, next, Continue, ribbon, streak, last activity), server per-course last/next (today derived client side `course_detail_screen.dart` 505–508; server has `views.last_position`, `session_material_completions`, `ProgressService.get_course_progress` progress_service.py 300), start/review/certificate states. Streak today only on `home_hero.dart` 208.

Games: 17 templates `lib/features/games/templates/*`, engines `engines/` (quiz, match, memory, order, fill_blank, word_puzzle); matching = memory/match, bubbles = balloon_pop, timed = challenge_quiz. Verified Quran: `data/games_seed/quran_uthmani.txt` (Tanzil Uthmani) + `MANIFEST.json` SHA-256, tables `quran_surahs`, `quran_ayat`, seeder `features/games/seeds/quran.py`, resolver `features/games/texts.py`, font Amiri Quran (D-1802). Audio `core/game_audio.dart`, `recitation_cache.dart`, `GET /games/quran/audio`. SRS `game_item_srs` (draw.py). Unlock `games.unlock {mode: prev, min_stars}`. Nahw `features/nahw/` back + `lib/features/nahw/` front (kinds choose/fill/classify/order with explanation), game `irab_hunter`. Shared: `core/game_session.dart`, `shell/game_shell.dart`, `shell/game_sounds.dart`, `core/flame_host.dart`, `content/level_cache.dart`, outbox in `game_play_page.dart`, leaderboards, champions, coins.

Engagement: breaks callers `course_detail_screen.dart` 22–23, 516, 700, 718; `video_player_screen.dart` 10, 1564; admin `admin/v4/breaks_page.dart`, `admin/v4/hub_links.dart`, `content/games_v4_api.dart` (`breaksConfig`, `V4BreaksConfig`); back `games_challenges_router.py` 55, 60, `feature_catalog.py` 652; test `test/games/breaks_test.dart`. Nudge pattern to copy: `features/self_learning/self_learning_service.py` (quiet hours, limits, `claim_many`), `features/live/live_claims.py:54`, ticks `features/platform/scheduler_service.py`, `notify_user` in `features/notifications/notification_service.py`, `users.last_login`. Rewards/coupons `features/rewards/` (single-use conditional UPDATE, `issue_key`, `per_user_month_cap`, `month_budget`, `valid_hours`), share `lib/design/app_share_sheet.dart`, `lib/features/share/`, `DeepLinkService`. Result sheet `learner/result_sheet.dart` (`GameResultExtras`). Settings `features/platform/module_settings.py`.

Teachers/packages: `features/teachers/teacher_service.py` (`is_admin`, `is_teacher`, `is_approved`, `_notify` 297), `SUBJECTS` tuple in `data/teacher_hub_models.py`, front `lib/features/teachers/teacher_onboarding.dart`, `TeacherStatusCard`, `TeacherSubjectBadges`; `required_document_types` (`data/models.py` 2158) + `features/platform/api/admin_required_documents.py`; uploads `POST /me/teacher-profile/documents` (private, pdf/jpg/png/webp, 10 MB, 60 s signed link; magic-byte check to reuse from governance `attachments.py`). Packages `features/packages/package_service.py` (`set_status` 287–312 publishes directly), `package_payments.py` (Paymob/Moyasar, coupons 102–113, 290; no TeacherEarning), front `package_wizard.dart`, `TeacherHubPage` + `MyPackagesSection`; admin `lib/features/teachers/teacher_review_admin.dart`; audit `admin_audit_log` (0180). Courses have review fields (migration 0182 `courses.review_*`) to copy.

## Game review findings (fix list)
1 High: no keyboard input in any game (`bases/lane_runner.dart` 1146–1157).
2 High: Car Race / Space Rocket keep running behind the pause dialog; gate loops (`car_race.dart` 320–325, 362–366; `space_rocket.dart` 187–191, 236).
3 High: timed round counts while app in background (`core/game_session.dart` 197; no lifecycle observer in `game_shell.dart`; `flame_host.dart` 53).
4 High: ranked play lost: `if (!mounted) return;` before outbox fallback (`game_play_page.dart` 560–561, fallback 575).
5 Med: no back-button guard (no PopScope).
6 Med: bought vehicle/trail cosmetics never drawn (`car_race.dart` 300; `space_rocket.dart` 167; `lane_runner.dart` 488, 656).
7 Med: tap lane ignores tap height (`lane_runner.dart` 149–153 `laneAtX`).
8 Med: step-only steering (`lane_runner.dart` 1139, 1149–1155).
9 Med: token Flame games lack semantics/keyboard targets (`bases/floating_tokens.dart` 906–917).
10 Med: pause is a raw AlertDialog; no restart / sound / haptics; resume() runs when quitting (`game_shell.dart` 787–801).
11 Low: haptics bypass mute (`drag_board.dart` 387, 597, 603; `question_stage.dart` 229, 263; `stage_kit.dart` 266, 340, 439).
12 Low: hard-coded colours (`lane_runner.dart` 120, 791, 1073–1080) vs D-1806 GamePalette.
13 Low: coin text by interpolation (`result_sheet.dart` 34–36) → countText/appDigits.
14 Low: no crash boundary around the template (`game_play_page.dart`).
15 Low: no recitation speed/repeat (`core/game_audio.dart`).
Unchecked: 6 classic engines, robot_coding, fractions_farm, science_lab, constellation (G0).

## Tasks
Every task ends with: front `flutter analyze --no-fatal-infos --fatal-warnings` on the changed paths + the named tests + `expectNoLayoutErrors` for each new widget; back the named e2e on its own SQLite `DATABASE_URL` + `scripts/lint/naive_clock.py` + `scripts/lint/async_routes.py --strict`. One commit per task with `git commit --only <paths>`.

| ID | Title | Repo | Depends | Model |
|---|---|---|---|---|
| M1 | All schema 0193–0199 + models (sole migration owner) | B | — | fable |
| C1 | Kit keys nav_sel, nav_sel_fg, nav_hover, glow_a, glow_b (optional; absent = today's look) + 0193 data migration | both | M1 | fable |
| C2 | Shell selection + hover in orange (`app_shell.dart`, roles in theme_config_provider) + `test/ui/shell_nav_accent_test.dart` (no keys → glass) | F | C1 | opus |
| C3 | Accents on tabs, badges, progress, headers, CTAs; gradient ring / glow (syncMotionLoop) | F | C1 | opus |
| B1 | Course bookmark service + `GET /courses/{id}/bookmark`, `GET /me/course-bookmarks`; hooks in progress_service / view_service; e2e_course_bookmark.py | B | M1 | opus |
| B2 | Book triggers (hover, fully-visible, tap), course image page, bookmark page, 3 states; `test/ui/subject_book_v5_test.dart` | F | B1 | fable |
| B3 | Course book shelf on student profile (one batch request, perf budget) | F | B2 | sonnet |
| G0 | Review remaining engines/templates → docs/v5/GAME_REVIEW.md | F | — | opus |
| G1 | Shared module v5: `core/game_input.dart` (keyboard, pointer, drag, joystick, fire), `core/game_guard.dart`, lifecycle pause, kit pause sheet (resume/restart/quit, sound + haptics), PopScope, finding 4; `test/games/v5_shell_test.dart` | F | — | fable |
| G2 | Lane runner fixes + Car Race polish (findings 2, 6, 7, 8, 12; arrows/AD; continuous drag; nicer car picker in `learner/wardrobe.dart`) | F | G1 | fable |
| G3 | `rocket_shooter` template (deferred import, sacred refused, reduced motion) | F | G1 | fable |
| G4 | `soldier` template (walk cycle 4 dirs, joystick + fire, WASD/arrows + Space) | F | G1 | fable |
| G5 | Token-game a11y + haptics mute + coin text (findings 9, 11, 13) | F | G1 | sonnet |
| G6 | Back: templates keys, item type `recite`, `next_ayah`, `identify_surah`; `features/games/paths.py` + router + seeds; e2e_games_paths.py | B | M1 | fable |
| G7 | Quran path UI `lib/features/games/paths/` (memorize w/ speed, repeat, highlight; recite; stages) | F | G1, G6 | fable |
| G8 | Nahw path stages + kinds `case_ending`, `fix`, explanation required | both | M1, G1 | opus |
| G9 | Arcade from course content (draw pool mode `course`) + level wizard lists new templates | both | G6 | opus |
| G10 | Daily challenge + Islamic badge seeds | both | G6 | sonnet |
| E1 | Remove the play break (front delete + callers; back config all-off; drop `games.breaks`) | both | — | sonnet |
| E2 | Re-engagement nudges `features/engagement/` + scheduler tick + settings module | B | M1 | fable |
| E3 | Milestone share + coupon (triggers `lesson_complete`, `milestone`) | B | M1 | opus |
| E4 | Front: next lesson card after a game, milestone share sheet + card, opt-out row, AppNavigator targets | F | B1, E2, E3 | opus |
| E5 | Admin engagement settings page + rewards rule triggers | F | E2, E3 | sonnet |
| T1 | Specialties as data, documents per specialty, magic bytes, history, per-specialty badge, notify on submit | B | M1 | fable |
| T2 | Package review, cover, outline, duration, earnings | B | M1 | fable |
| T3 | Teacher application UI by specialty + badge | F | T1 | opus |
| T4 | Package wizard (cover, outline, duration), review status, teacher dashboard | F | T2 | opus |
| T5 | Super admin package queue, in-app document viewer (pdfrx), specialties + documents admin | F | T1, T2 | opus |
| R | Registry gate per wave: feature_catalog.py, app_features_guide.json, main.py includes, register_all.dart, contract snapshots | both | wave | sonnet |
| S9 | Final review + DECISIONS + FLUTTER_API_CHANGES + help seed + full suites + web build | both | all | fable |

## Waves (≤ 4 Flutter agents at once; each in its own sub-worktree from the job branch)
| Wave | Flutter | Back |
|---|---|---|
| 1 | G1, C2+C3 (after C1 front half), E1-front, G0 | M1 → C1, B1, E1-back, G6 |
| 2 | B2, G2, G3, G4 | E2, E3, T1, T2 |
| 3 | G7, G8-front, G5, T3 | G8-back, G9-back, G10-back |
| 4 | T4, T5, E4, B3 | — |
| 5 | E5, G9-front, G10-front | R, S9 |

File ownership: `app_shell.dart` C2 only; `subject_space_parts.dart` B2 only; `lane_runner.dart` G2 only; `game_shell/game_session/game_play_page` G1 (then E4 result card only); `course_detail_screen.dart`, `video_player_screen.dart` E1 only; `progress_service.py` B1 then E3 (one hook line). `assets/translation.json`: insert keys after an anchor key named in the brief, prefixes `v5_nav_`, `v5_book_`, `v5_game_`, `v5_path_`, `v5_engage_`, `v5_teacher_`, `v5_pkg_`. `feature_catalog.py`, guide json, `main.py`, `register_all.dart`, snapshots: R tasks only (agents list needs in PROGRESS.md). Migrations: M1 only.

## Data model (migrations, additive, through migrations/helpers.py)
- 0193 kit nav accent data rewrite of rows still equal to the 0192 default (reversible, no DDL).
- 0194 `course_bookmarks` (user_id, course_id PK; last_session_id, last_material_id, last_kind, last_title, last_at, updated_at).
- 0195 `game_paths` (id, kind quran/nahw, key unique, ref JSON, title_ar, title_en, juz, sort, enabled); `games.path_id`, `games.stage`; `game_path_progress` (user_id, path_id PK; stage_reached, stars, box, review_due_at, updated_at).
- 0196 `nahw_exercises.stage` (example/practice/test, default practice); `nahw_progress.stage_reached`.
- 0197 `engagement_nudges` (id, user_id, kind, channel, week_key, seq, sent_at; unique user_id+kind+week_key+seq); `engagement_prefs` (user_id PK, nudges, updated_at); `milestone_shares` (id, user_id, course_id, milestone, token unique, coupon_id, created_at; unique user_id+course_id+milestone).
- 0198 `teacher_specialties` (key PK, name_ar, name_en, badge_ar, badge_en, enabled, sort; seed quran, nahw, tajweed, fiqh); `required_document_types.specialty_keys` JSON (null = all), `accept` JSON, `max_mb`; `teacher_documents.specialty_key`; `teacher_cards.verified_specialties` JSON; `teacher_card_events` (id, teacher_id, actor_id, from_status, to_status, specialty, reason, at).
- 0199 `packages.cover_url`, `duration_weeks`, `outline` JSON, `review_status`, `review_reason`, `review_submitted_at`, `review_decided_at`, `review_decided_by`, `pending_changes` JSON; `teacher_earnings.package_payment_id` nullable unique (check the table shape first).

Kit keys `kit.brand.nav_sel`, `nav_sel_fg`, `nav_hover`, `glow_a`, `glow_b`: `_check` accepts them; `merge_kit` drops them when a stored kit sets its own primary without them (hero_flat rule); app reads missing as null → today's glass.

## API (all /api/v1)
| Route | Who | Answer | Errors |
|---|---|---|---|
| GET /courses/{id}/bookmark | enrolled student | {state start/continue/review, progress, done, total, last{session_id, material_id, kind, title, at}, next{session_id, material_id, kind, title}, streak_days, last_activity_at, certificate_id} | 403 not_enrolled |
| GET /me/course-bookmarks?limit= | student | {items:[{course_id, title, image, subject, …same}]} | — |
| GET /games/paths?kind= | signed in | {items:[{id, key, title, juz, stages:[{stage, game_id, locked, stars}], review_due}], juz:[{juz, stars, done, total}]} | 403 feature_disabled |
| GET /games/paths/{id} | signed in | path + stages; Quran ayat [{surah, ayah, text, audio{url, start_ms, end_ms}}] from quran_ayat | 404 |
| POST /games/paths/{id}/stages/{stage}/done | signed in | {client_id, self_check?} → {stage_reached, stars, review_due_at} (memorize, recite) | 403 stage_locked |
| GET /games/daily | signed in | {game, done} | — |
| GET/PUT /me/engagement | signed in | {nudges} | — |
| GET/PUT /admin/engagement/settings | super admin | {inactive_days, quiet_from_min, quiet_to_min, weekly_cap, channels, copy_ar, copy_en, milestones, share_reward_rule_id} | 403 |
| POST /courses/{id}/milestones/{m}/share | enrolled, reached | {share_url, coupon{code, expires_at, kind, value}\|null} idempotent | 403 milestone_not_reached, 409 reward_cap |
| GET /teachers/specialties | public | {items:[{key, name, required_documents}]} | — |
| GET/POST/PUT /admin/teachers/specialties[/{key}] | super admin | rows | 403 |
| POST /admin/teachers/{id}/approve | admin, super admin | body + {specialties} | — |
| GET /admin/teachers/{id}/history | admin, super admin | teacher_card_events | 403 |
| POST /packages/{id}/submit | owner, approved teacher | review_status pending | 403 teacher_not_approved |
| GET /admin/packages/review?status= | super admin | queue | 403 |
| POST /admin/packages/{id}/approve, /reject {reason} | super admin | package | 400 reason_required, 409 not_pending |
| POST /packages/{id}/cover | owner | multipart image, checked | 400 bad_file |
| GET /me/teacher/dashboard | teacher | {packages, students, earnings{total, pending, by_package}} | 403 teacher_only |

Changed: non-admin publish of an unreviewed package → 409 review_required; GET /packages lists review_status null/approved only; /games/breaks/config all-off; /me/home unchanged.
Kill-switch keys new: course.book, games.paths, games.daily, engage.nudges, engage.share_reward, packages.review, admin.engagement. Removed: games.breaks.

## Alfaheem sync
After NextBrain production: Alfaheem front/back `sync/sync.sh <nextbrain commit>` on a sync branch from Alfaheem's real production; `apply_identity.py` must write `null` for the five new optional kit keys (Alfaheem keeps its glass selection); gates `check_identity.py` 0, analyzer, suites, web build; back `check_identity.py --list`, SQLite loop, `export_api_paths.py --check`, alembic head + `alfaheem_seed.py` twice. 0193 only touches rows equal to NextBrain's 0192 default. New strings must not name NextBrain.

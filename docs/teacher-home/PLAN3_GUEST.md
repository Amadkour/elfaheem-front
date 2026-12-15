# Round 3, section 6: the guest video page (D-2328 … D-2330)

Planner: Fable. Read-only plan. `F` = `D:/platform/nextbrain/nextbrain-front/_wt/th2`, `B` = `D:/platform/nextbrain/back/_wt/th2`.
Parts (d) share-only videos, (e) the course «فيديوهات مُشاركة» section and (f) the access code come in a later addendum (6.7+).

## 6.1 Findings

**Front**
- The page is `GuestRecordPage(kind: GuestMediaKind.video)` in `F/lib/features/records/record_guest_page.dart`. `main.dart:866` routes `/s/video/v_<secret>` to it, outside `_Guard`.
- Its body is the plain-values `GuestRecordView` (`records_guests_parts.dart:238`): card, player slot, drifting `GuestWatermark` (`:288`, `:381`), footer `GuestLinkCta`.
- The player is the private `_GuestPlayer` (`record_guest_page.dart:164`): play / pause, ±10 s, scrub. No audio mode, no fullscreen, no end state.
- Protection that must stay: `ScreenSecurity.instance.protect(this)`; `armGuestVideoGuard()` / `hardenGuestVideos()` (`guest_video_guard_web.dart`); `GuestLinkVisit.enter`; every call with `auth: false` (`RemoteGuestVideoApi`, `material_guest_links_api.dart:135`).
- The card model is `GuestRecordCard` (`records_guests_api.dart:209`): `subtitle`, `ownerName`, `ownerImage`, `watermark`; no course id, cover, price or next courses.
- Reusable plain-values parts: `VodAudioStage` (`vod_player_parts.dart:940`), `VodGlassPill` / `VodListenButton` (`:754`, `:767`), `VodFullChrome`, `VodExitPill`, `VodSeekBar`, `VodFullTransport` (`vod_full_chrome.dart`), `fullscreen_stub.dart` / `fullscreen_web.dart`, `vodFinished(position, total, playing:)` (`:681`), `VodNextUpCard` (`:119`).
- **Never use `VodListenSession` / `VodListenLayer` here**: they make authenticated calls.
- Opening a course without an account exists: `Navigator.pushNamed(AppLink.course(id).path)` → `ShareLinkPage`.
- Prices are always `coursePriceLabel` (`courses/course_price_tag.dart:289`).

**Back**
- Public routes in `B/features/live/api/material_guest_router.py`: `GET /api/v1/public/videos/{token}`, `POST …/{token}/play`, `GET|HEAD …/stream/{signed}`; all rate limited per IP by `_guard`. Logic in `features/live/material_guests.py`.
- `card()` (`:297`) already resolves the `Course` for material and draft links (`_Shared.course`).
- Roadmap helpers in `features/courses/learning/roadmap.py`: `_next_of(db, [course_id])`, `_visible(c, staff=False)`, `_personal(c)`, `course_brief(c)` (`:77`, too wide for guests).
- e2e `tests/org_v2/e2e_guest_share.py` asserts "nothing but the lesson, course and teacher's name"; widen on purpose.
- Records guest links (`g_`) have no course; only `v_` links change.

## 6.2 Decisions

| D | Decision |
|---|---|
| 2328 | The guest video player gains "Audio only" and fullscreen from the course player's plain-values parts. Audio only covers the picture on the same controller and stream: no second `/play`, no background session, no authenticated call. Already-audio media always shows the stage, no toggle. Screen protection, the web guard and the watermark stay on in every mode. |
| 2329 | The guest card carries an optional `course` block and `next_courses[]`, public fields only, only for a personal, published, not private, not archived course. Otherwise absent; the page shows the teacher's public profile link when there is one, or nothing. Next courses follow D-120 (`_next_of` order, `_visible(staff=False)`, max 6). Kill switch `materials.guest_recommend` (server + front); `roadmap` / `roadmap.next_steps` off also drop `next_courses`. |
| 2330 | When the video ends, an end card covers the player: «اشترك في الدورة» as the one filled button, up to two next courses, «إعادة المشاهدة». Every course button opens `AppLink.course(id)` (existing `ShareLinkPage` flow). The course card and the next row also sit under the player, above `GuestLinkCta`. |

## 6.3 Tasks

Order: GB1 ∥ G1 → G2 → folded by Z1. No two tasks share a file. Front rules of PLAN3 §3 apply.

### GB1 — back: the course block on the guest card (sonnet)
Files (B): `features/live/material_guests.py`, `tests/org_v2/e2e_guest_share.py`, `tests/org_v2/e2e_draft_guest_link.py`. Not `feature_catalog.py`, the guide or `FLUTTER_API_CHANGES.md` (B1 owns them).
1. `RECOMMEND_KEY = "materials.guest_recommend"`, `_public_course(c)` returning exactly: `id`, `name_ar`, `name_en`, `image_url`, `is_free`, `price` (`presented_fees`), `final_price` (`presented_final_fees`), `currency`, `teacher: {name, image_url, username}`.
2. `_recommend(db, c) -> (Optional[dict], list)`: `(None, [])` when the key is off, the course is not `roadmap._visible(c, False)`, or `c.is_private`; next = `_next_of` ids in order, `_visible` and not private, `[:6]`; empty when `roadmap` or `roadmap.next_steps` is off. Import the roadmap helpers, don't copy queries.
3. `card()` adds `course`, `next_courses`, `teacher_username`. Existing keys, `play()`, the stream, `_guard`, 404 `link_not_found` untouched.
4. Tests in `e2e_guest_share.py`: published personal course with two next (one unpublished); exact key sets; org course → none; private / unpublished → none; key off → none, still plays; `roadmap.next_steps` off → course, no next; no auth needed; rate limit still counts. In `e2e_draft_guest_link.py`: draft of an unpublished course → no block, `teacher_username` present.
5. Widen the old assertion with a D-2329 comment.
Accept: no route, model or migration; a non-public course's payload = today's + three null/empty keys.

### G1 — front: guest player parts, new files only (opus)
Files: new `lib/features/records/guest_video_parts.dart`, `test/ui/guest_video_parts_test.dart`, `test/visual/guest_video_golden_test.dart`, sidecar `docs/teacher-home/strings/G1.json`. Edit no existing file.
Public surface (plain values, no controller, provider or request):
```dart
const kGuestRecommendFeatureKey = 'materials.guest_recommend';
bool get guestRecommendOn;
class GuestCourse { int id; String name; String? imageUrl, teacherName, teacherImage, teacherUsername;
  bool isFree; double price, finalPrice; String currency;
  static GuestCourse? fromJson(Object? j); static List<GuestCourse> listFrom(Object? j); String priceLabel(); }
class GuestPlayerControls({required playing, required hasError, required scrub, required onPlayPause,
  required onBack10, required onForward10, onReload, audioOnly = false, onAudioOnly, onFullscreen}) // null hides
class GuestAudioCover({watermark, site = ''})
class GuestCourseCard({required course, required onOpen, compact = false})
class GuestNextCourses({required courses, required onOpen})
class GuestEndCard({course, next = const [], required onOpen, required onReplay, teacherName, onTeacher})
class GuestTeacherLink({required name, imageUrl, required onOpen})
```
Design: bar keeps today's look (`c.heroShade` 0.72, on-hero ink), 48 px targets with tooltips, media bar LTR (D-312); under 360 px ±10 s go first, then the scrub shrinks. End card: dark scrim, small cover, `gv_end_line`, name, price, ONE filled «اشترك في الدورة» (orange accent), up to two next rows, ghost «إعادة المشاهدة»; below 300 high drop next, then cover. Course card: `AppCard` petrol / orange; next row `AppHScroll`, hidden when empty.
Strings: `gv_audio_only` «الاستماع فقط» / Audio only; `gv_audio_back` «العودة إلى الفيديو» / Back to the video; fullscreen reuses `fullscreen` / `exit_fullscreen`; `gv_course_kicker` «هذا الدرس من دورة»; `gv_course_open` «اعرض الدورة كاملة»; `gv_course_subscribe` «اشترك في الدورة»; `gv_next_title` «دورات تأتي بعد هذه الدورة»; `gv_end_line` «هل أعجبك هذا الدرس؟ أكمل التعلّم في الدورة كاملة.»; `gv_end_replay` «إعادة المشاهدة»; `gv_teacher_open` «صفحة المعلّم»; `gv_free` «مجانية».
Tests: layout harness for every widget with long Arabic names; null callbacks hide buttons, callbacks fire once, error shows reload; end card variants (course + 2 next, course only, teacher only, nothing, 200-high box); `fromJson` variants; `priceLabel` == `coursePriceLabel`.
Run: `flutter test test/ui/guest_video_parts_test.dart test/ui/vod_player_layout_test.dart test/ui/kit_rules_test.dart test/ui/rtl_icons_test.dart`. Goldens at 390 and 1360 ar.

### G2 — front: wire it into the guest page (sonnet, after GB1 and G1)
Files: `record_guest_page.dart`, `records_guests_api.dart` (`GuestRecordCard` only), `records_guests_parts.dart` (`GuestRecordView`, additive), tests `guest_share_layout_test.dart`, `records_guests_layout_test.dart`, `test/org/guest_share_test.dart`, the page's doc header, sidecar `G2.json` if needed.
1. `GuestRecordCard` gains `course`, `nextCourses`, `teacherUsername`; an older server → today's page.
2. `_GuestPlayer` stateful with `GuestPlayerControls`: audio only keeps the `VideoPlayer` in the tree under `GuestAudioCover`; fullscreen pushes a route drawing the SAME controller in `VodFullChrome` + watermark + `VodExitPill`, phones landscape + immersiveSticky and restore on exit / dispose (as `video_player_screen.dart:1346-1371`, not edited), web via `fullscreen_*` then `hardenGuestVideos()`; Esc / Back leave; ScreenSecurity not released. Ended → `GuestEndCard`; replay seeks to zero (expired stream → `_play()`).
3. `GuestRecordView.below` between card and footer: course card + next row, or teacher link, or nothing; only for video and `guestRecommendOn`.
4. Course: pause then `pushNamed(AppLink.course(id).path)`; teacher: `/@<username>`. No authenticated call.
5. Tests with a fake `GuestRecordApi` (course / teacher / nothing / key off / `g_` link) + layout harness.
Run: `flutter test test/ui/guest_share_layout_test.dart test/ui/records_guests_layout_test.dart test/ui/guest_video_parts_test.dart test/org/guest_share_test.dart test/ui/high_contrast_test.dart test/ui/a11y_guidelines_test.dart`

## 6.4 Additions to the main plan
- **B1** adds `materials.guest_recommend` («اقتراح الدورة والدورات التالية في صفحة فيديو الضيف» / "Course and next-course suggestions on the guest video page"), updates the guide's guest-link entry, and a `FLUTTER_API_CHANGES.md` section ("`GET /public/videos/{token}` gains optional `course`, `next_courses[]`, `teacher_username`; additive").
- **Z1** folds `G1.json` (+ `G2.json`), writes D-2328 … D-2330, regenerates the contract snapshot and the guest card fixture if one exists, runs the G test lists, renders `guest_video_golden_test.dart`.

## 6.5 Manual checks
1. Private window on `/s/video/v_…`: play, audio only (sound continues, watermark drifts), back, fullscreen, Esc.
2. End: course + next offered; Subscribe → sign up → course profile.
3. Org course and draft of an unpublished course: no course card; teacher link when a username exists.
4. `materials.guest_recommend` off: today's page + the two new buttons.
5. Phone app: screenshot black in all three modes.

## 6.6 Lead answers to the open questions
1. Background listening for guests: no (needs an account); sound only while the page is open.
2. Teacher fallback: link to the public page only; nothing without a username.
3. Private courses: never suggested.

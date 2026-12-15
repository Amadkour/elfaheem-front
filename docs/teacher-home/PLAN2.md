# Teacher home round 2: plan

Worktrees (both on `feature/teacher-home-2`): front `F = D:/platform/nextbrain/nextbrain-front/_wt/th2`, back `B = D:/platform/nextbrain/back/_wt/th2`. I only read code; nothing was run or edited.

## 1. Findings

**No new route, model or migration is needed.** Everything the owner asked for is already served; the only back work is two kill-switch keys and the features guide.

### Teacher home
- `F/lib/features/home/teacher/home_screen.dart:749-1166` (`TeacherHomeBody`, plain values) already has both data sets:
  - "Needs you" (`:961-977`): the to-do list (`todo ?? extra?.todo`, `TodoList.totalCount` / `highCount`), else the `pending` counts (`attendance_missing`, `grading`, `materials_missing`, `enrollment_requests`).
  - "Today" (`:978-998`): `teacherTodaySessions(schedule)`, with `enterRoom` and `openTeacherGuestLink`.
- Round 1 draws them as two glass panels in the hero: `panels: HomeEntrance(index: 1, child: StudentHeroPanels(needs: needsPanel, today: todayPanel))` at `:1152`. Those panels are the "blocks" to remove.
- The panel widgets are `TeacherNeedsPanel` / `TeacherTodayPanel` in `teacher_home_shelf.dart:149,232`.
- The hero is `T1HomeHero` (`t1_home_parts.dart:30`, slots `head / stats / panels / chips / footer / body`). `T1GlassButton` (`:144`) is the on-hero glass pill.
- Paper-styled rows for the panel content already exist:
  - `TodoHomeTile` (`todo/teacher_todo_widgets.dart:624`), which takes `onOpen` and `onMenu`;
  - `T1TodayCard` / `T1TodayRow` (`t1_home_cards.dart:172-226`), unused since round 1, whose live row has "Enter the room".
- The side panel exists: `showAppSheet(context, builder, mode: AppSheetMode.side)` (`lib/design/app_kit.dart:173`, `app_side_sheet.dart`). It is a full-height panel from the end edge on wide windows and the bottom sheet on phones, which is exactly the request.
- Home data stays the ONE `/me/home` call, so `homeBudgets['teacher']` must not change.

### Studio
- The Studio is `RecordStudioPage` (`F/lib/features/records/records_studio.dart`, 2117 lines), opened by:
  - `MaterialStudioPage` (`material_studio_page.dart:185`) for any video material;
  - `CourseMergeStudioPage` (`course_merge_page.dart:144`) after a merge.
- An Export button already exists on the top bar (`records_studio_parts.dart:282`, key `studio.export`). It opens the Export panel (`records_studio.dart:1435-1537`): name and quality, then Export, which renders a draft and shows the job card.
- The destinations come only after the render, behind small pills:
  - merge: "حفظ في…" opens `MergeSaveSheet` (`course_merge_page.dart:313-640`) with four checkboxes, `enum MergeDest { course, device, drive, link }` (`course_merge_parts.dart:321`);
  - material: "نشر" opens `_PublishSheet` (new / replace).
- So the request is a reordering: the five options move to the front of the Export panel.
- Calls that already exist for each option (all on a draft id):

| # | Option | Front call | Back route |
|---|---|---|---|
| 1 | New video in the module | `CourseMergeApi.saveToCourse(did, title:, sessionId:)` | `POST /studio/drafts/{did}/publish {mode:new,title,session_id}` |
| 2 | Replace the original | `MaterialStudioApi.publish(did, MaterialPublishMode.replace)` | same route, `mode:replace` |
| 3 | Drive | `CourseMergeApi.saveToDrive(did, provider:)`, drive state on `CourseMergeApi.draft(did).drive`, event `material_drive` | `POST /studio/drafts/{did}/drive {provider: google_drive or onedrive}` |
| 4 | Quick link | `MergeShareLinkApi` list / create / revoke (`merge_share_link.dart:57`) plus `MergeLinkExpiryPicker`, `MergeShareLinkPanel`, `MergeLinkHonestLine` | `/studio/drafts/{did}/guest-links` |
| 5 | Device | `MaterialStudioApi.downloadDraft(did)` + `saver.studioSaveUrl` | `POST /studio/drafts/{did}/download` |

- Connected drives: `RemoteMeetingRecordingApi().cloud()` → `GET /me/cloud` → `List<CloudAccount>` (`provider`, `usable`, `email`; `lib/features/live/meeting_recording.dart:28-95,453`). `CourseMergeApi.drive()` returns Google only, so it must not be used for the list.
- The draft routes are not merge-only: `start_drive` and `material_guests.draft_create` go through `material_studio.draft_of`, so they accept a material-Studio draft too.

### Server rules the UI must respect
- **Replace is refused for a merged video**: `material_studio.py:891-893` answers 422 `bad_mode`, and `draft_item` sends `source_material_id: null` for it. Option 2 therefore shows disabled with a reason in the merge Studio (see open questions).
- **Publishing revokes the draft's quick links** (`material_studio.py:955`), and a published draft cannot get a new one (409 `material_draft_published`).
- **A draft with a live link cannot be discarded** (409 `material_draft_shared`).
- **An unedited single video cannot be exported**: `_exportProblem` says "لم تغيّر شيئاً بعد" (`records_studio.dart:1146`). This stays. A merge always can, because it opens with one clip per video.
- Existing kill switches: `materials.studio`, `materials.merge`, `materials.guest_link`, `materials.merge_link` (`B/features/platform/feature_catalog.py:434-440,643`), `teacher_home.todo`, `teacher_home_schedule`, `teacher_home.library`.

## 2. Decisions (record as D-2320 … D-2322)

| D | Decision |
|---|---|
| 2320 | The teacher hero carries two glass count chips, "يحتاج انتباهك" and "جدول اليوم", in the `panels` slot. Each opens `showAppSheet(…, mode: AppSheetMode.side)`. The glass panels leave. Kill switch `teacher_home.hero_chips`: off brings back the round 1 panels. |
| 2321 | The Studio's Export panel starts with "أين يذهب الفيديو؟": five single-choice tiles. Export renders, then the chosen destination runs by itself when the draft is ready and its result shows on the job card with "وجهة أخرى". Single choice because publishing revokes the quick link. Kill switch `materials.export_options`: off brings back the pills. Records (meeting recordings) are untouched. |
| 2322 | Drive: zero connected shows "ربط حساب" (opens `CloudDrivesPage`); one connected saves at once; two shows a chooser inside the tile. Replace is disabled for a merged video and with "two files". |

No purple: only `context.colors` and the on-hero roles; a count badge uses the kit's orange accent.

## 3. Tasks

Order: H1, S1 and B1 in parallel → S2 (after S1) → D1 last. No two tasks share a file.

Rules for every front task:
- Do not edit `assets/translation.json`, `test/contract/*.json` or `docs/DECISIONS.md` (D1 owns them). New strings go in a sidecar `docs/teacher-home/strings/<task>.json`, shaped `{"key": {"en": "...", "ar": "..."}}`.
- No `dart format` on existing files.
- Tokens only (`AppSpace`, `AppRadius`, `AppTouch`, `AppType`), `context.colors`, `countText` for a count with a noun, `AppTime` for times.
- New widgets go through `expectNoLayoutErrors` (`test/ui/layout_harness.dart`: 320×640 and 1400×900, ar/en, text 1.3).
- Arabic is polite فصحى, and «دورات», never «كورسات».
- Gate: `flutter analyze --no-fatal-infos --fatal-warnings` exits 0, then only the tests listed in the task.

### H1 — front: hero chips and the two panels (opus)

Files:
- new `lib/features/home/teacher/teacher_home_peek.dart`
- `lib/features/home/teacher/home_screen.dart` (only `TeacherHomeBody._build` and the header comment)
- `lib/features/home/teacher/t1_home_cards.dart` (only if a headless today list is needed)
- `test/ui/teacher_home_layout_test.dart`, `test/ui/teacher_home_shelf_test.dart`, new `test/ui/teacher_home_peek_test.dart`
- `test/visual/teacher_home_golden_test.dart`
- `docs/guides/home-screens.md`
- sidecar `docs/teacher-home/strings/H1.json`

Do not touch `teacher_home_shelf.dart`, `t1_home_parts.dart` or `home_hero_panels.dart`: the old panels stay as the kill-switch fallback.

Work:
1. `TeacherHeroPeekBar({needsCount, needsUrgent, todayCount, todayLive, onNeeds, onToday})`, plain values.
   - Two glass pills styled like `T1GlassButton` (`c.heroGlass`, `heroGlassBorder`, `c.onHero`, min height `AppTouch.min`).
   - Each has an icon, a one-line label that ellipsizes, and a count badge.
   - The badge is the orange accent with readable ink (`ensureContrast`) when the count is above zero, and a check glyph when it is zero.
   - Today shows `HeroGlassTag(label: 'sa_home_tag_live'.tr, live: true)` while a session runs. No decorative loop.
   - Side by side with `Expanded`; stacked under 300 px via `LayoutBuilder`.
   - `Semantics(button: true, label: '<label>, <count>')`.
   - Keys `teacher_home.peek.needs` and `teacher_home.peek.today`.
2. `showTeacherNeedsPeek(context, {todo, needs, onOpenTodo, onTodoMenu, onSeeAll, caughtUpLine})` opens the side sheet with `AppSheetContent(title: 'th2_needs_title'.tr, icon: Icons.checklist_rounded, children: […])`.
   - With a to-do list: every item as `TodoHomeTile(item:, onOpen:, onMenu:)`, then "عرض الكل" (`todo_see_all`).
   - Without one: one row per `TeacherNeed` whose count is above zero.
   - Nothing waiting: `AppEmpty` with `home_caught_up` and the caught-up line.
   - A tapped row pops the sheet first, then runs its callback.
3. `showTeacherTodayPeek(context, {rows: List<T1TodayRow>, freeLine, onSchedule})`.
   - The same sheet with title `th2_today_title`.
   - The live session first, with "Enter the room" (`AppButton.live`, long-press for the guest link), then the rest by the clock.
   - A free day shows `freeLine`. The foot is "الجدول" (`home_schedule_link`).
   - Reuse `T1TodayCard`'s rows. If its head repeats the sheet title, add an additive `bare` flag in `t1_home_cards.dart`.
4. In `TeacherHomeBody._build`:
   - Keep `needsPanel` and `todayPanel` as they are.
   - Build the peek bar from the same values. The needs count is `todoList.totalCount`, else `needsNoPayout`. The today count is `today.length`.
   - `panels:` is the peek bar when `teacher_home.hero_chips` is not in `AppConfig.disableList`, else today's `StudentHeroPanels(…)`.
   - The needs chip is hidden with `teacher_home.todo` off and no pending counts. The today chip keeps `ParentComponent(key: ValueKey('teacher_home_schedule'))`.
   - Leave the organization-mode branch (`:354-372`) alone.
5. Tests:
   - bar and both sheets through the layout harness;
   - a tap opens the sheet (a side panel at 1400 wide, a bottom sheet at 320);
   - a to-do tap closes the sheet and calls back once;
   - zero counts show the check and the empty state;
   - switch off → the panels come back.
   - Update the round 1 assertions that expect the panels on the body.

Strings (`th2_*`):
- `th2_needs_title` «يحتاج انتباهك» / "Needs your attention"
- `th2_today_title` «جدول اليوم» / "Today's schedule"
- `th2_needs_chip_a11y` «يحتاج انتباهك، {n}» / "Needs your attention, {n}"
- `th2_today_chip_a11y` «جدول اليوم، {n}» / "Today's schedule, {n}"
- `th2_today_live_now` «حصة تُبث الآن» / "A class is live now"

Accept:
- the hero shows the greeting, the figures and two chips, and no list of tasks or sessions is drawn on the page;
- each count appears once;
- a first-visit teacher still gets the three first steps;
- no new request;
- student home goldens unchanged.

Tests:
`flutter test test/ui/teacher_home_peek_test.dart test/ui/teacher_home_layout_test.dart test/ui/teacher_home_shelf_test.dart test/ui/teacher_todo_test.dart test/ui/home_live_layout_test.dart test/ui/student_home_layout_test.dart test/perf/home_requests_teacher_test.dart test/perf/idle_frames_test.dart test/ui/a11y_guidelines_test.dart test/ui/rtl_icons_test.dart test/ui/kit_rules_test.dart`

### S1 — front: export destinations, new files only (opus)

Files:
- new `lib/features/records/studio_export_dest.dart` (controller, pure)
- new `lib/features/records/studio_export_dest_parts.dart` (plain-values widgets)
- new `test/ui/studio_export_dest_test.dart`
- sidecar `docs/teacher-home/strings/S1.json`

Edit no existing file. Reuse by import:
- `CourseMergeApi`, `MergeSession`, `MergeDraft`, `MergeDrive`, `courseMergeErrorText` (`course_merge_api.dart`);
- `MaterialStudioApi`, `MaterialPublishMode`, `materialStudioErrorText` (`material_studio_api.dart`);
- `MergeShareLinkApi`, `RemoteMergeShareLinkApi`, `mergeShareLinkOn`, `liveMergeLinks`, `mergeLinkErrorText`, `kMergeLinkDefaultDays`, `MergeLinkExpiryPicker`, `MergeShareLinkPanel`, `MergeLinkHonestLine` (`merge_share_link.dart`);
- `CloudAccount`, `CloudProvider`, `RemoteMeetingRecordingApi` (`features/live/meeting_recording.dart`);
- `CloudDrivesPage`, `openExternalUrl` (`features/live/meeting_recording_sheets.dart`);
- `JobWatch` (`core/live/event_wait.dart`);
- the saver conditional import, exactly as `course_merge_page.dart:38`.

Copy the working logic from `_MergeSaveSheetState` (`course_merge_page.dart:377-640`); it is the reference for each call.

Public surface (S2 codes against exactly this):
```dart
const kStudioExportOptionsKey = 'materials.export_options';
bool get studioExportOptionsOn; // key not in AppConfig.disableList

enum StudioDest { module, replace, drive, link, device }
enum StudioDestPhase { idle, working, done, failed }
class StudioDestState { phase; String? note; double? progress; String? driveUrl; MaterialGuestLink? link; }

class StudioExportDests extends ChangeNotifier {
  StudioExportDests({
    required CourseMergeApi api, required MaterialStudioApi drafts,
    MergeShareLinkApi? links,
    Future<List<CloudAccount>> Function()? drives,   // null: RemoteMeetingRecordingApi().cloud()
    Future<String?> Function(String url, String fileName, {void Function(double)? onProgress})? saveFile,
    List<MergeSession> sessions = const [], int? sessionId,   // sessions empty: the draft's own class, no picker
    bool canReplace = false, VoidCallback? onPublished,
  });
  StudioDest picked;           // default module
  bool twoFiles;               // S2 sets it: replace is disabled while true
  Future<void> load();         // the drives and the link switch, once
  void pick(StudioDest d); void setSession(int id); void setProvider(CloudProvider p); void setLinkExpiry(int? days);
  bool offered(StudioDest d);  // link: mergeShareLinkOn; device: can save here
  String? disabledReason(StudioDest d);
  String? get problem;         // why Export cannot start (null: it can)
  Future<bool> confirm(BuildContext context);       // before the render
  void jobChanged(List<RecordItem> job, {required String title});  // runs the picked destination ONCE per finished draft id
  Future<void> run(int draftId, StudioDest d, {required String title});
  StudioDestState stateOf(int draftId);
  Future<void> copyLink(int draftId); Future<void> revokeLink(BuildContext context, int draftId);
  Future<void> linkDrive(BuildContext context);     // opens CloudDrivesPage, then load()
}
```

Widgets in the parts file:
- `StudioDestPicker(dests)`: five radio tiles with icon, title and a one-line hint, rebuilt by `ListenableBuilder`. The picked tile opens its own fields:
  - module: the class `AppDropdown`, only when `sessions.length > 1`;
  - drive: the account line, or `AppChoiceChip`s when two are connected, or "ربط حساب";
  - link: `MergeLinkExpiryPicker` and `MergeLinkHonestLine`.
  - A disabled tile shows its reason.
- `StudioDestResult(dests, draftId, title)`: for the job card. Shows the state note, progress, "فتح في Drive", `MergeShareLinkPanel` for a link, a retry on failure, and "وجهة أخرى".
- `showStudioDestSheet(context, dests, draftId:, title:)`: the same picker plus a "تنفيذ" button for a finished draft.

Rules:
- **module**: `api.saveToCourse(did, title:, sessionId: session ?? the draft's)`, then `onPublished`.
- **replace**:
  - only with `canReplace && !twoFiles`;
  - `confirm` asks `appConfirm(danger: true)` with the meaning from `MaterialPublishMode.replace.hint`;
  - call `drafts.publish(did, MaterialPublishMode.replace)`, then `onPublished`;
  - the done note says the old file is kept until it is deleted from the class's drafts.
- **drive**: usable accounts are `drives().where((a) => a.usable)`.
  - Zero: `problem` is set, and the tile offers `linkDrive`.
  - One: `saveToDrive(did, provider: it)` with no question.
  - Two: the chosen chip.
  - Follow with `JobWatch(kind: 'material_drive', id: '$did')` reading `api.draft(did).drive`, as `_awaitDrive` does. A failure changes nothing else.
- **link**: `links.create(did, expiresDays:)` and copy to the clipboard. On a draft that is already published, show `vmerge_err_link_published`. If module or replace is asked while a live link exists, `confirm` warns that the link will stop.
- **device**: `drafts.downloadDraft(did)`, then the saver with progress.
- Every failure sets that destination's `failed` note and never throws.
- `jobChanged` ignores failed and running items and never runs a draft id twice.

Strings (`sx_*`). Reuse the `vmerge_*` notes for working / done / failed.

| Key | ar | en |
|---|---|---|
| `sx_where` | «أين يذهب الفيديو؟» | "Where should the video go?" |
| `sx_module` | «فيديو جديد في الموديول» | "A new video in the module" |
| `sx_module_hint` | «يُضاف فيديو مستقلاً، ويبقى الأصل كما هو.» | "Added as its own video; the original stays as it is." |
| `sx_replace` | «استبدال الفيديو الأصلي» | "Replace the original video" |
| `sx_replace_hint` | «يحل الجديد محل الأصل، ويحتفظ الطلاب بتقدّمهم.» | "The new one takes the original's place; students keep their progress." |
| `sx_replace_merge_off` | «غير متاح للفيديو المدمج: الفيديوهات الأصلية لا تُستبدل.» | "Not available for a merged video: the original videos are never replaced." |
| `sx_replace_two_off` | «غير متاح عند التصدير في ملفين.» | "Not available when exporting two files." |
| `sx_replace_confirm` | «سيحل الفيديو الجديد محل الأصل أمام الطلاب. هل تودّ المتابعة؟» | "The new video will take the original's place for students. Continue?" |
| `sx_drive` | «حفظ في Drive» | "Save to Drive" |
| `sx_drive_to` | «سيُحفظ في {name}» | "It will be saved to {name}" |
| `sx_drive_none` | «لا يوجد حساب تخزين مرتبط بعد.» | "No drive is connected yet." |
| `sx_drive_connect` | «ربط حساب» | "Connect a drive" |
| `sx_drive_choose` | «اختر الحساب» | "Choose the drive" |
| `sx_link` | «مشاركة سريعة دون حساب» | "Quick share, no account" |
| `sx_link_hint` | «رابط يفتحه أي شخص للمشاهدة فقط، دون اشتراك أو حساب.» | "A link anyone can open to watch only, with no subscription or account." |
| `sx_link_stops` | «سيتوقف رابط المشاركة السريعة عند النشر. هل تودّ المتابعة؟» | "The quick share link stops when this is published. Continue?" |
| `sx_device` | «تنزيل على الجهاز» | "Download to this device" |
| `sx_other` | «وجهة أخرى» | "Another destination" |
| `sx_run` | «تنفيذ» | "Go" |
| `sx_keep_open` | «أبقِ الاستوديو مفتوحاً ليكتمل الحفظ تلقائياً، أو أكمله لاحقاً من مسودات الحصة.» | "Keep the Studio open and it finishes by itself, or finish later from the class's drafts." |

Tests (fakes of the three APIs, as in `test/ui/course_merge_test.dart:380-560`):
- each destination alone;
- one drive saves with no question, two ask, none offers connect;
- replace is disabled for a merge and for two files, and asks first otherwise;
- a failed drive leaves the rest untouched and can be retried;
- `jobChanged` runs once per draft;
- link then publish warns;
- link switch off → the tile is hidden;
- picker, result and sheet through the layout harness.

Accept: all five work against fakes with no edit to existing files.

Tests: `flutter test test/ui/studio_export_dest_test.dart test/ui/course_merge_test.dart test/org/merge_share_link_api_test.dart`

### S2 — front: wire it into the Studio (sonnet, after S1)

Files:
- `lib/features/records/records_studio.dart`
- `lib/features/records/studio_export.dart`
- `lib/features/records/course_merge_page.dart`
- `lib/features/records/material_studio_page.dart`
- `test/ui/records_studio_layout_test.dart`, `test/ui/material_studio_nav_test.dart`, `test/ui/course_merge_test.dart` (additions only)
- `docs/guides/export-studio.md` only if it describes this Studio, else the header comments
- sidecar `docs/teacher-home/strings/S2.json` (only if a string is needed)

Work:
1. `studio_export.dart`: `StudioExportSettings` gains `final Widget? destinations;`, drawn first, above `form`. Null keeps today's layout.
2. `records_studio.dart`:
   - `RecordStudioPage` gains `final StudioExportDests? dests;`.
   - `initState`: `dests?.load()` and `dests?.addListener(_sheet rebuild)`; remove the listener in `dispose`.
   - `_exportPanel`: pass `destinations: dests == null ? null : StudioDestPicker(dests)`.
   - The export problem becomes `_exportProblem ?? dests?.problem`.
   - Keep `dests.twoFiles = _twoFiles` in sync.
   - `_export()`: after the existing checks, `if (dests != null && !await dests.confirm(context)) return;`.
   - Call `dests?.jobChanged(job, title: _title.text)` in `_started` and where the job refresh lands (about `:1316`).
   - Job card: `actionsFor: (r) => dests != null ? StudioDestResult(dests, r.id, r.title) : widget.jobActions?.call(ctx, r)`.
   - Under the running job, show the `sx_keep_open` line when `dests != null`.
   - Nothing changes when `dests` is null (Records).
3. `course_merge_page.dart`, `CourseMergeStudioPage`, when `studioExportOptionsOn`:
   - build one `StudioExportDests(api: _api, drafts: _drafts, sessions: widget.sessions, sessionId: _base.draft.sessionId, canReplace: false, onPublished: () => _changed = true)` in state, and dispose it;
   - pass `dests:`.
   - Else keep `jobActions: _jobActions`. `MergeSaveSheet` stays untouched as the fallback.
4. `material_studio_page.dart`, `MaterialStudioPage`: the same with `RemoteCourseMergeApi()`, `sessions: const []`, `sessionId: widget.sessionId`, `canReplace: true`. Else the Publish pill.
5. Tests:
   - the Export panel shows five tiles in both Studios;
   - the switch off shows the old pills;
   - with a fake source, an export with "module" picked ends with one `saveToCourse` call and the page pops `true`;
   - the panel passes the layout harness at 320×640 and 1400×900.

Accept:
- Export → five options → Export → the result lands with no second sheet;
- Records' Studio is pixel-identical;
- Back still pops once.

Tests: `flutter test test/ui/records_studio_layout_test.dart test/ui/material_studio_nav_test.dart test/ui/course_merge_test.dart test/ui/studio_export_dest_test.dart test/ui/studio_inline_test.dart test/ui/studio_qa_test.dart test/org/studio_project_test.dart test/ui/course_meetings_test.dart`

### B1 — back: catalog and guide (haiku)

Files:
- `features/platform/feature_catalog.py`
- `data/app_features_guide.json`
- `FLUTTER_API_CHANGES.md`

Work:
- Add two keys next to `materials.merge_link` (`:643`):
  - `teacher_home.hero_chips`: «زرّا «يحتاج انتباهك» و«جدول اليوم» في أعلى رئيسية المعلم» / "Teacher home hero buttons: Needs your attention, Today's schedule"
  - `materials.export_options`: «خيارات التصدير الخمسة في الاستوديو (الموديول · الاستبدال · Drive · رابط سريع · الجهاز)» / "The Studio's five export options"
- Retitle `materials.merge_link` to «رابط مشاركة سريع لمسودة الاستوديو قبل نشرها» / "Quick share link on a Studio draft before publishing". It now also serves a single-video export.
- Guide: update the teacher home entry and the Studio / merge entries (around `:971`, `:13308`, `:13335`) with the new place, steps and keys. Fix any «كورسات» in the lines touched.
- `FLUTTER_API_CHANGES.md`: one short section, "Teacher home round 2: no route change; two front-enforced kill switches".

Accept: the catalog's own unit test passes; no route or model diff.

Tests: the catalog / guide unit under `tests/org_v2/` (grep `feature_catalog` and `app_features_guide`), run as `PYTHONUTF8=1 DATABASE_URL="sqlite:///<scratch>/x.db" .venv312/Scripts/python tests/org_v2/<file>.py`.

### D1 — integration (sonnet, last)

Files:
- `assets/translation.json`
- `test/contract/feature_keys.json` (and `api_paths.json` if the exporter rewrites it)
- `docs/DECISIONS.md`
- `docs/teacher-home/PROGRESS.md`
- `test/ui/kit_rules_baseline.json` only if the rule test asks

Work:
1. Fold: `py -3.12 tool/redesign/fold_strings.py docs/teacher-home/strings/H1.json docs/teacher-home/strings/S1.json docs/teacher-home/strings/S2.json`. Check that no value contains "كورس".
2. From `B`: `PYTHONUTF8=1 .venv312/Scripts/python scripts/contract/export_api_paths.py --front ../../nextbrain-front/_wt/th2`.
3. Write D-2320 … D-2322 and the round 2 lines in `PROGRESS.md`.
4. Run the analyzer, every test list above, and `flutter test test/contract/ test/ui/help_ids_test.dart`.

Accept: all green; `homeBudgets['teacher']` unchanged; `feature_keys_test` knows both keys.

## 4. Manual checks
1. Teacher home, web and Android, light and dark: two chips on the petrol hero with orange counts. A tap opens the end-side panel on a wide window and the bottom sheet on a phone. The body starts at live now / the library. No violet.
2. A running session: the Today chip shows the live tag, and Enter the room is one tap inside.
3. A module's ⋮ → merge → Studio → Export: five tiles, Replace disabled with its reason. Each of the other four lands.
4. A single video → Studio → trim → Export → Replace: it asks, then the class shows the new file with Restore in its drafts.
5. Drive with one account saves with no question; with Google and OneDrive it asks.
6. The quick link in a private window: plays, no download, watermark. In the phone app, a screenshot is black.

## 5. Open questions for the owner
1. **Replace after a merge.** The server refuses it (`material_studio.py:891`). The plan shows it disabled with the reason. Making it real means a back change: publish the merged video and hide or archive the module's source videos, with a restore. That touches student progress, so I left it out.
2. **One extra tap to Enter the room.** With the panels gone, a running session's Enter button is inside the Today panel. A slim live button on the hero is possible if he wants it back at one tap.
3. **A single video with no edit.** Export still says "nothing changed". Download and guest link for the untouched original already exist on the top bar and the material card.

### Critical Files for Implementation
- D:/platform/nextbrain/nextbrain-front/_wt/th2/lib/features/home/teacher/home_screen.dart
- D:/platform/nextbrain/nextbrain-front/_wt/th2/lib/features/records/records_studio.dart
- D:/platform/nextbrain/nextbrain-front/_wt/th2/lib/features/records/course_merge_page.dart
- D:/platform/nextbrain/nextbrain-front/_wt/th2/lib/features/records/material_studio_page.dart
- D:/platform/nextbrain/back/_wt/th2/features/platform/feature_catalog.py

## 6. Lead's answers to §5
1. Replace stays disabled for a merged video, with its reason.
2. One extra tap is fine: the Today chip carries the live tag; no extra hero button.
3. Unchanged.
D-numbers this round: D-2320..D-2322 (a peer session owns D-2340+).

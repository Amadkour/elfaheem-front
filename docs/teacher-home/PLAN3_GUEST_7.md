# Round 3, section 7: share-only videos, «فيديوهات مُشاركة», access codes (D-2331 … D-2333)

Planner: Fable. Extends PLAN3_GUEST.md (section 6: GB1 / G1 / G2). Adds GB2, G3, G4 and extends G1, G2.
`F` = `D:/platform/nextbrain/nextbrain-front/_wt/th2`, `B` = `D:/platform/nextbrain/back/_wt/th2`.

## 7.1 Findings
- (d) A shared draft is a `MaterialEdit` row with `state = "draft"` (`B/data/live_recording_models.py:142`), never a `session_materials` row, so students never see it. But it sits in the class's staff "Studio drafts" strip (`material_studio.session_drafts`, `:309`; front `MaterialDraftsStrip`, `material_studio_parts.dart:102`); it cannot be discarded while a link lives (409 `material_draft_shared`, `:1031`); publishing revokes its links (`material_studio.py:955`). S1's `StudioDest.link` calls `MergeShareLinkApi.create(draftId, expiresDays:)` → `POST /studio/drafts/{did}/guest-links` (`merge_share_link.dart:73`).
- (e) No course-wide list (per material `GET /sessions/{sid}/materials/{mid}/guest-links`, per draft `GET /studio/drafts/{did}/guest-links`). No PATCH; expiry only at creation (`EXPIRY_DAYS = (1, 7, 30)` or never). `_row()` (`material_guests.py:116`) has views / opened / expiry. Front per-video sheet `showMaterialGuestLinksSheet` (`material_guest_links_sheet.dart:31`), opened from `session_material_grid.dart:443,822`. Classes card "Merge videos" at `sessions/teacher/components/sessions_section.dart:36`.
- (f) No code today; `MaterialGuestLink` (`live_recording_models.py:198`). Stream token is Fernet `{l, t, b, k, exp}`, re-checked per request (`stream_target`, `:358`). Rate limits: `features/auth/auth_security.py` `LIMITS` (`:65`), `throttle(db, kind, key=, ip=)`, `record(...)`, `_Limit(per_key, per_ip, window, per_key_ip=)`. Latest migration `0230_draft_guest_links.py`; 0231 is ours.

## 7.2 Decisions
| D | Decision |
|---|---|
| 2331 | "Share only" is a real flag, `material_edits.share_only`. A share-only draft is never listed in a class's drafts strip and never becomes a material by itself; it lives only in the course's «فيديوهات مُشاركة». `StudioDest.link` sets it. From the list the teacher can "Add to the class" (normal publish, revokes the links after a confirm) or delete it (revoke all, then discard). Kill switch `materials.shared_videos`: off → today's behaviour. |
| 2332 | One «فيديوهات مُشاركة» list per course: every non-revoked guest link across its classes (drafts and materials), with views, last opened, expiry, code state, copy, revoke and edit expiry (1 · 7 · 30 days from now · never). An expired link can be revived; a revoked one cannot. New routes keyed by link id. |
| 2333 | Optional access code per guest link. Hash only. A coded link's card says only that a code is needed; `unlock` returns a short-lived pass bound to link + code version; `play` and every stream request need a pass of the current version. Changing / removing the code bumps the version, killing every pass and running stream. Wrong codes limited per link + IP and per link. The code is returned once, never in a list. Kill switch `materials.guest_code` hides / refuses setting; codes already set stay enforced and can be removed. |

## 7.3 Tasks
Order: GB2 after GB1 · G3 in parallel (new files) · G1 / G2 take the additions · G4 after G3 and GB2 · Z1 folds.

### GB2 — back: migration 0231, share-only, course list, expiry edit, access codes (opus)
Files (B): new `migrations/versions/0231_guest_link_codes_share_only.py`; `data/live_recording_models.py` (`MaterialEdit`, `MaterialGuestLink` only); `features/live/material_guests.py`; `features/live/api/material_guest_router.py`; `features/live/material_studio.py` (only `_visible_draft` / `session_drafts`, `draft_item`, the discard path); `features/auth/auth_security.py` (one `LIMITS` entry); new `tests/org_v2/e2e_shared_videos.py`; additions to `e2e_guest_share.py`, `e2e_draft_guest_link.py`. Not `feature_catalog.py`, guide, `FLUTTER_API_CHANGES.md`. Read `B/CLAUDE.md` first.
1. **Migration 0231** (`down_revision = "0230"`, the style / helpers of 0230, idempotent): `material_edits.share_only` Boolean NOT NULL default false; `material_guest_links.code_hash` String(255) NULL; `code_version` Integer NOT NULL default 0; `code_set_at` DateTime NULL. Downgrade drops them; refuse while a `code_hash` exists (`refuse_downgrade_if_rows`). Mirror on the models.
2. **Share only**: `draft_create` accepts `share_only: bool = False` (router `LinkIn` gains it); set only when `feature_on(db, "materials.shared_videos")`. `_visible_draft()` excludes share-only rows (so `session_drafts` / `open_studio` drafts don't list them); with the switch off the flag is ignored on read. `draft_item` adds `share_only`. `publish` clears it (links revoked as today).
3. **Course list**: `GET /api/v1/courses/{course_id}/guest-links` → `{course_id, enabled, code_enabled, items}`. Staff only, same rights as today (`material_studio.may_edit` per session; course teacher / admin all). Items: links with `revoked_at IS NULL` whose target exists, newest first; `_row(g)` + `kind` (material|draft), `material_id`, `draft_id`, `session_id`, `session_name`, `title`, `duration_seconds`, `media`, `share_only`, `has_code`, `code_set_at`. Never `code_hash` or the code. `_row` gains `has_code` everywhere.
4. **Routes by link id** (staff; 404 `link_not_found` for another course's or a revoked link):
   - `PATCH /api/v1/guest-links/{link_id}` `{expires_days: 1|7|30|null}` → item; from now; null = never; else 422 `bad_expiry`; allowed on an expired link.
   - `DELETE /api/v1/guest-links/{link_id}` → `{revoked: true}`.
   - `PUT /api/v1/guest-links/{link_id}/code` `{code?, generate?}` → item + `"code"` this once. `generate` = 6 digits via `secrets`; typed 4–32 chars trimmed else 422 `bad_code_format`; hash with the account-password hasher (find it in `features/auth`), never bare SHA; set `code_hash`, `code_set_at`, `code_version += 1`; needs `materials.guest_code` on (403 `feature_disabled`).
   - `DELETE /api/v1/guest-links/{link_id}/code` → item; `code_hash = None`, `code_version += 1`; allowed with the switch off.
   - `DELETE /api/v1/studio/drafts/{draft_id}/shared` → revoke all links of a share-only draft and discard it (409 if not share-only).
5. **Guest side**:
   - `card()`: coded link without a valid pass → only `{"title", "owner": {"name"}, "kind": "video", "needs_code": true, "watermark": None}`; no cover, duration, course block; not counted as an open. Otherwise today's card (+ GB1) and `"needs_code": false`.
   - `POST /api/v1/public/videos/{token}/unlock` `{code}` → `{"pass", "expires_in"}`. `authsec.throttle(db, "video_guest_code", key=str(g.id), ip=ip)` first; wrong → `record(success=False)`, 403 `bad_code`; right → record success; uncoded link → 404 `link_not_found`. Pass = Fernet `{l, v: code_version, exp}`, 12 h, never past the link's expiry, key derived like `_fernet` with its own label.
   - Header `X-Guest-Pass` on `card` and `play`. `play` on a coded link without a current pass → 403 `code_required`, no view counted.
   - Stream payload gains `"v"`; `stream_target` 404 when the link has a code and `v` differs.
   - `LIMITS["video_guest_code"] = _Limit(30, 60, timedelta(minutes=15), per_key_ip=5)`; 429 `too_many_attempts`. `_guard` still runs.
6. **Tests** `e2e_shared_videos.py` (harness of `e2e_guest_share.py`): migration upgrade from 0230 with rows + downgrade refused; share-only flows (not in drafts strip, in course list, not for students; publish clears + revokes; switch off → back in strip; `DELETE …/shared`); course list (two classes, draft + material, revoked excluded, expired included `expired: true`, other teacher 403/404, assistant scope, no `code` / `code_hash` anywhere — walk the payload); PATCH (extend, shorten, never, revive, revoked 404, 422, stream dies after shorten); code (returned once, DB has no plain code, locked card exact keys, play w/o pass 403, wrong 403 counted, 6th wrong per IP 429 while another IP may try, right → pass works, change → old pass 403 and old stream 404, remove → open and old stream still 404, switch off → set refused / existing enforced / remove allowed, pass of A never opens B, expired pass refused). Older files: uncoded flows unchanged with `needs_code: false`.
Run: `e2e_shared_videos.py`, `e2e_guest_share.py`, `e2e_draft_guest_link.py`, `e2e_share_links.py`, the Studio e2e (grep `material_studio` under `tests/org_v2/`), the migration chain test (grep `alembic` under `tests/`).

### G1 addition — `GuestCodeGate` (same new files)
```dart
class GuestCodeGate extends StatelessWidget {
  const GuestCodeGate({super.key, required this.title, this.teacherName, required this.controller,
    required this.onSubmit, this.busy = false, this.error, this.locked = false});
}
```
Lock mark, title, hint, ONE `AppField` (LTR, no autofill, visible text, Enter submits), filled «فتح الفيديو»; `error` under the field; `locked` disables the field and shows the wait line.
Strings: `gv_code_title` «هذا الفيديو محمي برمز دخول» / "This video needs an access code"; `gv_code_hint` «أدخل الرمز الذي أرسله لك المعلّم» / "Enter the code your teacher sent you"; `gv_code_field` «رمز الدخول» / "Access code"; `gv_code_open` «فتح الفيديو» / "Open the video"; `gv_code_wrong` «الرمز غير صحيح. يُرجى المحاولة مرة أخرى.» / "That code is not right. Please try again."; `gv_code_locked` «محاولات كثيرة. يُرجى الانتظار قليلاً ثم المحاولة.» / "Too many tries. Please wait a little, then try again."; `gv_code_changed` «تغيّر رمز الدخول. يُرجى إدخال الرمز الجديد.» / "The access code changed. Please enter the new one."
Tests: harness (idle, busy, error, locked, long title); submit once; Enter submits. Golden at 390 / 1360.

### G2 addition — the gate on the guest page
Extra file `lib/features/sessions/material/material_guest_links_api.dart` (`RemoteGuestVideoApi` only).
1. `GuestRecordCard.needsCode` (from `needs_code`).
2. `GuestRecordApi` gains default-bodied `Future<String?> unlock(String token, String code) async => null;` and a settable `String? pass`. `RemoteGuestVideoApi` implements unlock (`POST /public/videos/{token}/unlock`, `auth: false`) and sends `X-Guest-Pass` on card / play when held.
3. Pass in memory only (page state), never disk / URL.
4. `needsCode` → `GuestCodeGate` instead of card + player, nothing else; submit → unlock → store → `_load()`.
5. 403 `bad_code` → `gv_code_wrong`; 429 → locked; 403 `code_required` or a stream error on a coded link → dispose player, drop pass, gate with `gv_code_changed`. Add the codes to `guestRecordErrorText`.
6. Tests with a fake: gate → wrong → right → card; `code_required` back to gate; uncoded never gates; `g_` unchanged; header only after unlock. Add `X-Guest-Pass` / `pass` to `logSensitiveKeys` (`lib/core/api_client.dart`) if one line.

### G3 — front «فيديوهات مُشاركة», new files only (opus)
Files: new `lib/features/courses/shared_videos/shared_videos_api.dart`, `shared_videos_parts.dart`, `shared_videos_page.dart`; `test/ui/shared_videos_test.dart`, `test/org/shared_videos_api_test.dart`; golden `test/visual/shared_videos_golden_test.dart`; sidecar `docs/teacher-home/strings/G3.json`. Edit no existing file. Reuse: `materialGuestExpiries`, `materialGuestExpiryLabel` (`material_guest_links_api.dart`), `showAppShareSheet`, `AppLink.video`, `T2HeroPage` / `AppHero`, `AppCard`, `AppEmpty`, `AppListSkeleton`, `showAppSheet`, `appConfirm`, `AppField`, `AppChoiceChip`, `AppTime`, `countText`, `appDigits`.
```dart
const kSharedVideosFeatureKey = 'materials.shared_videos';
const kGuestCodeFeatureKey = 'materials.guest_code';
bool get sharedVideosOn;   // this key AND 'materials.guest_link' not disabled
bool get guestCodeOn;
class SharedVideo { id, token, link, kind (material|draft), materialId, draftId, sessionId, sessionName, title,
  durationSeconds, audio, shareOnly, views, lastOpenedAt, createdAt, expiresAt, expired, hasCode, codeSetAt;
  static SharedVideo? fromJson(Map<String, dynamic> j); }
abstract class SharedVideosApi {
  Future<List<SharedVideo>> list(int courseId);
  Future<SharedVideo> setExpiry(int linkId, int? days);
  Future<void> revoke(int linkId);
  Future<(SharedVideo, String code)> setCode(int linkId, {String? code});   // null: server generates
  Future<SharedVideo> removeCode(int linkId);
  Future<void> deleteSharedDraft(int draftId);
  Future<void> addToClass(int draftId, {required String title, required int sessionId});  // POST /studio/drafts/{did}/publish {mode:new,…}
}
class RemoteSharedVideosApi implements SharedVideosApi { … }
String sharedVideoErrorText(Object e);
Future<void> openSharedVideos(BuildContext context, {required int courseId, required String courseName, SharedVideosApi? api});
class SharedVideosPage extends StatefulWidget { … }
```
Page (home look: petrol `AppHero`, orange accent, cards):
- Hero «فيديوهات مُشاركة», line «روابط يفتحها أي شخص دون حساب، وأنت تتحكم في مدتها ورمز دخولها», three figures (live links · total views · expiring within 3 days).
- Body: search when > 8; chips (الكل · مشاركة فقط · من الحصص · منتهية); `SharedVideoCard` per link in a 1 / 2 column grid: title, class name, «مشاركة فقط» tag, meta (views via `countText`, last opened, «ينتهي خلال …» / «بلا انتهاء» / danger «منتهٍ»), lock chip when coded; actions Copy, Share, ⋮ (تعديل المدة · رمز الدخول · إضافة إلى الحصة (share-only) · إلغاء الرابط · حذف الفيديو (share-only)).
- Expiry sheet: four chips, "from now" stated, Save; expired → title «تجديد الرابط».
- Code sheet: no code → «إنشاء رمز تلقائي» or typed; after setting → the code ONCE in large LTR digits, «نسخ الرابط والرمز», line «لن يظهر الرمز مرة أخرى. احتفظ به أو أنشئ رمزاً جديداً لاحقاً.»; with a code → «تغيير الرمز» (confirm: everyone watching is locked out until the new one) and «إزالة الرمز» (confirm). Behind `guestCodeOn`, except Remove on an already coded link.
- Revoke / delete through `appConfirm(danger: true)`. Empty: `AppEmpty` with how to share. One `list` call on open, pull to refresh, no timer; mutations update the row from the answer. Plain code only in sheet state.
- Strings `sv_*` in `G3.json`; `sv_title` «فيديوهات مُشاركة» / "Shared videos".
Tests: api parsing / paths / bodies / error texts; page, card, both sheets through the harness; expiry edit once + row update; code shown once; change / remove confirm; `guestCodeOn` false hides set / change keeps remove; revoke removes row; share-only offers Add / Delete, material doesn't.
Run: `flutter test test/ui/shared_videos_test.dart test/org/shared_videos_api_test.dart test/ui/guest_share_layout_test.dart test/ui/kit_rules_test.dart test/ui/rtl_icons_test.dart test/ui/a11y_guidelines_test.dart`. Golden: page with 5 links (390 / 1360 ar), expiry sheet, code sheet "shown once".

### G4 — front wiring (sonnet, after G3 and GB2)
Files: `lib/features/sessions/teacher/components/sessions_section.dart`; `lib/features/records/merge_share_link.dart` (`create` only); `lib/features/records/studio_export_dest.dart` (`StudioDest.link` branch, ~`:263`); `lib/features/sessions/material/material_guest_links_sheet.dart` (one foot row); `lib/features/records/material_studio_api.dart` (`MaterialDraft.shareOnly`, parse only); tests `studio_export_dest_test.dart`, `merge_share_link_api_test.dart`, `guest_share_layout_test.dart`, the sessions section layout test; sidecar `G4.json`.
1. Classes card: next to "Merge videos", «فيديوهات مُشاركة» (key `sessions.shared_videos`, while `sharedVideosOn`) → `openSharedVideos`. No request until opened.
2. `MergeShareLinkApi.create(draftId, {expiresDays, bool shareOnly = false})` sends `share_only`; the link destination passes `shareOnly: sharedVideosOn`; done note `sv_link_done` «الرابط جاهز. تجده لاحقاً في «فيديوهات مُشاركة» بصفحة الدورة، ولن يظهر في الحصة.» / "The link is ready. Find it later under Shared videos on the course page; it does not appear in the class." Switch off → today.
3. `MaterialGuestLinksBody`: foot row «إدارة المدة ورمز الدخول في «فيديوهات مُشاركة»» via optional `onManage`, hidden when null.
4. Tests: entry shows / hides; `share_only: true` only with the switch on; foot row hidden without `onManage`.
Run: `flutter test test/ui/studio_export_dest_test.dart test/org/merge_share_link_api_test.dart test/ui/guest_share_layout_test.dart test/ui/course_merge_test.dart test/ui/records_studio_layout_test.dart test/ui/shared_videos_test.dart`

## 7.4 Additions to B1 and Z1
- **B1b**: keys `materials.shared_videos` («قسم «فيديوهات مُشاركة» في الدورة وحالة «مشاركة فقط»» / "The course's Shared videos section and the share-only state") and `materials.guest_code` («رمز دخول اختياري لروابط مشاركة الفيديو» / "Optional access code on video share links"); guide entries; `FLUTTER_API_CHANGES.md` for the new routes, `X-Guest-Pass`, `share_only`, `has_code`, `needs_code`.
- **Z1**: fold `G3.json`, `G4.json`; D-2331 … D-2333; regenerate `api_paths.json` and `feature_keys.json`; `logSensitiveKeys` if G2 didn't; G lists + GB2 e2e + `alembic upgrade head` on scratch SQLite; render the shared videos and gate goldens.

## 7.5 Manual checks
1. Export → «مشاركة سريعة»: link works; not in the class drafts strip; in «فيديوهات مُشاركة»; students see nothing new.
2. Extend an expired link; shorten to a day; set never.
3. Set a code: private window asks, no cover, nothing plays; 5 wrong → wait line; right plays.
4. Change the code while playing: stops, gate with "code changed". Remove: opens without asking.
5. Reload the list: the code is nowhere.
6. Add to the class: warns the link stops, then it's in the class.
7. Switches off one by one: old behaviour; no set-code, existing code still asked.

## 7.6 Lead answers
1. Add to the class keeps D-2321 (publish revokes the links, after a confirm).
2. The pass is not remembered on the device: the code is asked on every visit (safer on shared devices).
3. Edit uses the same four choices, counted from now.

# NextBrain round 3 plan: «مساحتك» in the avatar menu, «جدولي» + links, «المزيد» as boxes

Worktrees (both on `feature/teacher-home-2`): front `F = D:/platform/nextbrain/nextbrain-front/_wt/th2`, back `B = D:/platform/nextbrain/back/_wt/th2`. I only read code; nothing was run or edited.

## 1. Findings

**No new route, model or migration.** Back work is three kill-switch keys and the features guide.

### «مساحتك»
- It is the caption of the `ContextSwitcher` pill (`F/lib/design/context_switcher.dart:360`, key `ctx_personal_space`; inside an organization it reads `ctx_in_org` + the org name). State is `AppModeController`; visibility is `contextSwitchVisible` (`home.org_tab` + `AppConfig.orgsEnabled`).
- Drawn today at:
  - student home `lib/features/home/student/home_screen.dart:236`
  - teacher home `lib/features/home/teacher/home_screen.dart:317` (greeting; wide: beside Go live; phone in org mode: top row) and `:397` (`TeacherHomeBody.switcher`, hero footer on phones, `:1185`)
  - org member home `lib/features/org/org_member_dashboard.dart:1105` (with `ContextExitButton`)
- The avatar menu `_ShellMenu` (`lib/design/app_shell.dart:2446`) **already has** a plain `context` entry (`ctx_switch_title`, `:2496`), but with no name, no pending count and no way out. It is used on the wide top bar (`:2376`) and in `ShellPhoneTools` (`:2582`).
- Three avatar surfaces have no such entry:
  - `ShellHeroTools` (`:2639`, the student's wide hero bar) and the rail (`:2795`) use `_AvatarButton`, which opens the account editor directly;
  - `_SidebarUser` (`:1483`) has a menu without it.

### Schedule and meeting links
- `SchedulePage` (`lib/features/calendar/schedule_page.dart`, 2294 lines) has three bodies:
  - teacher `_teacherPage` (`:1012`), with `T2bScheduleHero` (`:2222`) whose `T2bHeroPills` are Calendar / Scheduled meetings;
  - student `_studentPage` (`:790`), list only (D-2200), hero `_stuHero` (`:702`);
  - everyone else `_page`/`_main` with `CalPageTabs` (`:1537`).
- `MeetingLinksPage` (`lib/features/live/meeting_links_page.dart`, 518 lines) is a separate route `/meeting-links` (`main.dart:908`) with its own three role bodies over ONE `GET /me/meeting-links`. Parts: `meeting_links_parts.dart`, `teacher_links.dart`, model `meeting_links.dart`.
- Entries to it today: teacher home glass button (`home_screen.dart:303`, `:393`), org home (`org_dashboard_home.dart:682`), and inside the schedule a side card (`schedule_page.dart:1056`), a toolbar icon (`:1624`) and a More-menu item (`:2117`).
- A member link needs no request: `AppLink.meeting(id)` / `AppLink.session(id)` (`core/share/app_links.dart`). So a schedule row can copy its own link.

### «حسابي»
| Role | Tab | Page |
|---|---|---|
| student | label `my_profile`, already `titleKey: 'stu_more_title'` («المزيد») (`dashboard_screen.dart:236`) | `ProfileScreen._studentPage` → `StudentProfileView` (hero, 4 `SdShortcut` cards, category rows, exit buttons) |
| teacher | `my_profile` = «حسابي» (`teacher_dashboard_screen.dart:128`) | `ProfileScreen` → `T2bAccountPage` (`profile/teacher/t2b_account.dart`: hero, 4 `T2bShortcut` cards, category rows, `T2bAccountExits`) |
| parent | `pl_tab_more` (`parent_dashboard_screen.dart:304`) | `ParentMorePage` = `AppSettingsPage(drill: true)` + danger group |
| admin | phone `admin_more` → `AdminMorePage`; wide `admin_my_account` = «حسابي» → `AdminProfilePage(asTab: true)` (`admin_dashboard_screen.dart:260,347`) | `AppSettingsPage(drill: true)` |
| org staff | `settings`, «المزيد» compact / «الإعدادات» wide (`org_dashboard_screen.dart:209,232`) | `OrgSettingsPage` = `AppSettingsPage(drill: true)` |
| org workspace | «الملف الشخصي» (`workspace/ws_shell.dart:230`) | `ws_profile.dart` = `AppSettingsPage(drill: true)` |

- **Every one of these draws its categories through `AppSettingsCategoryList`** (`lib/design/app_settings_drill.dart:49`), directly or via `AppSettingsPage(drill: true)` (`app_settings.dart:787`). One kit change turns all roles' rows into boxes.
- `DashboardItem.label` is the tab id and the kill switch (`teacher_tab_my_profile`). A rename must use `titleKey`, never change `label`.
- D-2323 is taken by the agent now editing the teacher home. A peer session owns D-2340+.

## 2. Decisions (record as D-2324 … D-2327)

| D | Decision |
|---|---|
| 2324 | «مساحتك» lives in the avatar menu on every shell surface: one two-line entry (title «مساحتك», value = "الشخصي" or the org name, the pending-elsewhere count as an orange badge), plus «العودة إلى حسابك الشخصي» while inside an organization. The avatar carries an orange dot while something waits elsewhere. The home pills leave. Org page headers (`OrgPageHeader`) and the org member home keep theirs. Kill switch `shell.space_in_menu`: off brings the pills back. |
| 2325 | «جدولي» is ONE page with the links inside it. Teacher hero pills: «القادمة» · «التقويم» · «الروابط». Student: «جدولي» · «روابطي». Other roles: a third `CalPageTabs` tab. Every online row in the list also carries a copy-link button (no request). `openMeetingLinks` and `/meeting-links` open the schedule on Links. The links load lazily (one `GET /me/meeting-links` on first open, never from a home). Kill switch `schedule.links_tab`: off brings back the separate page and its entries. `live.meeting_links` off hides the tab and the row buttons. |
| 2326 | The account tab is named «المزيد» for every role (via `titleKey`; ids and kill switches unchanged). Its body is the hero, then ONE grid of boxes (`AppMoreGrid`): the role's shortcut boxes (filled accent), the category boxes (paper, tinted icon box; a tap opens `/more/<id>` as today), and Sign out as the last box. Kill switch `more.tiles`: off brings back the rows and the exit buttons. |
| 2327 | Box colours are fixed by category id, so a category has one colour in every role: work → sky, talk → pink, money → mint, prefs → sun, security → lime, help → sky; anything else cycles sky · mint · sun · pink · lime. Never `AppAccent.grape`. Delete account moves to the last danger row of the Security / Account category, so Sign out is the last box. «حسابي» stays as the avatar menu's first entry (the account editor). |

## 3. Tasks

Order:
- Wave 1 in parallel: A1, K1, C1, B1.
- Wave 2 in parallel: M1, M2, M3 (after K1); C2 (after C1).
- Last: Z1, **after the other agent's teacher-home work is committed**.

No two tasks share a file. No task before Z1 touches the files the other agent holds:
- `lib/features/home/teacher/home_screen.dart`, `teacher_home_peek.dart`, `t1_home_cards.dart`
- `test/support/redesign/t1_home_fakes.dart`
- `test/ui/teacher_home_layout_test.dart`, `test/ui/teacher_home_peek_test.dart`
- `test/visual/home_screens_golden_test.dart`, `test/visual/teacher_home_golden_test.dart`
- `docs/guides/home-screens.md`, `docs/DECISIONS.md`, `assets/translation.json`

Rules for every front task (put them in each brief):
- Do not edit `assets/translation.json`, `test/contract/*.json`, `docs/DECISIONS.md` or `docs/guides/home-screens.md`; Z1 owns them. New strings go in `docs/teacher-home/strings/<task>.json`, shaped `{"key": {"en": "...", "ar": "..."}}`, with `"__edits__"` for an existing key. Until the fold a new key draws as its own name, so tests assert on keys / `ValueKey`s, not on Arabic text.
- No `dart format` on existing files.
- Tokens only (`AppSpace`, `AppRadius`, `AppTouch`, `AppType`, `AppIconSize`), `context.colors` and the on-hero roles, `countText`, `AppTime`, `appDigits`. No `Colors.white` / hex.
- Petrol hero + orange accent, no purple.
- Arabic is polite فصحى, and «دورات», never «كورسات».
- New widgets go through `expectNoLayoutErrors` (`test/ui/layout_harness.dart`: 320×640 and 1400×900, ar/en, text 1.3).
- No new request on any home: `test/perf/home_requests_harness.dart` `homeBudgets` must not change.
- Gate: `flutter analyze --no-fatal-infos --fatal-warnings` exits 0, then only the tests listed. Do not run `test/contract/` before Z1 (the new keys are not in the snapshot yet).
- Goldens: `flutter test <file> --update-goldens`, then open the PNGs and look at them (390 and 1360 wide, ar).

### A1 — front: «مساحتك» in the avatar menu (sonnet)

Files:
- `lib/design/app_shell.dart` (only `_ShellMenu`, `_SidebarUser`, `ShellHeroTools`, the rail's avatar at `:2795`, `ShellPhoneTools`' comment)
- `lib/design/context_switcher.dart`
- `lib/features/home/student/home_screen.dart` (line 236 only)
- `lib/features/org/org_member_dashboard.dart` (line 1105 only)
- tests: new `test/ui/shell_space_menu_test.dart`; fix as needed `test/ui/app_shell_layout_test.dart`, `test/org/org_context_switcher_test.dart`, `test/ui/of_f1_switcher_layout_test.dart`, `test/ui/home_screens_layout_test.dart`
- golden `test/visual/shell_kit_golden_test.dart`
- sidecar `docs/teacher-home/strings/A1.json`

Work:
1. `context_switcher.dart`:
   - add `const kSpaceInMenuFeatureKey = 'shell.space_in_menu';` and `bool get spaceInMenu => !AppConfig.disableList.contains(kSpaceInMenuFeatureKey);`
   - `ContextSwitcher` gains `final bool keep;` (default false). Its build returns `SizedBox.shrink()` when `spaceInMenu && !keep`.
   - add `Widget? homeContextSwitcher()`, which returns null while `spaceInMenu`, else `const ContextSwitcher()`.
2. Student home `:236` becomes `switcher: guest ? null : homeContextSwitcher()`. Org member home `:1105` becomes `ContextSwitcher(keep: true)`. Do not touch the teacher home (Z1 does).
3. `_ShellMenu`:
   - Replace the `context` entry with a two-line `MenuItemButton`, key `app.shell.menu.context`, placed right after `account`. Leading icon `Icons.person_rounded`, or the org type icon in org mode. Title `'ctx_personal_space'.tr` («مساحتك») in `AppType.row`. Under it, in `AppType.meta` on one ellipsized line, `'ctx_personal'.tr` or `orgNameOf(org)`.
   - Trailing `AppCountBadge(count: pendingElsewhere(mode))` when above zero. Tap → `showContextSwitcherSheet(context)`.
   - In org mode with `PersonalAccess.enabled`, add entry `exit` (`DirIcons.logout`, `'ctx_exit'.tr`) → `leaveToPersonal(context)`.
   - Wrap the menu in `ListenableBuilder(listenable: AppModeController.instance)`.
   - Draw a small orange dot (the kit's hot accent; `Stack` + `PositionedDirectional`) on the avatar while `pendingElsewhere > 0`, and append the count to the `Semantics` label (`shell_space_a11y`).
4. `ShellHeroTools` and the rail use `_ShellMenu(user:, size:)` instead of `_AvatarButton` (the menu's first entry is still the account). `_SidebarUser`'s menu gains the same `context` (+ `exit`) entries. Move the entry builder into one private helper so the three menus share it.
5. With the switch off, the menus keep today's plain `context` entry and the pills come back.

Strings:
- `shell_space_a11y` «{name}، {n} بانتظارك في مساحة أخرى» / "{name}, {n} waiting in another space"

Accept:
- No «مساحتك» pill on the student home at any width.
- The entry is in the menu on phone, wide bar, wide hero and sidebar.
- A guest sees no entry. `home.org_tab` off hides the entry.
- In org mode «العودة إلى حسابك الشخصي» works in one tap from the menu.
- No new request.

Tests: `flutter test test/ui/shell_space_menu_test.dart test/ui/app_shell_layout_test.dart test/ui/app_shell_nav_test.dart test/org/org_context_switcher_test.dart test/org/ux_v3_p3_test.dart test/ui/of_f1_switcher_layout_test.dart test/ui/home_screens_layout_test.dart test/ui/student_home_layout_test.dart test/perf/home_requests_student_test.dart test/ui/a11y_guidelines_test.dart test/ui/rtl_icons_test.dart`

Golden: `shell_kit_golden_test.dart` plus one scene with the menu open (390 and 1360, ar): personal with a count, and inside an organization.

### K1 — front: the boxes kit (opus)

Files:
- new `lib/design/app_more_grid.dart`
- `lib/design/app_settings_drill.dart`
- `lib/design/app_settings.dart` (drill branch `:785-795` and the class doc only)
- `lib/design/app_kit.dart` (one export line)
- `lib/design/README.md` (the "More as categories" row)
- tests: new `test/ui/app_more_grid_test.dart`; update `test/ui/app_settings_drill_test.dart`, `test/ui/app_settings_layout_test.dart`
- new golden `test/visual/more_grid_golden_test.dart`
- sidecar `docs/teacher-home/strings/K1.json`

Public surface (M1–M3 code against exactly this):
```dart
const kMoreTilesFeatureKey = 'more.tiles';
bool get moreTilesOn; // key not in AppConfig.disableList

class AppMoreBox {
  const AppMoreBox({required this.id, required this.icon, required this.title, required this.onTap,
    this.meta, this.accent, this.badge = 0, this.badgeTab, this.badgeText,
    this.featureKeys = const [], this.filled = false, this.danger = false});
  // badgeTab: an AttentionTabs key whose live count is the badge (ListenableBuilder on AttentionService, at the leaf)
  // featureKeys: hidden when ANY is in the disable list; a hidden box leaves no hole
  static AppMoreBox category(AppSettingsGroup g, {required VoidCallback onOpen, int index = 0}); // colour by g.id (D-2327)
  static AppAccent accentFor(String? id, int index);
}

class AppMoreGrid extends StatelessWidget {
  const AppMoreGrid({super.key, required this.boxes, this.exit}); // exit is always drawn last
}
```
- `AppSettingsCategoryList` gains `lead: List<AppMoreBox>` (default empty) and `exit: AppMoreBox?`. When `moreTilesOn` it draws `AppMoreGrid([...lead, for each visible group AppMoreBox.category(...)], exit: exit)`, with keys `more.cat.<id>` kept on the category boxes and `more.box.<id>` on the others. Else it draws today's rows (`lead` / `exit` ignored; the caller draws its old cards).
- `AppSettingsPage` gains `leadBoxes` and `exitBox`, passed through in drill mode. When `moreTilesOn && exitBox != null`, danger groups are not drawn inline (the caller has moved their rows, see M tasks). While searching, the flat rows are unchanged.

Design (same hand as the home):
- A box is a paper card (`AppCard(onTap:)`, `AppRadius.card`, hairline, hover lift): a tinted icon box at the top start (the accent's tint and ink from `context.colors.kit.accent(a)`), the badge at the top end (orange pill with readable ink, `ensureContrast`; `badgeText` else the count through `appDigits`), then the title (`AppType.tileTitle`, 2 lines max) and the meta (`AppType.meta`, 2 lines max, ellipsis).
- `filled: true` is the role's top shortcuts: the accent as the fill with `appInkOnFill` ink, like `T2bShortcutCard` (`t2b_account.dart:234`).
- `danger: true` (Sign out): paper with the danger tint on the icon box and danger ink on the title.
- Columns from the available width (`LayoutBuilder`, divide by `textScaler.scale(1)` as `meeting_links_page.dart` does): below 280 one, below 600 two, below 900 three, else four. Rows are `IntrinsicHeight` + `Expanded` cells so a row's boxes are equal and nothing has a fixed height. Gaps `AppSpace.sm`.
- `Semantics(button: true, label: 'title, meta, count')`. Minimum height `AppTouch.primary`.
- One entrance: `AppReveal(index:, group: 'more')`. No loop.

Strings:
- `more_box_logout_meta` «الخروج من حسابك على هذا الجهاز» / "Sign out of your account on this device"

Tests:
- the grid through the layout harness with 1, 4, 11 boxes, long Arabic titles, a badge and an exit;
- a kill-switched box leaves no hole, and all boxes hidden draws nothing;
- exit is last;
- `more.tiles` off → the rows, exactly as before;
- a category tap calls `onOpen` once;
- `accentFor` is stable per id.

Accept: with no caller change, every role's category list already draws as boxes.

Tests: `flutter test test/ui/app_more_grid_test.dart test/ui/app_settings_drill_test.dart test/ui/app_settings_layout_test.dart test/ui/sd_profile_layout_test.dart test/ui/t2b_layout_test.dart test/ui/pa_pages_layout_test.dart test/ui/org_settings_profile_e_test.dart test/ui/kit_rules_test.dart test/ui/a11y_guidelines_test.dart`

Golden: `more_grid_golden_test.dart` (390 / 1360, ar + en, light + dark): 4 filled + 6 paper + exit.

### C1 — front: the links view, new files only (opus)

Files:
- new `lib/features/calendar/schedule_links.dart`
- new `lib/features/live/meeting_links_view.dart`
- new `test/ui/schedule_links_test.dart`
- sidecar `docs/teacher-home/strings/C1.json`

Edit no existing file. Reuse by import:
- `MeetingLinksApi`, `MeetingLinksData`, `MeetingLinkItem`, `MeetingLinksFilter`, `filterMeetingLinks` (`meeting_links.dart`);
- `MeetingLinkCard`, `MeetingLinksFilterBar`, `StuLinkRow`, `StuMinutesCard`, `meetingLinkDayLabel` (`meeting_links_parts.dart`);
- `TeacherLinkRow`, `TeacherShareCard` (`teacher_links.dart`);
- `shareAppLink`, `showAppShareSheet`, `appLinkOrigin`, `AppLink`;
- `openMeetingRoom`, `startQuickMeeting`, `openCourseLiveRoom`, `CoursePageLoader`.

Copy the working logic from `_MeetingLinksPageState` (`meeting_links_page.dart:98-518`): load, `_copy`, `_share`, `_shareGuest`, `_open`, `_joinOf`, the three role bodies.

Public surface (C2 codes against exactly this):
```dart
// schedule_links.dart
const kScheduleLinksFeatureKey = 'schedule.links_tab';
bool get scheduleLinksOn;   // this key AND 'live.meeting_links' both not in AppConfig.disableList
AppLink? calEventLink(CalEvent e);   // meeting → AppLink.meeting(meetingId); a course live session → AppLink.session(id) only if the
                                     // event carries the session id (read CalEvent.fromJson and how schedule_page's _join finds it); else null
Future<void> copyCalEventLink(BuildContext context, CalEvent e);   // clipboard + showAppNotice
class SchLinkButton extends StatelessWidget { const SchLinkButton({super.key, required this.onCopy, this.onShare, this.onHero = false}); }
    // a 48 px target, Icons.link_rounded, tooltip 'sch_link_copy'; long-press = share

// meeting_links_view.dart
class MeetingLinksView extends StatefulWidget {
  const MeetingLinksView({super.key, this.api = const MeetingLinksApi(), this.role, this.plan, this.wide = false});
}
class MeetingLinksViewState { Future<void> reload(); }   // public state, so the page's pull-to-refresh reaches it through a GlobalKey
```
- `MeetingLinksView` is a body with no `Scaffold`, hero or scroll view of its own: a `Column` to sit inside the schedule's scroll.
  - Teacher: search + `MeetingLinksFilterBar` + groups (مباشر الآن · القادمة · آخر 7 أيام) of `TeacherLinkRow` in one `AppCard`, and `TeacherShareCard` beside it from 900 px (`T2Columns`), under it on a phone.
  - Student: one card of `StuLinkRow` + `StuMinutesCard` (only with points on).
  - Others: the `MeetingLinkCard` grid (1 / 2 / 3 columns).
- It loads once in `initState`, reloads on `LiveEvents.meetingLive / sessionLive / calendarUpdated` (no timer), `AppListSkeleton` while loading, `AppEmpty` with Retry on failure, the existing empty state with "اجتمع الآن" when `live.quick_meeting` is on.
- Keep every `ValueKey` the page uses (`links.card.<key>`, `links.meet_now`).

Strings (`sch_*`):
- `sch_tab_upcoming` «القادمة» / "Upcoming"
- `sch_tab_calendar` «التقويم» / "Calendar"
- `sch_tab_links` «الروابط» / "Links"
- `sch_tab_my_schedule` «جدولي» / "My schedule"
- `sch_tab_my_links` «روابطي» / "My links"
- `sch_link_copy` «نسخ رابط الاجتماع» / "Copy the meeting link"
- `sch_link_copied` «تم نسخ الرابط» / "Link copied"
- The inline `t('…','…')` texts copied from the page stay inline.

Tests (a fake `MeetingLinksApi`, as `test/ui/meeting_links_layout_test.dart` does):
- each role's view through the layout harness;
- empty, error + retry;
- copy puts the member link on the clipboard, and the host's active guest link wins for a teacher;
- a live event reloads;
- `calEventLink` for a meeting, a session, and a timetable slot (null);
- `SchLinkButton` through the harness.

Accept: all three role views work against fakes with no edit to existing files.

Tests: `flutter test test/ui/schedule_links_test.dart test/ui/meeting_links_layout_test.dart test/org/meeting_links_test.dart test/org/app_links_test.dart`

### B1 — back: catalog and guide (haiku)

Files (in `B`):
- `features/platform/feature_catalog.py`
- `data/app_features_guide.json`
- `FLUTTER_API_CHANGES.md`

Work:
- Add three keys next to `teacher_home.hero_chips` (`:646`):
  - `shell.space_in_menu`: «مبدّل المساحة «مساحتك» داخل قائمة الصورة الشخصية» / "The space switcher inside the avatar menu"
  - `schedule.links_tab`: «روابط الاجتماعات داخل صفحة «جدولي»» / "Meeting links inside the schedule page"
  - `more.tiles`: «صفحة «المزيد» على هيئة مربعات لكل الأدوار» / "The More page as boxes, every role"
- Guide: update the entries for the context switcher, meeting links, the schedule and each role's account / More page with the new place, steps and keys. The tab is «المزيد». Fix any «كورسات» in lines touched.
- `FLUTTER_API_CHANGES.md`: one short section, "Round 3: no route change; three front-enforced kill switches".

Accept: no route or model diff.

Tests: `PYTHONUTF8=1 DATABASE_URL="sqlite:///<scratch>/x.db" .venv312/Scripts/python tests/org_v2/e2e_feature_guide.py` and `tests/org_v2/e2e_about_features.py`.

### M1 — front: student and teacher «المزيد» (sonnet, after K1)

Files:
- `lib/features/profile/profile_screen.dart`
- `lib/features/profile/student_profile_view.dart`
- `lib/features/profile/teacher/t2b_account.dart`
- `lib/features/home/teacher/dashboard/teacher_dashboard_screen.dart` (the `my_profile` item only, `:128-136`)
- tests `test/ui/sd_profile_layout_test.dart`, `test/ui/t2b_layout_test.dart`, `test/ui/stu_v7_account_layout_test.dart`, `test/ui/t6_account_layout_test.dart`, `test/ui/profile_area_fixes_test.dart`
- goldens `test/visual/redesign/sd/sd_screens_golden_test.dart`, `test/visual/profile_pages_golden_test.dart`
- sidecar `docs/teacher-home/strings/M1.json`

Work:
1. Teacher tab: keep label `'my_profile'`; add `titleKey: 'more'`; icons `Icons.grid_view_outlined` / `grid_view_rounded`, `glyph: 'grid'` (as the student's item, `dashboard_screen.dart:236-247`). Page titles `'account'.tr` at `profile_screen.dart:603` and `:689` become `'more'.tr`.
2. `T2bAccountPage` and `StudentProfileView`, when `moreTilesOn`: map the shortcuts to `AppMoreBox(filled: true, …)` with the same id, icon, title, meta, `badgeTab`, `onTap`, and `featureKeys: [its key, 'profile.account']`. Pass them as `lead:` to ONE `AppSettingsCategoryList`. Do not draw the old shortcut cards or the exits row. Else today's layout, untouched.
3. Sign out: `exit: AppMoreBox(id: 'logout', icon: DirIcons.logout, title: 'logout'.tr, meta: 'more_box_logout_meta'.tr, danger: true, featureKeys: ['profile.logout', 'profile.exit_group'], onTap: logout)`. The box key must be `ValueKey('profile.logout')`.
4. Delete account, when `moreTilesOn`: the last row of the `security` group, an `AppSettingsTile(danger: true, featureKey: 'profile.delete_account', key: ValueKey('profile.delete_account'), …)` calling the same `deleteAccount`, hidden with `profile.exit_group` too.
5. Teacher: add two more filled boxes from rows that already exist in the `work` group if their switches are on (my ads `profile.my_ads`, store `kStoreManageFeatureKey`). Reuse their `onTap`; the rows stay in the category too.
6. The student's org card, book shelf, recommendations and version line stay where they are.

Accept:
- Both pages: hero, one grid, Sign out last, version line.
- Every old row is reachable and every `profile.*` switch still hides its thing.
- `teacher_tab_my_profile` still hides the tab.
- `/more/<id>` links still open (`AppMoreCategoryHost`).
- `more.tiles` off is pixel-identical to today.

Tests: `flutter test test/ui/sd_profile_layout_test.dart test/ui/t2b_layout_test.dart test/ui/stu_v7_account_layout_test.dart test/ui/t6_account_layout_test.dart test/ui/profile_area_fixes_test.dart test/ui/app_settings_drill_test.dart test/ui/app_shell_nav_test.dart test/ui/a11y_guidelines_test.dart test/ui/rtl_icons_test.dart`

Goldens: student and teacher More at 390 and 1360, ar.

### M2 — front: parent and admin «المزيد» (sonnet, after K1)

Files:
- `lib/features/parent/pa_more_page.dart`
- `lib/features/admin/admin_more_page.dart`
- `lib/features/admin/admin_profile_page.dart`
- `lib/features/admin/admin_dashboard_screen.dart` (the `admin_my_account` item only, `:347-358`)
- tests `test/ui/pa_pages_layout_test.dart`, `test/ui/parent_pages_layout_test.dart`
- goldens `test/visual/parent_screens_golden_test.dart`, `test/visual/redesign/a2x/j/account_golden_test.dart`
- sidecar `docs/teacher-home/strings/M2.json` (only if a string is needed)

Work:
1. Parent: the three `_MoreShortcut` cards (link a child with its pending count, book, payments) become `leadBoxes` (filled) when `moreTilesOn`. `exitBox` = Sign out as in M1 (same confirm and `logout` call as `:281-289`). The delete-account tile moves to the end of the `account` group. The danger group is not passed while `moreTilesOn`. The kids list stays as the header.
2. Admin phone (`AdminMorePage`): the service groups and settings groups already become boxes through the kit. Pass `exitBox` (key `ValueKey('profile.logout')`, `featureKeys: ['profile.logout']`) and drop the inline exit group while `moreTilesOn` (`adminSettingsGroups` gains a `bool exit = true` parameter).
3. Admin wide tab: keep label `'admin_my_account'`; add `titleKey: 'more'`, icons grid, `glyph: 'grid'`. `AdminProfilePage(asTab: true)` keeps its account card and draws its settings through the same grid with Sign out last (its own logout button at `:459` is hidden while `moreTilesOn`).

Accept: as M1 for both roles; the admin's service counts show as box badges; search still finds every service row.

Tests: `flutter test test/ui/pa_pages_layout_test.dart test/ui/parent_pages_layout_test.dart test/ui/parent_home_layout_test.dart test/admin/ test/ui/app_settings_drill_test.dart test/ui/a11y_guidelines_test.dart`

Goldens: parent More and admin More at 390, admin account tab at 1360.

### M3 — front: organization «المزيد» (sonnet, after K1)

Files:
- `lib/features/org/org_dashboard_settings.dart`
- `lib/features/org/org_settings_groups.dart`
- `lib/features/org/org_dashboard_screen.dart` (`settingsTitle`, `:209`, only)
- `lib/features/org/workspace/ws_profile.dart`
- `lib/features/org/workspace/ws_shell.dart` (the profile item's title, `:230`, only)
- tests `test/ui/org_settings_profile_e_test.dart`, `test/ui/org_more_entry_test.dart`
- golden `test/visual/org_shell_golden_test.dart`

Work:
1. `settingsTitle` is `t('المزيد', 'More')` at every width while `moreTilesOn` (else as today). The workspace Profile tab's drawn title is «المزيد» likewise. Ids, `prefKey` and help ids unchanged.
2. `OrgSettingsPage` and `ws_profile.dart`: pass `exitBox` = Sign out (the existing `settings.logout` action at `org_settings_groups.dart:453`; keep that `ValueKey` on the box). Leave the organization / close the organization stay in `OrgDangerFold`, moved to the end of the Organization category page, never a box.
3. Read `lib/features/org/CLAUDE.md` first; org strings use `t(ar, en)`.

Accept:
- Every org-wide page is still reachable in two taps.
- The exit to the personal space still exists on the page header.
- `more.tiles` off is identical to today.

Tests: `flutter test test/ui/org_settings_profile_e_test.dart test/ui/org_more_entry_test.dart test/org/ws_alerts_test.dart test/ui/app_settings_drill_test.dart test/ui/a11y_guidelines_test.dart`

Golden: org More at 390 and 1360.

### C2 — front: wire the links into «جدولي» (opus, after C1)

Files:
- `lib/features/calendar/schedule_page.dart`
- `lib/features/calendar/schedule_parts.dart`, `teacher_schedule_parts.dart`, `student_schedule_parts.dart` (additive parameters only)
- `lib/features/live/meeting_links_page.dart` (`openMeetingLinks` and the header comment only)
- `lib/main.dart` (the `/calendar` case at `:1085` and the `/meeting-links` case at `:908`, only)
- tests `test/ui/schedule_layout_test.dart`, `test/ui/calendar_test.dart`, `test/ui/meeting_links_layout_test.dart`, `test/ui/org_pushed_schedule_layout_test.dart`
- goldens `test/visual/schedule_golden_test.dart`, `test/visual/redesign/t2b/t2b_schedule_golden_test.dart`, `test/visual/redesign/sc/sc_more_golden_test.dart`
- `docs/guides/calendar.md`
- sidecar `docs/teacher-home/strings/C2.json` (only if needed)

Work:
1. `SchedulePage` gains `final bool initialLinks;` (default false) and state `bool _links`. This is not a `CalView` and is not saved in `calViewPrefKey`. Picking another pill sets `_links = false`.
2. Teacher: `T2bScheduleHero` gains `linksOpen` and `onLinks`. Its `T2bHeroPills` become «القادمة» (`cal.tab.list`, with the invites count) · «التقويم» (`cal.tab.calendar`) · «الروابط» (new key `cal.tab.links`), the last only while `scheduleLinksOn`. In `_teacherPage`, `main` is `MeetingLinksView(key: _linksKey, role: 'teacher', wide: wide)` when `_links`, and the side column is then empty (the view brings its share card). `_refresh` also calls `_linksKey.currentState?.reload()`.
3. Student: `_stuHero` gains the two pills «جدولي» · «روابطي» on its lower edge (the same `T2bHeroPills`, so both roles read as one design). `_studentPage` swaps its card for `MeetingLinksView(role: 'student')`.
4. Other roles: `CalPageTabs` (`schedule_parts.dart`) gains an optional third tab «الروابط». `_main` draws the view (no sidebar, no FAB while on it).
5. Rows: `T3ListRow`, `T3LiveBand` (`teacher_schedule_parts.dart`), `StuSchRow` (`student_schedule_parts.dart`) and the agenda row of `schedule_parts.dart` gain `VoidCallback? onCopyLink`. When non-null they draw `SchLinkButton` at the row's end, before Join. `schedule_page.dart` passes `calEventLink(e) == null || !scheduleLinksOn || cancelled || ended ? null : () => copyCalEventLink(context, e)`. Check that no row overflows at 320 with text 1.3 (the title gives way).
6. While `scheduleLinksOn`, remove the duplicate entries inside the page: the "روابط القاعات" side card (`:1056-1073`), `MeetingLinksIcon` in the toolbar (`:1624`) and the More-menu item (`:2117`). With the switch off they stay exactly as today.
7. `openMeetingLinks(context)`: when `scheduleLinksOn`, `Navigator.of(context).pushNamed('/calendar', arguments: {'tab': 'links'})`; else today's `pushNamed(kMeetingLinksRoute)`. `main.dart`: the `/calendar` case passes `initialLinks: args['tab'] == 'links'`; the `/meeting-links` case builds the same schedule page on Links while `scheduleLinksOn`, else `deferredMeetingLinksPage()`. `MeetingLinksPage` itself stays untouched as the fallback.
8. `docs/guides/calendar.md`: one paragraph on the Links view, the row button and the two switches.

Accept:
- Teacher and student reach any link in one tap from «جدولي» (the pill) and copy a coming meeting's link without leaving the list.
- The teacher home's "روابط الاجتماعات" button and the org home's button land on the Links view with a back arrow.
- Only ONE `/me/calendar` per range, and `/me/meeting-links` only after Links is opened.
- `live.meeting_links` off: no pill, no row button, and the route shows the "coming soon" page as today.
- `teacher_tab_my_schedule` / `student_tab_my_schedule` still hide the tab.
- The student still has no grid (D-2200).

Tests: `flutter test test/ui/schedule_layout_test.dart test/ui/calendar_test.dart test/ui/schedule_logic_test.dart test/ui/schedule_links_test.dart test/ui/meeting_links_layout_test.dart test/ui/org_pushed_schedule_layout_test.dart test/ui/t2b_layout_test.dart test/ui/stu_v7_layout_test.dart test/ui/a11y_guidelines_test.dart test/ui/rtl_icons_test.dart test/perf/home_requests_teacher_test.dart test/perf/home_requests_student_test.dart`

Goldens: teacher schedule on each of the three pills, student on both, 390 and 1360, ar; one with a live row and its link button.

### Z1 — integration (sonnet, last; after the other agent's teacher-home commit)

Files:
- `lib/features/home/teacher/home_screen.dart` (three lines)
- `assets/translation.json`
- `test/contract/feature_keys.json` (and `api_paths.json` if the exporter rewrites it)
- `docs/DECISIONS.md`
- `docs/guides/home-screens.md`
- `docs/teacher-home/PROGRESS.md`
- `test/ui/kit_rules_baseline.json` only if the rule test asks
- the teacher home tests and goldens, only if the switcher change needs it

Work:
1. Teacher home: `switcher: const ContextSwitcher()` at `:317` and `:397` (re-find by grep; the file moved under the other agent) becomes `switcher: homeContextSwitcher()`, so no empty footer gap or `Wrap` gap is left. Check that `switcherOnPhone` still compiles with null. In `home-screens.md` add one sentence: the context switcher is in the avatar menu (D-2324).
2. Fold: `py -3.12 tool/redesign/fold_strings.py docs/teacher-home/strings/A1.json docs/teacher-home/strings/K1.json docs/teacher-home/strings/C1.json` plus any of `M1.json`, `M2.json`, `C2.json` that exist. Check that no value contains "كورس".
3. From `B`: `PYTHONUTF8=1 .venv312/Scripts/python scripts/contract/export_api_paths.py --front ../../nextbrain-front/_wt/th2`.
4. Write D-2324 … D-2327 and the round 3 lines in `PROGRESS.md`.
5. Run the analyzer, every test list above, then `flutter test test/contract/ test/ui/help_ids_test.dart test/ui/teacher_home_layout_test.dart test/ui/teacher_home_peek_test.dart test/perf/ test/ui/kit_rules_test.dart`.
6. Render and look at: `test/visual/home_screens_golden_test.dart`, `teacher_home_golden_test.dart`, `shell_kit_golden_test.dart`, `more_grid_golden_test.dart`, `schedule_golden_test.dart`, `profile_pages_golden_test.dart`, `parent_screens_golden_test.dart`, `org_shell_golden_test.dart`. Report anything violet, any overflow stripe, any box row with unequal heights.

Accept:
- All green.
- `homeBudgets` unchanged.
- `feature_keys_test` knows the three keys.
- Each of the three switches turned off restores the previous screen.

## 4. Manual checks
1. Every role, phone and wide: tap the avatar. «حسابي» first, then «مساحتك» with the current space and an orange count. Inside an organization, «العودة إلى حسابك الشخصي» leaves in one tap. No pill on the student or teacher home.
2. «جدولي» as a teacher: three pills on the petrol hero. Links shows live now first, with copy / share / guest link. A coming meeting's row copies its link from the list.
3. «جدولي» as a student: two pills, no grid, the free-minutes card beside the links.
4. The teacher home's "روابط الاجتماعات" opens the schedule on Links; Back returns home.
5. «المزيد» for student, teacher, parent, admin, org: hero, one grid, equal boxes, Sign out last and red-inked. Delete account is inside Security.
6. Switch `more.tiles`, `schedule.links_tab` and `shell.space_in_menu` off one by one from the super admin's features page: the old screens return.
7. 320 wide with large text, Arabic and English, light and dark: no overflow.

## 5. Open questions for the owner
1. **Organization mode.** The plan removes the pill from the homes there too; the way out is in the avatar menu, and organization pages keep the pill in their own header. If he wants the pill to stay visible while inside an organization, `ContextSwitcher` hides only in personal mode (a one-line change in A1).
2. **Delete account.** It moves into the Security category so that Sign out is the last box. The alternative is a quiet text link under the grid.
3. **Admin wide tab.** «حسابي» is renamed «المزيد» there too, and the sidebar heading `shell_section_account` («حسابي») above it stays.
4. **Filled boxes.** The role's top shortcuts are filled with colour and the categories are paper. If he wants every box filled, it is one flag in `AppMoreBox.category`.

### Critical Files for Implementation
- D:/platform/nextbrain/nextbrain-front/_wt/th2/lib/design/app_shell.dart
- D:/platform/nextbrain/nextbrain-front/_wt/th2/lib/design/app_settings_drill.dart
- D:/platform/nextbrain/nextbrain-front/_wt/th2/lib/features/calendar/schedule_page.dart
- D:/platform/nextbrain/nextbrain-front/_wt/th2/lib/features/live/meeting_links_page.dart
- D:/platform/nextbrain/nextbrain-front/_wt/th2/lib/features/profile/profile_screen.dart

## 6. Lead's answers to §5
1. As planned: the pill leaves every home, org pages keep theirs in the header.
2. Delete account goes inside Security.
3. Yes, «المزيد» on the admin wide tab too.
4. Shortcuts filled, categories paper.
The guest video section (G*) is added separately as PLAN3_GUEST.md.

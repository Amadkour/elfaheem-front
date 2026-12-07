# Plan P5-M: the student's "حسابي" tab becomes "المزيد" (More hub) and takes the join-university card

Owner (2026-12-07): "شيل انضم الي جامعتك من الهوم وتحطها في الملف الشخصي وتغير اسم الملف الشخصي الي المزيد ويكون علي شكل component شيك اووي اووي". Plan by Fable; follow it exactly. Another agent removes the card from the HOME; this task does the More side only.

## 0. Findings

- The student tab is `DashboardItem(..., 'my_profile', ...)` at `lib/features/home/student/dashboard/dashboard_screen.dart:229`. That label is several things at once:
  - the translation key;
  - the kill switch `student_tab_my_profile`;
  - the tab id and URL;
  - the help id `home.student/my_profile`;
  - the target of `AppNavigator.requestedTab` (`'profile'`, `'last'`).

  The teacher tab and the shell user menu (`app_shell.dart` ~1491, ~2431) also use `my_profile`. The rename is therefore a new optional `titleKey` on `DashboardItem`, and the label stays as it is.
- The student page today is `ProfileScreen._studentPage` (`lib/features/profile/profile_screen.dart` ~706). It fills `StudentProfileView` (`lib/features/profile/student_profile_view.dart`): a hero, four shortcut cards, two row cards, a folded "إعدادات متقدمة" card and the exits. Evolve it in place.
- Don't use `AppSettingsPage`: its search drops non-searchable rows. Search is not a goal here.
- The join card today is `OrgHomeEntry` (`lib/features/org/org_member_pages.dart:43`), under kill switch `student_home.org`.
  - Don't reuse the widget: it has raw numbers and a bare GestureDetector.
  - Do reuse its logic: `OrgMembershipProvider.loadMine()`, `openOrgJoin`, the memberships list.
- The parent's More page (`lib/features/parent/pa_more_page.dart`) is the visual pattern to copy (bleed hero, role pill in `heroGlass`, shortcut cards riding the hero). Copy the pattern, not its widgets.
- A student's avatar is an initial, never a photo.
- The ref PNGs carry Alfaheem branding and dialect: take the layout from them only.

## 1. Information architecture (top to bottom)

1. **Hero** (`StudentProfileHero`, extended):
   - the initial avatar with its pencil, the name and "عدّل";
   - under the name, two glass pills: the role "طالب" and `@username` (LTR-isolated);
   - quick stats on wide screens only: دوراتي · أيام متتالية · دروس محفوظة (native only). Phones don't show stats.
   - The stats come from memory, with no requests: `MeHomeService.instance.home?.coursesProgress.length`, `studentStreakDays(home)`, `OfflineVideoService.instance.downloadedIds.value.length`.
2. **University card, prominent** (state `none`): the first child, riding over the hero's edge above the shortcuts.
3. **Shortcut cards**, unchanged: grades and certificates · wallet · payments · favourites.
4. **University card, compact** (states `member` and `pending`): one slim row card after the shortcuts.
5. **Five titled groups**, in two balanced columns from 900 px and one column below. The "advanced" fold is removed and every row is visible.
6. `extra` (book shelf, recommendations), the exits (sign out, delete) and the version line: unchanged.

The groups below keep every existing row and its `featureKey`, moved as they are (icons, labels, `onTap`, `featureKey`). Drop the per-row `SdAccentRow` and the per-row `ParentComponent('profile.settings' / 'profile.help_group')` wrappers: the group supplies the accent through `AppSettingsAccent` and carries the group switch.

| Group (accent, icon), weight | Rows, in order |
|---|---|
| **G1 تعلّمي** (sky, `Icons.auto_stories_outlined`), weight 7 | `MyProfileTile` (if `PersonalAccess.enabled`, in `ParentComponent('profile.my_profile')`) · `StudyProfileTile` · Downloads (`!kIsWeb`, `profile.downloads`, live count subtitle) · `MyRewardsTile` · `RecordsSettingsTile` · `CloudDrivesSettingsEntry(rowOnly: true)` · Exams (`kExamHubFeatureKey`, only if `examHubTeachesInAnyOrg`) |
| **G2 التواصل والمواعيد** (grape, `Icons.forum_outlined`), weight 3 | `ChatEntryTile` · `CalendarEntryTile` · parent link (`profile.parent_link`) |
| **G3 الإعدادات** (sun, `Icons.tune_rounded`), weight 8; the whole group under `profile.settings` | notifications switch (`profile.notifications`) · `EngagementNudgesTile` · `AppLanguageTile` · dark mode switch (`profile.dark_mode`) · `DisplaySettingsTile` · `AppAssistantOpenTile` · `AppAssistantBubbleTile` · `GetAppTile` (if `GetAppTile.available`) |
| **G4 الحساب والأمان** (mint, `Icons.shield_outlined`), weight 4 | change password (`profile.change_password`) · `MfaSettingsEntry(rowsOnly: true)` · `PersonalAccountTile` · `SwitchAccountTile` |
| **G5 المساعدة والسياسات** (pink, `Icons.help_outline_rounded`), weight 7; the whole group under `profile.help_group` | complaints and support (`profile.help_center`, badge, same onTap) · app assistant chat (`profile.app_assistant`) · `CertVerifyEntryTile` · data export (`profile.data_export`) · terms (`profile.terms`) · privacy (`profile.privacy`) · about (`profile.about`) |

## 2. Components

### A. `DashboardItem.titleKey` (`lib/design/app_shell.dart`)

1. Add the named parameter `this.titleKey` and the field `final String? titleKey;`. Its doc: "The drawn name when it differs from [label], which stays the tab's id, kill switch and help id".
2. Add `String get title => (titleKey ?? label).tr;`.
3. Replace the drawn reads with `.title`: line ~719 (`it.label.tr`) and the `item.label.tr` reads at ~2018, 2204, 2911, 2918, 3441 and 3560.
4. Leave `items.first.label` (~2201) and `group.label.tr` (~3310) as they are.
5. Check: afterwards, `grep -n "label\.tr" lib/design/app_shell.dart` shows only those two.

Keep this edit minimal: another agent is changing the top bar's colour in the same file.

### B. `OrgMoreCard` and helpers (new file `lib/features/org/org_more_entry.dart`, plain values, no provider)

```dart
enum OrgMoreState { none, pending, member }

({OrgMoreState state, Map<String, dynamic>? org, int count}) orgMoreOf({
  required bool loaded,
  required List<Map<String, dynamic>> mine,   // OrgMembershipProvider.mine
  required List<Map<String, dynamic>> seed,   // AppModeController.instance.liveEntries
});

class OrgMoreCard extends StatelessWidget {
  const OrgMoreCard({super.key, required this.state, this.orgName, this.orgIcon, this.orgCount = 0, required this.onTap});
}
```

**`orgMoreOf` rules:**
- When loaded:
  - active = the `mine` entries with `status == 'active'`. If there are any → `member`, with org = the first one's `['organization']` and count = the number of active entries;
  - else, if any entry has `status == 'pending'` → `pending`;
  - else → `none`.
- When not loaded: a non-empty `seed` → `member`, taken from the seed's first `['organization']`; otherwise → `none`.

**State `none`:**
- The card is `AppCard(key: ValueKey('more.org.join'), variant: AppCardVariant.tint, tone: c.kit.hotTone, highlight: true)`. The card itself is not tappable.
- Its child is a `LayoutBuilder`:
  - from `Breakpoints.mobile`: `Row[AppIconBox(icon: Icons.account_balance_outlined, tone: hotTone, solid: true), gap sm, Expanded(texts), gap md, cta]`;
  - below that: a `Column` of `Row[icon, gap sm, Expanded(texts)]`, then gap sm, then `Align(AlignmentDirectional.centerStart, cta)`.
- texts:
  - title `stu_more_org_join_title` (`AppType.section`, maxLines 2, ellipsis);
  - subtitle `stu_more_org_join_sub` (`AppType.meta`, maxLines 3, ellipsis).
- cta: `AppButton.hot(key: ValueKey('more.org.join.cta'), label: 'stu_more_org_join_cta'.tr, size: AppButtonSize.md, onPressed: onTap)`. It is the page's only filled button.

**States `pending` and `member`:**
- Wrap the card like this: `Semantics(button: true, label: '$title, $sub', onTap: onTap, excludeSemantics: true, child: AppCard(key: ValueKey('more.org.row'), onTap: onTap, padding: EdgeInsets.all(AppSpace.md), child: Row[...]))`. This follows the `_ShortcutCard` semantics pattern in `student_profile_view.dart`.
- The row is: `AppIconBox`, gap sm, `Expanded(Column[title (maxLines 1, ellipsis, AppType.tileTitle), sub (maxLines 2, AppType.meta)])`, gap xs, `Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight)`.
- `member`:
  - icon `orgIcon ?? Icons.account_balance_outlined`, tone `c.kit.primaryTone`, title `orgName`;
  - sub is `'stu_more_org_member_sub'.tr`. When `orgCount > 1`, prefix it with `countText(orgCount, ar1: 'مؤسسة واحدة', ar2: 'مؤسستان', arFew: '{n} مؤسسات', arMany: '{n} مؤسسة', en1: '1 organization', en: '{n} organizations') + ' · '`, all through `appDigits`.
- `pending`: icon `Icons.hourglass_top_rounded`, tone `c.kit.warn`, title `stu_more_org_pending_title`, sub `stu_more_org_pending_sub`.

No entrance animation.

### C. `SdMoreGroup` (new public widget in `student_profile_view.dart`)

- Constructor: `const SdMoreGroup({super.key, required this.id, required this.title, this.subtitle, required this.icon, required this.accent /*AppAccent*/, required this.rows})`.
- Build:
  - `tone = context.colors.kit.accent(accent)`;
  - `AppSettingsAccent(color: tone.color, child: AppCard(key: ValueKey('more.group.$id'), padding: EdgeInsets.symmetric(vertical: AppSpace.xs), child: Column(stretch, [...])))`.
- Head: `Padding(EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.sm), Row[AppIconBox(icon, tone: tone), gap sm, Expanded(Column(start)[Semantics(header: true, Text(title, maxLines 2, ellipsis, AppType.section)), if subtitle: Text(maxLines 2, ellipsis, AppType.meta)])])`.
- Then `Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: kit.line)`.
- Then the rows, through the existing `_Hairlined(last:, child:)`.

### D. `StudentProfileHero`

- Add `this.role` (`String?`) and `this.stats = const <AppHeroStat>[]`.
- Pass `subtitle: null`.
- Pass `belowTitle: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [pill(role), pill(user)])`, where pill is `Container(padding: EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs), decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.pill)), child: Text(x, maxLines: 1, overflow: ellipsis, style: AppType.meta(context).copyWith(color: c.onHero)))`.
- Pass `stats: stats` and don't set `statsOnPhone`.

### E. `StudentProfileView`

- New API: `hero, shortcuts, org (Widget?), orgProminent (bool, default false), groups (List<(int weight, Widget group)>), extra, exits, footer`.
- Remove `menuA`, `menuB`, `advanced`, `advancedOpen` and `_AdvancedCard`. Keep `SdRowsCard`, `SdAccentRow` and `_Hairlined`.
- The children of `SdHeroList(width: AppWidth.content)`, in order:
  1. `if (org != null && orgProminent)`: org, then `SizedBox(height: AppSpace.md)`;
  2. the shortcut grid, then gap md;
  3. `if (org != null && !orgProminent)`: org, then gap md;
  4. a `LayoutBuilder`:
     - below `_twoFrom` (900): a column of groups with gap md;
     - from 900: `Row(crossAxisAlignment: start)[Expanded(col0), SizedBox(width: AppSpace.md), Expanded(col1)]`;
     - a greedy splitter balances the two columns: each group goes to the shorter column, and that column's height += 1.5 + weight (the same rule as `profileSectionColumns`);
  5. `extra`, the exits and the footer, as today.

Use only `context.colors`, `c.kit.*`, `c.onHero`, `c.heroGlass`, `AppSpace`, `AppRadius`, `AppIconSize`, `AppBorder` and `AppType`. No raw numbers and no `Colors.*`.

## 3. Layout and a11y

- **Wide (1360):** the hero with the 96 avatar, the pills and the stat tiles; a full-width join strip; the four shortcut cards; the groups in two columns; the exits centred.
- **Phone (390):** the hero without stats; the join card stacked, with the CTA under the text; the shortcuts 2×2; the groups in one column.
- **320 wide or text scale 1.3:**
  - every text has maxLines and an ellipsis;
  - the join card switches to the column form below `Breakpoints.mobile`;
  - the pills sit in a Wrap;
  - the hero keeps its existing rule: the pencil icon alone under 360 px or at a text scale above 1.15.
- **RTL:** only `EdgeInsetsDirectional` and `AlignmentDirectional`. `chevron_right_rounded` mirrors by itself; logout stays `DirIcons.logout`.
- **Targets:** the rows are `AppSettingsTile` (48 or more); the CTA is `AppButtonSize.md` (48).
- **Semantics:** group titles are headers; each compact org card is one button node.

## 4. Renaming

- **The student's last `DashboardItem`:**
  - `titleKey: 'stu_more_title'`;
  - icons `Icons.grid_view_outlined` / `Icons.grid_view_rounded`, with `glyph: 'grid'`.
- **Unchanged:** the label `my_profile`, `area: AppArea.me`, `attentionKeys`, `GuestGate`, `ValueKey('profile')`, the route `/profile`, `student_tab_my_profile`, the help id and `requestedTab`.
- **Page title:** `AppHeader(title: 'stu_more_title'.tr, …)` at `profile_screen.dart` ~934. `sd_profile_title` stays as the hero's empty-name fallback.
- **Other roles:** no change. Parent is already "المزيد"; teacher, admin and org keep their names.

## 5. Files, step by step

**1. `docs/v11-home/strings/new_p5m.json` (new):**

```json
{
  "stu_more_title": {"en": "More", "ar": "المزيد"},
  "stu_more_stat_downloads": {"en": "Saved lessons", "ar": "دروس محفوظة"},
  "stu_more_org_join_title": {"en": "Join your university", "ar": "انضم إلى جامعتك"},
  "stu_more_org_join_sub": {"en": "Link your account to your university or faculty to see its courses and timetable.", "ar": "اربط حسابك بجامعتك أو كليتك لتطّلع على دوراتها وجدولها."},
  "stu_more_org_join_cta": {"en": "Join now", "ar": "انضم الآن"},
  "stu_more_org_pending_title": {"en": "Your request is under review", "ar": "طلبك قيد المراجعة"},
  "stu_more_org_pending_sub": {"en": "We will let you know as soon as your university replies.", "ar": "سنُعلمك فور ردّ جامعتك."},
  "stu_more_org_member_sub": {"en": "Courses and timetable", "ar": "الدورات والجدول"},
  "stu_more_sec_learning": {"en": "My learning", "ar": "تعلّمي"},
  "stu_more_sec_learning_sub": {"en": "Your profile, study details, downloads and rewards", "ar": "ملفك وبياناتك الدراسية وتنزيلاتك ومكافآتك"},
  "stu_more_sec_talk": {"en": "Messages and schedule", "ar": "التواصل والمواعيد"},
  "stu_more_sec_talk_sub": {"en": "Your conversations, calendar and parent link", "ar": "محادثاتك وتقويمك وربط وليّ أمرك"},
  "stu_more_sec_prefs": {"en": "Settings", "ar": "الإعدادات"},
  "stu_more_sec_prefs_sub": {"en": "Notifications, appearance, language and the assistant", "ar": "الإشعارات والمظهر واللغة والمساعد"},
  "stu_more_sec_security": {"en": "Account and security", "ar": "الحساب والأمان"},
  "stu_more_sec_security_sub": {"en": "Your password, sign-in protection and accounts", "ar": "كلمة المرور وحماية الدخول وحساباتك"},
  "stu_more_sec_help": {"en": "Help and policies", "ar": "المساعدة والسياسات"},
  "stu_more_sec_help_sub": {"en": "Support, policies and your data", "ar": "الدعم والسياسات وبياناتك"}
}
```

- Reuse the existing keys `role_student` (through `appRoleLabel('student')`), `sa_stat_courses`, `sa_stat_streak` and `sd_profile_*`.
- Fold locally with `PYTHONIOENCODING=utf-8 py -3.12 tool/redesign/fold_strings.py docs/v11-home/strings/new_p5m.json` to run the gates, but do NOT commit `assets/translation.json`.

**2. `lib/design/app_shell.dart`:** component A.

**3. `lib/features/home/student/dashboard/dashboard_screen.dart`:** the last item only, as in §4. Fix the comments that say "Profile" to say "More".

**4. `lib/features/org/org_more_entry.dart`:** component B. Imports: `app_kit.dart`, `theme_config_provider.dart`, `core/plural.dart`, `core/app_digits.dart`, `app_responsive.dart show Breakpoints`.

**5. `lib/features/profile/student_profile_view.dart`:** components C, D and E. Rewrite the header comment (More hub; slots hero / org / shortcuts / groups / exits).

**6. `lib/features/profile/profile_screen.dart`:**

- **State:**
  - Add `OrgMembershipProvider? _orgs;`.
  - In `initState`, when `context.read<MyAuthProvider>().currentUser?.role == 'student' && !GuestState.active && !AppConfig.disableList.contains('student_home.org')`: `_orgs = OrgMembershipProvider()..addListener(_onOrgsChanged)..loadMine();`.
  - In `dispose`: `_orgs?..removeListener(_onOrgsChanged)..dispose();`.
- **`_studentPage`:**
  - When `_orgs != null`: `final o = orgMoreOf(loaded: _orgs!.loaded, mine: _orgs!.mine, seed: AppModeController.instance.liveEntries);`.
  - The card is `ParentComponent(featureKey: 'student_home.org', child: OrgMoreCard(state: o.state, orgName: o.org == null ? null : OrgSession.nameOf(o.org!), orgIcon: o.org == null ? null : orgTypeIcons[o.org!['type']], orgCount: o.count, onTap: …))`.
  - Its onTap follows the same rule as `OrgHomeEntry`:
    - when `o.state == OrgMoreState.none && _orgs!.loaded`: `openOrgJoin(context, onDone: _orgs!.loadMine)`;
    - otherwise: `_push(deferredOrgMemberships()).then((_) => _orgs?.loadMine())`.
  - Pass `org:` (null when `_orgs == null` or the switch is off) and `orgProminent: o.state == OrgMoreState.none`.
- **Hero:** `StudentProfileHero(name:, username:, role: appRoleLabel('student'), stats: [...], onEdit:)`, with `home = MeHomeService.instance.home` (no stats when it is null). The stats:
  - courses: `AppHeroStat(icon: Icons.menu_book_outlined, value: '${home.coursesProgress.length}', label: 'sa_stat_courses'.tr, onTap: () => AppNavigator.requestedTab.value = 'my_courses')`;
  - the streak, when `studentStreakDays(home)` is not null: `Icons.local_fire_department_outlined`, label `sa_stat_streak`;
  - downloads, when `!kIsWeb && !AppConfig.disableList.contains('profile.downloads')`: `Icons.download_rounded`, label `stu_more_stat_downloads`, onTap pushes `DownloadsScreen`.
- **Groups:**
  - Replace `menuA` / `menuB` / `advanced` with `groups: <(int, Widget)>[...]`, per the table in §1.
  - Add G3 only `if (!AppConfig.disableList.contains('profile.settings'))`, as `ParentComponent(featureKey: 'profile.settings', child: SdMoreGroup(...))`. Treat G5 the same way with `profile.help_group`.
- **Downloads copy fix:** its `countText` literals become فصحى: `ar1: 'درس واحد على جهازك', ar2: 'درسان على جهازك', arFew: '{n} دروس على جهازك', arMany: '{n} درسًا على جهازك'`.
- **Title:** the AppHeader title becomes `'stu_more_title'.tr`.
- **Imports:** check the real paths yourself: org_more_entry, `OrgMembershipProvider`/`OrgSession` (org_providers), `orgTypeIcons` (org_common), `openOrgJoin`, `MeHomeService`, `studentStreakDays`, `GuestState`, `AppNavigator`.
- **Scope:** the non-student branches stay untouched.

**7. `lib/config/app_config.dart` (~54):** a comment only: the `student_home.org` card now lives on the student's More page.

**8. `docs/DECISIONS.md`:** add the next D-number (check the last one). Record:
- the student tab is drawn as "المزيد" through `DashboardItem.titleKey`, with its ids unchanged;
- the join card moved from the home to More, under the same switch;
- five groups replace the "advanced" fold;
- there is no search;
- the teacher's tab is not renamed.

## 6. Tests

**`test/ui/sd_profile_layout_test.dart`:**
- Rewrite `_view`.
- Run `expectNoLayoutErrors` on three variants:
  - `orgProminent` with state `none`;
  - `member`, with a very long `orgName` and `orgCount: 3`;
  - `pending`.
- Include five `SdMoreGroup`s with long titles in both languages, and a hero with three stats and a long username.
- Replace the fold tests with "every group's rows are on screen" (`skipOffstage: false`).
- Keep the Reduce-motion test and the security-devices test.

**`test/ui/org_more_entry_test.dart` (new):**
- `orgMoreOf` cases:
  - not loaded, empty seed → `none`;
  - not loaded, with a seed → `member`;
  - loaded, two active → `member` with count 2;
  - loaded, pending only → `pending`;
  - loaded, empty → `none`.
- Tapping the CTA and the row each calls `onTap` once.

**`test/ui/app_shell_nav_test.dart`:**
- With `titleKey`: `item.title == 'المزيد'` and `item.tabId == 'my_profile'`.
- Without `titleKey`: `title == 'حسابي'`.

**`test/ui/a11y_guidelines_test.dart`:**
- Add a "student more" case (state `none`).

**Golden, in `test/visual/redesign/sd/sd_screens_golden_test.dart`:**
- Replace the `profile` scene with `sd_more` (state `none`) and `sd_more_member`, `langs: ['ar'], modes: [false]`.
- Load the sidecar after `kitGoldenSetUp()`, as `test/visual/redesign/sa/stu_account_pages_golden_test.dart` does.
- Demo copy in فصحى.
- Delete the old `goldens/sd_profile_*.png`.
- Run `flutter test test/visual/redesign/sd/sd_screens_golden_test.dart --update-goldens --plain-name more`, then LOOK at the PNGs.

**Gates:**
- `flutter analyze --no-fatal-infos --fatal-warnings lib/features lib/design` must exit 0, with no unused code.
- Then run the focused tests:
  - `test/ui/sd_profile_layout_test.dart`
  - `test/ui/org_more_entry_test.dart`
  - `test/ui/app_shell_nav_test.dart`
  - `test/ui/app_shell_layout_test.dart`
  - `test/ui/shell_nav_accent_test.dart`
  - `test/ui/a11y_guidelines_test.dart`
  - `test/ui/help_ids_test.dart`
  - `test/ui/dialect_words_test.dart`
  - `test/ui/translation_keys_test.dart`
  - `test/ui/kit_rules_test.dart`
  - `test/ui/rtl_icons_test.dart`
  - `test/ui/profile_hero_layout_test.dart`
  - `test/contract/feature_keys_test.dart`

## 7. Risks

- `translation_keys_test` reads `titleKey:` arguments, so the local fold must be in place before running it.
- `my_profile` and its translation stay untouched, so the shell user menu still reads "حسابي". The ad link list in `ads_pages.dart` is left as it is.
- The server-managed help text and `app_features_guide.json` still say "حسابي". That is a back follow-up, not this task.
- Kill switches:
  - `student_home.org` also hides the More card, and organizations-off hides it too through `orgEntryKeys`;
  - `student_tab_my_profile` still hides the tab.
- There is one new request, `GET /org/public/mine`, on the first open of the lazy More tab. The home budgets are unaffected.
- A pending-only student sees the prominent card until `loadMine` returns. Members are seeded from `liveEntries`, so they don't flash.
- Deep links (`/profile`, `requestedTab 'profile'` and `'last'`) all still resolve.

# Plan P5S: the student's "جدولي" becomes a list-only agenda, with no calendar

The owner's request (2026-12-07): "قسم جدولي فيه جزء اسمه التقويم وحش اووي شيله وخلي المواعيد بتصميم واضح ومنظم يغني عن التقويم نهائي لاننا بنتعامل مع طلاب استيعابهم قليل".

The plan was written by Fable. Follow it exactly. Do not touch `lib/features/home/**` or `dashboard_screen.dart`.

## 0. Findings

- **The student tab** is `SchedulePage(asTab: true)`.
- **A student list already exists.** `_s2` (a student with no org and no dept) in `lib/features/calendar/schedule_page.dart` draws `StuSchHero` plus `_studentAgenda` from `student_schedule_parts.dart`. Make it the ONLY mode and make it clearer.
- **A student still reaches the calendar today:**
  - the hero switch "المواعيد / التقويم" (`StuSchTabs`);
  - the wide-screen default (`CalView.week`);
  - the stored `calViewPrefKey`;
  - the week strip and the sidebar mini month (both call `_go(CalView.day, d)`).
- **Teachers use none of `student_schedule_parts.dart`.** Do not edit `teacher_schedule_parts.dart`, `T2bScheduleHero`, `calendar_views.dart` or `schedule_parts.dart`.
- **`CalEvent`** (`calendar_models.dart`) has these fields:
  - `source`: `meeting`, `timetable`, `extra`, `exam`, `course_session` or `course_weekly`;
  - `title`;
  - `subtitle` (the teacher's name, when the server sends it);
  - `start` / `end` (UTC);
  - `mode`, `myStatus`, `cancelled`;
  - `status == 'ended'`;
  - `courseId`, `meetingId`, `sessionId`, `change.onlineUrl`.

  Join goes through the existing `_join(e)`, and details through `_tap(e)`.
- **No deep link carries a date.** `/calendar` takes `meeting_id`, `org_id` and `dept_id`.
- **The student's "Create meeting"** is the hero's "+" (`_NewButton`, key `cal.new_meeting`) → `_add()` → `showMeetingForm`. Keep it.

## 1. The agenda (the student's own schedule, `_s2`)

One column, the same on phone and wide. On wide it is centred at `AppWidth.reading.max`, with no sidebar.

### 1.1 Hero (`StuSchHero`, slimmed)

- **Kicker:** the date (`EEEE d MMMM`).
- **Title:** today's count, or `p5s_hero_free` when there are none. Build the count with `countText(n, ar1: 'لديك اليوم موعد واحد', ar2: 'لديك اليوم موعدان', arFew: 'لديك اليوم {n} مواعيد', arMany: 'لديك اليوم {n} موعدًا', en1: '1 appointment today', en: '{n} appointments today')`, where n counts today's events that are neither cancelled nor declined.
- **Removed:** the subtitle, the tabs and the join button.
- **Bottom row:** `_NewButton` (always labelled, text `p5s_new_meeting`, key `cal.new_meeting`), then a `Spacer`, then the More menu.
- **`bare` (the load failed):** the same row, with no hero.
- **No filled button** in the hero.

### 1.2 Next-up card (`StuNextCard`, new, key `stu.sch.next`)

Shown when the range has a live event or one still to come.

- **Pick:**
  1. Sort `calComing(shown, now, liveKeys)` by start.
  2. Drop cancelled and declined events.
  3. Take the first one whose `stuSchRowOf(...).state == StuSchState.live`, or else the first one.
- **Overline:** `HomePulseDot` plus `p5s_now` when live, otherwise `p5s_next`.
- **Icon:** `AppIconBox(size: AppTouch.primary)` with the kind's icon and tone.
- **Title:** `AppType.pageTitle`, 2 lines.
- **Teacher line:** the `subtitle`, `AppType.body`, 1 line.
- **Countdown:** large, `AppType.figureLarge`, inside `FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart)`.
- **"When" line:** `AppType.bodyStrong`. For today, `AppTime.time(start)`. For another day, `"<day label>، <time>"`.
- **One action** (key `stu.sch.next.action`): full width under the text on a phone, trailing on wide (`MediaQuery width >= Breakpoints.mobile`).

  | When | Button | Label | Calls |
  |---|---|---|---|
  | live, or `calJoinable` | `AppBreathe(AppButton.hot(icon: Icons.play_arrow_rounded))` | `p5s_join_meeting` for a meeting, else `p5s_join_class` | `_join(e)` |
  | an exam | `AppButton.primary` | `p5s_open_exams` | `openMyExams(context, orgId: e.orgId)` |
  | a meeting with `myStatus == 'pending'` | `AppButton.primary` | `p5s_open_invite` | `_tap(e)` |
  | anything else | `AppButton.tonal` | `p5s_details` | `_tap(e)` |

- **Tap:** the whole card opens `_tap(e)`.
- **Surface:**
  - a `Material` with `c.cardBg` and `AppRadius.block`;
  - a border of `AppBorder.strong` in `AppAreaScope.of(context).tone.color`;
  - padding `AppSpace.md`;
  - when live, the same live-tint gradient and border as the live row.

### 1.3 Days (`for i in 0 ..< _agendaDays`, 14 at first)

- **Today always shows,** with all of today's events sorted. Ended events stay, greyed (the existing .62 opacity plus the "انتهت" chip). If today is empty, show `StuFreeDay(text: p5s_hero_free)`.
- **Other days** show only what is not over yet. An empty day is skipped entirely.
- **Declined meetings are hidden.** Cancelled ones stay, struck through and muted, with a new "أُلغي" chip.
- **`StuDayHead`:**
  - the label "اليوم" / "غدًا" / the weekday, `AppType.section` (today's label in the area-tone ink);
  - the date, `AppType.meta`;
  - a count pill, `countText(n, ar1: 'موعد واحد', ar2: 'موعدان', arFew: '{n} مواعيد', arMany: '{n} موعدًا', en1: '1 appointment', en: '{n} appointments')`;
  - the hairline.
- **Each item** is a `StuSchRow` (§5): a big time, a kind chip with its icon and colour, the title, the teacher line, and one trailing state or action.

### 1.4 Footer

- `AppButton.tonal(key: ValueKey('cal.agenda.more'), label: 'sc2_more_weeks'.tr, icon: Icons.expand_more_rounded)` while `_agendaDays < 56`.
- `AppButton.ghost(key: ValueKey('cal.past.toggle'), label: 'p5s_past'.tr, icon: Icons.history_rounded)`.

### 1.5 Empty and removed

- **Empty** (nothing in the range and nothing today): the existing `AppEmpty` (`sc_sch_empty_title`, `sc_sch_empty_sub`, `sc_sch_browse`). No next card and no day heads; the footer stays.
- **Removed for students:**
  - the week strip;
  - the mini month;
  - the kinds/filters card;
  - the invitation side card (the row's "دعوة" chip and action replace it);
  - the Appointments/Calendar switch.

## 2. Data

- **No new call.** A student's view is always `CalView.agenda`, so `_range` is `today-1 .. today+_agendaDays`: one `GET /me/calendar` through `CalendarStore`, plus the cached weekly appointments.
- **Load more** is the existing `setState(() => _agendaDays += calAgendaDays); _load();`, capped at 56 days.
- **Live and now:**
  - the existing `_liveKeys` (`MeHomeService.liveNow`);
  - the store reloading on `session_live`, `meeting_live` and `calendar_updated`;
  - the existing one-minute `_clock`.

  Add no timer.
- **Filters:** a student's own schedule ignores the device filters. In `_page`: `final shown = _s2 ? all : _filters.apply(all);`.
- **New pure function** in `student_schedule_parts.dart`: `String stuSchCountdown(CalEvent e, DateTime nowUtc, {required bool live})`. Take the first case that applies, with `m = e.start.difference(nowUtc).inMinutes`:

  | Case | Returns |
  |---|---|
  | `live`, or `calRunning(e, nowUtc)` | `'p5s_now'.tr` |
  | `m < 1` | `'p5s_starts_now'.tr` |
  | `m < 60` | `'p5s_in'.tr.replaceAll('{t}', studentMinutes(m))` |
  | the same wall day | `'p5s_in'` with `countText((m/60).round(), ar1: 'ساعة', ar2: 'ساعتين', arFew: '{n} ساعات', arMany: '{n} ساعة', en1: '1 hour', en: '{n} hours')` |
  | tomorrow | `'sc2_tomorrow'.tr` |
  | later | `AppTime.date(noon of that day, pattern: 'EEEE')` |

  Wall days come from `calDay(AppTime.toZone(...))`. `studentMinutes` is in `lib/features/home/student/home_live.dart`, which `schedule_page.dart` already imports.

## 3. Edits in `lib/features/calendar/schedule_page.dart`

1. Add `bool get _listOnly => _student && !_dept;`.
2. In the post-frame callback of `initState`, if `_listOnly`: set `_view = CalView.agenda; _gridView = null;` and skip `_restoreView()`.
3. In `_go`, start with `if (_listOnly) v = CalView.agenda;` and change the save to `if (changed && !_listOnly) _saveView();`.
4. In `_page`: `final view = _listOnly ? CalView.agenda : (_view ?? (wide ? CalView.week : CalView.agenda));`.
5. In the wide `_s2` branch of `_page`, replace the Row and its sidebar with `Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: BoxConstraints(maxWidth: AppWidth.reading.max), child: main))`. Leave the teacher branch alone.
6. `_stuHero`: the new hero values from §1.1.
7. Rewrite `_studentAgenda` per §1. Keep the outer card `Container` and `AppRefresh`. Remove `StuWeekStrip` and the phone `CalFilterChips`.
8. Delete `_stuSidebar`.
9. For an org-scoped student (`_student && !_s2`):
   - in `_toolbar`, hide the tabs with `_ownHero || _listOnly ? const SizedBox.shrink() : …`;
   - in the phone branch of `_main`, hide them with `if (!_ownHero && !_listOnly)`;
   - in `_sidebar`, wrap `CalMonthPicker` and its `SizedBox` in `if (!_listOnly) ...[ ]`.
10. In `_agenda`:
    - `chips` is null also when `_s2`;
    - the past list uses `_NothingAhead(filtered: !_s2 && _filters.any, …)`.

**Delete from `student_schedule_parts.dart`** (no longer used): `StuSchTabs`, `StuWeekStrip`, `stuSchStripLabel`, `StuInviteCard`, `StuKind`, `StuKindsCard`, `stuSchAfterLine`, `stuSchSubjectOf`.

**Keep:** `ScScheduleHero` / `_studentHero`, `CalMonthPicker`, `CalViewSwitch`, `CalTimeGrid` and the grids, `CalView`, `calViewPrefKey`. Do not delete any translation keys.

**Decided by the lead.** On the org student dashboard (`org_member_dashboard.dart`), the quick action labelled "التقويم" now opens the list. Relabel it to the existing student schedule label ("جدولي" / "My schedule"). Use an existing key if one exists; otherwise add `p5s_my_schedule`. The subject page's month panel (`subject_panels.dart`) is outside "جدولي": leave it.

## 4. Create meeting

`_NewButton` stays in the hero row (key `cal.new_meeting`, `_add()` → `showMeetingForm`):
- always labelled, with `'p5s_new_meeting'.tr`;
- at the start of the row.

The More menu is unchanged.

## 5. Parts in `student_schedule_parts.dart` (update the header comment)

- **`StuSchHero`:** `StuSchHero({required String date, required String title, VoidCallback? onNew, Widget? menu, bool bare = false})` → `AppHero(overlap: false, wipe: false, kicker: date, title: title, bottom: Row[_NewButton, Spacer, menu])`.
- **`_NewButton`:** the text is `p5s_new_meeting`; drop its `label` flag.
- **`StuDayHead`:** `StuDayHead({required label, required date, String? count, bool today = false})`.
- **`StuFreeDay`:** `StuFreeDay({super.key, this.text})`, defaulting to `'sc2_free_day'.tr`.
- **`StuSchRow`:**
  - **New fields:** `String? action; IconData? actionIcon; VoidCallback? onAction;`.
  - **Time:** `AppType.figure(context).copyWith(fontWeight: FontWeight.w800)` inside `FittedBox(scaleDown)`. The time column is `Flexible(flex: 3)`; the text column stays `Expanded(flex: 6)`.
  - **Kind chip:** `_Chip` gains an optional `IconData? icon` (`AppIconSize.xs`, same `fg`), so the phone shows both the icon and the colour. The big `AppIconBox` stays wide-only.
  - **Trailing:**
    - the state chip, plus a new `StuSchState.cancelled` chip (`p5s_cancelled`, fg `c.textMedium`, bg `c.background`);
    - with no chip and no action: `Icon(Icons.chevron_right_rounded, color: c.textMedium, size: AppIconSize.md)` inside `ExcludeSemantics`.
  - **Action** (when `action != null`): `AppButton.tonal(label: action, icon: actionIcon, size: AppButtonSize.md, expand: !wide, onPressed: onAction)`.
    - On a phone it goes under the row content, `AppSpace.sm` above it.
    - On wide it is trailing, in place of the chip.
- **`stuSchRowOf`:**
  - check `cancelled` first;
  - the icon by source:

    | Source | Icon |
    |---|---|
    | `timetable`, `extra` | `Icons.school_outlined` |
    | `course_session`, `course_weekly` | `Icons.videocam_outlined` |
    | `exam` | `Icons.check_box_outlined` |
    | `meeting` | `Icons.groups_outlined` |

  - return `joinable` (`calJoinable(e, nowUtc, liveKeys: liveKeys)`) and `pending`.
- **Row action, set in the page:**
  - joinable and not live: `p5s_join_class` / `p5s_join_meeting` with `Icons.play_arrow_rounded` → `_join(e)`;
  - pending: `p5s_open_invite` → `_tap(e)`;
  - otherwise none.

  A live row keeps `_LiveChip`.
- **New `StuNextCard`** (plain values): `label`, `live`, `icon`, `tone`, `title`, `String? line`, `countdown`, `when`, `actionLabel`, `actionIcon`, `StuNextAction kind {join, primary, calm}`, `onAction`, `onTap`.
- **New `stuSchCountdown`** (see §2).

**Allowed tokens:**
- spacing and sizes: `AppSpace.*`, `AppRadius.block` / `pill`, `AppBorder.strong`, `AppTouch.min` / `primary`, `AppIconSize.*`;
- text: `AppType.*`;
- colours: `context.colors`, `c.kit.live`, `c.kit.accent(...)`, `c.kit.subject(...)`, `AppAreaScope.of(context)`.

**Not allowed:** hex values, `Colors.*` (the existing `Colors.transparent` uses can stay), and raw numbers.

**Docs:**
- `docs/guides/calendar.md`: add the sentence "a student never gets the Calendar tab: the list only, 14 days at a time".
- `docs/DECISIONS.md`: a new D-number: "owner order: students get no calendar grid; deviates from Stu2Schedule screen=cal". Cite it in the `schedule_page.dart` header comment.

**Strings:** a new sidecar, `docs/v11-home/strings/new_p5s.json`, in the same shape as `new_s2.json`.

| key | ar | en |
|---|---|---|
| p5s_hero_free | لا مواعيد لديك اليوم | Nothing on today |
| p5s_new_meeting | اجتماع جديد | New meeting |
| p5s_next | موعدك التالي | Next up |
| p5s_now | جارٍ الآن | On now |
| p5s_starts_now | يبدأ الآن | Starting now |
| p5s_in | بعد {t} | In {t} |
| p5s_join_class | ادخل الحصة | Join the class |
| p5s_join_meeting | ادخل الاجتماع | Join the meeting |
| p5s_open_exams | افتح الاختبارات | Open exams |
| p5s_open_invite | اعرض الدعوة | See the invitation |
| p5s_details | التفاصيل | Details |
| p5s_cancelled | أُلغي | Cancelled |
| p5s_past | المواعيد السابقة | Past appointments |

Reused keys: `today`, `sc2_tomorrow`, `sc2_tag_class`, `sc2_tag_meeting`, `sa_home_tag_exam`, `sc2_ended`, `sc2_live`, `sc2_waiting`, `sc2_closes`, `sc2_more_weeks`, `sc2_free_day`, `sc_sch_empty_*`, `sc_sch_error_*`.

## 6. Tests

**`test/ui/stu_v7_layout_test.dart`** (`expectNoLayoutErrors`). Rewrite the schedule test to cover:
- `StuSchHero`, with a long title and with `bare`;
- `StuNextCard` three times (live join, exam primary, calm);
- `StuDayHead` with a count;
- `StuSchRow` once for every state, plus one with an action;
- `StuFreeDay`.

Drop `StuWeekStrip` and `StuInviteCard`.

**`test/ui/schedule_layout_test.dart`:**
- Replace the student phone/wide test with "a student always gets the list".
  - Setup: 390x844 and 1400x900, with `SharedPreferences {calViewPrefKey: 'week|week'}` and with `initialView: CalView.month`.
  - Expect:
    - `StuSchRow` is found;
    - `CalTimeGrid`, `CalMonthPicker` and `ValueKey('cal.tab.calendar')` are not;
    - the pref is still `'week|week'`.
- Add these tests:
  - "show more is one wider feed call": tap `cal.agenda.more` (`ensureVisible`), then `api.feeds.length == 2`;
  - "the next card": with `liveKeys: {'session:5'}`, both `stu.sch.next` and `stu.sch.next.action` are found;
  - "create meeting stays": `cal.new_meeting` is found for `role: 'student'`.
- The role-less tests (tabs, grids, remembered view, sidebar) must pass unchanged.

**`test/ui/a11y_guidelines_test.dart`:** add one case, using the "kit gallery: buttons, chips, live" pattern: a `ListView` of `StuNextCard`, `StuDayHead` and `StuSchRow` (live, with an action, ended), inside `AppAreaScope(area: AppArea.sched)`. If `_LiveChip` fails the 48 target, wrap its InkWell child in `ConstrainedBox(minHeight/minWidth: AppTouch.min)`, centred. Do not add it to `_blocked`.

**Golden, `test/visual/redesign/sc/sc_more_golden_test.dart`:**
1. Load `new_p5s.json` in `setUpAll`, the same way as `new_sp.json`.
2. Delete the `sc_schedule_week` and `sc_schedule_month` rows and their PNGs.
3. Run `flutter test test/visual/redesign/sc --update-goldens --plain-name schedule`.
4. Check the Arabic 390 and 1360 PNGs by eye: the time sits at the start (right) and the action at the end.

**`test/visual/schedule_golden_test.dart`:** change `role: 'student'` to `'teacher'`, so the grids keep a visual review.

**Strings:** fold locally with `PYTHONIOENCODING=utf-8 py -3.12 tool/redesign/fold_strings.py docs/v11-home/strings/new_p5s.json` and run the string tests, but do NOT commit `assets/translation.json`.

**Run:**
- `flutter analyze --no-fatal-infos --fatal-warnings lib/features lib/design` (exit 0, no unused code);
- `flutter test test/ui/schedule_layout_test.dart test/ui/stu_v7_layout_test.dart test/ui/schedule_logic_test.dart test/ui/calendar_test.dart test/ui/a11y_guidelines_test.dart test/ui/kit_rules_test.dart test/ui/rtl_icons_test.dart test/ui/translation_keys_test.dart test/ui/dialect_words_test.dart`, plus the org member dashboard test if you relabel there.

## 7. Risks

- **Overflow at 320 width × 1.3 text scale:** keep the big time and the countdown in `FittedBox(scaleDown)`. On a phone the action goes under the row.
- **Filled buttons:** exactly one filled button above the fold (the next card's). The hero's new-meeting pill stays card-coloured, and row actions are tonal.
- **A pending invite more than 14 days away** shows only after "show more". The home and the notifications still carry it.
- **`../back/data/app_features_guide.json`** says the student schedule offers "أجندة أو يوم أو أسبوع أو شهر". The lead will update it in the back repo; this task does not.

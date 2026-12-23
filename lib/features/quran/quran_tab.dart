// lib/features/quran/quran_tab.dart — the student's Quran home, the ONE door to the section (kill switch
// `student_tab_quran`). Top to bottom: "Your journey with the Quran" (the progress and today's reminder in one card,
// quran_journey.dart), "Start from here" (the suggested next step and the doors Read · Memorise · Review · Learn ·
// Play · Teachers, quran_doors.dart, each opened through quran_routes.dart), the daily lessons, then a small strip of
// memorisation teachers whose "More" opens the full list with its filters (quran_teachers_page.dart).
//
//   QuranTab           GET /me/quran/hub (the student's own switch), /me/quran/progress, /quran/teachers and, while
//                      the reminders are on, /me/reminder/next (the request HubReminderSlot made; it moved here so the
//                      journey block knows whether a reminder is there). The switch off = the switch card, with the
//                      doors that work without it. The state stays in this widget: never on the device. A guest is
//                      asked to sign in by the doors that need an account. `quranHubEpoch` = the hub is read again.
//                      Where the person stopped reading comes from the device (QuranReading), never from a request
//   QuranBrowseView    the tab's body with plain values (test/ui/quran_layout_test.dart): Stu2Quran `screen=quran`
//   QuranFilterChips   the design's one row of filter chips (the full list's filters)
//   QuranFilterBar     (kept; no longer on the tab) THE course filter bar's pattern (CourseFilterBar): a "Filters" button + the active chips and a
//                      sheet on a phone, one row of fields on a desktop, the result count and "Clear"
//   QuranTeacherCard   one teacher in the full list
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show StuFramed;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/games/games_api.dart' show gamesOff;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/hubs/games_hub.dart' show gamesHubMixOff;
import 'package:flutter_education_app/features/hubs/quran_hub.dart' show QuranHubApi, QuranHubProgress, QuranHubState, quranMemorizeOff;
import 'package:flutter_education_app/features/hubs/reminder_card.dart' show HubReminderCard, hubReminderOff, hubReminderSeen;
import 'package:flutter_education_app/features/hubs/reminders_hub.dart' show HubReminder, ReminderAyah, RemindersHubApi;
import 'package:flutter_education_app/features/profile/private/quran_settings_page.dart' show openQuranSettings, quranHubChanged, quranHubEpoch;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart' show QuranPlace, QuranReading, quranAyatText;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/quran/quran_doors.dart';
import 'package:flutter_education_app/features/quran/quran_journey.dart';
import 'package:flutter_education_app/features/quran/quran_routes.dart';
import 'package:flutter_education_app/features/quran/quran_teacher_page.dart' show quranShowsPackages;
import 'package:flutter_education_app/features/quran/quran_teachers_page.dart';
import 'package:flutter_education_app/features/self_learning/self_learning_page.dart' show openSelfLearning;
import 'package:flutter_education_app/features/self_learning/sl_daily_cards.dart';
import 'package:flutter_education_app/features/self_learning/sl_models.dart' show SlState;
import 'package:flutter_education_app/features/hubs/open_learning.dart' show LearningPushed;
import 'package:flutter_education_app/features/home/student/stu_learn_switch.dart' show StuLearnHero, StuPhoneTools;
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show packagesText, teacherInitialName;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show TeacherRatingLine;

/// [gender] `f` = the list is filtered to women teachers: the Arabic counts them in the feminine.
String quranTeacherCountText(int n, {String? gender}) => gender == 'f'
    ? countText(n,
        ar1: 'معلمة واحدة',
        ar2: 'معلمتان',
        arFew: '$n معلمات',
        arMany: '$n معلمة',
        en1: '1 teacher',
        en: '$n teachers',
        ar0: 'لا توجد معلمات',
        en0: 'No teachers')
    : countText(n,
    ar1: 'معلم واحد',
    ar2: 'معلمان',
    arFew: '$n معلمين',
    arMany: '$n معلماً',
    en1: '1 teacher',
    en: '$n teachers',
    ar0: 'لا يوجد معلمون',
    en0: 'No teachers');

class QuranTab extends StatefulWidget {
  const QuranTab({super.key, this.api, this.hub, this.reminders});

  final QuranApi? api;
  final QuranHubApi? hub;
  final RemindersHubApi? reminders;

  @override
  State<QuranTab> createState() => _QuranTabState();
}

class _QuranTabState extends State<QuranTab> {
  late final QuranApi _api = widget.api ?? QuranApi();
  late final QuranHubApi _hubApi = widget.hub ?? QuranHubApi();
  late final RemindersHubApi _remApi = widget.reminders ?? RemindersHubApi();

  /// The student's own switch (null: not answered yet, a failure, or a guest).
  QuranHubState? _hub;
  bool _hubLoading = !GuestState.active;
  bool _turningOn = false;

  /// The unfiltered list: the home's strip and the full page's first answer.
  QuranTeacherList? _teachers;
  QuranHubProgress? _progress;
  bool _progressLoading = !GuestState.active;
  HubReminder? _reminder;

  /// Where the person stopped reading (this device; null: nowhere yet, a guest, "view as").
  QuranPlace? _place;
  String? _owner;

  @override
  void initState() {
    super.initState();
    _load();
    _loadHub();
    _loadProgress();
    _owner = QuranReading.ownerOf(context);
    QuranReading.restore(_owner).then((_) => _readPlace(), onError: (Object _) {});
    quranHubEpoch.addListener(_hubChanged);
  }

  @override
  void dispose() {
    quranHubEpoch.removeListener(_hubChanged);
    super.dispose();
  }

  void _readPlace() {
    if (mounted) setState(() => _place = QuranReading.placeOf(_owner));
  }

  /// The section or its reminder was changed on another page (the settings, the private choice).
  void _hubChanged() {
    if (!_turningOn) _loadHub();
  }

  Future<void> _load() async {
    try {
      final r = await _api.teachers(QuranFilters.empty);
      if (mounted) setState(() => _teachers = r);
    } catch (_) {
      // the strip is simply not drawn; the full page says what is wrong itself
    }
  }

  // the journey's figures; a guest or a failed call draws the first step
  Future<void> _loadProgress() async {
    if (GuestState.active) return;
    try {
      final p = await _hubApi.progress();
      if (mounted) setState(() => _progress = p);
    } catch (_) {
    } finally {
      if (mounted && _progressLoading) setState(() => _progressLoading = false);
    }
  }

  /// A failure leaves the doors open: each page behind them says what is wrong itself.
  Future<void> _loadHub() async {
    if (GuestState.active) return;
    try {
      final h = await _hubApi.hub();
      if (!mounted) return;
      setState(() => _hub = h);
      _loadReminder(h);
    } catch (_) {
    } finally {
      if (mounted && _hubLoading) setState(() => _hubLoading = false);
    }
  }

  /// Today's reminder, read again with the hub (what HubReminderSlot did).
  Future<void> _loadReminder(QuranHubState h) async {
    if (!h.enabled || !h.reminders || h.reminderPerWeek <= 0 || hubReminderOff()) {
      if (_reminder != null) setState(() => _reminder = null);
      return;
    }
    try {
      final s = await _remApi.next();
      if (mounted) setState(() => _reminder = s.reminder);
    } catch (_) {}
  }

  Future<void> _turnOn() async {
    if (offlineBlocked()) return;
    setState(() => _turningOn = true);
    try {
      final h = await _hubApi.saveHub(enabled: true);
      if (!mounted) return;
      setState(() => _hub = h);
      _loadReminder(h);
      quranHubChanged(); // the home's reminder
      showAppNotice('hub_q_on_ok'.tr);
    } catch (e) {
      if (mounted) showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    } finally {
      if (mounted) setState(() => _turningOn = false);
    }
  }

  Future<void> _refresh() => Future.wait([_load(), _loadHub(), _loadProgress()]);

  /// Opens a page, then reads again what it may have changed (the plans' page has the switch too).
  Future<void> _visit(Future<void> Function(BuildContext) open) async {
    await open(context);
    if (!mounted) return;
    _loadProgress();
    if (_hub?.enabled != true) _loadHub();
  }

  /// Opens the mushaf, then looks again where the person stopped.
  Future<void> _read(Future<void> Function(BuildContext) open) async {
    await open(context);
    _readPlace();
  }

  void _openTeachers() => openQuranTeachers(context, api: _api, initial: _teachers);

  /// The suggested first card: today's memorisation of an active plan, else continue reading where the person stopped.
  QuranNextStep? _next(bool memo) {
    final plan = !memo || !quranTodayReady
        ? null
        : _progress?.plans.where((p) => p.state == 'active' && p.next != null).firstOrNull;
    if (plan != null) {
      final goal = appDigits(quranAyatText(plan.dailyGoal));
      return QuranNextStep(
        id: 'today',
        icon: Icons.auto_stories_rounded,
        title: 'hub_q_today'.tr,
        sub: 'hub_q_tab_today_goal'.tr.replaceAll('{n}', goal),
        onTap: () => _visit((c) => openQuranToday(c, planId: plan.id)),
      );
    }
    final at = _place;
    if (at == null) return null;
    return QuranNextStep(
      id: 'read',
      icon: Icons.menu_book_rounded,
      title: 'hub_q_continue'.tr,
      sub: quranPlaceLine(at, QuranHubApi.cachedSurahs),
      onTap: () => _read((c) => openQuranReader(c, at)),
    );
  }

  Widget _doors() {
    if (_hubLoading) return const AppListSkeleton(items: 2, padding: EdgeInsets.zero);
    final h = _hub;
    final on = h?.enabled != false;
    final memo = on && !quranMemorizeOff() && h?.memorize != false;
    final doors = QuranDoors(
      onRead: () => _read(openQuranIndex),
      onMemorize: memo ? () => _visit(openQuranPlans) : null,
      onReview: memo && quranReviewReady ? () => _visit(openQuranReview) : null,
      onLearn: quranLearnReady && h?.learn != false ? () => openQuranLearn(context) : null,
      onGames: on && !gamesOff() && !gamesHubMixOff() ? () => openQuranGames(context) : null,
      onTeachers: LearningPushed.of(context) ? null : _openTeachers, // a teacher does not book a teacher
      due: _progress?.cardsDue ?? 0,
      next: _next(memo),
    );
    if (on) return doors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      QuranHubOffCard(onTurnOn: _turnOn, busy: _turningOn),
      const SizedBox(height: AppSpace.md),
      doors,
    ]);
  }

  void _openProgress() => _visit(openQuranProgress);

  @override
  Widget build(BuildContext context) {
    final h = _hub;
    // the reminder is drawn only while the switch that asked for it is still on
    final reminder = h != null && h.enabled && h.reminders && h.reminderPerWeek > 0 && !hubReminderOff() ? _reminder : null;
    return SdArea(
      area: AppArea.quran,
      child: BasePage(
        width: AppWidth.wide,
        appBar: ScreenAppBar(onRefresh: _refresh, 
          title: 'sd_quran_title'.tr,
          showBack: LearningPushed.of(context),
          actions: [
            if (!LearningPushed.of(context) && StuPhoneTools.on(context)) const StuPhoneTools(),
          ],
        ),
        child: SafeArea(
          child: SlStoreBuilder(
            builder: (context, daily) => QuranBrowseView(
              onRefresh: _refresh,
              doors: _doors(),
              onProgress: _openProgress,
              progress: _progress?.base,
              progressLoading: _progressLoading,
              due: _progress?.cardsDue ?? 0,
              reminder: reminder,
              onReminderSeen: (id) => hubReminderSeen(id, api: _remApi),
              onReminderRead: (a) => _read((c) => openQuranReader(c, QuranPlace.surah(a.surah, ayah: a.from))),
              onReminderSettings: () => openQuranSettings(context),
              teachers: LearningPushed.of(context) ? const [] : _teachers?.items ?? const [],
              onOpenTeacher: (it) => openQuranTeacher(context, it, _api),
              onMoreTeachers: _openTeachers,
              // today's Quran / tajweed / fiqh progress; the lesson and the reviews are on the daily page (D-1603)
              daily: daily,
              onDaily: () => openSelfLearning(context),
            ),
          ),
        ),
      ),
    );
  }
}

/// The browse body with plain values (Stu2Quran `screen=quran`): the hero with the play-and-learn switch ("القرآن",
/// on wide the kicker line), then, riding up over it, "Your journey with the Quran" (progress + today's reminder),
/// "Start from here" (the suggested step and the doors), the daily lessons card and the teachers' strip.
/// Calm area: the hero wipes in (M6), nothing loops, no sound, no images of living beings.
class QuranBrowseView extends StatelessWidget {
  const QuranBrowseView({
    super.key,
    this.progress,
    this.progressLoading = false,
    this.due = 0,
    this.onProgress,
    this.reminder,
    this.onReminderSeen,
    this.onReminderRead,
    this.onReminderSettings,
    this.doors,
    this.daily,
    this.onDaily,
    this.teachers = const [],
    this.onOpenTeacher,
    this.onMoreTeachers,
    this.onRefresh,
    this.learnTabs,
    this.onLearnTab,
  });

  /// The memorized totals (null: a guest, nothing yet or a failed call: the first step).
  final QuranProgress? progress;
  final bool progressLoading;

  /// Ayat due for review today.
  final int due;
  final VoidCallback? onProgress;

  /// Today's reminder (null: none, or switched off); drawn inside the journey block.
  final HubReminder? reminder;
  final ValueChanged<int>? onReminderSeen;
  final void Function(ReminderAyah ayah)? onReminderRead;
  final VoidCallback? onReminderSettings;

  /// "Start from here" (QuranDoors, the switch card above it while the section is off).
  final Widget? doors;

  /// The daily lessons (null: off, a guest, or not loaded: no card).
  final SlState? daily;

  /// Opens the daily lessons page.
  final VoidCallback? onDaily;

  /// The unfiltered teachers: the strip shows five and "More" (none: no strip).
  final List<QuranTeacher> teachers;
  final ValueChanged<QuranTeacher>? onOpenTeacher;
  final VoidCallback? onMoreTeachers;
  final Future<void> Function()? onRefresh;

  /// The hero switch's tabs and tap (tests; default: the dashboard's).
  final List<String>? learnTabs;
  final ValueChanged<String>? onLearnTab;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final hero = StuLearnHero(
      current: 'quran',
      available: learnTabs,
      onOpen: onLearnTab,
      hero: AppHero(
        surface: false,
        kicker: wide ? 's7q_quran_kicker'.tr : null,
        title: 'sd_quran_title'.tr,
        subtitle: 'sd_quran_sub'.tr,
      ),
    );
    final r = reminder;
    final d = daily;
    const gap = SizedBox(height: AppSpace.lg);
    final list = SdHeroList(hero: hero, width: AppWidth.wide, children: [
      QuranJourneyCard(
        progress: progress,
        loading: progressLoading,
        due: due,
        onProgress: onProgress,
        reminder: r == null
            ? null
            : HubReminderCard(
                key: ValueKey('quran.reminder.${r.id}'),
                reminder: r,
                bare: true,
                onSeen: onReminderSeen,
                onRead: onReminderRead,
                onSettings: onReminderSettings,
              ),
      ),
      if (doors != null) ...[gap, doors!],
      if (d != null && (d.on || slInviteCard(d, onDaily) != null)) ...[
        gap,
        SlDailyLessonsCard(state: d, subjects: const ['quran', 'tajweed', 'fiqh'], onOpen: onDaily),
      ],
      if (teachers.isNotEmpty && onOpenTeacher != null) ...[
        gap,
        QuranTeachersStrip(teachers: teachers, onOpen: onOpenTeacher!, onMore: onMoreTeachers),
      ],
    ]);
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }
}

/// The design's one row of filter chips: Teacher (m / f) | goals | session types, a tap toggles; it scrolls sideways
/// when the row is wider than the card.
class QuranFilterChips extends StatelessWidget {
  const QuranFilterChips({super.key, required this.value, required this.onChanged});

  final QuranFilters value;
  final ValueChanged<QuranFilters> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = value;
    Widget sep() => Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
          child: SizedBox(height: AppIconSize.lg, child: VerticalDivider(width: AppBorder.hairline, thickness: AppBorder.hairline, color: c.kit.line)),
        );
    Widget chip(String key, String label, bool on, VoidCallback tap) => Padding(
          padding: const EdgeInsetsDirectional.only(end: AppSpace.xs),
          child: AppChip(key: ValueKey('quran_filters.$key'), label: label, selected: on, onTap: tap),
        );
    return SingleChildScrollView(
      key: const ValueKey('quran_filters.chips'),
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final g in quranGenders) chip(g, quranGenderLabel(g), v.gender == g, () => onChanged(v.withGender(v.gender == g ? null : g))),
        sep(),
        for (final g in quranGoals) chip(g, quranGoalLabel(g), v.goal == g, () => onChanged(v.withGoal(v.goal == g ? null : g))),
        sep(),
        for (final s in quranSessionTypes)
          chip(s, quranSessionLabel(s), v.sessionType == s, () => onChanged(v.withSession(v.sessionType == s ? null : s))),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  The filter bar (CourseFilterBar's pattern)
// ═════════════════════════════════════════════════════════════════════════════

class QuranFilterBar extends StatelessWidget {
  const QuranFilterBar({super.key, required this.value, required this.onChanged, this.resultCount});

  final QuranFilters value;
  final ValueChanged<QuranFilters> onChanged;
  final int? resultCount;

  /// From this width the bar is one row of fields (CourseFilterBar.rowFrom).
  static const double rowFrom = 900;

  Future<void> _openSheet(BuildContext context) async {
    final r = await showAppSheet<QuranFilters>(context, (_) => _QuranFilterSheet(initial: value));
    if (r != null && r != value) onChanged(r);
  }

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, box) => box.maxWidth >= rowFrom ? _row(context) : _compact(context));

  Widget _summary(BuildContext context) {
    final c = context.colors;
    final n = resultCount;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (n != null)
        Flexible(
          child: Semantics(
            liveRegion: true,
            child: Text(quranTeacherCountText(n, gender: value.gender),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textDark)),
          ),
        ),
      if (!value.isEmpty) ...[
        const SizedBox(width: AppSpace.xs),
        TextButton.icon(
          key: const ValueKey('quran_filters.clear'),
          onPressed: () => onChanged(QuranFilters.empty),
          style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min)),
          icon: const Icon(Icons.close_rounded, size: AppIconSize.sm),
          label: Text(t('مسح', 'Clear')),
        ),
      ],
    ]);
  }

  Widget _compact(BuildContext context) {
    final v = value;
    final chips = <Widget>[
      if (v.gender != null)
        AppChoiceChip(label: quranGenderLabel(v.gender), selected: true, icon: Icons.close_rounded, onTap: () => onChanged(v.withGender(null))),
      if (v.goal != null)
        AppChoiceChip(label: quranGoalLabel(v.goal!), selected: true, icon: Icons.close_rounded, onTap: () => onChanged(v.withGoal(null))),
      if (v.sessionType != null)
        AppChoiceChip(
            label: quranSessionLabel(v.sessionType!), selected: true, icon: Icons.close_rounded, onTap: () => onChanged(v.withSession(null))),
    ];
    final n = v.activeCount;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        AppButton(
          key: const ValueKey('quran_filters.open'),
          label: n == 0 ? t('تصفية', 'Filters') : '${t('تصفية', 'Filters')} · $n',
          icon: Icons.tune_rounded,
          variant: n == 0 ? AppButtonVariant.secondary : AppButtonVariant.tonal,
          size: AppButtonSize.sm,
          onPressed: () => _openSheet(context),
        ),
        if (chips.isNotEmpty) ...[
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (var i = 0; i < chips.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpace.xs),
                  chips[i],
                ],
              ]),
            ),
          ),
        ] else
          const Spacer(),
      ]),
      if (resultCount != null || !v.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xxs),
          child: Align(alignment: AlignmentDirectional.centerStart, child: _summary(context)),
        ),
    ]);
  }

  Widget _row(BuildContext context) {
    final v = value;
    Widget field(String label, Widget child) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            AppFieldLabel(label),
            child,
          ]),
        );
    DropdownMenuItem<String> item(String v, String label) =>
        DropdownMenuItem(value: v, child: Text(label, overflow: TextOverflow.ellipsis));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        field(
          t('المعلم', 'Teacher'),
          AppDropdown<String>(
            key: const ValueKey('quran_filters.gender'),
            value: v.gender ?? '',
            items: [item('', t('الكل', 'Any')), for (final g in quranGenders) item(g, quranGenderLabel(g))],
            onChanged: (g) => onChanged(v.withGender(g == null || g.isEmpty ? null : g)),
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        field(
          t('الهدف', 'Goal'),
          AppDropdown<String>(
            key: const ValueKey('quran_filters.goal'),
            value: v.goal ?? '',
            items: [item('', t('الكل', 'Any')), for (final g in quranGoals) item(g, quranGoalLabel(g))],
            onChanged: (g) => onChanged(v.withGoal(g == null || g.isEmpty ? null : g)),
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        field(
          t('نوع الجلسة', 'Session'),
          AppDropdown<String>(
            key: const ValueKey('quran_filters.session'),
            value: v.sessionType ?? '',
            items: [item('', t('الكل', 'Any')), for (final s in quranSessionTypes) item(s, quranSessionLabel(s))],
            onChanged: (s) => onChanged(v.withSession(s == null || s.isEmpty ? null : s)),
          ),
        ),
      ]),
      if (resultCount != null || !v.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Align(alignment: AlignmentDirectional.centerStart, child: _summary(context)),
        ),
    ]);
  }
}

class _QuranFilterSheet extends StatefulWidget {
  const _QuranFilterSheet({required this.initial});

  final QuranFilters initial;

  @override
  State<_QuranFilterSheet> createState() => _QuranFilterSheetState();
}

class _QuranFilterSheetState extends State<_QuranFilterSheet> {
  late QuranFilters _f = widget.initial;

  Widget _group(String title, List<String> values, String? current, String Function(String) label, ValueChanged<String?> pick) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppFieldLabel(title),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppChoiceChip(label: t('الكل', 'Any'), selected: current == null, onTap: () => pick(null)),
          for (final v in values)
            AppChoiceChip(
              key: ValueKey('quran_filters.$v'),
              label: label(v),
              selected: current == v,
              onTap: () => pick(current == v ? null : v),
            ),
        ]),
        const SizedBox(height: AppSpace.md),
      ]);

  @override
  Widget build(BuildContext context) => AppSheetContent(
        title: t('تصفية المعلمين', 'Filter teachers'),
        icon: Icons.tune_rounded,
        children: [
          _group(t('المعلم', 'Teacher'), quranGenders, _f.gender, quranGenderLabel, (v) => setState(() => _f = _f.withGender(v))),
          _group(t('الهدف', 'Goal'), quranGoals, _f.goal, quranGoalLabel, (v) => setState(() => _f = _f.withGoal(v))),
          _group(t('نوع الجلسة', 'Session'), quranSessionTypes, _f.sessionType, quranSessionLabel,
              (v) => setState(() => _f = _f.withSession(v))),
          AppButtonRow(
            primary: AppButton.primary(
              key: const ValueKey('quran_filters.apply'),
              label: t('عرض المعلمين', 'Show teachers'),
              onPressed: () => Navigator.of(context).pop(_f),
            ),
            secondary: [
              AppButton.secondary(
                label: t('مسح', 'Clear'),
                onPressed: _f.isEmpty ? null : () => setState(() => _f = QuranFilters.empty),
              ),
            ],
          ),
        ],
      );
}

// ═════════════════════════════════════════════════════════════════════════════
//  The card
// ═════════════════════════════════════════════════════════════════════════════

/// One teacher (Stu2Quran's `.qr-tc`): the initial disc, the name, "Verified", the ijazah line; the goal and session
/// tags; the lowest program price at the start and "Profile" at the end (or why it is not open).
/// The teacher's initial on a filled circle whose colour follows the id (Stu2Quran: each card its own tone).
class QuranTeacherInitial extends StatelessWidget {
  const QuranTeacherInitial({super.key, required this.name, required this.id});

  final String name;
  final int id;

  static const _tones = [AppAccent.mint, AppAccent.sky, AppAccent.sun, AppAccent.grape, AppAccent.pink];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.accent(_tones[id.abs() % _tones.length]);
    return Container(
      width: AppDashSize.avatarSm,
      height: AppDashSize.avatarSm,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [tone.color, tone.ink])),
      child: Text(name.trim().isEmpty ? '?' : name.withoutTitle.characters.first,
          style: AppType.bodyStrong(context).copyWith(fontSize: AppDashSize.avatarSm * 0.42, color: c.onHero)),
    );
  }
}

class QuranTeacherCard extends StatelessWidget {
  const QuranTeacherCard({super.key, required this.teacher, this.onTap});

  final QuranTeacher teacher;
  final VoidCallback? onTap;

  static AppAccent _goalAccent(String g) => switch (g) {
        'tajweed' => AppAccent.grape,
        'revision' => AppAccent.sky,
        _ => AppAccent.mint,
      };

  /// "From 220 EGP": the cheapest open program.
  static String? priceText(QuranTeacher tr) {
    QuranCourse? low;
    for (final c in tr.courses) {
      if (low == null || c.fees < low.fees) low = c;
    }
    if (low == null) return null;
    final p = coursePriceLabel(AppCurrencyX.fromCode(low.currency), low.fees);
    return low.fees == 0 ? p : 's7q_from_price'.tr.replaceAll('{p}', p);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tr = teacher;
    final mint = c.kit.accent(AppAccent.mint);
    final blocked = tr.genderOk == false;
    final noPrograms = tr.courses.isEmpty && !quranShowsPackages(tr);
    final price = priceText(tr);
    final Widget end = blocked
        ? AppStatusBadge(label: t('غير متاح لك', 'Not open to you'), tone: AppTone.warning, icon: Icons.block_rounded, dense: true)
        : noPrograms
            ? AppStatusBadge(label: t('لا برامج متاحة الآن', 'No programs open now'), icon: Icons.event_busy_rounded, dense: true)
            : AppButton(
                label: 's7q_profile'.tr,
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.sm,
                onPressed: onTap,
              );
    return StuFramed(
      key: ValueKey('quran.teacher.${tr.userId}'),
      padding: AppSpace.card,
      color: blocked || noPrograms ? c.kit.well : null,
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          (tr.avatarUrl ?? '').isNotEmpty
              ? AppAvatar(name: teacherInitialName(tr.name), url: tr.avatarUrl, size: AppDashSize.avatarSm)
              : QuranTeacherInitial(name: teacherInitialName(tr.name), id: tr.userId),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(tr.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
              if (tr.verified)
                Tooltip(
                  message: t('موثّق من المنصة', 'Verified by the platform'),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.verified_user_outlined, size: AppIconSize.xs, color: appInkOn(context, mint.ink, c.cardBg)),
                    const SizedBox(width: AppSpace.xxs),
                    Flexible(
                      child: Text('s7q_verified'.tr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.meta(context).copyWith(color: appInkOn(context, mint.ink, c.cardBg), fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
              if ((tr.ijazah ?? '').isNotEmpty)
                Text(tr.ijazah!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final g in tr.goals) AppStatusBadge(label: quranGoalLabel(g), accent: _goalAccent(g), dense: true),
          for (final s in tr.sessionTypes) AppStatusBadge(label: quranSessionLabel(s), tone: AppTone.neutral, dense: true),
          // the teacher's Learning Hub v2 packages (D-1664): one teacher, so the card says what is open in both
          if (quranShowsPackages(tr))
            AppStatusBadge(
              key: ValueKey('quran.teacher.packages.${tr.userId}'),
              label: packagesText(tr.packagesCount),
              tone: AppTone.success,
              icon: Icons.inventory_2_outlined,
              dense: true,
            ),
          if (tr.courses.isNotEmpty)
            AppStatusBadge(
              label: countText(tr.courses.length,
                  ar1: 'برنامج واحد', ar2: 'برنامجان', arFew: '${tr.courses.length} برامج', arMany: '${tr.courses.length} برنامجاً',
                  en1: '1 program', en: '${tr.courses.length} programs'),
              icon: Icons.event_available_rounded,
              dense: true,
            ),
        ]),
        const SizedBox(height: AppSpace.sm),
        if (tr.rating != null && tr.reviewsCount > 0) ...[
          TeacherRatingLine(rating: tr.rating, count: tr.reviewsCount),
          const SizedBox(height: AppSpace.xs),
        ],
        Row(children: [
          Expanded(
            child: price == null
                ? const SizedBox.shrink()
                : Text(price, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: AppSpace.xs),
          Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, child: end)),
        ]),
      ]),
    );
  }
}

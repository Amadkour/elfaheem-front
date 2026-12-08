// lib/features/quran/quran_tab.dart — the student's Quran home, the ONE door to the section (kill switch
// `student_tab_quran`): Read · Memorise · Review · Learn · Play · Teachers (quran_doors.dart, each opened through
// quran_routes.dart), the daily lessons, then the memorization teachers with their filters.
//
//   QuranTab           GET /me/quran/hub (the student's own switch), /me/quran/progress and /quran/teachers. The switch
//                      off = the switch card, with the doors that work without it. The state stays in this widget:
//                      never on the device. A guest is asked to sign in by the doors that need an account. Under the
//                      doors: today's reminder (HubReminderSlot). `quranHubEpoch` = the hub is read again
//   QuranBrowseView    the tab's body with plain values (test/ui/quran_layout_test.dart): Stu2Quran `screen=quran`
//   QuranFilterChips   the design's one row of filter chips (the view's filters)
//   QuranFilterBar     (kept; no longer on the tab) THE course filter bar's pattern (CourseFilterBar): a "Filters" button + the active chips and a
//                      sheet on a phone, one row of fields on a desktop, the result count and "Clear"
//   QuranTeacherCard   one teacher in the list
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show StuFramed;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/notify_me.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/games/games_api.dart' show gamesOff;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/hubs/games_hub.dart' show gamesHubMixOff;
import 'package:flutter_education_app/features/hubs/quran_hub.dart' show QuranHubApi, QuranHubProgress, QuranHubState, quranMemorizeOff;
import 'package:flutter_education_app/features/hubs/reminder_card.dart' show HubReminderSlot;
import 'package:flutter_education_app/features/profile/private/quran_settings_page.dart' show openQuranSettings, quranHubChanged, quranHubEpoch;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart' show QuranPlace;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/quran/quran_doors.dart';
import 'package:flutter_education_app/features/quran/quran_routes.dart';
import 'package:flutter_education_app/features/quran/quran_teacher_page.dart';
import 'package:flutter_education_app/features/self_learning/self_learning_page.dart' show openSelfLearning;
import 'package:flutter_education_app/features/self_learning/sl_daily_cards.dart';
import 'package:flutter_education_app/features/self_learning/sl_models.dart' show SlState;
import 'package:flutter_education_app/features/home/student/stu_learn_switch.dart' show StuLearnHero, StuPhoneTools;
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppInkRing;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show openTeachers;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teacherDiscoveryOff;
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
  const QuranTab({super.key, this.api, this.hub});

  final QuranApi? api;
  final QuranHubApi? hub;

  @override
  State<QuranTab> createState() => _QuranTabState();
}

class _QuranTabState extends State<QuranTab> {
  late final QuranApi _api = widget.api ?? QuranApi();
  late final QuranHubApi _hubApi = widget.hub ?? QuranHubApi();

  /// The student's own switch (null: not answered yet, a failure, or a guest).
  QuranHubState? _hub;
  bool _hubLoading = !GuestState.active;
  bool _turningOn = false;
  final _teachers = GlobalKey();

  QuranFilters _filters = QuranFilters.empty;
  List<QuranTeacher> _items = const [];
  int _total = 0;
  String _matching = 'off';
  bool _loading = true;
  String? _error;
  int _seq = 0;
  QuranHubProgress? _progress;

  @override
  void initState() {
    super.initState();
    _load();
    _loadHub();
    _loadProgress();
    quranHubEpoch.addListener(_hubChanged);
  }

  @override
  void dispose() {
    quranHubEpoch.removeListener(_hubChanged);
    super.dispose();
  }

  /// The section or its reminder was changed on another page (the settings, the private choice).
  void _hubChanged() {
    if (!_turningOn) _loadHub();
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _api.teachers(_filters);
      if (!mounted || seq != _seq) return;
      setState(() {
        _items = r.items;
        _total = r.total;
        _matching = r.genderMatching;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _loading = false;
        _error = quranErrorText(e);
      });
    }
  }

  // the hero figures (Stu2Quran qstats); a guest or a failed call just draws no figures
  Future<void> _loadProgress() async {
    if (GuestState.active) return;
    try {
      final p = await _hubApi.progress();
      if (mounted) setState(() => _progress = p);
    } catch (_) {}
  }

  /// A failure leaves the doors open: each page behind them says what is wrong itself.
  Future<void> _loadHub() async {
    if (GuestState.active) return;
    try {
      final h = await _hubApi.hub();
      if (mounted) setState(() => _hub = h);
    } catch (_) {
    } finally {
      if (mounted && _hubLoading) setState(() => _hubLoading = false);
    }
  }

  Future<void> _turnOn() async {
    if (offlineBlocked()) return;
    setState(() => _turningOn = true);
    try {
      final h = await _hubApi.saveHub(enabled: true);
      if (!mounted) return;
      setState(() => _hub = h);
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

  void _toTeachers() {
    final at = _teachers.currentContext;
    if (at != null) Scrollable.ensureVisible(at, duration: AppMotion.of(context).slow, curve: AppMotion.curve);
  }

  Widget _doors() {
    if (_hubLoading) return const AppListSkeleton(items: 2, padding: EdgeInsets.zero);
    final h = _hub;
    final on = h?.enabled != false;
    final memo = on && !quranMemorizeOff() && h?.memorize != false;
    final doors = QuranDoors(
      onRead: () => openQuranIndex(context),
      onMemorize: memo ? () => _visit(openQuranPlans) : null,
      onReview: memo && quranReviewReady ? () => _visit(openQuranReview) : null,
      onLearn: quranLearnReady && h?.learn != false ? () => openQuranLearn(context) : null,
      onGames: on && !gamesOff() && !gamesHubMixOff() ? () => openQuranGames(context) : null,
      onTeachers: teacherDiscoveryOff() ? _toTeachers : () => openTeachers(context, subject: 'quran'),
      due: _progress?.cardsDue ?? 0,
    );
    if (h != null && h.enabled && h.reminders && h.reminderPerWeek > 0) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        doors,
        HubReminderSlot(
          key: ObjectKey(h), // read again with the hub
          padding: const EdgeInsets.only(top: AppSpace.md),
          onRead: (a) => openQuranReader(context, QuranPlace.surah(a.surah, ayah: a.from)),
          onSettings: () => openQuranSettings(context),
        ),
      ]);
    }
    if (on) return doors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      QuranHubOffCard(onTurnOn: _turnOn, busy: _turningOn),
      const SizedBox(height: AppSpace.md),
      doors,
    ]);
  }

  void _onFilters(QuranFilters f) {
    if (f == _filters) return;
    setState(() => _filters = f);
    _load();
  }

  void _open(QuranTeacher it) => Navigator.of(context).push(MaterialPageRoute<void>(
        settings: RouteSettings(name: '/quran/teachers/${it.userId}'),
        builder: (_) => QuranTeacherPage(teacherId: it.userId, initial: it, api: _api),
      ));

  void _openProgress() => _visit(openQuranProgress);

  @override
  Widget build(BuildContext context) {
    return SdArea(
      area: AppArea.quran,
      child: BasePage(
        width: AppWidth.wide,
        appBar: ScreenAppBar(
          title: 'sd_quran_title'.tr,
          showBack: false,
          actions: [
            // on a wide window the shell's bar holds the title and the hero the progress: no second band
            if (MediaQuery.sizeOf(context).width < Breakpoints.mobile) AppIconButton(
              key: const ValueKey('quran.progress'),
              tooltip: t('تقدّمي في الحفظ', 'My memorization'),
              icon: Icons.auto_graph_rounded,
              onPressed: _openProgress,
            ),
            if (StuPhoneTools.on(context)) const StuPhoneTools(),
          ],
        ),
        child: SafeArea(
          child: SlStoreBuilder(
            builder: (context, daily) => QuranBrowseView(
            filters: _filters,
            onFilters: _onFilters,
            items: _items,
            total: _loading ? null : _total,
            genderMatching: _matching,
            loading: _loading,
            error: _error,
            onOpen: _open,
            onRetry: _load,
            onRefresh: _refresh,
            top: _doors(),
            teachersKey: _teachers,
            onProgress: _openProgress,
            notify: NotifyMeButton(kind: NotifyMeKind.quranTeachers, label: 'w3_notify_quran'.tr, onOpen: _load),
            // today's Quran / tajweed / fiqh progress; the lesson and the reviews are on the daily page (D-1603)
            progress: _progress?.base,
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
/// on wide the kicker line and the "My memorization" pill), on a phone the memorization card riding up over it, the
/// daily lessons card, then "معلمو القرآن" with the count, one row of filter chips and the teacher cards.
/// Calm area: the hero wipes in (M6), nothing loops, no sound, no images of living beings.
class QuranBrowseView extends StatelessWidget {
  const QuranBrowseView({
    super.key,
    required this.filters,
    required this.onFilters,
    required this.items,
    this.total,
    this.genderMatching = 'off',
    this.loading = false,
    this.error,
    this.onOpen,
    this.onRetry,
    this.onRefresh,
    this.onProgress,
    this.progress,
    this.top,
    this.teachersKey,
    this.daily,
    this.notify,
    this.onDaily,
    this.learnTabs,
    this.onLearnTab,
  });

  /// The memorized totals for the hero figures and the phone card (null: a guest or not loaded).
  final QuranProgress? progress;

  /// The doors: drawn under the memorization card, before the daily lessons.
  final Widget? top;

  /// The teachers' card (the Teachers door scrolls to it).
  final Key? teachersKey;

  /// "Tell me when a teacher is available", under the empty list (core/notify_me.dart).
  final Widget? notify;

  /// The daily lessons (null: off, a guest, or not loaded: no card).
  final SlState? daily;

  /// Opens the daily lessons page.
  final VoidCallback? onDaily;

  /// The hero switch's tabs and tap (tests; default: the dashboard's).
  final List<String>? learnTabs;
  final ValueChanged<String>? onLearnTab;

  final QuranFilters filters;
  final ValueChanged<QuranFilters> onFilters;
  final List<QuranTeacher> items;
  final int? total;
  final String genderMatching;
  final bool loading;
  final String? error;
  final ValueChanged<QuranTeacher>? onOpen;
  final VoidCallback? onRetry, onProgress;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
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
        stats: quranHeroStats(progress),
        headAction: wide && onProgress != null
            ? QuranHeroPill(
                key: const ValueKey('quran.progress.card'),
                icon: Icons.bar_chart_rounded,
                label: 's7q_memo'.tr,
                onTap: onProgress!,
              )
            : null,
      ),
    );
    final Widget body;
    if (loading && items.isEmpty) {
      body = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (error != null) {
      body = AppErrorState(message: error, onRetry: onRetry);
    } else if (items.isEmpty) {
      final empty = AppEmpty(
        key: const ValueKey('quran.empty'),
        icon: Icons.menu_book_outlined,
        title: filters.isEmpty ? 'sd_quran_empty_title'.tr : t('لا يوجد معلمون لهذه الاختيارات', 'No teachers for these choices'),
        message: filters.isEmpty ? 'sd_quran_empty_msg'.tr : t('غيّر الاختيارات أو امسح التصفية.', 'Change the choices or clear the filters.'),
        actionLabel: filters.isEmpty ? null : t('امسح التصفية', 'Clear the filters'),
        onAction: filters.isEmpty ? null : () => onFilters(QuranFilters.empty),
      );
      if (filters.isEmpty && notify != null) {
        body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [empty, Center(child: notify)]);
      } else {
        body = empty;
      }
    } else {
      body = LayoutBuilder(builder: (context, box) {
        // the design's three columns on a wide page, one on a phone
        final cols = box.maxWidth >= Breakpoints.contentMax ? 3 : (box.maxWidth >= Breakpoints.mobile ? 2 : 1);
        final rows = <Widget>[];
        for (var i = 0; i < items.length; i += cols) {
          if (i > 0) rows.add(const SizedBox(height: AppSpace.sm));
          rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var j = i; j < i + cols; j++) ...[
                if (j > i) const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: j < items.length ? QuranTeacherCard(teacher: items[j], onTap: () => onOpen?.call(items[j])) : const SizedBox.shrink(),
                ),
              ],
            ]));
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: rows);
      });
    }
    final n = total;
    final teachers = AppCard(
      key: teachersKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text('sd_quran_teachers'.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
            ),
          ),
          if (n != null && n > 0) ...[
            const SizedBox(width: AppSpace.xs),
            Semantics(
              liveRegion: true,
              child: Text(quranTeacherCountText(n, gender: filters.gender),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ),
          ],
        ]),
        const SizedBox(height: AppSpace.sm),
        QuranFilterChips(value: filters, onChanged: onFilters),
        if (genderMatching == 'same') ...[
          const SizedBox(height: AppSpace.sm),
          AppBanner(
            icon: Icons.info_outline_rounded,
            text: t('الحجز متاح مع معلم من نفس جنس الطالب فقط.', 'Booking is open only with a teacher of the student\'s gender.'),
          ),
        ],
        const SizedBox(height: AppSpace.md),
        body,
      ]),
    );
    final d = daily;
    final dailyCard = d == null ? null : SlDailyLessonsCard(state: d, subjects: const ['quran', 'tajweed', 'fiqh'], onOpen: onDaily);
    final list = SdHeroList(hero: hero, width: AppWidth.wide, children: [
      if (!wide) ...[QuranMemoCard(key: const ValueKey('quran.progress.card'), onTap: onProgress, progress: progress), const SizedBox(height: AppSpace.md)],
      if (top != null) ...[top!, const SizedBox(height: AppSpace.md)],
      if (dailyCard != null && (d!.on || slInviteCard(d, onDaily) != null)) ...[dailyCard, const SizedBox(height: AppSpace.md)],
      teachers,
    ]);
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }
}

/// The glass pill on the hero (wide): "My memorization".
class QuranHeroPill extends StatelessWidget {
  const QuranHeroPill({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = BorderRadius.circular(AppRadius.pill);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: c.heroGlass,
        shape: RoundedRectangleBorder(borderRadius: shape, side: BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline)),
        child: InkWell(
          borderRadius: shape,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: AppIconSize.sm, color: c.onHero),
                const SizedBox(width: AppSpace.xs),
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The phone's memorization card under the hero: the ring with the mushaf glyph, "My memorization", the chevron.
/// (The design's figures need the progress call, which the tab does not make: the card names the page instead.)
/// The four figures on the wide hero (Stu2Quran qstats): share of the mushaf, ayahs, whole juz, whole surahs.
List<AppHeroStat> quranHeroStats(QuranProgress? p) => p == null
    ? const []
    : [
        AppHeroStat(value: appPercent(p.percent, decimals: 1), label: t('من المصحف', 'Of the mushaf')),
        AppHeroStat(value: appNumber(p.memorizedTotal), label: t('آية حفظتها', 'Ayahs memorized')),
        AppHeroStat(value: appNumber(p.juzDone), label: t('جزء كامل', 'Whole juz')),
        AppHeroStat(value: appNumber(p.surahsDone), label: t('سورة كاملة', 'Whole surahs')),
      ];

/// "Two whole juz and 53 surahs" under the phone memorization card.
String quranMemoSub(QuranProgress p) => countText(p.juzDone,
        ar1: 'جزء كامل', ar2: 'جزءان كاملان', arFew: '${appNumber(p.juzDone)} أجزاء كاملة', arMany: '${appNumber(p.juzDone)} جزءاً كاملاً',
        en1: '1 whole juz', en: '${appNumber(p.juzDone)} whole juz') +
    t('، و', ', and ') +
    countText(p.surahsDone,
        ar1: 'سورة', ar2: 'سورتان', arFew: '${appNumber(p.surahsDone)} سور', arMany: '${appNumber(p.surahsDone)} سورة',
        en1: '1 surah', en: '${appNumber(p.surahsDone)} surahs');

class QuranMemoCard extends StatelessWidget {
  const QuranMemoCard({super.key, this.onTap, this.progress});

  final VoidCallback? onTap;
  final QuranProgress? progress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mint = c.kit.accent(AppAccent.mint);
    return AppCard(
      onTap: onTap,
      child: Semantics(
        button: onTap != null,
        label: 's7q_memo'.tr,
        excludeSemantics: true,
        child: Row(children: [
          AppInkRing(
            value: (progress?.percent ?? 0) / 100,
            color: mint.color,
            track: mint.tint,
            size: AppDashSize.avatarSm,
            stroke: AppBorder.line * 2,
            center: Icon(Icons.menu_book_outlined, size: AppIconSize.md, color: appInkOn(context, mint.ink, c.cardBg)),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(progress == null ? 's7q_memo'.tr : t('حفظك: ', 'Memorized: ') + appPercent(progress!.percent, decimals: 1) + t(' من المصحف', ' of the mushaf'),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
              Text(progress == null ? 'sd_quran_progress_sub'.tr : quranMemoSub(progress!),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ),
          if (onTap != null) Icon(Icons.chevron_right_rounded, color: c.textLight),
        ]),
      ),
    );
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
class _TeacherInitial extends StatelessWidget {
  const _TeacherInitial({required this.name, required this.id});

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
              : _TeacherInitial(name: teacherInitialName(tr.name), id: tr.userId),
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

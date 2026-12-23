// lib/features/self_learning/self_learning_page.dart — the student's daily learning (Learning Hub v2 §5, D-1601,
// D-1603; kill switch `student_tab_self_learning`):
//
//   SelfLearningSection(subjects:)  the section at the top of the Quran tab (quran / tajweed / fiqh) and the Nahw tab
//                                   (nahw): the progress ring, today's first lesson and the review questions, and
//                                   "See all". Nothing at all while the admin has it off, for a guest, or on an error
//                                   (the tab's own content comes first); an invitation row while the student has it off
//   SelfLearningPage                "My daily learning" (route /learn/daily, a push tap): the control, progress per
//                                   subject, every lesson of today and the review round
//   SlDailyView                     the page's body over plain values (test/ui/self_learning_test.dart)
//   SlReviewRunner                  one review round over a list (SlReviewSession): answer → feedback → next
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show AppWidthBox, Breakpoints;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'sl_api.dart';
import 'sl_daily_cards.dart' show SlStreakPill, SlSubjectGrid, slStreakText;
import 'sl_models.dart';
import 'sl_review_session.dart';
import 'sl_store.dart';
import 'sl_widgets.dart';
import 'package:flutter_education_app/config/app_config.dart';

String slReviewsText(int n) => countText(n,
    ar1: 'سؤال مراجعة واحد',
    ar2: 'سؤالا مراجعة',
    arFew: '$n أسئلة مراجعة',
    arMany: '$n سؤال مراجعة',
    en1: '1 review question',
    en: '$n review questions');

/// Opens the daily learning page (the section's "See all", AppNavigator's push target).
Future<void> openSelfLearning(BuildContext context, {SlStore? store}) => Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/learn/daily'),
      builder: (_) => SelfLearningPage(store: store),
    ));

// ═════════════════════════════════════════════════════════════════════════════
//  The review round
// ═════════════════════════════════════════════════════════════════════════════

/// One review round over [items]: the card of the current question, then [done] once every one is answered.
class SlReviewRunner extends StatefulWidget {
  const SlReviewRunner({super.key, required this.items, required this.submit, this.onReviewed, this.done});

  final List<SlItem> items;
  final SlSubmit submit;

  /// After Next: the item and whether it was right (the store drops it from today's list).
  final void Function(SlItem item, bool right)? onReviewed;

  /// Drawn when the round is over (nothing by default).
  final Widget? done;

  @override
  State<SlReviewRunner> createState() => _SlReviewRunnerState();
}

class _SlReviewRunnerState extends State<SlReviewRunner> {
  late SlReviewSession _s = SlReviewSession(items: widget.items, submit: widget.submit);

  @override
  void initState() {
    super.initState();
    _s.addListener(_changed);
  }

  @override
  void didUpdateWidget(SlReviewRunner old) {
    super.didUpdateWidget(old);
    // a fresh list (a reload) restarts a round that has not been touched yet
    final ids = [for (final i in widget.items) i.id].join(','), was = [for (final i in old.items) i.id].join(',');
    if (ids != was && _s.index == 0 && _s.right == null) {
      _s.removeListener(_changed);
      _s.dispose();
      _s = SlReviewSession(items: widget.items, submit: widget.submit)..addListener(_changed);
    }
  }

  @override
  void dispose() {
    _s.removeListener(_changed);
    _s.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _next() {
    final item = _s.current;
    final right = _s.right ?? false;
    _s.next();
    if (item != null) widget.onReviewed?.call(item, right);
  }

  @override
  Widget build(BuildContext context) {
    final item = _s.current;
    if (item == null) return widget.done ?? const SizedBox.shrink();
    final last = _s.index + 1 >= _s.total;
    return SlReviewCard(
      key: ValueKey('sl.runner.${item.id}'),
      item: item,
      picked: _s.picked,
      right: _s.right,
      explanation: _s.explanation,
      queued: _s.queued,
      error: _s.error,
      index: _s.index,
      total: _s.total,
      onPick: _s.answer,
      onNext: _next,
      nextLabel: last ? t('تم', 'Done') : t('التالي', 'Next'),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  The tab section
// ═════════════════════════════════════════════════════════════════════════════

class SelfLearningSection extends StatefulWidget {
  const SelfLearningSection({super.key, required this.subjects, this.store});

  /// The subjects this tab shows.
  final Set<String> subjects;
  final SlStore? store;

  @override
  State<SelfLearningSection> createState() => _SelfLearningSectionState();
}

class _SelfLearningSectionState extends State<SelfLearningSection> {
  late final SlStore _store = widget.store ?? SlStore.instance;

  @override
  void initState() {
    super.initState();
    _store.addListener(_changed);
    if (!slOff() && !GuestState.active) _store.load();
  }

  @override
  void dispose() {
    _store.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _gotIt(SlItem item) async {
    final err = await _store.gotIt(item);
    if (err != null) showAppNotice(err, error: true);
  }

  @override
  Widget build(BuildContext context) {
    if (slOff() || GuestState.active) return const SizedBox.shrink();
    final all = _store.state;
    if (all == null) {
      return _store.loading
          ? const Padding(padding: EdgeInsets.only(bottom: AppSpace.md), child: AppListSkeleton(items: 1, padding: EdgeInsets.zero))
          : const SizedBox.shrink();
    }
    if (!all.available) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: SlTodaySection(
        state: all.forSubjects(widget.subjects),
        busyLessons: {for (final l in all.lessons) if (_store.seenBusy(l.id)) l.id},
        onGotIt: _gotIt,
        submit: (id, choice, clientId) => _store.api.review(id, choice: choice, clientId: clientId),
        onReviewed: (item, right) => _store.reviewed(item, right: right),
        onSeeAll: () => openSelfLearning(context, store: widget.store),
      ),
    );
  }
}

/// The section over plain values: a header with the ring, today's first lesson, the review round, "See all".
class SlTodaySection extends StatelessWidget {
  const SlTodaySection({
    super.key,
    required this.state,
    required this.submit,
    this.busyLessons = const {},
    this.onGotIt,
    this.onReviewed,
    this.onSeeAll,
  });

  final SlState state;
  final Set<int> busyLessons;
  final ValueChanged<SlItem>? onGotIt;
  final SlSubmit submit;
  final void Function(SlItem item, bool right)? onReviewed;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!state.enabled) {
      if (!state.canToggle) return const SizedBox.shrink();
      return AppActionCard(
        key: const ValueKey('sl.invite'),
        icon: Icons.auto_stories_rounded,
        title: t('الدروس اليومية', 'Daily lessons'),
        subtitle: t('درس قصير أو سؤال مراجعة بضع مرات في اليوم. شغّلها من هنا.',
            'A short lesson or a review question a few times a day. Switch them on here.'),
        onTap: onSeeAll,
      );
    }
    final lesson = state.lessons.isEmpty ? null : state.lessons.first;
    final reviews = [for (final r in state.reviews) if (r.question?.valid == true) r];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        padding: AppSpace.card,
        onTap: onSeeAll,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(t('تعلّمي اليومي', 'My daily learning'), style: AppType.section(context))),
            if (onSeeAll != null) Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
          ]),
          AppSpace.gapSm,
          SlProgressRing(progress: state.progress, compact: true),
          if (lesson == null && reviews.isEmpty) ...[
            AppSpace.gapSm,
            Text(t('لا جديد الآن. يصلك الدرس التالي لاحقاً اليوم.', 'Nothing new right now. The next one comes later today.'),
                style: AppType.meta(context)),
          ],
        ]),
      ),
      if (lesson != null) ...[
        AppSpace.gapSm,
        SlLessonCard(item: lesson, short: true, busy: busyLessons.contains(lesson.id), onGotIt: onGotIt == null ? null : () => onGotIt!(lesson)),
      ],
      if (reviews.isNotEmpty) ...[
        AppSpace.gapSm,
        SlReviewRunner(items: reviews, submit: submit, onReviewed: onReviewed),
      ],
    ]);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  The page
// ═════════════════════════════════════════════════════════════════════════════

class SelfLearningPage extends StatefulWidget {
  const SelfLearningPage({super.key, this.store});

  final SlStore? store;

  @override
  State<SelfLearningPage> createState() => _SelfLearningPageState();
}

class _SelfLearningPageState extends State<SelfLearningPage> {
  late final SlStore _store = widget.store ?? SlStore.instance;

  @override
  void initState() {
    super.initState();
    _store.addListener(_changed);
    _store.load(force: true);
  }

  @override
  void dispose() {
    _store.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _prefs({bool? enabled, List<String>? subjects}) async {
    final s = _store.state;
    if (s == null) return;
    final err = await _store.setPrefs(
        enabled: enabled ?? s.enabled, subjects: subjects ?? (s.subjects.isEmpty ? [...kSlSubjects] : s.subjects));
    if (err != null) showAppNotice(err, error: true);
  }

  Future<void> _gotIt(SlItem item) async {
    final err = await _store.gotIt(item);
    if (err != null) showAppNotice(err, error: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = _store.state;
    return SdArea(area: AppArea.quran, child: BasePage(
      width: AppWidth.reading,
      appBar: AppHeader(title: t('دروسك اليومية', 'Your daily lessons'), onRefresh: () => _store.load(force: true)),
      // the view draws its own hero (Stu2Quran screen=daily)
      child: SafeArea(
        child: AppRefresh(
          onRefresh: () => _store.load(force: true),
          child: SlDailyView(
            state: s,
            error: s == null ? _store.error : null,
            onRetry: () => _store.load(force: true),
            saving: _store.saving,
            busyLessons: {for (final l in s?.lessons ?? const <SlItem>[]) if (_store.seenBusy(l.id)) l.id},
            onEnabled: (v) => _prefs(enabled: v),
            onSubjects: (v) => _prefs(subjects: v),
            onGotIt: _gotIt,
            submit: (id, choice, clientId) => _store.api.review(id, choice: choice, clientId: clientId),
            onReviewed: (item, right) => _store.reviewed(item, right: right),
            onBack: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
    ));
  }
}

/// The page body over plain values (Stu2Quran screen=daily): the hero (the streak pill, "Your daily lessons", the
/// share learned as a ring, the subjects as tabs), then today's lessons in one card riding up, the review round as
/// its own dark card (Start → the questions in a card → "You finished today's review"), and the student's switch and
/// progress per subject under them.
class SlDailyView extends StatefulWidget {
  const SlDailyView({
    super.key,
    required this.state,
    required this.submit,
    this.error,
    this.onRetry,
    this.saving = false,
    this.busyLessons = const {},
    this.onEnabled,
    this.onSubjects,
    this.onGotIt,
    this.onReviewed,
    this.onBack,
  });

  /// null = loading.
  final SlState? state;
  final String? error;
  final VoidCallback? onRetry;
  final bool saving;
  final Set<int> busyLessons;
  final ValueChanged<bool>? onEnabled;
  final ValueChanged<List<String>>? onSubjects;
  final ValueChanged<SlItem>? onGotIt;
  final SlSubmit submit;
  final void Function(SlItem item, bool right)? onReviewed;

  /// "Back to the Quran" on the off state (null: the button is not drawn).
  final VoidCallback? onBack;

  @override
  State<SlDailyView> createState() => _SlDailyViewState();
}

class _SlDailyViewState extends State<SlDailyView> {
  /// The subject tab: null = every subject.
  String? _subject;

  /// The lesson open on the page (Stu2Quran mode=lesson).
  int? _lesson;

  /// The review round is open (Start pressed).
  bool _reviewing = false;

  /// This round's answers (for the done card).
  int _right = 0, _answered = 0;

  /// The questions of the open round, kept while the store drops the answered ones.
  List<SlItem> _round = const [];

  static double _share(SlProgress p) {
    final total = p.perSubject.values.fold(0, (a, s) => a + s.total);
    final all = total > 0 ? total : p.learned + p.due;
    return all <= 0 ? 0 : (p.learned / all).clamp(0.0, 1.0);
  }

  /// The open subject tab: the picked one, else the first subject that has something today (null: one subject or none, no tabs).
  String? _effective(SlState s, List<String> subjects) {
    if (subjects.length < 2) return null;
    if (_subject != null && subjects.contains(_subject)) return _subject;
    for (final x in subjects) {
      if (s.forSubjects({x}).lessons.isNotEmpty) return x;
    }
    for (final x in subjects) {
      if (s.forSubjects({x}).reviews.isNotEmpty) return x;
    }
    return subjects.first;
  }

  Widget _hero(BuildContext context, SlState s, List<String> subjects) {
    final c = context.colors;
    final v = _share(s.progress);
    final pct = appPercent((v * 100).round());
    return AppHero(
      title: t('دروسك اليومية', 'Your daily lessons'),
      subtitle: s.progress.doneToday > 0 ? 'w3_sl_today'.tr.replaceAll('{n}', appNumber(s.progress.doneToday)) : null,
      kicker: s.progress.streakDays > 0 ? slStreakText(s.progress.streakDays) : null,
      kickerPill: true,
      wipe: false,
      leading: Semantics(
        label: t('تعلّمتَ $pct', 'Learned $pct'),
        child: ExcludeSemantics(
          child: SizedBox.square(
            dimension: AppDashSize.avatarSm,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.square(
                dimension: AppDashSize.avatarSm,
                child: CircularProgressIndicator(
                  value: v,
                  strokeWidth: AppSpace.xxs + AppSpace.xxs,
                  strokeCap: StrokeCap.round,
                  color: c.kit.accent(AppAccent.sun).color,
                  backgroundColor: c.heroGlass,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpace.xs),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(pct, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
          ),
        ),
      ),
      bottom: subjects.length < 2
          ? null
          : Align(
              alignment: AlignmentDirectional.centerStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppWidth.strip),
                child: AppTabs(
              key: const ValueKey('sl.subjects'),
              expand: true,
              items: [for (final x in subjects) AppTabItem(slSubjectLabel(x))],
              index: subjects.indexOf(_effective(s, subjects) ?? subjects.first),
              onChanged: (i) => setState(() {
                _subject = subjects[i];
                _lesson = null;
              }),
            ),
              ),
            ),
    );
  }

  Widget _framed(Widget hero, List<Widget> cards) => ListView(padding: const EdgeInsets.only(bottom: AppSpace.xl), children: [
        AppHeroOverlap(
          hero: hero,
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < cards.length; i++) ...[if (i > 0) AppSpace.gapMd, cards[i]],
            ]),
          ),
        ),
      ]);

  /// Stu2Quran mode=off: the platform (or the school) has them off.
  Widget _off(BuildContext context) => _framed(
        AppHero(
          title: t('الدروس اليومية غير مفعّلة لديك', 'Daily lessons are not on for you'),
          subtitle: t('يمكنك الحفظ والتسميع مع معلمك كالمعتاد.', 'You can still memorize and recite with your teacher.'),
          wipe: false,
        ),
        [
          AppCard(
            padding: AppSpace.card,
            child: AppEmpty(
              icon: Icons.calendar_today_rounded,
              title: t('عند تفعيلها ستجدها هنا', 'Once they are on, you find them here'),
              actionLabel: widget.onBack == null ? null : t('رجوع للقرآن', 'Back to the Quran'),
              onAction: widget.onBack,
            ),
          ),
        ],
      );

  Widget _reviewCard(BuildContext context, List<SlItem> reviews) {
    final c = context.colors;
    return ClipRRect(
      borderRadius: AppRadius.cardAll,
      child: AppHeroSurface(
        child: Padding(
          padding: AppSpace.card,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.all(AppSpace.sm),
              decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.tile)),
              child: Icon(Icons.repeat_rounded, color: c.onHero, size: AppIconSize.lg),
            ),
            AppSpace.gapSm,
            Text(t('جولة المراجعة', 'The review round'), style: AppType.pageTitle(context).copyWith(color: c.onHero)),
            AppSpace.gapXs,
            Text(t('${slReviewsText(reviews.length)} من دروس سابقة، عادت إليك في وقتها.', '${slReviewsText(reviews.length)} from earlier lessons, back right on time.'),
                style: AppType.body(context).copyWith(color: c.onHeroMuted)),
            AppSpace.gapMd,
            AppButton.hot(
              key: const ValueKey('sl.review.start'),
              label: t('ابدأ المراجعة', 'Start the review'),
              icon: Icons.play_arrow_rounded,
              expand: true,
              size: AppButtonSize.lg,
              onPressed: () => setState(() {
                _reviewing = true;
                _round = reviews;
                _right = 0;
                _answered = 0;
              }),
            ),
          ]),
        ),
      ),
    );
  }

  /// Stu2Quran mode=done.
  Widget _doneCard(BuildContext context, int streak) {
    final c = context.colors;
    final ok = c.kit.ok;
    return AppCard(
      padding: AppSpace.card,
      child: Column(children: [
        Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(color: ok.tint, shape: BoxShape.circle),
          child: Icon(Icons.check_circle_outline_rounded, color: ok.color, size: AppIconSize.xl + AppIconSize.lg),
        ),
        AppSpace.gapMd,
        Text(t('أنهيتَ مراجعة اليوم', "You finished today's review"), textAlign: TextAlign.center, style: AppType.headline(context)),
        AppSpace.gapXs,
        Text(
            appDigits(t('$_right من $_answered صحيحة. وما أخطأتَ فيه يعود إليك بعد أيام.',
                '$_right of $_answered right. What you missed comes back in a few days.')),
            textAlign: TextAlign.center,
            style: AppType.body(context)),
        if (streak > 0) ...[AppSpace.gapSm, SlStreakPill(days: streak)],
        AppSpace.gapMd,
        AppButton.primary(
          key: const ValueKey('sl.review.done'),
          label: t('تم', 'Done'),
          onPressed: () => setState(() => _reviewing = false),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    if (s == null) {
      return ListView(padding: AppSpace.card, children: [
        widget.error != null
            ? AppErrorState(message: widget.error, onRetry: widget.onRetry)
            : const AppListSkeleton(items: 3, padding: EdgeInsets.zero),
      ]);
    }
    if (!s.available) return _off(context);
    final subjects = s.subjects.isEmpty ? kSlSubjects : s.subjects;
    final settings = SlSettingsCard(
      enabled: s.enabled,
      subjects: subjects,
      canToggle: s.canToggle,
      busy: widget.saving,
      onEnabled: widget.onEnabled,
      onSubjects: widget.onSubjects,
    );
    final cards = <Widget>[];
    if (!s.enabled) {
      cards.addAll([
        AppCard(
          padding: AppSpace.card,
          child: AppEmpty(
            key: const ValueKey('sl.paused'),
            icon: Icons.notifications_paused_rounded,
            title: t('الدروس اليومية متوقفة لديك', 'Your daily lessons are off'),
            message: s.canToggle
                ? t('فعّلها من الأسفل ليصلك درس قصير أو سؤال مراجعة عدة مرات في اليوم.',
                    'Switch them on below to get a short lesson or a review question a few times a day.')
                : t('تديرها إدارة المنصة أو مدرستك.', 'The platform or your school manages them.'),
          ),
        ),
        settings,
      ]);
      return _framed(_hero(context, s, subjects), cards);
    }
    final eff = _effective(s, subjects);
    final view = s.forSubjects(eff == null ? null : {eff});
    final reviews = [for (final r in view.reviews) if (r.question?.valid == true) r];
    final open = view.lessons.where((l) => l.id == _lesson).firstOrNull;
    if (open != null && !_reviewing) {
      return _framed(_hero(context, s, subjects), [
        AppWidthBox(
          width: AppWidth.reading,
          gutters: false,
          child: SlLessonCard(
            item: open,
            page: true,
            busy: widget.busyLessons.contains(open.id),
            onGotIt: widget.onGotIt == null
                ? null
                : () {
                    widget.onGotIt!(open);
                    setState(() => _lesson = null);
                  },
            onClose: () => setState(() => _lesson = null),
          ),
        ),
      ]);
    }
    if (_reviewing) {
      cards.add(SlReviewRunner(
          items: _round,
          submit: widget.submit,
          onReviewed: (item, right) {
            setState(() {
              _answered++;
              if (right) _right++;
            });
            widget.onReviewed?.call(item, right);
          },
          done: _doneCard(context, s.progress.streakDays),
        ),
      );
    } else {
      if (view.lessons.isEmpty && reviews.isEmpty) {
        cards.add(AppCard(
          padding: AppSpace.card,
          child: AppEmpty(
            key: const ValueKey('sl.caught_up'),
            icon: Icons.task_alt_rounded,
            title: t('أنهيتَ ما لديك الآن', "You're all caught up"),
            message: t('يصلك الدرس التالي لاحقًا اليوم في أوقات النشاط.', 'The next one comes later today, during active hours.'),
          ),
        ));
      }
      Widget? lessonsCard;
      if (view.lessons.isNotEmpty) {
        lessonsCard = (AppCard(
          title: t('دروس اليوم', "Today's lessons"),
          action: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(appDigits(slLessonsText(view.lessons.length)), style: AppType.meta(context)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < view.lessons.length; i++) ...[
              if (i > 0) AppSpace.gapSm,
              SlLessonTile(item: view.lessons[i], index: i, onTap: () => setState(() => _lesson = view.lessons[i].id)),
            ],
          ]),
        ));
      }
      final reviewCard = reviews.isNotEmpty ? _reviewCard(context, reviews) : null;
      if (lessonsCard != null && reviewCard != null && MediaQuery.sizeOf(context).width >= Breakpoints.contentMax) {
        // Stu2Quran daily (wide): the lessons and the review round side by side, two to one
        cards.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 2, child: lessonsCard),
          const SizedBox(width: AppSpace.md),
          Expanded(child: reviewCard),
        ]));
      } else {
        if (lessonsCard != null) cards.add(lessonsCard);
        if (reviewCard != null) cards.add(reviewCard);
      }
    }
    // the switch and the progress per subject stay on the page, under today's work
    cards.add(AppCard(
      padding: AppSpace.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('تقدّمي', 'My progress'), style: AppType.section(context)),
        AppSpace.gapSm,
        SlSubjectGrid(progress: s.progress, subjects: subjects),
      ]),
    ));
    cards.add(settings);
    // Stu2Quran mode=review / done: the round alone under the hero
    if (_reviewing) {
      return _framed(_hero(context, s, subjects), [AppWidthBox(width: AppWidth.reading, gutters: false, child: cards.first)]);
    }
    return _framed(_hero(context, s, subjects), cards);
  }
}

String slLessonsText(int n) =>
    countText(n, ar1: 'درس واحد', ar2: 'درسان', arFew: '$n دروس', arMany: '$n درساً', en1: '1 lesson', en: '$n lessons');

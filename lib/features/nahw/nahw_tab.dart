// lib/features/nahw/nahw_tab.dart — the student's Arabic grammar (nahw) tab (Learning Hub Phase 6, D-1349; kill
// switch `student_tab_nahw`): levels beginner → advanced, each with its lessons and the student's progress.
//
//   NahwTab               GET /api/v1/nahw/path (hubs B5) for the stage the student chose (remembered on the device) or
//                         their own: the levels with their locks, tests and the rules due; the doors to the review, the
//                         games and the teachers. Loads nothing until the tab opens (LazyTabStack). A guest signs in.
//   NahwLevelsView        the levels with progress per level and per lesson, plain values (read-only for a parent):
//                         Stu2Nahw `screen=nahw`
//   NahwGuestView         a guest (Stu2Nahw `state=guest`)
//   ParentChildNahwPage   GET /api/v1/parent/children/{id}/nahw: the same view of a linked child
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/course_filters.dart' show CourseFilterStore;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/parent/pa_child_tabs.dart';
import 'package:flutter_education_app/features/parent/parent_consent.dart' show isConsentRequired;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'package:flutter_education_app/features/self_learning/self_learning_page.dart' show openSelfLearning;
import 'package:flutter_education_app/features/self_learning/sl_daily_cards.dart';
import 'package:flutter_education_app/features/self_learning/sl_models.dart' show SlState;
import 'package:flutter_education_app/features/hubs/open_learning.dart' show LearningPushed;
import 'package:flutter_education_app/features/home/student/stu_learn_switch.dart' show StuLearnHero, StuPhoneTools;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;

import 'package:flutter_education_app/features/hubs/nahw_hub.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show openTeachers;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teacherDiscoveryOff;
import 'package:flutter_education_app/utils/widget/app_navigator.dart';

import 'nahw_api.dart';
import 'nahw_home_parts.dart';
import 'nahw_lesson_page.dart';
import 'nahw_models.dart';
import 'nahw_review_page.dart';
import 'nahw_test_page.dart';

class NahwTab extends StatefulWidget {
  const NahwTab({super.key, this.api, this.hubApi});

  final NahwApi? api;
  final NahwHubApi? hubApi;

  @override
  State<NahwTab> createState() => _NahwTabState();
}

class _NahwTabState extends State<NahwTab> {
  late final NahwApi _api = widget.api ?? NahwApi();
  late final NahwHubApi _hub = widget.hubApi ?? NahwHubApi();
  NahwPath? _path;
  String? _error;

  /// The stage the student chose (null = the server's: the study profile, or the age) and the country that names it.
  String? _band;
  String? _country;
  String _user = 'guest';

  /// The stage's levels only, or every level.
  bool _mine = true;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    NahwBus.revision.addListener(_load);
    if (!GuestState.active) _start();
  }

  @override
  void dispose() {
    NahwBus.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _start() async {
    try {
      _user = (await CourseFilterStore.user()).id;
      _country = (await CourseFilterStore.initial(_user)).country?.trim().toUpperCase();
      _band = await NahwBandStore.read(_user);
    } catch (_) {}
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final seq = ++_seq;
    setState(() => _error = null);
    try {
      final p = await _hub.path(band: _band);
      if (mounted && seq == _seq) setState(() => _path = p);
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() => _error = nahwErrorText(e));
      // the old path stays on screen: say that it was not renewed
      if (_path != null) showAppNotice(_error!, error: true);
    }
  }

  Future<void> _pickStage() async {
    final p = _path;
    if (p == null) return;
    final b = await showNahwStageSheet(context, bands: p.bands, value: p.band, mine: p.myBand, country: _country);
    if (b == null || !mounted || b == p.band) return;
    unawaited(NahwBandStore.save(_user, b));
    setState(() {
      _band = b;
      _mine = true;
      _path = null;
    });
    unawaited(_load());
  }

  void _push(String name, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(settings: RouteSettings(name: name), builder: (_) => page));

  void _open(NahwLessonRef l) =>
      _push('/nahw/lessons/${l.id}', NahwLessonPage(lessonId: l.id, title: l.title, api: _api, kicker: _kicker(l), lockedWhy: _lockedWhy));

  void _test(NahwPathLevel l) => _push('/nahw/levels/${l.id}/test', NahwTestPage(level: l, band: _path?.band, api: _hub, onReview: _review));

  void _review() => _push('/nahw/review', NahwReviewPage(api: _hub));

  /// Why the lesson's level is locked now (null = open, or not on the path).
  String? _lockedWhy(int lessonId) {
    final p = _path;
    if (p == null) return null;
    for (final l in p.levels) {
      if (l.lessons.any((x) => x.id == lessonId) || l.rules.any((r) => r.lessons.any((x) => x.id == lessonId))) return nahwLockWhy(p, l);
    }
    return null;
  }

  /// "Level Beginner, lesson 4" for the lesson's hero (from the list already loaded).
  String? _kicker(NahwLessonRef l) {
    final p = _path;
    if (p == null) return null;
    for (final level in nahwLevelsOf(p)) {
      final i = level.lessons.indexWhere((x) => x.id == l.id);
      if (i >= 0) return appDigits('nh_kicker'.tr.replaceAll('{l}', level.title).replaceAll('{n}', '${i + 1}'));
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (GuestState.active) {
      // Stu2Nahw `state=guest`: sign in, or create an account
      body = NahwGuestView(onSignIn: () => GuestGuard.ensure(context), onRegister: GuestGuard.goToRegister);
    } else {
      final p = _path;
      final levels = p == null ? null : nahwLevelsOf(p);
      final inBand = {for (final l in p?.levels ?? const <NahwPathLevel>[]) if (l.inBand) l.id};
      // a stage with all of the levels (or none) leaves nothing to choose between
      final choice = p != null && inBand.isNotEmpty && inBand.length < p.levels.length;
      body = SlStoreBuilder(
        builder: (context, daily) => NahwLevelsView(
          levels: levels == null || !choice || !_mine ? levels : [for (final l in levels) if (inBand.contains(l.id)) l],
          all: levels,
          path: p,
          error: _error,
          onRetry: _load,
          onOpen: _open,
          onTest: nahwTestsOff() ? null : _test,
          // today's grammar progress; the lesson and the reviews are on the daily page (D-1603)
          daily: daily,
          onDaily: () => openSelfLearning(context),
          hero: true,
          mine: choice ? _mine : null,
          onMine: (v) => setState(() => _mine = v),
          stage: p == null || p.bands.length < 2
              ? null
              : NahwStageButton(name: p.band == null ? null : nahwBandName(p.band!, country: _country), onTap: _pickStage),
          doors: p == null
              ? null
              : NahwDoors(
                  review: p.review,
                  onReview: nahwReviewOff() ? null : _review,
                  onGames: AppConfig.disableList.contains('student_tab_games') ? null : () => AppNavigator.openModule('games_hub', kind: 'nahw'),
                  onTeachers: teacherDiscoveryOff() || LearningPushed.of(context) ? null : () => nahwOpenTeachers(context),
                ),
        ),
      );
    }
    return SdArea(
      area: AppArea.nahw,
      child: BasePage(
        width: AppWidth.reading,
        appBar: ScreenAppBar(onRefresh: _load, title: t('النحو', 'Arabic grammar'), showBack: LearningPushed.of(context), actions: [if (!LearningPushed.of(context) && StuPhoneTools.on(context)) const StuPhoneTools()]),
        child: SafeArea(child: body),
      ),
    );
  }
}

/// The Teachers door: the teacher search, opened on grammar.
void nahwOpenTeachers(BuildContext context) => openTeachers(context, subject: 'nahw');

/// The levels (Stu2Nahw `screen=nahw`): with [hero] (the student's tab) the hero with the play-and-learn switch
/// ("النحو", on wide the kicker line and four figures), the dark "Today's grammar lesson" card riding up over it,
/// then "دروس النحو" with the For my grade / Every level pill, and each level as a card: its number, its title with
/// "3 of 6", its progress bar and its lessons (two columns on wide) with a done tick, the next one's number and a
/// "Now" / "New" tag. Without [hero] (a parent's read-only view) the same cards in a plain list.
class NahwLevelsView extends StatelessWidget {
  const NahwLevelsView({
    super.key,
    required this.levels,
    this.error,
    this.onRetry,
    this.onOpen,
    this.mine,
    this.onMine,
    this.top,
    this.hero = false,
    this.daily,
    this.onDaily,
    this.learnTabs,
    this.onLearnTab,
    this.path,
    this.all,
    this.onTest,
    this.stage,
    this.doors,
  });

  /// The locks, the tests and the rules' mastery of [levels] (null: a parent's view, no locks).
  final NahwPath? path;

  /// Every level, for the hero's figures when [levels] is the stage's part of them.
  final List<NahwLevel>? all;

  /// Opens a level's test (null: the tests are off).
  final ValueChanged<NahwPathLevel>? onTest;

  /// The stage picker's button, under the heading; the doors, under the daily card.
  final Widget? stage, doors;

  /// Drawn first (before the daily card).
  final Widget? top;

  /// null = loading.
  final List<NahwLevel>? levels;
  final String? error;
  final VoidCallback? onRetry;

  /// null = read-only (a parent's view).
  final ValueChanged<NahwLessonRef>? onOpen;

  /// "My grade only": null hides the choice (no stage known).
  final bool? mine;
  final ValueChanged<bool>? onMine;

  /// The student's tab: the hero band on top.
  final bool hero;

  /// The daily lessons (null: off, a guest, or not loaded: no card, no review / streak figures).
  final SlState? daily;
  final VoidCallback? onDaily;

  /// The hero switch's tabs and tap (tests; default: the dashboard's).
  final List<String>? learnTabs;
  final ValueChanged<String>? onLearnTab;

  /// The hero's figures: lessons done of all, the average best score, to review, days in a row.
  List<AppHeroStat> _stats(List<NahwLevel> list) {
    var done = 0, total = 0, sum = 0, tried = 0;
    for (final l in list) {
      done += l.completed;
      total += l.total;
      for (final r in l.lessons) {
        final p = r.progress;
        if (p != null && p.attempts > 0) {
          sum += p.percent;
          tried++;
        }
      }
    }
    final d = daily;
    final on = d != null && d.on;
    // what waits: the rules due when the path tells them, else the daily lessons'
    final due = path?.review?.due ?? (on ? (d.progress.perSubject['nahw']?.due ?? 0) : null);
    return [
      AppHeroStat(
          value: 's7q_of'.tr.replaceAll('{n}', appDigits('$done')).replaceAll('{t}', appDigits('$total')), label: 's7q_stat_done'.tr),
      if (tried > 0) AppHeroStat(value: appDigits('${(sum / tried).round()}%'), label: 's7q_stat_avg'.tr),
      if (due != null) AppHeroStat(value: appDigits('$due'), label: 's7q_stat_due'.tr),
      if (on && d.progress.streakDays > 0) AppHeroStat(value: slDaysText(d.progress.streakDays), label: 's7q_stat_streak'.tr),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final list = levels;
    // a narrow phone puts the pill under the heading
    final head = Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
      Semantics(header: true, child: Text('sd_nahw_lessons'.tr, style: AppType.section(context))),
      // the pill and the stage stay together at the end of a wide row
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
        if (mine != null)
          AppTabs(
            key: const ValueKey('nahw.mine'),
            hug: true,
            items: [AppTabItem(path == null ? t('لصفّي', 'For my grade') : 'nh_my_stage'.tr), AppTabItem(t('كل المستويات', 'Every level'))],
            index: mine! ? 0 : 1,
            onChanged: (i) => onMine?.call(i == 0),
          ),
        ?stage,
      ]),
    ]);
    final List<Widget> body;
    if (list == null) {
      body = [if (error != null) AppErrorState(message: error, onRetry: onRetry) else const AppListSkeleton(items: 4)];
    } else if (list.isEmpty) {
      body = [
        AppCard(
          child: AppEmpty(
            icon: Icons.translate_rounded,
            title: t('لا توجد دروس بعد', 'No lessons yet'),
            message: t('ستظهر دروس النحو هنا عند إضافتها', 'Grammar lessons show here once they are added'),
          ),
        ),
      ];
    } else {
      // ONE lesson to do next on the page: the first not done, level by level (the design's single "Now")
      final info = {for (final l in path?.levels ?? const <NahwPathLevel>[]) l.id: l};
      int? nextId = path?.next?.lessonId;
      for (final l in list) {
        if (info[l.id]?.locked ?? false) continue;
        for (final r in l.lessons) {
          if (nextId == null && r.progress?.completed != true) nextId = r.id;
        }
      }
      body = [
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) AppSpace.gapMd,
          _LevelCard(
            level: list[i],
            step: info[list[i].id]?.number ?? i + 1,
            nextId: nextId,
            onOpen: onOpen,
            info: info[list[i].id],
            lockedWhy: info[list[i].id] == null ? null : nahwLockWhy(path!, info[list[i].id]!),
            onTest: onTest,
          ),
        ],
      ];
    }
    final d = daily;
    final dailyCard = hero && d != null && (d.on || slInviteCard(d, onDaily) != null) ? SlNahwTodayCard(state: d, onOpen: onDaily) : null;
    final children = <Widget>[
      if (top != null) ...[top!, AppSpace.gapLg],
      if (dailyCard != null) ...[dailyCard, AppSpace.gapMd],
      if (doors != null) ...[doors!, AppSpace.gapLg] else if (dailyCard != null) AppSpace.gapXs,
      head,
      AppSpace.gapSm,
      ...body,
    ];
    if (hero) {
      final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
      return SdHeroList(
        width: AppWidth.wide,
        hero: StuLearnHero(
          current: 'nahw',
          available: learnTabs,
          onOpen: onLearnTab,
          hero: AppHero(
            surface: false,
            kicker: wide ? 's7q_nahw_kicker'.tr : null,
            title: t('النحو', 'Arabic grammar'),
            subtitle: 'sd_nahw_sub'.tr,
            stats: list == null || list.isEmpty ? const [] : _stats(all ?? list),
          ),
        ),
        children: children,
      );
    }
    return ListView(padding: AppSpace.card, children: children);
  }
}

/// A guest on the Nahw tab (Stu2Nahw `state=guest`): the hero asks to sign in, one card with the sign-in button and
/// the "No account? Create one" link.
class NahwGuestView extends StatelessWidget {
  const NahwGuestView({super.key, required this.onSignIn, required this.onRegister, this.learnTabs, this.onLearnTab});

  final VoidCallback onSignIn, onRegister;
  final List<String>? learnTabs;
  final ValueChanged<String>? onLearnTab;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SdHeroList(
      width: AppWidth.wide,
      hero: StuLearnHero(
        current: 'nahw',
        available: learnTabs,
        onOpen: onLearnTab,
        hero: AppHero(surface: false, title: 's7q_nahw_guest_title'.tr, subtitle: 's7q_nahw_guest_sub'.tr),
      ),
      children: [
        AppCard(
          key: const ValueKey('nahw.guest'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            AppEmpty(
              icon: Icons.notes_rounded,
              title: 's7q_nahw_guest_card'.tr,
              message: 's7q_nahw_guest_msg'.tr,
              actionLabel: 's7q_sign_in'.tr,
              onAction: onSignIn,
            ),
            Center(
              child: TextButton(
                key: const ValueKey('nahw.guest.register'),
                onPressed: onRegister,
                style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min)),
                child: Text('s7q_no_account'.tr,
                    textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: AppSpace.md),
          ]),
        ),
      ],
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.level, required this.step, this.nextId, this.onOpen, this.info, this.lockedWhy, this.onTest});

  final NahwPathLevel? info;

  /// What opens the level (null = it is open).
  final String? lockedWhy;
  final ValueChanged<NahwPathLevel>? onTest;

  final NahwLevel level;
  final int step;

  /// The page's one lesson to do next.
  final int? nextId;
  final ValueChanged<NahwLessonRef>? onOpen;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    final c = context.colors;
    final locked = lockedWhy != null;
    final states = {for (final r in info?.rules ?? const <NahwRule>[]) for (final l in r.lessons) l.id: r.mastery};
    final rows = [
      for (final (i, l) in level.lessons.indexed)
        _LessonRow(
          lesson: l,
          number: i + 1,
          next: !locked && l.id == nextId,
          weak: states[l.id]?.state == 'weak' || (states[l.id]?.due ?? false),
          locked: locked,
          // a locked lesson says what opens it
          onOpen: locked && onOpen != null ? (_) => showAppNotice(lockedWhy!) : onOpen,
        ),
    ];
    final x = info;
    return AppCard(
      key: ValueKey('nahw.level.${level.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: AppTouch.min,
            height: AppTouch.min,
            alignment: Alignment.center,
            decoration: locked
                ? BoxDecoration(color: c.kit.track, borderRadius: BorderRadius.circular(AppRadius.tile))
                : BoxDecoration(gradient: set.button, borderRadius: BorderRadius.circular(AppRadius.tile)),
            child: locked
                ? Icon(Icons.lock_outline_rounded, color: c.textMedium, semanticLabel: 'nh_locked'.tr)
                : Text(appDigits('$step'), style: AppType.section(context).copyWith(color: set.btnFg)),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text(level.title,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
                ),
                const SizedBox(width: AppSpace.xs),
                Text('s7q_of'.tr.replaceAll('{n}', appDigits('${level.completed}')).replaceAll('{t}', appDigits('${level.total}')),
                    maxLines: 1, style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
              const SizedBox(height: AppSpace.xs),
              Semantics(
                label: t('أتممت ${level.completed} من ${level.total}', '${level.completed} of ${level.total} done'),
                child: AppProgressBar(value: level.fraction, max: 1),
              ),
            ]),
          ),
        ]),
        AppSpace.gapMd,
        if (locked) ...[
          Text(lockedWhy!, key: ValueKey('nahw.level.${level.id}.locked'), style: AppType.body(context).copyWith(color: c.textDark, height: 1.6)),
          AppSpace.gapSm,
        ],
        if (rows.isNotEmpty)
          LayoutBuilder(builder: (context, box) {
            final two = box.maxWidth >= Breakpoints.mobile;
            if (!two) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < rows.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.xs), rows[i]],
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < rows.length; i += 2) ...[
                if (i > 0) const SizedBox(height: AppSpace.xs),
                IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(child: rows[i]),
                    const SizedBox(width: AppSpace.xs),
                    Expanded(child: i + 1 < rows.length ? rows[i + 1] : const SizedBox.shrink()),
                  ]),
                ),
              ],
            ]);
          }),
        if (x != null && onTest != null && (x.test.available || x.test.passed)) ...[
          AppSpace.gapSm,
          NahwLevelTestRow(level: x, onTap: () => onTest!(x)),
        ],
        if (level.lessons.isEmpty) Text(t('لا توجد دروس بعد', 'No lessons yet'), style: AppType.meta(context).copyWith(color: c.textMedium)),
      ]),
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({required this.lesson, required this.number, required this.next, this.onOpen, this.weak = false, this.locked = false});

  /// Its rule needs a review; its level is not open yet.
  final bool weak, locked;

  final NahwLessonRef lesson;
  final int number;
  final bool next;
  final ValueChanged<NahwLessonRef>? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final lime = kit.accent(AppAccent.lime);
    final p = lesson.progress;
    final done = p?.completed == true;
    final tried = p != null && p.percent > 0;
    final String? minutes = lesson.minutes <= 0 || done
        ? null
        : countText(lesson.minutes, ar1: 'دقيقة واحدة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes');
    final String? first = done || tried
        ? 'sd_nahw_best'.tr.replaceAll('{n}', appDigits('${p!.percent}'))
        : next
            ? 'sd_nahw_continue'.tr
            : lesson.exerciseCount > 0
                ? countText(lesson.exerciseCount,
                    ar1: 'تمرين واحد',
                    ar2: 'تمرينان',
                    arFew: '${lesson.exerciseCount} تمارين',
                    arMany: '${lesson.exerciseCount} تمريناً',
                    en1: '1 exercise',
                    en: '${lesson.exerciseCount} exercises')
                : null;
    final parts = [?first, ?minutes];
    final String? status = parts.isEmpty ? null : parts.join(AppConfig.lang == 'ar' ? '، ' : ', ');
    final String? tag = locked ? null : (weak ? 'nh_state_weak'.tr : (done ? null : (next ? 's7q_now'.tr : (tried ? null : 's7q_new'.tr))));
    const mark = AppIconSize.xl;
    final Widget badge = done
        ? Container(
            width: mark,
            height: mark,
            decoration: BoxDecoration(color: kit.ok.color, shape: BoxShape.circle),
            child: Icon(Icons.check_rounded, color: appInkOnFill(context, kit.ok.color), size: AppIconSize.sm),
          )
        : Container(
            width: mark,
            height: mark,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: next ? lime.color : kit.track,
              shape: BoxShape.circle,
              boxShadow: next ? [BoxShadow(color: lime.tint, spreadRadius: AppSpace.xxs)] : null,
            ),
            child: locked
                ? Icon(Icons.lock_outline_rounded, size: AppIconSize.sm, color: c.textMedium)
                : Text(appDigits('$number'),
                style: AppType.label(context)
                    .copyWith(color: next ? appInkOnFill(context, lime.color) : c.textMedium, fontWeight: FontWeight.w700)),
          );
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      key: ValueKey('nahw.lesson.${lesson.id}'),
      button: onOpen != null,
      selected: next,
      label: [lesson.title, ?status, ?tag, if (locked) 'nh_locked'.tr].join('، '),
      excludeSemantics: true,
      child: Material(
        color: kit.well,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: next ? lime.color : kit.line, width: AppBorder.strong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen == null ? null : () => onOpen!(lesson),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
              child: Row(children: [
                badge,
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(lesson.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
                    if (status != null)
                      Text(status, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                  ]),
                ),
                if (tag != null) ...[
                  const SizedBox(width: AppSpace.xs),
                  AppStatusBadge(label: tag, accent: next || weak ? AppAccent.sun : AppAccent.mint, dense: true),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A parent's view of a linked child's grammar progress.
class ParentChildNahwPage extends StatefulWidget {
  const ParentChildNahwPage({super.key, required this.studentId, this.studentName = '', this.api});

  final int studentId;
  final String studentName;
  final NahwApi? api;

  @override
  State<ParentChildNahwPage> createState() => _ParentChildNahwPageState();
}

class _ParentChildNahwPageState extends State<ParentChildNahwPage> {
  late final NahwApi _api = widget.api ?? NahwApi();
  List<NahwLevel>? _levels;
  String? _error;

  /// 403 `consent_required`: a minor whose parent has not consented yet (D-1371).
  bool _consent = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _consent = false;
    });
    try {
      final l = await _api.child(widget.studentId);
      if (mounted) setState(() => _levels = l);
    } catch (e) {
      if (mounted) {
        setState(() {
          _consent = isConsentRequired(e);
          _error = nahwErrorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PaChildTabPage(
      childId: widget.studentId,
      childName: widget.studentName.trim(),
      tab: t('النحو', 'Arabic grammar'),
      title: paNahwTitle(_levels),
      subtitle: paNahwSubtitle(_levels),
      stats: paNahwStats(_levels),
      consent: _consent,
      onGranted: _load,
      onRefresh: _load,
      onSwitch: (id, name) => ParentChildNahwPage(studentId: id, studentName: name, api: widget.api),
      body: ParentNahwView(levels: _levels, error: _error, onRetry: _load),
    );
  }
}

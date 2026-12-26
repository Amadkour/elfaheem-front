// lib/features/parent/pa_child_pages.dart — one child's pages (Pa2Kids `screen=detail` and `screen=course`, phase 4).
//
//   ParentChildPage        the child: avatar · grade · name · linked since · View the report (hot) · Book a subject ·
//                          four figures (courses · progress · attendance · exams); then "Overview" (the status, one
//                          plain sentence, this week's active days / missed / homework due), the consent notice, the
//                          courses (each opens its page), Reports / Games / Quran / Nahw, the sign-in code of a
//                          child this parent created (pa_child_code.dart), and the panel "as your child sees it"
//                          (D-290, EntityNavigator), and «حجوزات المعلمين» (the child's bookings with a teacher's
//                          package, pay/pa_packages_page.dart, D-2965; kill switch `packages`)
//   ParentChildCoursePage  one course of the child: progress · attendance · average · exams, the big ring with one
//                          sentence, the exam list, Message the teacher
// Data: what the dashboard already holds (ParentLinkProvider: /parent/children + /profile, the overview's pulse);
// a page opened without the dashboard loads the children itself. The switcher on top moves to another child.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_navigator.dart';
import 'package:flutter_education_app/features/analytics/analytics_ui.dart' show anInsightSentence;
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart' show DlCourseBlock, DlProfile;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'pa_child_activity.dart';
import 'pa_child_tabs.dart' show paShortTime;
import 'pa_kit.dart';
import 'package:flutter_education_app/features/games/games_api.dart' show gamesOff;
import 'package:flutter_education_app/features/nahw/nahw_api.dart' show nahwOff;
import 'package:flutter_education_app/features/quran/quran_api.dart' show quranOff;
import 'parent_children_page.dart' show ParentChildFollowList, paGiveConsent;
import 'parent_child_marks.dart';
import 'parent_consent.dart';
import 'parent_link_providers.dart';
import 'parent_message_teacher.dart';
import 'parent_overview.dart';
import 'parent_pulse.dart';
import 'parent_pulse_widgets.dart';
import 'parent_reports_page.dart';
import 'parent_widgets.dart';
import 'pay/pa_packages_page.dart' show PaPackagesPage;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show packagesOff;

/// Extra blocks other parts of the parent area add to a child's page (the sign-in code of a child this parent
/// created, the "book a subject" action); set once by the dashboard.
typedef PaChildExtra = Widget? Function(BuildContext context, Map<String, dynamic> child);

class ParentChildPage extends StatefulWidget {
  const ParentChildPage({super.key, required this.childId, this.openCourseId});

  final int childId;

  /// A course to open on top once the child's profile is read (a book on the home's bookcase,
  /// parent_home_shelf.dart); a course the profile does not list leaves the child's page open.
  final int? openCourseId;

  /// The child's sign-in code block (pa_child_code.dart sets it; null = none).
  static PaChildExtra? codeBlock;

  /// "Book a subject" for this child (the parent's booking entry sets it; null = not offered).
  static void Function(BuildContext context, int childId)? onBook;

  @override
  State<ParentChildPage> createState() => _ParentChildPageState();
}

/// One child's bookings waiting for a payment, from the `packages.to_pay` attention item's `counts_by_child`.
int paToPayOf(Iterable<AttentionItem> items, int childId) {
  var n = 0;
  for (final x in items) {
    final by = x.raw['counts_by_child'];
    if (by is Map) n += int.tryParse('${by['$childId'] ?? ''}') ?? 0;
  }
  return n;
}

class _ParentChildPageState extends State<ParentChildPage> {
  ParentLinkProvider? _own;

  /// This week's figures and the courses' latest events; null until read (or when it cannot be read).
  PaActivity? _activity;

  /// [ParentChildPage.openCourseId] was handled (opened, or not on the profile).
  bool _courseHandled = false;

  Future<void> _loadActivity() async {
    final a = await PaActivity.load(widget.childId);
    if (mounted && a != null) setState(() => _activity = a);
  }

  @override
  void initState() {
    super.initState();
    _loadActivity();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        context.read<ParentLinkProvider>().ensureLoaded();
      } on ProviderNotFoundException {
        setState(() => _own = ParentLinkProvider()..loadAll());
      }
    });
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  ParentChildOverview? _overview(BuildContext context, int id) {
    try {
      for (final c in context.watch<ParentOverviewProvider>().data?.children ?? const <ParentChildOverview>[]) {
        if (c.id == id) return c;
      }
    } on ProviderNotFoundException {
      // opened on its own: no pulse
    }
    return null;
  }

  void _switch(int? id) {
    if (id == null || id == widget.childId) return;
    PaKids.maybeOf(context, listen: false)?.select(id);
    final next = paCarry(context, ParentChildPage(childId: id));
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => next,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final own = _own;
    if (own != null) return ChangeNotifierProvider.value(value: own, child: Builder(builder: _build));
    return _build(context);
  }

  Widget _build(BuildContext context) {
    ParentLinkProvider? p;
    try {
      p = context.watch<ParentLinkProvider>();
    } on ProviderNotFoundException {
      p = null;
    }
    Map<String, dynamic>? row;
    for (final c in p?.children ?? const <Map<String, dynamic>>[]) {
      if ((c['id'] as num?)?.toInt() == widget.childId) row = c;
    }
    final name = '${row?['name'] ?? ''}';
    final body = row == null
        ? (p == null || p.isLoading || !p.loadedOnce
            ? const AppListSkeleton(items: 3)
            : AppEmpty(icon: Icons.person_off_outlined, title: 'pl_no_children'.tr))
        : _page(context, row, p!.profiles[widget.childId], p.profiles.containsKey(widget.childId), _overview(context, widget.childId));
    return BasePage(
      appBar: ScreenAppBar(title: name.split(' ').first, actions: paBarTools(context), onRefresh: _loadActivity),
      child: Column(children: [
        PaSwitcherBand(showAll: false, selectedId: widget.childId, onSelect: _switch),
        Expanded(child: body),
      ]),
    );
  }

  Widget _page(BuildContext context, Map<String, dynamic> row, DlProfile? pr, bool loaded, ParentChildOverview? ov) {
    final id = widget.childId;
    final name = '${row['name']}';
    final grade = '${row['grade_name'] ?? ''}';
    final linked = parentUtc(row['linked_at']);
    final pulse = ov?.pulse;
    final wide = paWide(context);
    final needsConsent = row['needs_consent'] == true;
    String pct(double? v) => v == null ? '—' : appDigits('${v.round()}%');

    final book = ParentChildPage.onBook;
    final hero = PaHero(
      kicker: grade.isEmpty ? null : grade,
      plainKicker: true,
      title: name,
      subtitle: linked == null ? null : paFmt('pa_linked_since', {'date': AppTime.date(linked)}),
      leading: PaKidAvatar(id: id, name: name, size: AppHero.leadingSize(wide), ring: true),
      // Pa2 `.hero-acts`: Book a subject (glass) beside View the report (hot), side by side on a phone too
      action: LayoutBuilder(builder: (context, box) {
        final report = AppButton.hot(
          key: const ValueKey('pa.child.report'),
          label: 'pa_view_report'.tr,
          expand: !wide,
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ParentChildReportScreen(studentId: id, studentName: name))),
        );
        if (book == null) return report;
        final glass = PaGlassButton(
          key: const ValueKey('pa.child.book'),
          label: 'pa_book_subject'.tr,
          expand: !wide,
          onPressed: () => book(context, id),
        );
        if (wide) return Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [glass, report]);
        if (box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < _pairMin) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [report, const SizedBox(height: AppSpace.sm), glass]);
        }
        return Row(children: [Expanded(child: glass), const SizedBox(width: AppSpace.sm), Expanded(child: report)]);
      }),
      stats: [
        PaHeroStat(valueFirst: true, label: 'pa_courses'.tr, value: pr == null ? (ov == null ? '—' : appDigits('${ov.courses}')) : appDigits('${pr.courses.length}')),
        PaHeroStat(valueFirst: true, label: 'pa_progress'.tr, value: pct(pr?.progress)),
        PaHeroStat(valueFirst: true, label: 'pa_attendance'.tr, value: pct(pr?.attendance ?? ov?.attendancePct30d?.toDouble())),
        PaHeroStat(valueFirst: true, label: 'pa_exams'.tr, value: pct(pr?.examAvg)),
      ],
    );

    final overview = pulse == null && pr == null
        ? null
        : AppCard(
            title: 'pa_overview'.tr,
            action: pulse == null
                ? null
                : Flexible(flex: 0, child: AppStatusBadge(label: pulseStatusLabel(pulse.status), tone: pulseStatusTone(pulse.status))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                pulse != null && pulse.insights.isNotEmpty
                    ? parentInsightText(pulse.insights.first, name)
                    : anInsightSentence(pr?.progress, pr?.attendance, pr?.examAvg, mine: false),
                style: AppType.body(context),
              ),
              if (_weekStats(pulse).isNotEmpty) ...[
                const SizedBox(height: AppSpace.md),
                _MiniRow(children: _weekStats(pulse)),
              ],
            ]),
          );

    void openCourse(DlCourseBlock b) => paPush<void>(
          context,
          ParentChildCoursePage(
            childId: id,
            childName: name,
            course: b,
            subject: _subject(pulse, b.courseId),
            teachers: pulse?.teachers ?? const [],
            activity: _activity,
            withdrawn: pr?.withdrawn ?? const [],
          ),
        );
    final want = widget.openCourseId;
    if (want != null && !_courseHandled && loaded) {
      _courseHandled = true;
      final b = pr?.courses.where((x) => x.courseId == want).firstOrNull;
      if (b != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) openCourse(b);
        });
      }
    }
    final courses = pr == null || pr.courses.isEmpty
        ? (loaded ? null : const AppListSkeleton(items: 2, padding: EdgeInsets.zero))
        : AppCard(
            title: 'pa_courses_title'.tr,
            action: PaCardHint('pa_courses_hint'.tr),
            child: PaStack(gap: AppSpace.sm, children: [
              for (var i = 0; i < pr.courses.length; i++)
                _CourseFold(
                  key: ValueKey('pa.child.course.${pr.courses[i].courseId}'),
                  course: pr.courses[i],
                  teacher: _subject(pulse, pr.courses[i].courseId)?.teacher?.name,
                  tone: _subject(pulse, pr.courses[i].courseId)?.tone,
                  events: _activity?.of(pr.courses[i].courseId).take(3).toList() ?? const [],
                  open: i == 0,
                  onOpen: () => openCourse(pr.courses[i]),
                ),
            ]),
          );

    final follow = ParentChildFollowList.hasAny(book: book != null)
        ? AppCard(
            title: 'pa_follow_more'.tr,
            child: ParentChildFollowList(id: id, name: name, needsConsent: needsConsent, onBook: book == null ? null : () => book(context, id)),
          )
        : null;
    final teachers = pulse?.teachers ?? const <PulseTeacher>[];
    final teachersCard = teachers.isEmpty ? null : _TeachersCard(childId: id, childName: name, teachers: teachers);
    final code = ParentChildPage.codeBlock?.call(context, row);
    final bookings = packagesOff()
        ? null
        : AppCard(
            key: ValueKey('pkp.child.$id'),
            title: 'pkp_title'.tr,
            child: AppTile(
              key: ValueKey('pkp.child.open.$id'),
              icon: Icons.event_available_rounded,
              title: 'pkp_entry'.tr,
              subtitle: paFmt('pkp_entry_sub', {'name': name.split(' ').first}),
              // how many of this child's bookings wait for the parent's payment (D-3125); it follows the attention
              // feed, so a payment made on the packages page takes the count away on the way back
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                ListenableBuilder(
                  listenable: AttentionService.instance,
                  builder: (_, _) => AppCountBadge(count: paToPayOf(AttentionService.instance.items(AttentionTabs.packagesToPay), id)),
                ),
                const Icon(Icons.chevron_right_rounded, size: AppIconSize.md),
              ]),
              onTap: () => paPush<void>(context, PaPackagesPage(childId: id), settings: RouteSettings(name: '/parent/children/$id/packages')),
            ),
          );
    final canRevoke = !needsConsent && !(gamesOff() && quranOff() && nahwOff());
    final link = AppCard(
      variant: AppCardVariant.flat,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          [
            if (linked != null) paFmt('pa_linked_since', {'date': AppTime.date(linked)}),
            if (!needsConsent) 'pa_consent_recorded'.tr,
          ].join(paT('، ', ', ')),
          style: AppType.meta(context),
        ),
        const SizedBox(height: AppSpace.xs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          PaTextLink(
            key: ValueKey('pa.child.panel.$id'),
            label: 'pa_as_child_sees'.tr,
            onTap: () => EntityNavigator.open(context, EntityRef(EntityKind.student, id, label: name)),
          ),
          // Pa2Kids `.kd-revoke`: a red, underlined text link (a destructive step, never a button)
          if (canRevoke)
            PaDangerLink(
              key: ValueKey('consent.revoke.$id'),
              label: 'pa_withdraw_consent'.tr,
              onTap: () async {
                final p = context.read<ParentLinkProvider>();
                if (await revokeParentConsentFlow(context, id, name)) await p.refreshChildrenAndRequests();
              },
            ),
        ]),
      ]),
    );
    return PaHeroPage(
      onRefresh: () async {
        _loadActivity();
        try {
          await context.read<ParentLinkProvider>().loadAll();
        } on ProviderNotFoundException {
          // nothing to reload
        }
      },
      hero: hero,
      body: PaColumns(
        // Pa2Kids detail: overview + courses in the wide column, Follow more + Teachers beside them
        start: [
          if (needsConsent) ConsentNeededNotice(onGive: () => paGiveConsent(context, id, name, grade)),
          ?overview,
          ?courses,
        ],
        end: [?bookings, ?follow, ?teachersCard, ?code, link],
        startFlex: 2,
        endFlex: 1,
      ),
    );
  }

  /// Days in a row · study time · certificates (the report), else the overview's week.
  List<_MiniStat> _weekStats(ParentPulse? pulse) {
    final a = _activity;
    if (a != null && a.streak != null && a.studyMinutes != null) {
      return [
        _MiniStat(
          value: countText(a.streak!, ar0: appNumber(0), ar1: 'يوم واحد', ar2: 'يومان', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days'),
          label: paT('نشاط متتالٍ', 'In a row'),
        ),
        _MiniStat(value: paShortTime(a.studyMinutes!), label: paT('مذاكرة هذا الأسبوع', 'Study this week')),
        if (a.certificates != null) _MiniStat(value: appNumber(a.certificates!), label: paT('شهادات هذا الشهر', 'Certificates this month')),
      ];
    }
    if (pulse == null) return const [];
    return [
      _MiniStat(value: appNumber(pulse.week.activeDays), label: 'pa_active_days'.tr),
      _MiniStat(value: appNumber(pulse.week.missed + pulse.week.homeworkMissing), label: 'pa_missed'.tr),
      _MiniStat(value: appNumber(pulse.week.homeworkDueSoon), label: 'pa_hw_soon'.tr),
    ];
  }

  PulseSubject? _subject(ParentPulse? p, int courseId) {
    for (final s in p?.subjects ?? const <PulseSubject>[]) {
      if (s.courseId == courseId) return s;
    }
    return null;
  }
}

/// Under this width (logical px over the text scale) the hero's two buttons stack.
const double _pairMin = 300;

/// Three small figures side by side, equal in height; one under the other on large text.
class _MiniRow extends StatelessWidget {
  const _MiniRow({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(1) > 1.2 && !paWide(context)) {
      return PaStack(gap: AppSpace.xs, children: children);
    }
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, w) in children.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.sm - AppBorder.focus), Expanded(child: w)],
      ]),
    );
  }
}

/// One fact of a course (Pa2 `.crs-facts`): its name over the value, on the well, no edge.
class _Fact extends StatelessWidget {
  const _Fact({required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
        decoration: BoxDecoration(color: context.colors.kit.well, borderRadius: BorderRadius.circular(AppRadius.control)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w800)),
        ]),
      );
}

/// A small figure on the well (Pa2 `.ov-mini`): the value large, its name under it.
class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: '$label $value',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
          decoration: BoxDecoration(
            color: c.kit.well,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: c.kit.line, width: AppBorder.hairline),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpace.xxs),
            Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
      ),
    );
  }
}

/// One course of the child that opens in place (Pa2 `.crs`): subject icon · title · teacher · ring; open: progress,
/// attendance, exams, classes attended and "Open the whole course".
class _CourseFold extends StatefulWidget {
  const _CourseFold({super.key, required this.course, required this.onOpen, this.teacher, this.tone, this.events = const [], this.open = false});
  final DlCourseBlock course;
  final String? teacher;

  /// The overview's word for this course (`strength | steady | focus`).
  final String? tone;
  final List<PaCourseEvent> events;
  final bool open;
  final VoidCallback onOpen;

  @override
  State<_CourseFold> createState() => _CourseFoldState();
}

class _CourseFoldState extends State<_CourseFold> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = widget.course;
    final p = b.progress ?? 0;
    String pct(double? v) => v == null ? '—' : appPercent(v.round());
    final head = InkWell(
      onTap: () => setState(() => _open = !_open),
      borderRadius: BorderRadius.circular(AppRadius.tile),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Row(children: [
            paIconBox(parentSubjectIcon(b.title), tone: c.kit.sparkFor(AppAreaScope.of(context)) ?? c.kit.warmTone),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                if ((widget.teacher ?? '').isNotEmpty)
                  Text(widget.teacher!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ]),
            ),
            const SizedBox(width: AppSpace.xs),
            // Pa2 hides the word on a phone
            if (widget.tone != null && paWide(context)) ...[
              AppStatusBadge(
                label: switch (widget.tone) {
                  'strength' => 'pa_course_tone_success'.tr,
                  'focus' => paT('تحتاج اهتمامًا', 'Needs attention'),
                  _ => paT('مستقرة', 'Steady'),
                },
                tone: switch (widget.tone) { 'strength' => AppTone.success, 'focus' => AppTone.warning, _ => AppTone.neutral },
              ),
              const SizedBox(width: AppSpace.sm),
            ],
            AppProgressRing(
              value: p / 100,
              tone: c.kit.sparkFor(AppAreaScope.of(context)) ?? c.kit.warmTone,
              size: AppDashSize.ringSm,
              stroke: AppSpace.xs - AppBorder.hairline,
              label: pct(b.progress),
              labelStyle: AppType.overline(context).copyWith(color: c.textDark, letterSpacing: 0),
              semanticLabel: pct(b.progress),
            ),
            const SizedBox(width: AppSpace.sm),
            Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: AppIconSize.md, color: c.kit.ink),
          ]),
        ),
      ),
    );
    return Semantics(
      expanded: _open,
      child: Container(
        decoration: BoxDecoration(
          color: _open ? c.cardBg : c.kit.well,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: _open ? AppAreaScope.of(context).tone.color.withValues(alpha: .35) : c.kit.line, width: AppBorder.hairline),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          head,
          AnimatedSize(
            duration: AppMotion.of(context).base,
            curve: AppMotion.curve,
            alignment: AlignmentDirectional.topCenter,
            child: !_open
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.sm),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      _MiniRow(children: [
                        _Fact(
                          value: b.held == 0 ? '—' : paFmt('pa_n_of_m', {'n': appNumber(b.attended), 'm': appNumber(b.held)}),
                          label: paT('الحصص', 'Classes'),
                        ),
                        _Fact(value: pct(b.attendance), label: 'pa_attendance'.tr),
                        _Fact(value: pct(b.examAvg), label: 'pa_exams'.tr),
                      ]),
                      if (widget.events.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.sm),
                        PaTimeline(events: widget.events),
                      ],
                      const SizedBox(height: AppSpace.xs),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: PaTextLink(
                          key: ValueKey('pa.child.course.open.${b.courseId}'),
                          label: 'pa_open_course'.tr,
                          onTap: widget.onOpen,
                        ),
                      ),
                    ]),
                  ),
          ),
        ]),
      ),
    );
  }
}

/// The child's teachers (Pa2 `.tch`): avatar · name · course, and a round message button on each.
class _TeachersCard extends StatelessWidget {
  const _TeachersCard({required this.childId, required this.childName, required this.teachers});
  final int childId;
  final String childName;
  final List<PulseTeacher> teachers;

  @override
  Widget build(BuildContext context) {
    final canMessage = parentMessageTeacherOn;
    return AppCard(
      title: 'pa_teachers'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final t in teachers)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
            child: Row(children: [
              PaKidAvatar(id: t.id, name: t.name, size: AppTouch.min - AppSpace.sm),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                  if (t.course.isNotEmpty) Text(t.course, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ]),
              ),
              if (canMessage)
                PaRoundIconButton(
                  key: ValueKey('pa.child.teacher.${t.id}.${t.courseId}'),
                  icon: Icons.chat_bubble_outline_rounded,
                  tooltip: '${'pa_message_teacher'.tr} · ${t.name}',
                  onPressed: () => showParentMessageTeacher(context, childId: childId, childName: childName, teachers: [t], courseId: t.courseId),
                ),
            ]),
          ),
      ]),
    );
  }
}

/// One course of the child (Pa2Kids `screen=course`).
class ParentChildCoursePage extends StatefulWidget {
  const ParentChildCoursePage({
    super.key,
    required this.childId,
    required this.childName,
    required this.course,
    this.subject,
    this.teachers = const [],
    this.activity,
    this.withdrawn = const [],
  });

  final int childId;
  final String childName;
  final DlCourseBlock course;

  /// The overview's line for this course (tone, teacher, the class's exam average), when the server sent one.
  final PulseSubject? subject;
  final List<PulseTeacher> teachers;

  /// What the child's page already read; null = this page reads it.
  final PaActivity? activity;

  /// The courses the child left (optional).
  final List<Map<String, dynamic>> withdrawn;

  @override
  State<ParentChildCoursePage> createState() => _ParentChildCoursePageState();
}

class _ParentChildCoursePageState extends State<ParentChildCoursePage> {
  late PaActivity? _activity = widget.activity;

  static const double _ring = 104;

  @override
  void initState() {
    super.initState();
    if (_activity == null) _load();
  }

  Future<void> _load() async {
    final a = await PaActivity.load(widget.childId);
    if (mounted && a != null) setState(() => _activity = a);
  }

  String _pct(double? v) => v == null ? '—' : appPercent(v.round());

  void _switch(int? id) {
    if (id == null || id == widget.childId) return;
    PaKids.maybeOf(context, listen: false)?.select(id);
    final next = paCarry(context, ParentChildPage(childId: id));
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => next));
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.course;
    final name = widget.childName;
    final first = name.split(' ').first;
    final wide = paWide(context);
    final x = b.parent;
    final teacher = widget.subject?.teacher;
    final mate = widget.teachers.where((t) => t.courseId == b.courseId).firstOrNull;
    final progress = b.progress ?? 0;
    final tone = progress >= 75 ? AppTone.success : (progress >= 50 ? AppTone.warning : AppTone.danger);
    final kit = context.colors.kit;
    final kitTone = tone == AppTone.success ? kit.ok : (tone == AppTone.warning ? kit.warn : kit.live);
    final homework = x['homework'] is Map ? x['homework'] as Map : null;
    final hero = PaHero(
      kicker: paFmt('pa_course_of', {'name': name}),
      plainKicker: true,
      title: b.title,
      subtitle: teacher == null ? null : paFmt('pa_with_teacher', {'name': teacher.name}),
      leading: PaKidAvatar(id: widget.childId, name: name, size: AppHero.leadingSize(wide)),
      stats: [
        PaHeroStat(valueFirst: true, label: 'pa_progress'.tr, value: _pct(b.progress)),
        PaHeroStat(valueFirst: true, label: 'pa_attendance'.tr, value: _pct(b.attendance)),
        PaHeroStat(valueFirst: true, label: 'pa_exam_avg'.tr, value: _pct(b.examAvg)),
        if (homework != null)
          PaHeroStat(
            valueFirst: true,
            label: paT('الواجبات', 'Homework'),
            value: paFmt('pa_n_of_m', {'n': appDigits('${homework['done'] ?? 0}'), 'm': appDigits('${homework['total'] ?? 0}')}),
          )
        else
          PaHeroStat(
            valueFirst: true,
            label: 'pa_sessions_attended'.tr,
            value: b.held == 0 ? '—' : paFmt('pa_n_of_m', {'n': appNumber(b.attended), 'm': appNumber(b.held)}),
          ),
      ],
    );
    final from = parentUtc(x['enrolled_at']), to = parentUtc(x['ends_at']);
    final dates = [
      if (from != null) paT('مشترك منذ ${AppTime.date(from)}', 'Since ${AppTime.date(from)}'),
      if (to != null) paT('تنتهي في ${AppTime.date(to)}', 'ends ${AppTime.date(to)}'),
    ].join(paT('، ', ', '));
    final big = AppProgressRing(
      value: progress / 100,
      size: _ring,
      stroke: AppSpace.xs,
      tone: kitTone,
      label: _pct(b.progress),
      labelStyle: AppType.headline(context).copyWith(fontWeight: FontWeight.w800),
      semanticLabel: _pct(b.progress),
    );
    final words = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      AppStatusBadge(label: 'pa_course_tone_${tone.name}'.tr, tone: tone),
      const SizedBox(height: AppSpace.xxs),
      Text(paFmt('pa_course_line', {'name': first, 'p': _pct(b.progress), 'course': b.title}), style: AppType.section(context)),
      if (dates.isNotEmpty) Text(dates, style: AppType.meta(context)),
    ]);
    final learner = AppCard(
      variant: AppCardVariant.tint,
      tone: kitTone,
      child: wide
          ? Row(children: [big, const SizedBox(width: AppSpace.lg - AppSpace.xxs), Expanded(child: words)])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [big, const SizedBox(height: AppSpace.lg - AppSpace.xxs), words]),
    );

    final events = _activity?.of(b.courseId) ?? const <PaCourseEvent>[];
    final journey = events.isEmpty
        ? null
        : AppCard(
            title: paT('المسيرة', 'The journey'),
            action: PaCardHint(appDigits(paT('آخر 4 أسابيع', 'Last 4 weeks'))),
            child: PaTimeline(events: events.take(8).toList(), tags: true),
          );
    // the exams the month's journey does not already show
    final seen = {for (final e in events) if (e.kind == PaEventKind.exam) e.title};
    final older = [for (final e in b.exams) if (!seen.contains(e.name)) e];
    final exams = older.isEmpty && events.isNotEmpty
        ? null
        : AppCard(
            title: 'pa_exams'.tr,
            child: older.isEmpty
                ? Text('pl_ov_no_marks'.tr, style: AppType.body(context))
                : PaStack(gap: AppSpace.sm, children: [
                    for (final e in older)
                      AppTile(
                        icon: e.passed == false ? Icons.close_rounded : Icons.check_rounded,
                        tone: e.passed == false ? kit.live : kit.ok,
                        title: e.name,
                        trailing: AppStatusBadge(label: _pct(e.best), tone: e.passed == false ? AppTone.danger : AppTone.success),
                      ),
                  ]),
          );

    double? avg(String k) => ParentChildMarksSection.classAvg(b, k);
    final rows = [
      ('pa_progress'.tr, b.progress, avg('progress')),
      ('pa_attendance'.tr, b.attendance, avg('attendance')),
      ('pa_exams'.tr, b.examAvg, avg('exam_avg') ?? widget.subject?.classAvg),
    ].where((r) => r.$2 != null && r.$3 != null).toList();
    final compare = rows.isEmpty
        ? null
        : AppCard(
            title: paT('مقارنة بالفصل', 'Against the class'),
            child: PaStack(gap: AppSpace.sm, children: [
              for (final r in rows)
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(r.$1, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700))),
                    const SizedBox(width: AppSpace.xs),
                    Expanded(
                      flex: 2,
                      child: Text(paT('$first ${_pct(r.$2)}، الفصل ${_pct(r.$3)}', '$first ${_pct(r.$2)}, class ${_pct(r.$3)}'),
                          textAlign: TextAlign.end, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                    ),
                  ]),
                  const SizedBox(height: AppSpace.xxs),
                  PaMarkerBar(value: r.$2!, marker: r.$3, color: (kit.sparkFor(AppAreaScope.of(context)) ?? kit.warmTone).color),
                ]),
              PaNote(icon: Icons.visibility_outlined, text: paT('متوسط الفصل فقط، دون بيانات أي طالب آخر.', 'The class average only, never another student.')),
            ]),
          );

    final left = widget.withdrawn.isEmpty
        ? null
        : AppCard(
            title: paT('دورات انسحب منها', 'Courses left'),
            child: PaStack(gap: AppSpace.sm, children: [
              for (final w in widget.withdrawn)
                Container(
                  padding: const EdgeInsets.all(AppSpace.md),
                  decoration: BoxDecoration(
                    color: kit.warmTone.tint,
                    borderRadius: BorderRadius.circular(AppRadius.tile),
                    border: Border.all(color: kit.warmTone.color.withValues(alpha: .25)),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('${w['name'] ?? ''}', style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
                    if (parentUtc(w['left_at']) case final DateTime at)
                      Text(paT('تاريخ الانسحاب: ${AppTime.date(at)}', 'Left on ${AppTime.date(at)}'), style: AppType.meta(context).copyWith(color: kit.warmTone.ink)),
                    if ('${w['reason'] ?? ''}'.isNotEmpty)
                      Text(paT('السبب: ${w['reason']}', 'Reason: ${w['reason']}'), style: AppType.meta(context).copyWith(color: kit.warmTone.ink)),
                  ]),
                ),
            ]),
          );

    final message = parentMessageTeacherOn && mate != null
        ? AppButton.secondary(
            key: const ValueKey('pa.course.message'),
            label: paT('راسل ${mate.name}', 'Message ${mate.name}'),
            expand: true,
            onPressed: () => showParentMessageTeacher(context, childId: widget.childId, childName: name, teachers: widget.teachers, courseId: b.courseId),
          )
        : null;
    return BasePage(
      appBar: ScreenAppBar(title: 'pa_course'.tr, actions: paBarTools(context), onRefresh: _load),
      child: Column(children: [
        PaSwitcherBand(showAll: false, selectedId: widget.childId, onSelect: _switch),
        Expanded(
          child: PaHeroPage(
            onRefresh: _load,
            hero: hero,
            body: PaColumns(
              start: [learner, ?journey, if (compare != null) ?exams],
              end: [?compare, if (compare == null) ?exams, ?left, ?message],
              startFlex: 2,
              endFlex: 1,
            ),
          ),
        ),
      ]),
    );
  }
}

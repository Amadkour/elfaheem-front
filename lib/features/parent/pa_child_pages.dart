// lib/features/parent/pa_child_pages.dart — one child's pages (Pa2Kids `screen=detail` and `screen=course`, phase 4).
//
//   ParentChildPage        the child: avatar · grade · name · linked since · View the report (hot) · Book a subject ·
//                          four figures (courses · progress · attendance · exams); then "Overview" (the status, one
//                          plain sentence, this week's active days / missed / homework due), the consent notice, the
//                          courses (each opens its page), Reports / Games / Quran / Nahw, the sign-in code of a
//                          child this parent created (pa_child_code.dart), and the panel "as your child sees it"
//                          (D-290, EntityNavigator)
//   ParentChildCoursePage  one course of the child: progress · attendance · average · exams, the big ring with one
//                          sentence, the exam list, Message the teacher
// Data: what the dashboard already holds (ParentLinkProvider: /parent/children + /profile, the overview's pulse);
// a page opened without the dashboard loads the children itself. The switcher on top moves to another child.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_navigator.dart';
import 'package:flutter_education_app/features/analytics/analytics_ui.dart' show anInsightSentence;
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart' show DlCourseBlock, DlProfile;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'pa_kit.dart';
import 'package:flutter_education_app/features/games/games_api.dart' show gamesOff;
import 'package:flutter_education_app/features/nahw/nahw_api.dart' show nahwOff;
import 'package:flutter_education_app/features/quran/quran_api.dart' show quranOff;
import 'parent_children_page.dart' show ParentChildFollowList, paGiveConsent;
import 'parent_consent.dart';
import 'parent_link_providers.dart';
import 'parent_message_teacher.dart';
import 'parent_overview.dart';
import 'parent_pulse.dart';
import 'parent_pulse_widgets.dart';
import 'parent_reports_page.dart';
import 'parent_widgets.dart';

/// Extra blocks other parts of the parent area add to a child's page (the sign-in code of a child this parent
/// created, the "book a subject" action); set once by the dashboard.
typedef PaChildExtra = Widget? Function(BuildContext context, Map<String, dynamic> child);

class ParentChildPage extends StatefulWidget {
  const ParentChildPage({super.key, required this.childId});

  final int childId;

  /// The child's sign-in code block (pa_child_code.dart sets it; null = none).
  static PaChildExtra? codeBlock;

  /// "Book a subject" for this child (the parent's booking entry sets it; null = not offered).
  static void Function(BuildContext context, int childId)? onBook;

  @override
  State<ParentChildPage> createState() => _ParentChildPageState();
}

class _ParentChildPageState extends State<ParentChildPage> {
  ParentLinkProvider? _own;

  @override
  void initState() {
    super.initState();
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
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => paRole(_carry(context, ParentChildPage(childId: id))),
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
      appBar: ScreenAppBar(title: name.split(' ').first, actions: paBarTools(context)),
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
      leading: PaKidAvatar(id: id, name: name, size: AppHero.leadingSize(wide)),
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
        PaHeroStat(label: 'pa_courses'.tr, value: pr == null ? (ov == null ? '—' : appDigits('${ov.courses}')) : appDigits('${pr.courses.length}')),
        PaHeroStat(label: 'pa_progress'.tr, value: pct(pr?.progress)),
        PaHeroStat(label: 'pa_attendance'.tr, value: pct(pr?.attendance ?? ov?.attendancePct30d?.toDouble())),
        PaHeroStat(label: 'pa_exams'.tr, value: pct(pr?.examAvg)),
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
              if (pulse != null) ...[
                const SizedBox(height: AppSpace.md),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: _MiniStat(value: appDigits('${pulse.week.activeDays}'), label: 'pa_active_days'.tr)),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(child: _MiniStat(value: appDigits('${pulse.week.missed + pulse.week.homeworkMissing}'), label: 'pa_missed'.tr)),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(child: _MiniStat(value: appDigits('${pulse.week.homeworkDueSoon}'), label: 'pa_hw_soon'.tr)),
                ]),
              ],
            ]),
          );

    void openCourse(DlCourseBlock b) => paPush<void>(
          context,
          ParentChildCoursePage(childId: id, childName: name, course: b, subject: _subject(pulse, b.courseId), teachers: pulse?.teachers ?? const []),
        );
    final courses = pr == null || pr.courses.isEmpty
        ? (loaded ? null : const AppListSkeleton(items: 2, padding: EdgeInsets.zero))
        : AppCard(
            title: 'pa_courses_title'.tr,
            action: Flexible(child: Text('pa_courses_hint'.tr, textAlign: TextAlign.end, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
            child: PaStack(gap: AppSpace.sm, children: [
              for (var i = 0; i < pr.courses.length; i++)
                _CourseFold(
                  key: ValueKey('pa.child.course.${pr.courses[i].courseId}'),
                  course: pr.courses[i],
                  teacher: _subject(pulse, pr.courses[i].courseId)?.teacher?.name,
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
    final canRevoke = !needsConsent && !(gamesOff() && quranOff() && nahwOff());
    final link = AppCard(
      title: 'pa_link_card'.tr,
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
          AppButton.ghost(
            key: ValueKey('pa.child.panel.$id'),
            label: 'pa_as_child_sees'.tr,
            icon: Icons.open_in_new_rounded,
            size: AppButtonSize.sm,
            onPressed: () => EntityNavigator.open(context, EntityRef(EntityKind.student, id, label: name)),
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
        end: [?follow, ?teachersCard, ?code, link],
        startFlex: 2,
        endFlex: 1,
      ),
    );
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
  const _CourseFold({super.key, required this.course, required this.onOpen, this.teacher, this.open = false});
  final DlCourseBlock course;
  final String? teacher;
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
    final tone = p >= 75 ? c.kit.ok : (p >= 50 ? c.kit.warn : c.kit.live);
    String pct(double? v) => v == null ? '—' : appDigits('${v.round()}%');
    final head = InkWell(
      onTap: () => setState(() => _open = !_open),
      borderRadius: BorderRadius.circular(AppRadius.tile),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Row(children: [
            AppIconBox(icon: parentSubjectIcon(b.title), tone: c.kit.warmTone),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                if ((widget.teacher ?? '').isNotEmpty)
                  Text(widget.teacher!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ]),
            ),
            const SizedBox(width: AppSpace.xs),
            AppProgressRing(value: p / 100, tone: tone, size: AppDashSize.ringSm, semanticLabel: pct(b.progress)),
            const SizedBox(width: AppSpace.xxs),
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
          border: Border.all(color: _open ? tone.color.withValues(alpha: .45) : c.kit.line, width: AppBorder.hairline),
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
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: _MiniStat(
                            value: b.held == 0 ? '—' : paFmt('pa_n_of_m', {'n': appDigits('${b.attended}'), 'm': appDigits('${b.held}')}),
                            label: 'pa_sessions_attended'.tr,
                          ),
                        ),
                        const SizedBox(width: AppSpace.xs),
                        Expanded(child: _MiniStat(value: pct(b.attendance), label: 'pa_attendance'.tr)),
                        const SizedBox(width: AppSpace.xs),
                        Expanded(child: _MiniStat(value: pct(b.examAvg), label: 'pa_exams'.tr)),
                      ]),
                      const SizedBox(height: AppSpace.xs),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: AppButton.ghost(
                          key: ValueKey('pa.child.course.open.${b.courseId}'),
                          label: 'pa_open_course'.tr,
                          size: AppButtonSize.sm,
                          onPressed: widget.onOpen,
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

Widget _carry(BuildContext context, Widget page) {
  final providers = <ChangeNotifierProvider>[];
  void add<P extends ChangeNotifier>() {
    try {
      providers.add(ChangeNotifierProvider<P>.value(value: context.read<P>()));
    } on ProviderNotFoundException {
      // not there
    }
  }

  add<PaKids>();
  add<ParentLinkProvider>();
  add<ParentOverviewProvider>();
  return providers.isEmpty ? page : MultiProvider(providers: providers, child: page);
}

/// One course of the child (Pa2Kids `screen=course`).
class ParentChildCoursePage extends StatelessWidget {
  const ParentChildCoursePage({
    super.key,
    required this.childId,
    required this.childName,
    required this.course,
    this.subject,
    this.teachers = const [],
  });

  final int childId;
  final String childName;
  final DlCourseBlock course;

  /// The overview's line for this course (tone, teacher), when the server sent one.
  final PulseSubject? subject;
  final List<PulseTeacher> teachers;

  @override
  Widget build(BuildContext context) {
    final b = course;
    final first = childName.split(' ').first;
    final wide = paWide(context);
    final teacher = subject?.teacher;
    String pct(double? v) => v == null ? '—' : appDigits('${v.round()}%');
    final progress = b.progress ?? 0;
    final tone = progress >= 75 ? AppTone.success : (progress >= 50 ? AppTone.warning : AppTone.danger);
    final canMessage = parentMessageTeacherOn && teachers.any((t) => t.courseId == b.courseId);
    final hero = PaHero(
      kicker: paFmt('pa_course_of', {'name': childName}),
      plainKicker: true,
      title: b.title,
      subtitle: teacher == null ? null : paFmt('pa_with_teacher', {'name': teacher.name}),
      leading: PaKidAvatar(id: childId, name: childName, size: AppHero.leadingSize(wide)),
      actions: [
        if (canMessage)
          AppButton.secondary(
            label: 'pa_message_teacher'.tr,
            icon: Icons.chat_bubble_outline_rounded,
            expand: !wide,
            onPressed: () => showParentMessageTeacher(context, childId: childId, childName: childName, teachers: teachers, courseId: b.courseId),
          ),
      ],
      stats: [
        AppHeroStat(label: 'pa_progress'.tr, value: pct(b.progress)),
        AppHeroStat(label: 'pa_attendance'.tr, value: pct(b.attendance)),
        AppHeroStat(label: 'pa_exam_avg'.tr, value: pct(b.examAvg)),
        AppHeroStat(
          label: 'pa_sessions_attended'.tr,
          value: b.held == 0 ? '—' : paFmt('pa_n_of_m', {'n': appDigits('${b.attended}'), 'm': appDigits('${b.held}')}),
        ),
      ],
    );
    return BasePage(
      appBar: ScreenAppBar(title: 'pa_course'.tr, actions: paBarTools(context)),
      child: PaHeroPage(
        hero: hero,
        body: PaColumns(
          start: [
            AppCard(
              variant: AppCardVariant.tint,
              tone: context.colors.kit.ok,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                AppProgressRing(value: progress / 100, size: AppDashSize.ring * 1.6, stroke: AppSpace.xs, semanticLabel: pct(b.progress)),
                const SizedBox(height: AppSpace.sm),
                AppStatusBadge(label: 'pa_course_tone_${tone.name}'.tr, tone: tone),
                const SizedBox(height: AppSpace.xs),
                Text(paFmt('pa_course_line', {'name': first, 'p': pct(b.progress), 'course': b.title}), style: AppType.section(context)),
              ]),
            ),
          ],
          end: [
            AppCard(
              title: 'pa_exams'.tr,
              child: b.exams.isEmpty
                  ? Text('pl_ov_no_marks'.tr, style: AppType.body(context))
                  : PaStack(gap: AppSpace.sm, children: [
                      for (final e in b.exams)
                        AppTile(
                          icon: e.passed == false ? Icons.close_rounded : Icons.check_rounded,
                          tone: e.passed == false ? context.colors.kit.live : context.colors.kit.ok,
                          title: e.name,
                          trailing: AppStatusBadge(label: pct(e.best), tone: e.passed == false ? AppTone.danger : AppTone.success),
                        ),
                    ]),
            ),
          ],
        ),
      ),
    );
  }
}


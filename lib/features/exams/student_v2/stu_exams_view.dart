// The student's exams as a page body, plain values (exams redesign S01): what is open · Upcoming / Finished with the
// course filter · the two latest results. My exams (my_exams_screen.dart) and a course's Exams tab
// (engine_exams_section.dart) draw it; My exams opens on [StuExamsHero], the page's full-bleed hero (D-2860).
// Tests: test/ui/stu_exams_v2_layout_test.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

import 'stu_exam_cards.dart';
import 'stu_exams_logic.dart';

/// A sitting kept on this phone ([StuExamsView.waiting]).
typedef StuWaiting = ({int examId, String title, bool finished});

class StuExamsView extends StatefulWidget {
  const StuExamsView({
    super.key,
    required this.exams,
    required this.now,
    this.courses = const {},
    this.waiting = const [],
    this.saved = const {},
    this.filter = true,
    this.onOpen,
    this.onResult,
    this.onCheck,
    this.onDownload,
    this.onWaiting,
  });

  final List<StuExam> exams;
  final DateTime now;
  final Map<int, StuCourse> courses;
  final List<StuWaiting> waiting;

  /// Exams whose offline copy is on this phone.
  final Set<int> saved;

  /// The course filter (the whole list; one course's tab has none, and names no course).
  final bool filter;

  final ValueChanged<StuExam>? onOpen, onResult, onCheck;

  /// Null: this device keeps no exams.
  final Future<void> Function(StuExam e)? onDownload;
  final ValueChanged<StuWaiting>? onWaiting;

  @override
  State<StuExamsView> createState() => _StuExamsViewState();
}

class _StuExamsViewState extends State<StuExamsView> {
  /// Null: the tab with something in it.
  int? _tab;

  /// Null: every course; [_outside]: the exams of no course.
  int? _course;
  static const _outside = -1;

  /// The exam's own row names its course and teacher; [StuExamsView.courses] fills what an older server leaves out.
  StuCourse? _courseOf(StuExam e) {
    if (!widget.filter || e.courseId == null) return null;
    final mine = widget.courses[e.courseId], name = e.courseName(AppConfig.lang);
    final title = name.isNotEmpty ? name : mine?.title ?? '', teacher = e.teacher.isNotEmpty ? e.teacher : mine?.teacher ?? '';
    return title.isEmpty && teacher.isEmpty ? null : (title: title, teacher: teacher);
  }

  List<StuExam> get _shown => switch (_course) {
        null => widget.exams,
        _outside => [for (final e in widget.exams) if (e.courseId == null) e],
        final id => [for (final e in widget.exams) if (e.courseId == id) e],
      };

  Widget? _filterField() {
    if (!widget.filter) return null;
    final names = {for (final e in widget.exams) if ((_courseOf(e)?.title ?? '').isNotEmpty) e.courseId!: _courseOf(e)!.title};
    final outside = widget.exams.any((e) => e.courseId == null);
    if (names.length + (outside ? 1 : 0) < 2) return null;
    DropdownMenuItem<int?> item(int? v, String text) =>
        DropdownMenuItem(value: v, child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis));
    return SizedBox(
      width: AppWidth.chip,
      child: AppDropdown<int?>(
        key: const ValueKey('stu.exams.course'),
        value: _course,
        decoration: InputDecoration(hintText: xw('xw_p8_all_courses'), isDense: true),
        items: [
          item(null, xw('xw_p8_all_courses')),
          for (final MapEntry(key: id, value: name) in names.entries) item(id, name),
          if (outside) item(_outside, xw('xw_p8_other')),
        ],
        onChanged: (v) => setState(() => _course = v),
      ),
    );
  }

  Widget _result(StuExam e) => StuResultCard(
        key: ValueKey('stu.exam.${e.key}'),
        exam: e,
        now: widget.now,
        course: _courseOf(e),
        onOpen: e.last == null || widget.onResult == null ? null : () => widget.onResult!(e),
        onRetry: e.last != null && e.startable(widget.now) && widget.onOpen != null ? () => widget.onOpen!(e) : null,
      );

  List<Widget> _pairs(List<StuExam> list, bool wide) => [
        if (wide)
          for (var i = 0; i < list.length; i += 2)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _result(list[i])),
              AppSpace.gapMd,
              Expanded(child: i + 1 < list.length ? _result(list[i + 1]) : const SizedBox.shrink()),
            ])
        else
          for (final e in list) _result(e),
      ];

  @override
  Widget build(BuildContext context) {
    final now = widget.now;
    final g = StuExamGroups.of(_shown, now);
    final tab = _tab ?? (g.upcoming.isEmpty && g.finished.isNotEmpty ? 1 : 0);
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= kStuExamsWideFrom;
      final gap = wide ? AppSpace.gapMd : AppSpace.gapSm;
      List<Widget> spaced(List<Widget> l) => [
            for (final (i, w) in l.indexed) ...[if (i > 0) gap, w],
          ];
      final cards = <Widget>[
        for (final w in widget.waiting)
          StuWaitingCard(title: w.title, finished: w.finished, onTap: () => widget.onWaiting?.call(w)),
        for (final e in g.open)
          StuOpenCard(
              key: ValueKey('stu.exam.${e.key}'),
              exam: e,
              now: now,
              course: _courseOf(e),
              saved: widget.saved.contains(e.id),
              onOpen: widget.onOpen == null ? null : () => widget.onOpen!(e)),
      ];
      final list = tab == 0
          ? [
              if (g.upcoming.isEmpty) _Nothing(xw('xw_p8_empty_upcoming')),
              for (final e in g.upcoming)
                StuUpcomingCard(
                  key: ValueKey('stu.exam.${e.key}'),
                  exam: e,
                  now: now,
                  course: _courseOf(e),
                  saved: widget.saved.contains(e.id),
                  // a paper exam or a timetable row has nothing to open
                  onTap: !e.engine || e.paper || widget.onOpen == null ? null : () => widget.onOpen!(e),
                  onCheck: e.brief.deviceCheck && widget.onCheck != null ? () => widget.onCheck!(e) : null,
                  onDownload: e.offline && widget.onDownload != null ? () => widget.onDownload!(e) : null,
                ),
            ]
          : [
              if (g.finished.isEmpty) _Nothing(xw('xw_p8_empty_finished')),
              ..._pairs(g.finished, wide),
            ];
      final latest = tab == 0 ? g.withResults.take(2).toList() : const <StuExam>[];
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        ...spaced(cards),
        if (widget.exams.isEmpty && cards.isEmpty)
          AppEmpty(icon: Icons.assignment_outlined, title: xw('xw_p8_empty_title'), message: xw('xw_p8_empty_line'))
        else ...[
          if (cards.isNotEmpty) AppSpace.gapLg,
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xs,
            children: [
              AppTabs(
                key: const ValueKey('stu.exams.tabs'),
                hug: true,
                items: [
                  AppTabItem(xwFill('xw_p8_upcoming', {'n': appDigits('${g.upcoming.length}')})),
                  AppTabItem(xwFill('xw_p8_finished', {'n': appDigits('${g.finished.length}')})),
                ],
                index: tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              ?_filterField(),
            ],
          ),
          AppSpace.gapMd,
          ...spaced(list),
          if (latest.isNotEmpty) ...[
            AppSpace.gapLg,
            Row(children: [
              Expanded(child: Semantics(header: true, child: Text(xw('xw_p8_last_results'), style: AppType.section(context)))),
              AppButton.link(
                  key: const ValueKey('stu.exams.all_finished'),
                  label: xw('xw_p8_all_finished'),
                  onPressed: () => setState(() => _tab = 1)),
            ]),
            AppSpace.gapXs,
            ...spaced(_pairs(latest, wide)),
          ],
        ],
      ]);
    });
  }
}

/// My exams' head (S01, D-2860): the full-bleed hero with the kicker («بالتوفيق يا مريم») and the sentence of the day
/// («لديك اختبار مفتوح الآن، و٢ هذا الأسبوع»); while [exams] is null (loading) the page's name. [headAction] sits at
/// the end of the title row (the refresh).
class StuExamsHero extends StatelessWidget {
  const StuExamsHero({super.key, required this.exams, required this.now, this.kicker, this.headAction, this.overlap = false});

  final List<StuExam>? exams;
  final DateTime now;
  final String? kicker;
  final Widget? headAction;

  /// Leave the bottom room a riding card needs (inside [AppHeroOverlap]).
  final bool overlap;

  /// The sentence of the day for [exams].
  static String titleOf(List<StuExam> exams, DateTime now) {
    final g = StuExamGroups.of(exams, now);
    final week = g.withinWeek(now);
    return [
      g.open.isEmpty ? xw('xw_p8_head_none') : xwCount(g.open.length, 'xw_p8_head_open'),
      if (week > 0) xwCount(week, 'xw_p8_head_week'),
    ].join(AppConfig.lang == 'ar' ? '، ' : ', ');
  }

  @override
  Widget build(BuildContext context) {
    final list = exams;
    return AppHero(
      key: const ValueKey('stu.exams.hero'),
      kicker: (kicker ?? '').isEmpty ? null : kicker,
      title: list == null ? xw('xw_p8_title') : titleOf(list, now),
      headAction: headAction,
      overlap: overlap,
      wipe: false,
    );
  }
}

class _Nothing extends StatelessWidget {
  const _Nothing(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
        child: Text(text, textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: context.colors.textMedium)),
      );
}

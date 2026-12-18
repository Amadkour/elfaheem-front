// The Exam Hub's drawing (D-350, made plain by D-700 – D-703). Plain values only, so the layout harness pumps every
// piece:
//
//   HubAttentionCards    "Needs you now": one card per thing the teacher owes, only when its count is above 0, each
//                        with its one way in
//   HubListToolbar       the three stage tabs (Drafts / Running / Finished), the search, the course and one Filter
//   HubExamTile          one exam: its name and course, how it is sat in words, one plain sentence, ONE next step, ⋯
//   HubExamDetail        the selected exam as a step tracker: Questions · Send or print · Grading · Results, the
//                        current step's button primary, everything else quiet links
//   HubNotEndedBody · HubNoDegreesBody          the two "before you go on" sheets
//   ExamHubBody          the page below the header: cards, then the list (beside the detail on a wide window)
//
// The decisions are in `hub_logic.dart`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, t;
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/exam_all_screen.dart' show allExamTypeIcon;
import 'package:flutter_education_app/features/exams/exam_run_control.dart' show ExamRunControlView, ExamRunState, PausedExamBanner;
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report_screen.dart' show openProctorReport;
import 'package:flutter_education_app/features/exams/shared/exam_courses_drawer.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show SharedCourse, examSharedCoursesOn, sharedCoursesCount;
import 'package:flutter_education_app/features/exams/hub/create/exam_invites.dart' show openExamStudentsSheet;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2HeroScroll;
import 'tea_sections.dart';

/// From this width the page is a list beside the selected exam's details.
const hubSplitFrom = 1040.0;

/// The detail card's width beside the list.
const _detailSide = 360.0;

/// The AppReveal group of the hub's one entrance: played once per visit, never again on a tab switch.
const _revealGroup = 'exam.hub';

IconData hubActionIcon(HubAction a) => switch (a) {
      HubAction.edit => Icons.edit_outlined,
      HubAction.deliver => Icons.print_rounded,
      HubAction.results => Icons.fact_check_outlined,
      HubAction.publish => Icons.send_rounded,
      HubAction.paper => Icons.description_outlined,
      HubAction.correct => Icons.task_alt_rounded,
      HubAction.getResult => Icons.insights_rounded,
      HubAction.addDegrees => Icons.playlist_add_rounded,
      HubAction.importDegrees => Icons.upload_file_rounded,
      HubAction.revision => Icons.compare_arrows_rounded,
      HubAction.duplicate => Icons.content_copy_rounded,
      HubAction.settings => Icons.tune_rounded,
      HubAction.stop => Icons.stop_circle_outlined,
      HubAction.resume => Icons.play_arrow_rounded,
      HubAction.reopen => Icons.lock_open_rounded,
      HubAction.preview => Icons.visibility_outlined,
      HubAction.sendKey => Icons.mark_email_read_outlined,
    };

/// "Mathematics · Online": where the exam belongs and how it is sat, to tell two exams of the same name apart.
String hubWhereText(AllExam e, {String? course, String? org}) => [
      if (course != null && course.isNotEmpty) course else if (e.courseId == null) t('بدون مقرر', 'No course'),
      if (org != null && org.isNotEmpty) org,
      hubTypeLabel(e.type),
    ].join(' · ');

// ═══════════════════════════════════════ needs you now ═════════════════════════════════════════════════════════════

KitTone _attentionTone(BuildContext context, HubAttentionKind k) {
  final kit = context.colors.kit;
  return switch (k) {
    HubAttentionKind.locked => kit.error,
    HubAttentionKind.toCorrect => AppAreaScope.of(context).tone,
    HubAttentionKind.inCorrection => kit.warn,
    HubAttentionKind.unpublished => kit.error,
    HubAttentionKind.drafts => kit.primaryTone,
  };
}

/// The card's short name (Tea2Exams "Needs you now").
String _attentionTitle(HubAttentionKind k) => switch (k) {
      HubAttentionKind.locked => t('طلاب ينتظرون تفتح لهم الاختبار', 'Students waiting to be let back in'),
      HubAttentionKind.toCorrect => t('تنتظر التصحيح', 'Waiting to be graded'),
      HubAttentionKind.inCorrection => t('تصحيح لم يكتمل', 'Grading not finished'),
      HubAttentionKind.unpublished => t('نتائج لم تُنشر', 'Results not out'),
      HubAttentionKind.drafts => t('مسودات لم تكتمل', 'Unfinished drafts'),
    };

/// "Needs you now" (Tea2Exams): a card per thing the teacher owes, most urgent first, two to a row on a phone and
/// side by side on a wide page, each with its tone on the top edge, the count large, the short name and the sentence.
/// Nothing owed: nothing drawn.
class HubAttentionCards extends StatelessWidget {
  const HubAttentionCards({super.key, required this.items, required this.onTap, this.active, this.lineOf});
  final List<HubAttention> items;
  final ValueChanged<HubAttentionKind> onTap;

  /// The second line of a card (the exam it stands for); null: the plain sentence.
  final String Function(HubAttentionKind)? lineOf;

  /// The card whose exams the list shows now (outlined).
  final HubAttentionKind? active;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 600;
      final cards = [
        for (final a in items) _AttentionCard(key: ValueKey('exam.hub.attention.${a.kind.name}'), item: a, line: lineOf?.call(a.kind), active: a.kind == active, onTap: () => onTap(a.kind)),
      ];
      // two to a row on a phone; on a wide page side by side while each keeps room, rows balanced (4 → 2 + 2 when narrow)
      final room = wide ? (box.maxWidth / 220).floor().clamp(1, 4) : 2;
      final rows = (cards.length / room).ceil();
      final perRow = (cards.length / rows).ceil();
      return Column(key: const ValueKey('exam.hub.attention'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        // the label sits on the hero's bleed on a wide page; a phone shows the cards alone
        if (wide) ...[
          Semantics(header: true, child: Text(t('يحتاجك الآن', 'Needs you now'), style: AppType.tileTitle(context).copyWith(color: c.onHero, fontSize: AppSpace.md, fontWeight: FontWeight.w700))),
          AppSpace.gapSm,
        ],
        for (var r = 0; r < cards.length; r += perRow) ...[
          if (r > 0) SizedBox(height: teaGap(context)),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var k = 0; k < perRow; k++) ...[
                if (k > 0) SizedBox(width: teaGap(context)),
                Expanded(child: r + k < cards.length ? cards[r + k] : const SizedBox.shrink()),
              ],
            ]),
          ),
        ],
      ]);
    });
  }
}

/// One thing the teacher owes: the tone on the top edge, the count large in the tone's ink, the short name and the
/// plain sentence with its way in.
class _AttentionCard extends StatelessWidget {
  const _AttentionCard({super.key, required this.item, required this.onTap, this.active = false, this.line});
  final HubAttention item;
  final VoidCallback onTap;
  final bool active;
  final String? line;

  static const double _edge = 4, _figure = 26;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = _attentionTone(context, item.kind);
    final text = hubAttentionText(item);
    final action = hubAttentionAction(item.kind);
    final radius = BorderRadius.circular(AppRadius.sheet);
    return Semantics(
      button: true,
      label: '${item.count} ${_attentionTitle(item.kind)}. $text. $action',
      selected: active,
      excludeSemantics: true,
      child: AppPressScale(
        child: Container(
          foregroundDecoration: active ? BoxDecoration(border: Border.all(color: tone.color, width: AppBorder.focus), borderRadius: radius) : null,
          // the tone shows past the card's curve as its top edge
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: AppShadow.card(context),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tone.color, tone.color, c.cardBg, c.cardBg], stops: const [0, .5, .5, 1]),
          ),
          padding: const EdgeInsets.only(top: _edge),
          child: Material(
            color: c.cardBg,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: AppSpace.card,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(appNumber(item.count),
                      style: AppType.figure(context).copyWith(color: appInkOn(context, tone.color, c.cardBg), fontSize: _figure, fontWeight: FontWeight.w700, height: 1.4)),
                  const SizedBox(height: AppSpace.xxs),
                  Text(_attentionTitle(item.kind), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: AppSpace.xxs),
                  Text(line ?? text, maxLines: line == null ? 2 : 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════ the list toolbar ══════════════════════════════════════════════════════════

/// The stage tabs, then the search, the course and one Filter (how students sit it).
class HubListToolbar extends StatelessWidget {
  const HubListToolbar({
    super.key,
    required this.data,
    required this.stage,
    required this.counts,
    required this.filter,
    required this.onStage,
    required this.onFilter,
    this.focus,
    this.searchController,
    this.onClearFocus,
  });

  final AllExamsData data;
  final HubStage stage;
  final Map<HubStage, int> counts;
  final AllExamsFilter filter;
  final ValueChanged<HubStage> onStage;
  final ValueChanged<AllExamsFilter> onFilter;

  /// An attention card narrowed the list: its "Showing" line stands in for the tabs.
  final HubAttentionKind? focus;
  final VoidCallback? onClearFocus;
  final TextEditingController? searchController;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final courses = data.coursesWithExams;
    final picked = filter.courseId == null
        ? null
        : filter.courseId == AllExamsFilter.noCourse
            ? t('بدون مقرر', 'Without a course')
            : courses.where((x) => x.$1 == filter.courseId).firstOrNull?.$2;
    final course = courses.length < 2 && !data.anyWithoutCourse
        ? null
        : _ChipMenu<int>(
            key: const ValueKey('exam.hub.course'),
            icon: Icons.menu_book_outlined,
            label: picked ?? t('كل المقررات', 'All courses'),
            selected: picked != null,
            value: filter.courseId ?? 0,
            items: [
              (0, t('كل المقررات', 'All courses')),
              ...courses,
              if (data.anyWithoutCourse) (AllExamsFilter.noCourse, t('بدون مقرر', 'Without a course')),
            ],
            onPick: (v) => onFilter(filter.copyWith(courseId: v == 0 ? null : v)),
          );
    final search = AppSearchField(
      key: const ValueKey('exam.hub.search'),
      controller: searchController,
      hint: t('ابحث باسم الاختبار أو المقرر', 'Search by exam or course name'),
      onChanged: (v) => onFilter(filter.copyWith(query: v)),
    );
    final how = AppChip(
      key: const ValueKey('exam.hub.filter'),
      label: filter.type == null ? t('كيف يؤدونه', 'How they sit it') : hubTypeLabel(filter.type!),
      icon: Icons.filter_alt_outlined,
      selected: filter.type != null,
      onTap: () => showHubFilterSheet(context, filter: filter, onFilter: onFilter),
    );
    // an attention card's list stands in for the tabs until "Show all"
    final head = focus == null
        ? AppTabs(
            key: const ValueKey('exam.hub.stages'),
            expand: true,
            items: [for (final s in HubStage.values) AppTabItem((counts[s] ?? 0) > 0 ? '${hubStageLabel(s)} ${appNumber(counts[s]!)}' : hubStageLabel(s))],
            index: stage.index,
            onChanged: (i) => onStage(HubStage.values[i]),
          )
        : Row(key: const ValueKey('exam.hub.focus'), children: [
            Icon(Icons.filter_alt_outlined, size: AppIconSize.sm, color: c.textMedium),
            const SizedBox(width: AppSpace.xxs),
            Expanded(
              child: Text(teaDigits('${t('المعروض', 'Showing')}: ${hubFocusLabel(focus!)}'),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
            ),
            AppButton.ghost(
              key: const ValueKey('exam.hub.focus.clear'),
              label: t('اعرض الكل', 'Show all'),
              icon: Icons.close_rounded,
              size: AppButtonSize.sm,
              onPressed: onClearFocus,
            ),
          ]);
    return LayoutBuilder(builder: (context, box) {
      final narrow = box.maxWidth < 560;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        head,
        AppSpace.gapSm,
        if (narrow) ...[
          search,
          AppSpace.gapXs,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [?course, how]),
        ] else
          Row(children: [
            Expanded(child: search),
            if (course != null) ...[AppSpace.gapXs, ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * .3), child: course)],
            AppSpace.gapXs,
            how,
          ]),
      ]);
    });
  }
}

/// A chip that opens its choices as a menu under it.
class _ChipMenu<T> extends StatelessWidget {
  const _ChipMenu({super.key, required this.icon, required this.label, required this.selected, required this.value, required this.items, required this.onPick});
  final IconData icon;
  final String label;
  final bool selected;
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onPick;

  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
        tooltip: label,
        initialValue: value,
        position: PopupMenuPosition.under,
        onSelected: onPick,
        itemBuilder: (_) => [for (final x in items) PopupMenuItem<T>(value: x.$1, child: Text(x.$2, style: AppType.row(context)))],
        child: IgnorePointer(child: AppChip(icon: icon, label: label, selected: selected, onTap: () {})),
      );
}

/// The one Filter: how students sit the exam. Each choice applies at once.
Future<void> showHubFilterSheet(BuildContext context, {required AllExamsFilter filter, required ValueChanged<AllExamsFilter> onFilter}) {
  var current = filter;
  return showAppSheet<void>(
    context,
    (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => AppSheetContent(tone: AppTone.neutral, icon: Icons.tune_rounded, title: t('تصفية', 'Filter'), children: [
        HubFilterBody(
          type: current.type,
          onType: (k) {
            current = current.copyWith(type: k);
            setSheet(() {});
            onFilter(current);
          },
          onDone: () => Navigator.pop(ctx),
        ),
      ]),
    ),
  );
}

/// The Filter sheet's body (plain values).
class HubFilterBody extends StatelessWidget {
  const HubFilterBody({super.key, required this.type, required this.onType, required this.onDone});
  final AllExamType? type;
  final ValueChanged<AllExamType?> onType;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(t('كيف يؤدي الطلاب الاختبار', 'How students sit the exam'), style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600)),
      AppSpace.gapXs,
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppChoiceChip(label: t('كل الأنواع', 'All kinds'), selected: type == null, onTap: () => onType(null)),
        for (final k in AllExamType.values)
          AppChoiceChip(label: hubTypeLabel(k), icon: allExamTypeIcon(k), selected: type == k, onTap: () => onType(type == k ? null : k)),
      ]),
      AppSpace.gapLg,
      AppButton.primary(label: t('تم', 'Done'), expand: true, onPressed: onDone),
    ]);
  }
}

// ═══════════════════════════════════════ one exam ══════════════════════════════════════════════════════════════════

/// The tone of how an exam is sat: online the area's, on paper the warm one, a file the yellow one.
KitTone hubTypeTone(BuildContext context, AllExamType k) {
  final kit = context.colors.kit;
  return switch (k) {
    AllExamType.online => AppAreaScope.of(context).tone,
    AllExamType.paper => kit.warmTone,
    AllExamType.file => kit.accent(AppAccent.sun),
  };
}

class _ExamMenu extends StatelessWidget {
  const _ExamMenu({required this.actions, required this.onAction, this.onCourses, this.onStudents});
  final List<HubAction> actions;
  final ValueChanged<HubAction> onAction;

  /// «الدورات» (shared exam): its own item at the end; null = not offered.
  final VoidCallback? onCourses;

  /// «إضافة طلاب» (a "specific students" exam, D-2463); null = not offered.
  final VoidCallback? onStudents;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopupMenuButton<Object>(
      tooltip: t('إجراءات أخرى', 'More actions'),
      padding: EdgeInsets.zero,
      icon: TeaRound.face(context, Icons.more_horiz_rounded),
      onSelected: (a) => a is HubAction ? onAction(a) : (a == 'students' ? onStudents?.call() : onCourses?.call()),
      itemBuilder: (_) => [
        if (onStudents != null)
          PopupMenuItem<Object>(
            key: const ValueKey('exam.hub.students'),
            value: 'students',
            child: Row(children: [
              Icon(Icons.person_add_alt_1_outlined, size: AppIconSize.sm, color: c.textMedium),
              AppSpace.gapSm,
              Flexible(child: Text(t('إضافة طلاب', 'Add students'), style: AppType.row(context))),
            ]),
          ),
        if (onCourses != null)
          PopupMenuItem<Object>(
            key: const ValueKey('exam.hub.courses'),
            value: 'courses',
            child: Row(children: [
              Icon(Icons.hub_outlined, size: AppIconSize.sm, color: c.textMedium),
              AppSpace.gapSm,
              Flexible(child: Text(t('الدورات', 'Courses'), style: AppType.row(context))),
            ]),
          ),
        for (final a in actions)
          PopupMenuItem<Object>(
            value: a,
            child: Row(children: [
              Icon(hubActionIcon(a), size: AppIconSize.sm, color: c.textMedium),
              AppSpace.gapSm,
              Flexible(child: Text(hubActionLabel(a), style: AppType.row(context))),
            ]),
          ),
      ],
    );
  }
}

/// One exam in the list: name and course, how it is sat, one sentence, ONE next step, and ⋯ for the rest. The button
/// sits at the end when there is room, under the sentence on a phone.
class HubExamTile extends StatelessWidget {
  const HubExamTile({super.key, required this.exam, this.course, this.org, this.busy = false, this.selected = false, required this.onAction, this.onOpen, this.now, this.onCourses, this.onStudents});
  final AllExam exam;
  final String? course, org;
  final bool busy, selected;
  final ValueChanged<HubAction> onAction;

  /// The «الدورات» menu item of a shareable exam (null: not offered).
  final VoidCallback? onCourses;

  /// A tap on the exam itself: shows its details (beside the list, or as its own page on a phone).
  final VoidCallback? onOpen;
  final DateTime? now;
  final VoidCallback? onStudents;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = exam;
    final next = hubNextStep(e, now: now);
    final more = hubMenuActions(e, now: now);
    final menu = more.isNotEmpty || onCourses != null || onStudents != null;
    final set = AppAreaScope.of(context);
    // what the teacher owes stands out, a look at something settled stays quiet
    final mood = hubMoodOf(e, now: now);
    final owed = hubStageOf(e, now: now) == HubStage.finished && (mood == HubMood.todo || mood == HubMood.waiting);
    final quiet = hubStageOf(e, now: now) == HubStage.finished && !owed;
    Widget button({bool expand = false}) {
      final key = ValueKey('exam.hub.next.${e.id}');
      final label = hubNextLabel(e, now: now);
      final tap = busy ? null : () => onAction(next);
      if (owed) return AppButton.hot(key: key, label: label, size: AppButtonSize.sm, busy: busy, expand: expand, onPressed: tap);
      if (quiet) return AppButton.secondary(key: key, label: label, size: AppButtonSize.sm, busy: busy, expand: expand, onPressed: tap);
      return AppButton.primary(key: key, label: label, size: AppButtonSize.sm, busy: busy, expand: expand, onPressed: tap);
    }

    final where = [
      if ((course ?? '').isNotEmpty) course! else if (e.courseId == null) t('بدون مقرر', 'No course'),
      if ((org ?? '').isNotEmpty) org!,
    ].join(' · ');
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(e.displayTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: AppSpace.xxs),
      Row(children: [
        TeaTag(hubTypeLabel(e.type), tone: hubTypeTone(context, e.type)),
        if (where.isNotEmpty) ...[
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(where, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
        ],
        if (e.shared && examSharedCoursesOn()) ...[
          const SizedBox(width: AppSpace.xs),
          Flexible(child: AppStatusBadge(key: ValueKey('exam.hub.shared.${e.id}'), label: sharedCoursesCount(e.courseCount), tone: AppTone.brand, icon: Icons.hub_outlined, dense: true)),
        ],
      ]),
      const SizedBox(height: AppSpace.xxs),
      Text(hubStatusText(e, now: now), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
    ]);
    final radius = BorderRadius.circular(AppRadius.tile);
    return LayoutBuilder(builder: (context, box) {
      final inline = box.maxWidth >= 560;
      return Container(
        key: ValueKey('exam.hub.card.${e.id}'),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: radius,
          gradient: selected
              ? LinearGradient(begin: AlignmentDirectional.topEnd, end: AlignmentDirectional.bottomStart, colors: [Color.lerp(c.cardBg, set.tint, .5)!, c.cardBg])
              : null,
          border: Border.all(color: selected ? set.a : c.kit.line, width: AppBorder.strong),
          boxShadow: selected ? teaGlow(set.a) : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.sm + AppSpace.hair),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  AppIconBox(icon: allExamTypeIcon(e.type), tone: hubTypeTone(context, e.type)),
                  AppSpace.gapSm,
                  Expanded(child: text),
                  if (inline) ...[AppSpace.gapSm, button(), if (menu) _ExamMenu(actions: more, onAction: onAction, onCourses: onCourses, onStudents: onStudents)],
                ]),
                if (!inline) ...[
                  AppSpace.gapSm,
                  Row(children: [Expanded(child: button(expand: true)), if (menu) _ExamMenu(actions: more, onAction: onAction, onCourses: onCourses, onStudents: onStudents)]),
                ],
              ]),
            ),
          ),
        ),
      );
    });
  }
}

// ═══════════════════════════════════════ the detail: a step tracker ════════════════════════════════════════════════

/// The selected exam: what it is, where it stands, the four steps with the current one's button, then quiet links.
class HubExamDetail extends StatelessWidget {
  const HubExamDetail({super.key, required this.exam, this.course, this.org, this.busy = false, required this.onAction, this.now, this.showTitle = true, this.onProctorReport});
  final AllExam exam;

  /// Opens the proctoring report (tests); null: the report screen itself.
  final VoidCallback? onProctorReport;
  final String? course, org;
  final bool busy;
  final ValueChanged<HubAction> onAction;
  final DateTime? now;

  /// false on the phone's page, whose header already carries the name.
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final e = exam;
    final g = e.grading;
    final next = hubNextStep(e, now: now);
    final current = hubCurrentStep(e, now: now);
    final more = hubMenuActions(e, now: now);
    final stage = hubStageOf(e, now: now);
    final run = hubRunState(e, now: now);
    final where = hubWhereText(e, course: course, org: org);
    final came = e.type == AllExamType.online ? (g?.submitted ?? e.attempts) : (g?.papers ?? e.attempts);
    final duration = e.durationMinutes ?? 0;
    final figures = [
      if (!e.draft)
        TeaFigure(
            value: g?.expected == null ? appNumber(came) : t('${appNumber(came)} من ${appNumber(g!.expected!)}', '${appNumber(came)} of ${appNumber(g.expected!)}'),
            label: e.type == AllExamType.online ? t('سلّموا', 'Handed in') : t('ورقة مرفوعة', 'Papers in')),
      TeaFigure(value: appNumber(e.questionCount), label: t('سؤال', 'Questions')),
      if (duration > 0) TeaFigure(value: t('${appNumber(duration)} د', '${appNumber(duration)} min'), label: t('المدة', 'Duration')),
    ];
    return AppCard(
      key: ValueKey('exam.hub.detail.${e.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(showTitle ? t('الاختبار المحدد', 'Selected exam') : where, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              Text(showTitle ? e.displayTitle : hubStatusText(e, now: now),
                  maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(fontWeight: FontWeight.w700)),
            ]),
          ),
          if (stage == HubStage.running && !hubScheduled(e, now: now)) ...[AppSpace.gapXs, AppLiveTag(label: t('مفتوح', 'Open'))],
          if (more.isNotEmpty) _ExamMenu(actions: more, onAction: onAction),
        ]),
        AppSpace.gapSm,
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < figures.length; i++) ...[if (i > 0) AppSpace.gapXs, Expanded(child: figures[i])],
          ]),
        ),
        if (run == ExamRunState.paused) ...[
          AppSpace.gapSm,
          PausedExamBanner(
            at: e.paused?.at,
            waiting: asInt(asMap(e.raw['paused'])['waiting']),
            note: e.paused?.note ?? '',
            busy: busy,
            now: now,
            onResume: () => onAction(HubAction.resume),
            onFinish: () => onAction(HubAction.stop),
          ),
        ],
        if (hubCanSettings(e) || e.questionCount > 0 || run != ExamRunState.hidden) ...[
          AppSpace.gapSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              // the one stop / open control (D-2800): its label follows the exam's state (paused: the banner above)
              if (run != ExamRunState.hidden && run != ExamRunState.paused)
                ExamRunControlView(
                    state: run,
                    paperOnly: e.type != AllExamType.online,
                    busy: busy,
                    onPressed: () => onAction(run == ExamRunState.stopped ? HubAction.reopen : HubAction.stop)),
              if (e.questionCount > 0)
                AppButton.ghost(
                    key: const ValueKey('exam.hub.detail.preview'),
                    label: hubActionLabel(HubAction.preview),
                    icon: hubActionIcon(HubAction.preview),
                    size: AppButtonSize.sm,
                    onPressed: busy ? null : () => onAction(HubAction.preview)),
              if (hubCanSettings(e))
                AppButton.ghost(
                    key: const ValueKey('exam.hub.detail.settings'),
                    label: hubActionLabel(HubAction.settings),
                    icon: hubActionIcon(HubAction.settings),
                    size: AppButtonSize.sm,
                    onPressed: busy ? null : () => onAction(HubAction.settings)),
            ]),
          ),
        ],
        AppSpace.gapMd,
        for (final s in HubStep.values)
          _StepRow(
            key: ValueKey('exam.hub.step.${s.name}'),
            index: s.index + 1,
            title: hubStepTitle(s, e),
            note: hubStepNote(e, s, now: now),
            state: hubStepState(e, s, now: now),
            last: s == HubStep.values.last,
            action: s == current
                ? AppButton.primary(
                    key: const ValueKey('exam.hub.detail.main'),
                    label: hubNextLabel(e, now: now),
                    size: AppButtonSize.sm,
                    busy: busy,
                    onPressed: busy ? null : () => onAction(next))
                : null,
          ),
        if (hubShowsProctorReport(e)) ...[
          AppSpace.gapSm,
          HubProctorReportButton(
              locked: e.lockedAttempts,
              onPressed: onProctorReport ?? () => openProctorReport(context, examId: e.id, examTitle: e.displayTitle, currentRound: e.currentRound)),
        ],
      ]),
    );
  }
}

/// «تقرير المراقبة» on an exam's page (D-2495): labelled, the locked students' count on its corner, so the teacher
/// finds the report and its «فتح الاختبار له» without knowing the Results page's icon.
class HubProctorReportButton extends StatelessWidget {
  const HubProctorReportButton({super.key, required this.locked, required this.onPressed});
  final int locked;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final button = AppButton.secondary(
      key: const ValueKey('exam.hub.detail.proctor'),
      label: t('تقرير المراقبة', 'Proctoring report'),
      icon: Icons.shield_outlined,
      size: AppButtonSize.sm,
      expand: true,
      onPressed: onPressed,
    );
    if (locked <= 0) return button;
    return AppCountBadge(
      count: locked,
      semanticLabel: countText(locked,
          ar1: 'طالب واحد ينتظر تفتح له الاختبار', ar2: 'طالبين ينتظرون تفتح لهم الاختبار',
          arFew: '{n} طلاب ينتظرون تفتح لهم الاختبار', arMany: '{n} طالب ينتظرون تفتح لهم الاختبار',
          en1: '1 student waiting to be let back in', en: '{n} students waiting to be let back in'),
      child: button,
    );
  }
}

/// One step: its mark (✓, its number in the brand ring, or a quiet number) on the rail, its name, one line, and the
/// button when it is the step the exam is on.
class _StepRow extends StatelessWidget {
  const _StepRow({super.key, required this.index, required this.title, required this.state, required this.last, this.note, this.action});
  final int index;
  final String title;
  final String? note;
  final HubStepState state;
  final bool last;
  final Widget? action;

  static const double _disc = 32;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = state == HubStepState.done;
    final current = !done && (state == HubStepState.current || action != null);
    final set = AppAreaScope.of(context);
    final ok = c.kit.ok.color;
    return Semantics(
      label: '$index. $title. ${done ? t('تم', 'Done') : current ? t('الخطوة الحالية', 'Current step') : t('لاحقاً', 'Later')}${note == null ? '' : '. $note'}',
      excludeSemantics: action == null,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Column(children: [
            Container(
              width: _disc,
              height: _disc,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: done ? ok : (current ? set.a : c.kit.line),
                shape: BoxShape.circle,
                boxShadow: current ? [BoxShadow(color: set.a.withValues(alpha: .18), spreadRadius: AppSpace.xxs)] : null,
              ),
              child: done
                  ? Icon(Icons.check_rounded, size: AppIconSize.sm, color: c.onHero)
                  : Text(appNumber(index), style: AppType.meta(context).copyWith(color: current ? c.onHero : c.textMedium, fontWeight: FontWeight.w700, height: 1.2)),
            ),
            if (!last) Expanded(child: Container(width: AppBorder.focus, color: done ? ok : c.kit.line)),
          ]),
          AppSpace.gapSm,
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : AppSpace.ml),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                if (note != null) Text(note!, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                if (action != null) ...[AppSpace.gapXs, action!],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

// ═══════════════════════════════════════ the two sheets ════════════════════════════════════════════════════════════

/// "This exam has not ended yet": when it ends (a sky block: it is about the calendar), and the way to start anyway.
class HubNotEndedBody extends StatelessWidget {
  const HubNotEndedBody({super.key, required this.text, required this.onWait, required this.onCorrectAnyway});
  final String text;
  final VoidCallback onWait, onCorrectAnyway;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      TeaBanner(icon: Icons.schedule_rounded, text: text),
      AppSpace.gapLg,
      AppButton.primary(key: const ValueKey('exam.hub.not_ended.wait'), label: t('حسناً، سأنتظر', 'OK, I will wait'), expand: true, onPressed: onWait),
      AppSpace.gapXs,
      AppButton.secondary(
          key: const ValueKey('exam.hub.not_ended.correct'),
          label: t('صحّح على أي حال', 'Grade anyway'),
          icon: Icons.task_alt_rounded,
          expand: true,
          onPressed: onCorrectAnyway),
    ]);
  }
}

/// One way forward in a sheet: the suggested one wears the teacher's edge.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({super.key, required this.icon, required this.title, required this.text, required this.onTap, this.recommended = false});
  final IconData icon;
  final String title, text;
  final bool recommended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TeaBox(
      selected: recommended,
      onTap: onTap,
      child: Row(children: [
        AppIconBox(icon: icon, size: TeaRow.glyph),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(title, style: AppType.bodyStrong(context)),
              if (recommended) TeaBadge(t('مقترح', 'Recommended')),
            ]),
            Text(text, style: AppType.meta(context)),
          ]),
        ),
        AppSpace.gapXs,
        Icon(Icons.chevron_right_rounded, size: AppIconSize.lg, color: context.colors.textLight),
      ]),
    );
  }
}

/// "No degrees yet": bring them from Excel, or correct the papers.
class HubNoDegreesBody extends StatelessWidget {
  const HubNoDegreesBody({super.key, required this.canImport, required this.importRecommended, required this.onImport, required this.onCorrect, this.noCourse = false});
  final bool canImport, importRecommended;

  /// Tells why Excel is missing: the exam has no course, so no student list to match against.
  final bool noCourse;
  final VoidCallback onImport, onCorrect;

  @override
  Widget build(BuildContext context) {
    final importRow = _ChoiceRow(
      key: const ValueKey('exam.hub.no_degrees.import'),
      icon: Icons.upload_file_rounded,
      title: t('استيراد من Excel', 'Import from Excel'),
      text: t('لديك الدرجات في ملف؟ نطابقها مع طلاب المقرر.', 'Have the grades in a file? We match them to the course\'s students.'),
      recommended: importRecommended,
      onTap: onImport,
    );
    final correctRow = _ChoiceRow(
      key: const ValueKey('exam.hub.no_degrees.correct'),
      icon: Icons.task_alt_rounded,
      title: t('الذهاب إلى التصحيح', 'Go to grading'),
      text: t('صحّح أوراق الطلاب أو إجاباتهم لتظهر الدرجات هنا.', 'Grade the students\' papers or answers and the grades appear here.'),
      recommended: canImport && !importRecommended,
      onTap: onCorrect,
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (canImport && importRecommended) ...[importRow, AppSpace.gapSm, correctRow],
      if (canImport && !importRecommended) ...[correctRow, AppSpace.gapSm, importRow],
      if (!canImport) correctRow,
      if (noCourse) ...[
        AppSpace.gapSm,
        TeaBanner(icon: Icons.info_outline_rounded, text: t('الاستيراد من Excel يحتاج اختباراً مرتبطاً بمقرر.', 'Importing from Excel needs an exam linked to a course.')),
      ],
    ]);
  }
}

// ═══════════════════════════════════════ the page body ═════════════════════════════════════════════════════════════

/// Runs [act] once the page of [context] is on top again. A flow that hands over with `pushReplacement` (the revision wizard
/// to its run screen, the wizard's last page to the editor) completes its caller's `await` at that moment, not on the return.
void whenBackOn(BuildContext context, VoidCallback act) {
  final route = ModalRoute.of(context);
  final above = route?.secondaryAnimation;
  if (route == null || route.isCurrent || above == null) return act();
  void listener(AnimationStatus s) {
    if (s != AnimationStatus.dismissed) return;
    above.removeStatusListener(listener);
    if (context.mounted) act();
  }

  above.addStatusListener(listener);
}

class ExamHubBody extends StatelessWidget {
  const ExamHubBody({
    super.key,
    required this.data,
    required this.stage,
    required this.filter,
    required this.onStage,
    required this.onFilter,
    required this.onAttention,
    required this.onAction,
    required this.onRetry,
    required this.onNew,
    required this.onRefresh,
    this.focus,
    this.onClearFocus,
    this.error,
    this.busy = const {},
    this.selectedId,
    this.onSelect,
    this.onOpen,
    this.searchController,
    this.now,
    this.hero,
  });

  /// The redesign's hero band (Tea2Exams.dc.html?screen=hub): the whole page becomes one scroll whose body rides up
  /// over it (null: the older layout with its own scrolls, kept for the course tab and the tests).
  final Widget? hero;

  /// null = still loading.
  final AllExamsData? data;
  final String? error;
  final HubStage stage;

  /// An attention card's exams, whatever their stage (null: the [stage] tab).
  final HubAttentionKind? focus;
  final AllExamsFilter filter;
  final Set<int> busy;

  /// Wide window: the exam shown beside the list.
  final int? selectedId;
  final ValueChanged<AllExam>? onSelect;

  /// Narrow window: a tap on an exam opens its details as a page.
  final ValueChanged<AllExam>? onOpen;

  final ValueChanged<HubStage> onStage;
  final ValueChanged<AllExamsFilter> onFilter;
  final ValueChanged<HubAttentionKind> onAttention;
  final VoidCallback? onClearFocus;
  final void Function(AllExam, HubAction) onAction;
  final VoidCallback onRetry, onNew;
  final Future<void> Function() onRefresh;
  final TextEditingController? searchController;

  /// Tests and renders: the instant "now" is (null: the clock).
  final DateTime? now;

  Widget _empty(AllExamsData d) {
    if (d.exams.isEmpty) {
      return AppEmpty(
        icon: Icons.fact_check_outlined,
        title: t('لا اختبارات بعد', 'No exams yet'),
        message: t('أنشئ أول اختبار: يدوياً، أو مولّداً من مستندات المقرر، أو من ملف، أو من Google Forms.',
            'Create your first exam: by hand, generated from the course documents, from a file or from Google Forms.'),
        actionLabel: t('اختبار جديد', 'New exam'),
        onAction: onNew,
      );
    }
    if (filter.narrowed) {
      return AppEmpty(
        icon: Icons.filter_alt_off_rounded,
        title: t('لا اختبارات تطابق', 'No matching exams'),
        message: t('غيّر البحث أو التصفية.', 'Change the search or the filters.'),
        actionLabel: t('مسح التصفية', 'Clear filters'),
        onAction: () => onFilter(const AllExamsFilter()),
      );
    }
    if (focus != null) {
      return AppEmpty(icon: Icons.check_circle_outline_rounded, title: t('لا شيء هنا الآن', 'Nothing here now'), actionLabel: t('اعرض الكل', 'Show all'), onAction: onClearFocus);
    }
    return switch (stage) {
      HubStage.drafts => AppEmpty(
          icon: Icons.edit_note_rounded,
          title: t('لا مسودات', 'No drafts'),
          message: t('الاختبار الذي تبدؤه ولا ترسله بعد ينتظرك هنا.', 'An exam you start but have not sent yet waits here.'),
          actionLabel: t('اختبار جديد', 'New exam'),
          onAction: onNew,
        ),
      HubStage.running => AppEmpty(
          icon: Icons.play_circle_outline_rounded,
          title: t('لا اختبار جارٍ الآن', 'No exam is running'),
          message: t('أرسل اختباراً للطلاب، أو اطبعه، ويبقى هنا حتى ينتهي.', 'Send an exam to students, or print it, and it stays here until it ends.'),
        ),
      HubStage.finished => AppEmpty(
          icon: Icons.history_rounded,
          title: t('لا اختبارات منتهية بعد', 'No finished exams yet'),
          message: t('يأتي هنا كل اختبار انتهى موعده، مع ما بقي من تصحيح ونتائج.', 'Every exam whose time is over comes here, with what is left to grade and publish.'),
        ),
    };
  }

  Widget _fallbackBanner() => TeaBanner(
      icon: Icons.info_outline_rounded,
      text: t('يعرض الخادم الحالي اختبارات حسابك والمؤسسات التي لديك فيها صلاحية الاختبارات فقط.',
          'This server lists your own exams and those of organizations where you hold exam rights only.'));

  @override
  Widget build(BuildContext context) {
    final d = data;
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= hubSplitFrom;
      // the body lines up with the header's gutters
      final side = AppSpace.gutter(box.maxWidth);
      final h = hero;
      if (error != null && d == null) {
        if (h != null) return T2HeroScroll(hero: h, children: [AppCard(child: AppErrorState(message: error, onRetry: onRetry))]);
        return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: EdgeInsets.symmetric(horizontal: side, vertical: AppSpace.md), children: [AppErrorState(message: error, onRetry: onRetry)]);
      }
      if (d == null) {
        if (h != null) return T2HeroScroll(hero: h, children: const [AppListSkeleton(items: 5)]);
        return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(horizontal: side, vertical: AppSpace.md),
            children: const [AppListSkeleton(items: 5)]);
      }
      final attention = hubAttention(d);
      // the one entrance: the cards lead, the first exams follow them
      final cards = attention.isEmpty ? null : AppReveal(index: 0, group: _revealGroup, child: HubAttentionCards(items: attention, active: focus, lineOf: (k) => hubAttentionLine(d, k), onTap: onAttention));
      final shown = hubStageList(d, stage, f: filter, focus: focus, now: now);
      final toolbar = d.exams.isEmpty
          ? null
          : HubListToolbar(
              data: d,
              stage: stage,
              counts: hubStageCounts(d, f: filter, now: now),
              filter: filter,
              focus: focus,
              searchController: searchController,
              onStage: onStage,
              onFilter: onFilter,
              onClearFocus: onClearFocus,
            );
      Widget tile(AllExam e, {bool selected = false, VoidCallback? open}) => HubExamTile(
            exam: e,
            course: d.courseName(e),
            org: d.orgName(e),
            busy: busy.contains(e.id),
            selected: selected,
            now: now,
            onAction: (a) => onAction(e, a),
            onOpen: open,
            onCourses: () {
              final cand = sharedCandidatesFor(e, d.courseNames, d.courseOrgs);
              return examCoursesMenuOn(e, cand.length)
                  ? () => openExamCoursesDrawer(context, exam: e, candidates: cand, onSaved: onRefresh)
                  : null;
            }(),
            onStudents: e.studentsAudience && examSharedCoursesOn() && e.status != 'archived' && e.status != 'closed'
                ? () => openExamStudentsSheet(context,
                    examId: e.id,
                    courses: [for (final id in {?e.courseId, ...e.courseIds}) SharedCourse(id: id, title: d.courseNames[id] ?? '#$id')],
                    onSaved: onRefresh)
                : null,
          );
      if (h != null) return AppRefresh(onRefresh: onRefresh, child: _oneScroll(context, h, d, wide: wide, box: box, cards: cards, toolbar: toolbar, shown: shown, tile: tile));
      if (!wide) {
        return AppRefresh(
          onRefresh: onRefresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(side, AppSpace.md, side, AppSpace.xl),
            children: [
              if (cards != null) ...[cards, AppSpace.gapLg],
              if (d.fallback) ...[_fallbackBanner(), AppSpace.gapMd],
              if (toolbar != null) ...[toolbar, AppSpace.gapMd],
              if (shown.isEmpty)
                _empty(d)
              else
                for (var i = 0; i < shown.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xs),
                    child: AppReveal(
                      index: i + 1,
                      group: _revealGroup,
                      cap: 6,
                      child: AppCard(padding: EdgeInsets.zero, child: tile(shown[i], open: onOpen == null ? null : () => onOpen!(shown[i]))),
                    ),
                  ),
            ],
          ),
        );
      }
      final selected = shown.where((e) => e.id == selectedId).firstOrNull ?? shown.firstOrNull;
      final c = context.colors;
      return Padding(
        padding: EdgeInsets.fromLTRB(side, AppSpace.md, side, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: AppRefresh(
              onRefresh: onRefresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: AppSpace.xl),
                children: [
                  if (cards != null) ...[cards, AppSpace.gapLg],
                  if (d.fallback) ...[_fallbackBanner(), AppSpace.gapMd],
                  if (toolbar != null) ...[toolbar, AppSpace.gapMd],
                  if (shown.isEmpty)
                    _empty(d)
                  else
                    AppReveal(
                      index: 1,
                      group: _revealGroup,
                      child: AppCard(
                        padding: const EdgeInsets.all(AppSpace.xxs),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          for (var i = 0; i < shown.length; i++) ...[
                            if (i > 0) Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, indent: AppSpace.md, endIndent: AppSpace.md, color: c.divider),
                            tile(shown[i], selected: shown[i].id == selected?.id, open: onSelect == null ? null : () => onSelect!(shown[i])),
                          ],
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          ),
          // nothing to open: the list (or its empty state) takes the whole width
          if (selected != null) ...[
            AppSpace.gapLg,
            SizedBox(
              width: (box.maxWidth * 0.3).clamp(360.0, 460.0),
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: AppSpace.xl),
                child: AppReveal(
                  index: 2,
                  group: _revealGroup,
                  child: HubExamDetail(
                    exam: selected,
                    course: d.courseName(selected),
                    org: d.orgName(selected),
                    busy: busy.contains(selected.id),
                    now: now,
                    onAction: (a) => onAction(selected, a),
                  ),
                ),
              ),
            ),
          ],
        ]),
      );
    });
  }

  /// The redesign: the hero, then the cards, the toolbar and the list riding up over it in ONE scroll; from
  /// [hubSplitFrom] the selected exam's steps stand beside the list (no inner scrolls).
  Widget _oneScroll(
    BuildContext context,
    Widget hero,
    AllExamsData d, {
    required bool wide,
    required BoxConstraints box,
    required Widget? cards,
    required Widget? toolbar,
    required List<AllExam> shown,
    required Widget Function(AllExam e, {bool selected, VoidCallback? open}) tile,
  }) {
    final selected = shown.where((e) => e.id == selectedId).firstOrNull ?? shown.firstOrNull;
    final list = AppCard(
      padding: EdgeInsets.all(wide ? AppSpace.ml : AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (toolbar != null) ...[toolbar, AppSpace.gapSm],
        if (shown.isEmpty) _empty(d),
        for (var i = 0; i < shown.length; i++) ...[
          if (i > 0) AppSpace.gapSm,
          AppReveal(
            index: i + 1,
            group: _revealGroup,
            cap: 6,
            child: tile(shown[i],
                selected: wide && shown[i].id == selected?.id,
                open: wide ? (onSelect == null ? null : () => onSelect!(shown[i])) : (onOpen == null ? null : () => onOpen!(shown[i]))),
          ),
        ],
      ]),
    );
    final children = <Widget>[
      ?cards,
      if (d.fallback) _fallbackBanner(),
      TeaSplit(side: _detailSide, from: wide ? 0 : double.infinity, main: [
        list
      ], aside: [
        // stacked (a phone, or a window narrower than hubSplitFrom): the detail is not repeated under the list; a tap on
        // a row opens it as its own page, so the same exam never shows twice
        if (wide && selected != null)
          HubExamDetail(
            exam: selected,
            course: d.courseName(selected),
            org: d.orgName(selected),
            busy: busy.contains(selected.id),
            now: now,
            onAction: (a) => onAction(selected, a),
          ),
      ]),
    ];
    return T2HeroScroll(hero: hero, children: children);
  }
}

/// «إرسال نموذج الإجابة» before anything is graded: explains and offers the grading flow ([onCorrect]); returns true
/// when the send flow may open (some answers are already graded).
Future<bool> hubSendKeyGate(BuildContext context, AllExam e, {required Future<void> Function() onCorrect}) async {
  if (!hubKeyNeedsGrading(e)) return true;
  final go = await appConfirm(context,
      message: t('ما تقدر ترسل النموذج قبل ما تصحّح الإجابات. صحّح الإجابات أول، وبعدين أرسله.', 'The model answer cannot be sent before the answers are graded. Grade the answers first, then send it.'),
      confirmLabel: t('صحّح الإجابات', 'Grade the answers'));
  if (go && context.mounted) await onCorrect();
  return false;
}

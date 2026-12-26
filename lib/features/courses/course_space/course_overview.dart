// lib/features/courses/course_space/course_overview.dart
//
// The course page's Overview tab (D-1090, the owner's A2 pick): the course's own dashboard, from the `page` block of
// GET /course-profile/{id}. Plain values only (no provider, no ApiClient) so test/ui/course_overview_layout_test.dart
// pumps every card at every size, in both languages.
//
//   wide (≥ 900)   (3/5) Appointments · Exams · (personal) Reviews  |  (2/5) Weekly schedule · Attendance · Course
//                  rules · Team · (personal) After this course  →  the shelf
//   narrow         one column: the first side, then the second (Tea1Course)
//
// Rules of the page (owner, 2026-11-16): a student only ever sees the lectures and THEIR section (the server already
// filters; the card never offers another group); staff filter by Lectures / Sections and by section group; "no
// material" is ONE staff note, not a warning per row. The page's ONE highlighted card is the "Next for you" card
// ([CourseNextCard], in the spotlight above the tabs), so no card here is highlighted.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits, appNumber, appPercent;
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_page_models.dart';
import 'package:flutter_education_app/features/courses/projects/prj_overview_card.dart';
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart' show ClColumns, ClDashRule, ClLink;
import 'package:flutter_education_app/features/exams/shared/exam_shared_parts.dart' show SharedExamChip;
import 'package:flutter_education_app/utils/widget/parent_component.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// One session row of the Appointments card (plain values; each role's screen maps its own sessions into it).
class CourseApptRow {
  const CourseApptRow({
    required this.id,
    required this.name,
    this.track = 'lecture',
    this.groupNo,
    this.at,
    this.minutes,
    this.hasMaterial = true,
    this.liveNow = false,
  });

  final int id;
  final String name;

  /// lecture · section
  final String track;
  final int? groupNo;
  final DateTime? at;
  final int? minutes;
  final bool hasMaterial;
  final bool liveNow;
  bool get isSection => track == 'section';
}

/// One exam of the staff Exams card (Tea1Course "الاختبارات"): its name, the hub's one sentence and its ONE next step
/// (the course screen maps the Exam Hub's list into it; `exams/hub/hub_course.dart`).
class CourseExamItem {
  const CourseExamItem({required this.id, required this.title, required this.status, this.action, this.urgent = false, this.onAction, this.onOpen, this.sharedCount = 0, this.managedFrom, this.onShared});

  final int id;
  final String title, status;

  /// The next step's words ("صحّح", "اعرض النتائج", "أكمل التعديل"); null = no button.
  final String? action;

  /// The teacher owes it (grading): the row's button is the filled one.
  final bool urgent;
  final VoidCallback? onAction, onOpen;

  /// Courses the exam is on when it is shared (more than 1 draws the chip «اختبار مشترك»).
  final int sharedCount;

  /// Set when the person cannot manage the exam from this course: the row is read-only and says where it is managed
  /// (the home course's title; an empty string = the title is unknown).
  final String? managedFrom;

  /// The chip's tap (the courses drawer).
  final VoidCallback? onShared;
}

/// What the Overview's buttons do (null = the button is not drawn).
class CourseOverviewActions {
  const CourseOverviewActions({
    this.onOpenSession,
    this.onAllSessions,
    this.onNewSession,
    this.onEditSchedule,
    this.onOpenExams,
    this.onEditRules,
    this.onManageSections,
    this.onPickSection,
    this.onAttendance,
    this.onTeam,
    this.onReviews,
    this.onProjects,
    this.onOpenPathCourse,
    this.onEditPath,
    this.examItems,
  });

  final ValueChanged<int>? onOpenSession;
  final VoidCallback? onAllSessions, onNewSession, onEditSchedule, onOpenExams, onEditRules, onManageSections;
  final VoidCallback? onPickSection, onAttendance, onTeam, onReviews, onEditPath, onProjects;
  final ValueChanged<int>? onOpenPathCourse;

  /// Staff: the course's exams with their next step (null = not loaded, the card keeps its summary).
  final List<CourseExamItem>? examItems;
}

/// The Overview tab.
class CourseOverview extends StatefulWidget {
  const CourseOverview({
    super.key,
    required this.page,
    required this.staff,
    required this.sessions,
    this.actions = const CourseOverviewActions(),
    this.now,
    this.shelf,
    this.lead = const [],
    this.desk = false,
    this.padding = const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.md),
  });

  final CoursePage page;
  final bool staff;
  final List<CourseApptRow> sessions;
  final CourseOverviewActions actions;

  /// "Now" (tests pin it); null → DateTime.now().
  final DateTime? now;

  /// The course's book shelf (D-1925: the owner loads it, e.g. `CourseBookShelf`), full width under the rules; a
  /// widget that has nothing to show draws `SizedBox.shrink()` and only leaves a gap.
  final Widget? shelf;

  /// Staff (Tea1Course): the Next card, or the draft's "prepare your course", first in the main column.
  final List<Widget> lead;

  /// The teacher's course page (staff only): ONE stacked column of lead, appointments, weekly schedule, exams and the
  /// shelf. The other cards (attendance, rules, team, path, reviews) are placed by the page itself. False keeps the
  /// two-column layout.
  final bool desk;
  final EdgeInsetsGeometry padding;

  /// From this width: two columns.
  static const double wideAt = 900;

  @override
  State<CourseOverview> createState() => _CourseOverviewState();
}

class _CourseOverviewState extends State<CourseOverview> {
  /// all · lecture · section
  String _kind = 'all';

  /// A staff member's section-group filter (null = every group).
  int? _group;

  @override
  Widget build(BuildContext context) {
    final p = widget.page;
    final a = widget.actions;
    final appts = CourseAppointmentsCard(
      page: p,
      staff: widget.staff,
      sessions: widget.sessions,
      now: widget.now ?? DateTime.now().toUtc(),
      kind: _kind,
      group: _group,
      onKind: (k) => setState(() {
        _kind = k;
        if (k == 'lecture') _group = null;
      }),
      onGroup: (g) => setState(() => _group = g),
      actions: a,
    );
    final week = CourseWeekCard(page: p, staff: widget.staff, onEdit: a.onEditSchedule);
    final exams = CourseExamsCard(exams: p.exams, staff: widget.staff, onOpen: a.onOpenExams, items: widget.staff ? a.examItems : null);
    final rules = ParentComponent(
      featureKey: 'course.rules',
      child: CourseRulesCard(rules: p.rules, staff: widget.staff, onEdit: a.onEditRules),
    );
    // the course's projects (D-2760): from the page block, nothing drawn without it (a switch off, a visitor, an older server)
    final prj = p.projects;
    final projects = prj == null || (!widget.staff && prj.isEmpty)
        ? null
        : ParentComponent(featureKey: 'course.projects', child: PrjOverviewCard(projects: prj, staff: widget.staff, onOpen: a.onProjects));
    // Tea1Course: the main side (appointments, exams, reviews) and the side column (week, attendance, rules, team,
    // the path); a phone reads the main side first
    final main = <Widget>[
      appts,
      exams,
      ?projects,
      if (p.personal != null) CourseReviewsCard(personal: p.personal!, onOpen: a.onReviews),
    ];
    final side = <Widget>[
      week,
      CourseAttendanceCard(attendance: p.attendance, staff: widget.staff, onOpen: a.onAttendance),
      rules,
      CourseTeamCard(page: p, staff: widget.staff, onOpen: a.onTeam),
      if (p.personal != null)
        CoursePathCard(path: p.personal!.path, staff: widget.staff, onOpen: a.onOpenPathCourse, onEdit: a.onEditPath),
    ];
    if (widget.staff) {
      final draft = widget.sessions.isEmpty && p.setup != null;
      if (widget.desk) {
        const gap = SizedBox(height: AppSpace.md);
        final cards = <Widget>[
          ...widget.lead,
          appts,
          if (!draft || p.week.isNotEmpty) week,
          if (!draft || (a.examItems ?? const []).isNotEmpty) exams,
          ?projects,
          ?widget.shelf,
        ];
        return Padding(
          padding: widget.padding,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, w) in cards.indexed) ...[if (i > 0) gap, w],
          ]),
        );
      }
      return Padding(
        padding: widget.padding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClColumns(
            main: [
              ...widget.lead,
              if (!draft) appts,
              if (!draft || (a.examItems ?? const []).isNotEmpty) exams,
              if (!draft) ?projects,
              if (p.personal != null && (!draft || p.personal!.reviews > 0)) CourseReviewsCard(personal: p.personal!, onOpen: a.onReviews),
            ],
            // a draft (no class yet): its steps already say what is missing, so only "no classes yet" and the cards that
            // have something. The team is the app's own card: after the reference's four
            side: [
              if (draft) appts,
              if (!draft || p.week.isNotEmpty) week,
              if (!draft) side[1],
              if (!draft || !p.rules.isEmpty) rules,
              if (p.personal != null && (!draft || p.personal!.path.isNotEmpty)) side.last,
              if (!draft) CourseTeamCard(page: p, staff: true, onOpen: a.onTeam),
            ],
          ),
          ?widget.shelf,
        ]),
      );
    }
    return Padding(
      padding: widget.padding,
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= CourseOverview.wideAt;
          const gap = SizedBox(height: AppSpace.md, width: AppSpace.md);
          List<Widget> spaced(List<Widget> ws) => [for (final (i, w) in ws.indexed) ...[if (i > 0) gap, w]];
          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [...spaced([...main, ...side]), ?widget.shelf],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced(main))),
                  gap,
                  Expanded(flex: 2, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced(side))),
                ],
              ),
              ?widget.shelf,
            ],
          );
        },
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Small shared parts
// ═════════════════════════════════════════════════════════════════════════════

/// A tinted icon tile (the row's kind).
class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.tone});

  final IconData icon;
  final AppBlockTone tone;

  @override
  Widget build(BuildContext context) {
    final strong = appToneStrong(context, tone);
    return Container(
      width: AppTouch.min - AppSpace.xs,
      height: AppTouch.min - AppSpace.xs,
      decoration: BoxDecoration(color: AppBlockColors.of(context, tone).surface, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: Icon(icon, size: AppIconSize.md, color: strong),
    );
  }
}

/// A quiet one-line note (icon + text), e.g. "12 sessions without material".
class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text, this.color, this.action, this.onAction});

  final IconData icon;
  final String text;
  final Color? color;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Row(
        children: [
          Icon(icon, size: AppIconSize.sm, color: color ?? c.textLight),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: color ?? c.textLight)),
          ),
          if (action != null && onAction != null) _HeadLink(label: action!, onPressed: onAction),
        ],
      ),
    );
  }
}

/// A card head's action: a text link on the teacher's page (Tea1Course), the outlined button elsewhere.
class _HeadLink extends StatelessWidget {
  const _HeadLink({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => AppAreaScope.of(context).role
      ? ClLink(label: label, onPressed: onPressed)
      : AppButton(label: label, onPressed: onPressed, variant: AppButtonVariant.ghost, size: AppButtonSize.sm);
}

/// A thin bar 0…1 (the absence meter, the setup bar).
class CourseMeter extends StatelessWidget {
  const CourseMeter({super.key, required this.value, this.color});

  final double value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: SizedBox(
        height: AppSpace.xs,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: c.divider)),
            FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: value.clamp(0, 1).toDouble(),
              heightFactor: 1,
              child: ColoredBox(color: color ?? c.primary),
            ),
          ],
        ),
      ),
    );
  }
}

String _dayName(String day) => switch (day) {
  'saturday' => _t('السبت', 'Sat'),
  'sunday' => _t('الأحد', 'Sun'),
  'monday' => _t('الاثنين', 'Mon'),
  'tuesday' => _t('الثلاثاء', 'Tue'),
  'wednesday' => _t('الأربعاء', 'Wed'),
  'thursday' => _t('الخميس', 'Thu'),
  'friday' => _t('الجمعة', 'Fri'),
  _ => day,
};

String _groupLabel(CoursePage p, int? no) {
  final g = p.sections.group(no);
  if (g != null) return appDigits(g.labelFor(AppConfig.lang == 'ar'));
  return no == null ? _t('سكشن', 'Section') : _t('سكشن ${appNumber(no)}', 'Section ${appNumber(no)}');
}

String _minutes(int m) => m < 60
    ? countText(m, ar1: 'دقيقة واحدة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 min', en: '{n} min')
    : (m % 60 == 0 ? appDigits(_t('${m ~/ 60} س', '${m ~/ 60} h')) : appDigits(_t('${m ~/ 60} س ${m % 60} د', '${m ~/ 60} h ${m % 60} min')));

// ═════════════════════════════════════════════════════════════════════════════
// Next for you (the page's ONE highlighted card) and the setup bar
// ═════════════════════════════════════════════════════════════════════════════

/// The next class for the caller (Tea1Course overview): the time tile (time + day), "الحصة القادمة، بعد ساعتين", the
/// title, one meta line, then the quiet action (Start attendance) and the live one (Start the stream, the kit's live
/// role). The tinted card of the page.
class CourseNextCard extends StatelessWidget {
  const CourseNextCard({
    super.key,
    required this.title,
    required this.when,
    this.caption,
    this.section = false,
    this.live = false,
    this.staff = false,
    this.at,
    this.minutes,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.hotLabel,
    this.hotIcon,
    this.onHot,
    this.onTap,
  });

  final String title, when;
  final String? caption;
  final bool section, live;

  /// The teacher's card (Tea1Course): the role's soft tint instead of the highlighted edge.
  final bool staff;

  /// The class's time (the time tile and "in 2 hours"); null keeps [when] as the meta line.
  final DateTime? at;
  final int? minutes;

  /// The quiet button ("ابدأ الحضور").
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  /// The page's live button ("ابدأ البث"), after the quiet one.
  final String? hotLabel;
  final IconData? hotIcon;
  final VoidCallback? onHot;
  final VoidCallback? onTap;

  /// "بعد ساعتين" / "in 2 hours" (null when it is not ahead).
  static String? untilText(DateTime at, {DateTime? now}) {
    final d = at.toUtc().difference((now ?? DateTime.now()).toUtc());
    if (d.isNegative) return null;
    final String n;
    if (d.inMinutes < 60) {
      n = countText(d.inMinutes < 1 ? 1 : d.inMinutes,
          ar1: 'دقيقة', ar2: 'دقيقتين', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes');
    } else if (d.inHours < 24) {
      n = countText(d.inHours, ar1: 'ساعة', ar2: 'ساعتين', arFew: '{n} ساعات', arMany: '{n} ساعة', en1: '1 hour', en: '{n} hours');
    } else {
      n = countText(d.inDays, ar1: 'يوم', ar2: 'يومين', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days');
    }
    return _t('بعد $n', 'in $n');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final at = this.at;
    final until = at == null || live ? null : untilText(at);
    final chip = live
        ? AppLiveTag(label: _t('مباشر الآن', 'Live now'))
        : AppStatusBadge(
            label: until == null ? _t('الحصة القادمة', 'Next class') : _t('الحصة القادمة، $until', 'Next class, $until'),
            accent: AppAccent.sun,
          );
    final meta = [if (at == null) when, ?caption].where((s) => s.isNotEmpty).join(_t('، ', ', '));
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        chip,
        const SizedBox(height: AppSpace.xs),
        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
        if (meta.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
      ],
    );
    // the time tile (the reference): the time, the day under it; without a time, the kind's glyph
    final Widget tile = at == null
        ? _Tile(
            icon: live ? Icons.sensors_rounded : (section ? Icons.science_rounded : Icons.co_present_rounded),
            tone: section ? AppBlockTone.sky : AppBlockTone.emerald,
          )
        : Container(
            constraints: const BoxConstraints(minWidth: AppDashSize.ring, minHeight: AppDashSize.ring),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(
              gradient: set.button,
              borderRadius: BorderRadius.circular(AppRadius.cardWide),
              boxShadow: AppElevation.of(context, 2),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(AppTime.time(at), maxLines: 1, style: AppType.section(context).copyWith(color: set.btnFg)),
              Text(courseDayWord(at), maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppType.meta(context).copyWith(color: set.btnFg)),
            ]),
          );
    final buttons = [
      if (actionLabel != null && onAction != null)
        AppButton.secondary(label: actionLabel!, icon: actionIcon, onPressed: onAction),
      if (hotLabel != null && onHot != null) AppButton.live(label: hotLabel!, icon: hotIcon, onPressed: onHot),
    ];
    return AppCard(
      highlight: !staff,
      variant: staff ? AppCardVariant.tint : AppCardVariant.raised,
      onTap: onTap,
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= AppWidth.form.max;
        final head = Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          FittedBox(fit: BoxFit.scaleDown, child: tile),
          const SizedBox(width: AppSpace.md),
          Expanded(child: text),
        ]);
        final actions = Wrap(
          alignment: WrapAlignment.end,
          spacing: AppSpace.sm,
          runSpacing: AppSpace.sm,
          children: buttons,
        );
        // Tea1Course desktop: the time tile, the text and the two buttons on ONE row; a phone drops the buttons under
        if (wide && buttons.isNotEmpty) {
          // the buttons take what the text leaves and wrap there (a narrow desk column, large text) instead of spilling out
          return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(flex: 3, child: head),
            const SizedBox(width: AppSpace.md),
            Flexible(flex: 2, child: actions),
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          head,
          if (buttons.isNotEmpty) ...[const SizedBox(height: AppSpace.md), actions],
        ]);
      }),
    );
  }
}

/// "اليوم" / "غدًا" / the weekday of [at] (AppTime, the viewer's zone).
String courseDayWord(DateTime at) {
  final local = AppTime.toZone(at);
  final now = AppTime.toZone(DateTime.now().toUtc());
  final days = DateTime(local.year, local.month, local.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  return switch (days) {
    0 => _t('اليوم', 'Today'),
    1 => _t('غدًا', 'Tomorrow'),
    _ => AppTime.date(at, pattern: 'EEEE'),
  };
}

/// "Prepare your course, 2 of 5" (Tea1Course draft, T1): a card with the progress bar and one row per step — a done
/// step ticked and struck through, an open one with its own action; staff only, until every step is done. A tap on a
/// row (or its button) is the step ([onStep] with its key). [badge] is the course's state chip ("Draft").
class CourseSetupBar extends StatelessWidget {
  const CourseSetupBar({super.key, required this.steps, this.onStep, this.badge});

  final List<CourseSetupStep> steps;
  final ValueChanged<String>? onStep;
  final String? badge;

  static String stepLabel(String key) => switch (key) {
    'cover' => _t('صورة الغلاف', 'Cover image'),
    'description' => _t('وصف الدورة', 'Description'),
    'schedule' => _t('الجدول الأسبوعي', 'Weekly schedule'),
    'rules' => _t('قواعد الدورة', 'Course rules'),
    'first_exam' => _t('أول اختبار', 'First exam'),
    _ => key,
  };

  static String stepAction(String key) => switch (key) {
    'cover' => _t('أضف الصورة', 'Add a picture'),
    'description' => _t('أضف الوصف', 'Add a description'),
    'schedule' => _t('أضف المواعيد', 'Add the times'),
    'rules' => _t('أضف القواعد', 'Add rules'),
    'first_exam' => _t('أنشئ اختبارًا', 'Create an exam'),
    _ => key,
  };

  static IconData stepIcon(String key) => switch (key) {
    'cover' => Icons.image_outlined,
    'description' => Icons.notes_rounded,
    'schedule' => Icons.calendar_month_outlined,
    'rules' => Icons.gavel_rounded,
    'first_exam' => Icons.quiz_outlined,
    _ => Icons.check_circle_outline_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = steps.where((s) => s.done).length;
    if (steps.isEmpty || done >= steps.length) return const SizedBox.shrink();
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _t('جهّز دورتك، ${appNumber(done)} من ${appNumber(steps.length)}', 'Get your course ready, ${appNumber(done)} of ${appNumber(steps.length)}'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.section(context),
                ),
              ),
              if (badge != null && badge!.isNotEmpty) ...[
                const SizedBox(width: AppSpace.sm),
                AppStatusBadge(label: badge!, tone: AppTone.warning),
              ],
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          CourseMeter(value: done / steps.length, color: AppAreaScope.of(context).mark),
          const SizedBox(height: AppSpace.sm),
          for (final st in steps) ...[
            _SetupRow(
              step: st,
              first: st == steps.firstWhere((x) => !x.done),
              onTap: onStep == null ? null : () => onStep!(st.key),
              ok: c.success,
            ),
            const SizedBox(height: AppSpace.xs),
          ],
        ],
      ),
    );
  }
}

/// The row width from which a step's action sits beside its label.
const double _kSetupInlineAction = 300;

class _SetupRow extends StatelessWidget {
  const _SetupRow({required this.step, required this.ok, this.onTap, this.first = false});

  /// The next step: its button is the filled one.
  final bool first;

  final CourseSetupStep step;
  final Color ok;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = step.done;
    final label = Text(
      CourseSetupBar.stepLabel(step.key),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: AppType.row(context).copyWith(
        color: done ? c.textMedium : c.textDark,
        decoration: done ? TextDecoration.lineThrough : null,
        fontWeight: FontWeight.w600,
      ),
    );
    return Semantics(
      button: !done && onTap != null,
      child: Material(
        color: done ? Color.lerp(c.cardBg, c.kit.ok.tint, .4) : c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: done ? null : onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: done ? c.kit.ok.tint : c.kit.line, width: AppBorder.strong),
            ),
            child: Row(
              children: [
                Container(
                  width: AppDashSize.glyph - AppSpace.xs,
                  height: AppDashSize.glyph - AppSpace.xs,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? c.kit.ok.tint : AppAreaScope.of(context).tint,
                  ),
                  child: Icon(
                    done ? Icons.check_rounded : CourseSetupBar.stepIcon(step.key),
                    size: AppIconSize.md,
                    color: done ? c.kit.ok.ink : AppAreaScope.of(context).ink,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                // the action sits under the label while the row is narrow (a long action word, a large text size)
                Expanded(
                  child: LayoutBuilder(builder: (context, box) {
                    final action = done || onTap == null
                        ? null
                        : first
                            ? AppButton.primary(label: CourseSetupBar.stepAction(step.key), size: AppButtonSize.sm, onPressed: onTap)
                            : AppButton.secondary(label: CourseSetupBar.stepAction(step.key), size: AppButtonSize.sm, onPressed: onTap);
                    if (action == null) return label;
                    if (box.maxWidth < _kSetupInlineAction) {
                      return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        label,
                        const SizedBox(height: AppSpace.xs),
                        action,
                      ]);
                    }
                    return Row(children: [Expanded(child: label), const SizedBox(width: AppSpace.sm), action]);
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Appointments
// ═════════════════════════════════════════════════════════════════════════════

class CourseAppointmentsCard extends StatelessWidget {
  const CourseAppointmentsCard({
    super.key,
    required this.page,
    required this.staff,
    required this.sessions,
    required this.now,
    required this.kind,
    required this.group,
    required this.onKind,
    required this.onGroup,
    this.actions = const CourseOverviewActions(),
  });

  final CoursePage page;
  final bool staff;
  final List<CourseApptRow> sessions;
  final DateTime now;
  final String kind;
  final int? group;
  final ValueChanged<String> onKind;
  final ValueChanged<int?> onGroup;
  final CourseOverviewActions actions;

  static const int perGroup = 4;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = page.sections;
    final lectures = sessions.where((r) => !r.isSection).length;
    final sectionRows = sessions.where((r) => r.isSection).length;
    final hasSections = sectionRows > 0 || s.groups.isNotEmpty;

    if (sessions.isEmpty) {
      return AppSectionCard(
        title: staff ? _t('الحصص', 'Classes') : _t('المواعيد', 'Appointments'),
        child: AppEmpty(
          icon: Icons.event_note_rounded,
          tone: AppBlockTone.sky,
          title: staff ? _t('ما فيه حصص للحين', 'No classes yet') : _t('ما فيه مواعيد للحين', 'No appointments yet'),
          message: staff
              ? _t('أضف أول حصة ليبدأ طلابك منها.', 'Add the first class for your students to start from.')
              : _t('تظهر هنا محاضراتك وسكشنك عندما يضيفها المحاضر.', 'Your lectures and your section appear here once the teacher adds them.'),
          actionLabel: staff && actions.onNewSession != null ? _t('أضف أول حصة', 'Add the first class') : null,
          onAction: staff ? actions.onNewSession : null,
        ),
      );
    }

    // the filter
    var rows = sessions;
    if (kind == 'lecture') rows = rows.where((r) => !r.isSection).toList();
    if (kind == 'section') rows = rows.where((r) => r.isSection).toList();
    if (staff && group != null) rows = rows.where((r) => !r.isSection || r.groupNo == group).toList();

    final today = DateTime.utc(now.year, now.month, now.day);
    final upcoming = rows.where((r) => r.liveNow || r.at == null || !r.at!.isBefore(today)).toList()
      ..sort((x, y) => (x.at ?? now).compareTo(y.at ?? now));
    final past = rows.length - upcoming.length;
    final noMaterial = staff ? rows.where((r) => !r.hasMaterial).length : 0;

    final children = <Widget>[];
    // a student: their section, or the one-time pick
    if (!staff && hasSections) {
      if (s.myGroup != null) {
        children.add(_MySection(label: _groupLabel(page, s.myGroup)));
      } else if (s.canPick && actions.onPickSection != null) {
        children.add(_Note(
          icon: Icons.how_to_reg_rounded,
          text: _t('اختر سكشنك مرة واحدة لتظهر لك مواعيده.', 'Pick your section once to see its times.'),
          color: c.primary,
          action: _t('اختر', 'Pick'),
          onAction: actions.onPickSection,
        ));
      }
      children.add(const SizedBox(height: AppSpace.xs));
    }
    if (hasSections && staff) {
      // the reference: three small chips
      children.add(Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final (id, label) in [('all', _t('الكل', 'All')), ('lecture', _t('المحاضرات', 'Lectures')), ('section', _t('السكاشن', 'Sections'))])
          AppChip(label: label, selected: kind == id, onTap: () => onKind(id)),
      ]));
    } else if (hasSections) {
      children.add(Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppTabs(
          hug: true,
          index: switch (kind) { 'lecture' => 1, 'section' => 2, _ => 0 },
          onChanged: (i) => onKind(const ['all', 'lecture', 'section'][i]),
          items: [
            AppTabItem(_t('الكل', 'All')),
            AppTabItem(_t('المحاضرات', 'Lectures'), count: lectures),
            AppTabItem(_t('سكشني', 'My section'), count: sectionRows),
          ],
        ),
      ));
    }
    if (hasSections) {
      if (staff && s.groups.length > 1 && kind == 'section') {
        children.add(Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: ParentComponent(
            featureKey: 'course.sections',
            child: Wrap(
              spacing: AppSpace.xs,
              runSpacing: AppSpace.xs,
              children: [
                AppChoiceChip(label: _t('كل السكاشن', 'All sections'), selected: group == null, onTap: () => onGroup(null)),
                for (final g in s.groups)
                  AppChoiceChip(
                    label: g.students == null ? g.labelFor(AppConfig.lang == 'ar') : '${g.labelFor(AppConfig.lang == 'ar')} (${appNumber(g.students!)})',
                    selected: group == g.groupNo,
                    onTap: () => onGroup(group == g.groupNo ? null : g.groupNo),
                  ),
              ],
            ),
          ),
        ));
      }
      children.add(const SizedBox(height: AppSpace.xs));
    }
    if (upcoming.isEmpty) {
      children.add(_Note(icon: Icons.task_alt_rounded, text: _t('لا مواعيد قادمة في هذا الاختيار.', 'Nothing coming up in this view.')));
    }
    // the reference: one list in time order (no week heads), [perGroup] rows, a line between rows
    final shown = upcoming.take(perGroup).toList();
    for (final (i, r) in shown.indexed) {
      if (i > 0) children.add(staff ? const ClDashRule() : Divider(height: AppSpace.xs, thickness: AppBorder.hairline, color: c.kit.line));
      children.add(_ApptTile(row: r, page: page, staff: staff, next: r.id == page.next?.id, onTap: actions.onOpenSession));
    }
    if (upcoming.length > perGroup) {
      children.add(_Note(
        icon: Icons.more_horiz_rounded,
        text: _t('${appNumber(upcoming.length - perGroup)} أخرى', '${appNumber(upcoming.length - perGroup)} more'),
        action: actions.onAllSessions == null ? null : _t('عرض الكل', 'View all'),
        onAction: actions.onAllSessions,
      ));
    }
    if (noMaterial > 0) {
      children.add(const SizedBox(height: AppSpace.sm));
      children.add(_NoMaterialCallout(count: noMaterial, onAdd: actions.onAllSessions));
    }
    if (past > 0) {
      children.add(_Note(
        icon: Icons.history_rounded,
        text: countText(past, ar1: 'حصة واحدة منتهية', ar2: 'حصتان منتهيتان', arFew: '{n} حصص منتهية', arMany: '{n} حصة منتهية',
            en1: '1 finished session', en: '{n} finished sessions'),
        action: actions.onAllSessions == null ? null : _t('عرض', 'Show'),
        onAction: actions.onAllSessions,
      ));
    }

    // managing the section groups: under the list (the head carries "All classes", the reference)
    if (staff && actions.onManageSections != null && hasSections && kind == 'section') {
      children.add(Align(
        alignment: AlignmentDirectional.centerEnd,
        child: ParentComponent(
          featureKey: 'course.sections',
          child: _HeadLink(label: _t('السكاشن', 'Sections'), onPressed: actions.onManageSections),
        ),
      ));
    }
    return AppSectionCard(
      title: _t('المواعيد القادمة', 'Coming up'),
      actions: [
        if (actions.onAllSessions != null)
          _HeadLink(label: _t('كل الحصص', 'All classes'), onPressed: actions.onAllSessions),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class _MySection extends StatelessWidget {
  const _MySection({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = AppBlockColors.of(context, AppBlockTone.sky);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(color: tone.surface, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: Row(
        children: [
          Icon(Icons.badge_rounded, size: AppIconSize.sm, color: appToneStrong(context, AppBlockTone.sky)),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: _t('سكشنك: ', 'Your section: ')),
                TextSpan(text: label, style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: _t(' · تظهر لك مواعيده فقط', ' · only its times are shown'), style: TextStyle(color: c.textLight)),
              ]),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(color: tone.ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _ApptTile extends StatelessWidget {
  const _ApptTile({required this.row, required this.page, required this.staff, required this.next, this.onTap});

  final CourseApptRow row;
  final CoursePage page;
  final bool staff, next;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final at = row.at;
    // the reference: "محاضرة، بث مباشر، ٥٠ د"
    final meta = [
      row.isSection ? _groupLabel(page, row.groupNo) : _t('محاضرة', 'Lecture'),
      if (row.minutes != null && row.minutes! > 0) _minutes(row.minutes!),
    ].join(_t('، ', ', '));
    final tone = row.liveNow ? kit.live : (row.isSection ? kit.accent(AppAccent.sun) : AppAreaScope.of(context).tone);
    final chip = row.liveNow
        ? AppLiveTag(label: _t('مباشر', 'Live'), slap: false)
        : AppStatusBadge(
            label: row.isSection ? _t('سكشن', 'Section') : _t('محاضرة', 'Lecture'),
            accent: row.isSection ? AppAccent.sun : AppAccent.sky,
          );
    return Semantics(
      button: onTap != null,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.control),
        onTap: onTap == null ? null : () => onTap!(row.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // the time and the day, then the kind's bar
                SizedBox(
                  width: AppDashSize.disc,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(at == null ? '—' : AppTime.time(at), maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: AppType.bodyStrong(context).copyWith(color: next ? tone.ink : null)),
                    if (at != null)
                      Text(courseDayWord(at), maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: AppType.meta(context).copyWith(color: c.textLight)),
                  ]),
                ),
                const SizedBox(width: AppSpace.xs),
                Container(
                  width: AppSpace.xxs,
                  decoration: BoxDecoration(color: tone.color, borderRadius: BorderRadius.circular(AppRadius.pill)),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(row.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                      Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight)),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: AppTile.wideTrailing),
                    child: FittedBox(fit: BoxFit.scaleDown, child: chip),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "حصتان بلا مواد. يعود إليها الطلاب وقت المراجعة." with "أضف المواد" (staff; the reference's warm callout).
class _NoMaterialCallout extends StatelessWidget {
  const _NoMaterialCallout({required this.count, this.onAdd});

  final int count;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.kit.accent(AppAccent.sun);
    final text = countText(count,
        ar1: 'حصة واحدة بلا مواد.', ar2: 'حصتان بلا مواد.', arFew: '{n} حصص بلا مواد.', arMany: '{n} حصة بلا مواد.',
        en1: '1 class has no material.', en: '{n} classes have no material.');
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Row(children: [
        Icon(Icons.attach_file_rounded, size: AppIconSize.sm, color: tone.ink),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Text('$text ${_t('يعود إليها الطلاب وقت المراجعة.', 'Students come back to it when they revise.')}',
              style: AppType.meta(context).copyWith(color: tone.ink)),
        ),
        if (onAdd != null) ...[
          const SizedBox(width: AppSpace.xs),
          // bounded, so a long label on a narrow phone shrinks instead of pushing the text out
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppTile.wideTrailing + AppSpace.lg),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: _HeadLink(label: _t('أضف المواد', 'Add material'), onPressed: onAdd),
            ),
          ),
        ],
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Weekly schedule
// ═════════════════════════════════════════════════════════════════════════════

class CourseWeekCard extends StatelessWidget {
  const CourseWeekCard({super.key, required this.page, required this.staff, this.onEdit});

  final CoursePage page;
  final bool staff;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final slots = page.week;
    final edit = staff && onEdit != null && page.weekSource == 'course'
        ? [_HeadLink(label: slots.isEmpty ? _t('إنشاء', 'Create') : _t('تعديل', 'Edit'), onPressed: onEdit)]
        : const <Widget>[];
    if (slots.isEmpty) {
      return AppSectionCard(
        title: _t('الجدول الأسبوعي', 'Weekly schedule'),
        actions: edit,
        child: AppEmpty(
          icon: Icons.calendar_view_week_rounded,
          tone: AppBlockTone.sky,
          title: _t('لا جدول بعد', 'No schedule yet'),
          message: staff
              ? _t('حدّد مواعيد المحاضرة والسكاشن مرة واحدة فتتكرر كل أسبوع.', 'Set the lecture and section times once; they repeat every week.')
              : _t('يظهر جدولك عند تحديده.', 'Your schedule appears once it is set.'),
        ),
      );
    }
    final days = [
      for (final d in kCourseWeekDays)
        if (d != 'friday' || slots.any((s) => s.day == 'friday')) d,
    ];
    final ordered = [for (final d in days) ...slots.where((s) => s.day == d)];
    // a course with sections names the kind under each time; one length for every slot is said once, at the foot
    final kinds = slots.any((s) => s.isSection);
    final lengths = {for (final s in slots) _slotMinutes(s)};
    final minutes = lengths.length == 1 ? lengths.single : null;
    return AppSectionCard(
      title: _t('الجدول الأسبوعي', 'Weekly schedule'),
      subtitle: page.weekSource == 'timetable' ? _t('من جدول المؤسسة', "From the organization's timetable") : null,
      actions: edit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, s) in ordered.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpace.sm),
            _WeekRow(
              day: _dayName(s.day),
              staff: staff,
              time: AppTime.clockRange(s.start, s.end),
              kind: kinds ? (s.isSection ? _groupLabel(page, s.groupNo) : _t('محاضرة', 'Lecture')) : null,
            ),
          ],
          const SizedBox(height: AppSpace.md),
          Text(
            minutes != null && minutes > 0
                ? _t('مواعيد ثابتة تتكرر كل أسبوع، كل حصة ', 'Fixed times every week, each class ') +
                    countText(minutes, ar1: 'دقيقة واحدة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes')
                : _t('مواعيد ثابتة تتكرر كل أسبوع', 'Fixed times every week'),
            style: AppType.meta(context).copyWith(color: context.colors.textLight),
          ),
        ],
      ),
    );
  }

  /// A slot's length in minutes ("HH:MM" wall times); 0 when unreadable.
  static int _slotMinutes(CourseWeekSlot s) {
    int? m(String v) {
      final p = v.split(':');
      if (p.length < 2) return null;
      final h = int.tryParse(p[0]), mm = int.tryParse(p[1]);
      return h == null || mm == null ? null : h * 60 + mm;
    }

    final a = m(s.start), b = m(s.end);
    return a == null || b == null || b <= a ? 0 : b - a;
  }
}

/// One weekly time (Tea1Course): the day as a tinted pill at the start, the time at the end (the kind under it on a
/// course with sections).
class _WeekRow extends StatelessWidget {
  const _WeekRow({required this.day, required this.time, this.kind, this.staff = false});

  /// The teacher's card: a fixed day pill with the time right after it.

  final bool staff;
  final String day, time;
  final String? kind;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    if (staff) {
      return Row(children: [
        Container(
          constraints: const BoxConstraints(minWidth: AppDashSize.avatar),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: set.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Text(day, maxLines: 1, style: AppType.meta(context).copyWith(color: set.ink, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: time, style: AppType.label(context).copyWith(fontWeight: FontWeight.w600)),
              if (kind != null) TextSpan(text: '  $kind', style: AppType.meta(context).copyWith(color: context.colors.textLight)),
            ]),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ]);
    }
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xxs),
          decoration: BoxDecoration(color: set.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Text(day, maxLines: 1, style: AppType.meta(context).copyWith(color: set.ink, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(time, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
              if (kind != null)
                Text(kind!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: context.colors.textLight)),
            ],
          ),
        ),
      ],
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Exams
// ═════════════════════════════════════════════════════════════════════════════

class CourseExamsCard extends StatelessWidget {
  const CourseExamsCard({super.key, required this.exams, required this.staff, this.onOpen, this.items, this.bare = false});

  final CoursePageExams? exams;
  final bool staff;
  final VoidCallback? onOpen;

  /// Staff (Tea1Course): every exam of the course with its next step; null or empty → the summary below.
  final List<CourseExamItem>? items;

  /// The rows only, with no card and no title (the Exams tab draws its own head); applies to the staff list.
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = exams;
    final open = onOpen == null
        ? const <Widget>[]
        : [
            // "مركز الاختبارات" (the reference) where the head has room; "الكل" on a narrow card with large text
            Builder(builder: (context) {
              final room = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) >= AppWidth.chip * 2 + AppSpace.xxl;
              return _HeadLink(label: room ? _t('مركز الاختبارات', 'Exams centre') : _t('الكل', 'All'), onPressed: onOpen);
            }),
          ];
    final list = items;
    if (staff && list != null && list.isNotEmpty) {
      if (bare) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, x) in list.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpace.sm),
              _ExamRow(item: x),
            ],
          ],
        );
      }
      return AppSectionCard(
        title: _t('الاختبارات', 'Exams'),
        actions: open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, x) in list.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpace.sm),
              _ExamRow(item: x),
            ],
          ],
        ),
      );
    }
    if (e == null || (e.total == 0 && e.lastResult == null)) {
      return AppSectionCard(
        title: _t('الاختبارات', 'Exams'),
        actions: open,
        child: AppEmpty(
          icon: Icons.quiz_rounded,
          tone: AppBlockTone.gold,
          title: _t('لا اختبارات بعد', 'No exams yet'),
          message: staff ? _t('أنشئ اختبارًا للدورة.', 'Create an exam or a quiz for the course.') : _t('تظهر اختباراتك القادمة هنا.', 'Your upcoming exams appear here.'),
          actionLabel: staff && onOpen != null ? _t('اختبار جديد', 'New exam') : null,
          onAction: staff ? onOpen : null,
        ),
      );
    }
    final rows = <Widget>[
      for (final x in e.upcoming)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          child: Row(
            children: [
              const _Tile(icon: Icons.quiz_rounded, tone: AppBlockTone.gold),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(x.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
                    if (x.start != null)
                      Text(AppTime.dateTime(x.start!), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight)),
                  ],
                ),
              ),
            ],
          ),
        ),
      if (e.upcoming.isEmpty) _Note(icon: Icons.event_available_rounded, text: _t('لا اختبارات قادمة.', 'No upcoming exams.')),
      if (staff && (e.toGrade ?? 0) > 0)
        _Note(
          icon: Icons.grading_rounded,
          color: c.danger,
          text: countText(e.toGrade!, ar1: 'إجابة واحدة بانتظار التصحيح', ar2: 'إجابتان بانتظار التصحيح', arFew: '{n} إجابات بانتظار التصحيح', arMany: '{n} إجابة بانتظار التصحيح',
              en1: '1 answer waiting to be graded', en: '{n} answers waiting to be graded'),
        ),
      if (!staff && e.lastResult != null)
        _Note(
          icon: Icons.grade_rounded,
          color: e.lastResult!.passed == false ? c.danger : c.primary,
          text: _t(
            'آخر نتيجة: ${e.lastResult!.name} · ${_score(e.lastResult!)}',
            'Last result: ${e.lastResult!.name} · ${_score(e.lastResult!)}',
          ),
        ),
    ];
    return AppSectionCard(
      title: _t('الاختبارات', 'Exams'),
      subtitle: e.upcomingCount > 0
          ? countText(e.upcomingCount, ar1: 'امتحان قادم واحد', ar2: 'امتحانان قادمان', arFew: '{n} امتحانات قادمة', arMany: '{n} امتحانًا قادمًا', en1: '1 upcoming exam', en: '{n} upcoming exams')
          : null,
      actions: open,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
  }

  static String _score(CourseExamResult r) {
    String n(double v) => v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1);
    if (r.marks != null && r.total != null) return '${n(r.marks!)}/${n(r.total!)}';
    if (r.percentage != null) return '${n(r.percentage!)}%';
    return '—';
  }
}

/// One exam of the staff card (Tea1Course): the tile, the name, the hub's sentence, and its next step at the end (filled
/// when the teacher owes it, outlined otherwise). The row opens the exam in the hub.
class _ExamRow extends StatelessWidget {
  const _ExamRow({required this.item});

  final CourseExamItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final x = item;
    final set = AppAreaScope.of(context);
    final readOnly = x.managedFrom != null;
    final button = readOnly || x.action == null || x.onAction == null
        ? null
        : (x.urgent
            ? AppButton.primary(label: x.action!, onPressed: x.onAction, size: AppButtonSize.sm)
            : AppButton.secondary(label: x.action!, onPressed: x.onAction, size: AppButtonSize.sm));
    return Material(
      color: c.kit.well,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card), side: BorderSide(color: c.kit.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: readOnly ? null : x.onOpen,
        child: LayoutBuilder(builder: (context, box) {
          final width = box.maxWidth;
          return Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Row(
              children: [
                Container(
                  width: AppTouch.min - AppSpace.xs,
                  height: AppTouch.min - AppSpace.xs,
                  decoration: BoxDecoration(color: set.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
                  child: Icon(Icons.fact_check_outlined, size: AppIconSize.md, color: set.ink),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: AppSpace.xxs),
                      Text(
                        readOnly
                            ? (x.managedFrom!.isEmpty
                                ? _t('يُدار من دورة أخرى', 'Managed from another course')
                                : _t('يُدار من دورة «${x.managedFrom}»', 'Managed from the course "${x.managedFrom}"'))
                            : x.status,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.meta(context).copyWith(color: c.textLight),
                      ),
                      if (x.sharedCount > 1) ...[
                        const SizedBox(height: AppSpace.xs),
                        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [SharedExamChip(onTap: x.onShared)]),
                      ],
                    ],
                  ),
                ),
                if (button != null) ...[
                  const SizedBox(width: AppSpace.sm),
                  // the button hugs its label at the row's end, never more than half the row
                  ConstrainedBox(constraints: BoxConstraints(maxWidth: width / 2), child: button),
                ],
              ],
            ),
          );
        }),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Course rules
// ═════════════════════════════════════════════════════════════════════════════

class CourseRulesCard extends StatelessWidget {
  const CourseRulesCard({super.key, required this.rules, required this.staff, this.onEdit});

  final CourseRules rules;
  final bool staff;
  final VoidCallback? onEdit;

  /// The grade parts' colours, in order (the theme's own tones).
  static const _tones = [AppBlockTone.emerald, AppBlockTone.sky, AppBlockTone.gold, AppBlockTone.peach];

  static const int shownItems = 5;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = rules;
    final edit = staff && onEdit != null
        ? [_HeadLink(label: r.isEmpty ? _t('إضافة', 'Add') : _t('تعديل', 'Edit'), onPressed: onEdit)]
        : const <Widget>[];
    if (r.isEmpty) {
      return AppSectionCard(
        title: _t('قواعد الدورة', 'Course rules'),
        actions: edit,
        child: AppEmpty(
          icon: Icons.gavel_rounded,
          tone: AppBlockTone.peach,
          title: _t('لا قواعد بعد', 'No rules yet'),
          message: staff
              ? _t('أضف قواعد خاصة بهذه الدورة: حد الغياب، توزيع الدرجات، التسليم المتأخر، أو أي قاعدة تكتبها.',
                  'Add rules for this course: an absence limit, the grade breakdown, late work, or any rule you write.')
              : _t('يضيف المحاضر قواعد الدورة هنا.', 'The teacher adds the course rules here.'),
          actionLabel: staff && onEdit != null ? _t('إضافة قاعدة', 'Add a rule') : null,
          onAction: staff ? onEdit : null,
        ),
      );
    }
    if (staff) return AppSectionCard(title: _t('قواعد الدورة', 'Course rules'), actions: edit, child: _StaffRules(rules: r));
    final blocks = <Widget>[
      if (r.absenceLimit != null)
        _RuleBlock(
          icon: Icons.event_busy_rounded,
          title: _t('حد الغياب: ${r.absenceLimit}', 'Absence limit: ${r.absenceLimit}'),
          child: r.myAbsences == null
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CourseMeter(value: r.absenceLimit! == 0 ? 1 : r.myAbsences! / r.absenceLimit!, color: r.over ? c.danger : c.primary),
                    const SizedBox(height: AppSpace.xxs),
                    Text(
                      r.over
                          ? _t('تجاوزت الحد: ${r.myAbsences} من ${r.absenceLimit}', 'Over the limit: ${r.myAbsences} of ${r.absenceLimit}')
                          : _t('غبت ${r.myAbsences} من ${r.absenceLimit}', 'You missed ${r.myAbsences} of ${r.absenceLimit}'),
                      style: AppType.meta(context).copyWith(color: r.over ? c.danger : c.textLight),
                    ),
                  ],
                ),
        ),
      if (r.grades.isNotEmpty)
        _RuleBlock(
          icon: Icons.donut_small_rounded,
          title: _t('توزيع الدرجات', 'Grade breakdown'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: SizedBox(
                  height: AppSpace.xs,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final (i, g) in r.grades.indexed)
                      if (g.weight > 0) Expanded(flex: g.weight, child: ColoredBox(color: appToneStrong(context, _tones[i % _tones.length]))),
                  ]),
                ),
              ),
              const SizedBox(height: AppSpace.xs),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.xxs,
                children: [
                  for (final (i, g) in r.grades.indexed)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: AppSpace.xs,
                        height: AppSpace.xs,
                        decoration: BoxDecoration(color: appToneStrong(context, _tones[i % _tones.length]), borderRadius: BorderRadius.circular(AppRadius.pill)),
                      ),
                      const SizedBox(width: AppSpace.xxs),
                      Flexible(
                        child: Text('${g.label} ${appPercent(g.weight)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                      ),
                    ]),
                ],
              ),
            ],
          ),
        ),
      if (r.latePolicy != null)
        _RuleBlock(
          icon: Icons.schedule_rounded,
          title: _t('التسليم المتأخر', 'Late work'),
          child: Text(r.latePolicy!, maxLines: 4, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ),
      if (r.items.isNotEmpty)
        _RuleBlock(
          icon: Icons.rule_rounded,
          title: _t('قواعد المحاضر', "The teacher's rules"),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, it) in r.items.take(shownItems).indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.xxs),
                  child: Text('${appNumber(i + 1)}. ${it.text}', maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                ),
              if (r.items.length > shownItems)
                Text(_t('و${r.items.length - shownItems} أخرى', '+${r.items.length - shownItems} more'), style: AppType.meta(context).copyWith(color: c.primary)),
            ],
          ),
        ),
    ];
    return AppSectionCard(
      title: _t('قواعد الدورة', 'Course rules'),
      actions: edit,
      child: LayoutBuilder(
        builder: (context, box) {
          final cols = box.maxWidth >= 640 ? 2 : 1;
          if (cols == 1) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, b) in blocks.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.sm), b],
            ]);
          }
          final half = (box.maxWidth - AppSpace.sm) / 2;
          return Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [for (final b in blocks) SizedBox(width: half, child: b)]);
        },
      ),
    );
  }
}

/// The teacher's card (Tea1Course): the limit and the late policy as quiet tags, one thick grade bar and one line.
class _StaffRules extends StatelessWidget {
  const _StaffRules({required this.rules});

  final CourseRules rules;

  @override
  Widget build(BuildContext context) {
    final r = rules;
    final c = context.colors;
    Widget tag(String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
          decoration: BoxDecoration(color: c.kit.well, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: c.textMedium)),
        );
    final line = AppType.meta(context).copyWith(color: c.textLight);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        if (r.absenceLimit != null) tag(_t('حد الغياب ${appNumber(r.absenceLimit!)}', 'Absence limit ${appNumber(r.absenceLimit!)}')),
        if (r.latePolicy != null) tag(r.latePolicy!),
      ]),
      if (r.grades.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        CourseGradeBar(grades: r.grades),
        const SizedBox(height: AppSpace.xs),
        Text([for (final g in r.grades) '${g.label} ${appNumber(g.weight)}'].join(_t('، ', ', ')), style: line),
      ],
      if (r.items.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        Text(
          countText(r.items.length, ar1: 'قاعدة واحدة مكتوبة', ar2: 'قاعدتان مكتوبتان', arFew: '{n} قواعد مكتوبة', arMany: '{n} قاعدة مكتوبة', en1: '1 written rule', en: '{n} written rules'),
          style: line,
        ),
      ],
    ]);
  }
}

/// The grade parts' colours, in order: the role's own, then the kit's accents.
Color courseGradeColor(BuildContext context, int i) {
  final kit = context.colors.kit;
  return switch (i % 5) {
    0 => AppAreaScope.of(context).mark,
    1 => kit.accent(AppAccent.sky).color,
    2 => kit.accent(AppAccent.sun).color,
    3 => kit.accent(AppAccent.mint).color,
    _ => kit.accent(AppAccent.lime).color,
  };
}

/// The grade breakdown as one thick bar (14 px in the reference).
class CourseGradeBar extends StatelessWidget {
  const CourseGradeBar({super.key, required this.grades});

  final List<CourseGradePart> grades;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: ColoredBox(
          color: context.colors.kit.track,
          child: SizedBox(
            height: AppSpace.sm + AppBorder.focus,
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, g) in grades.indexed)
                if (g.weight > 0) Expanded(flex: g.weight, child: ColoredBox(color: courseGradeColor(context, i))),
              if (grades.fold(0, (s, g) => s + g.weight) < 100) Expanded(flex: 100 - grades.fold(0, (s, g) => s + g.weight), child: const SizedBox()),
            ]),
          ),
        ),
      );
}

class _RuleBlock extends StatelessWidget {
  const _RuleBlock({required this.icon, required this.title, this.child});

  final IconData icon;
  final String title;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Icon(icon, size: AppIconSize.md, color: c.primary),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context))),
          ]),
          if (child != null) ...[const SizedBox(height: AppSpace.xs), child!],
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Attendance · Team · Reviews · After this course
// ═════════════════════════════════════════════════════════════════════════════

class CourseAttendanceCard extends StatelessWidget {
  const CourseAttendanceCard({super.key, required this.attendance, required this.staff, this.onOpen});

  final CoursePageAttendance? attendance;
  final bool staff;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = attendance;
    final rate = staff ? a?.rate : a?.myRate;
    final open = onOpen == null ? const <Widget>[] : [_HeadLink(label: _t('افتح', 'Open'), onPressed: onOpen)];
    if (rate == null) {
      return AppSectionCard(
        title: _t('الحضور', 'Attendance'),
        actions: open,
        child: _Note(icon: Icons.how_to_reg_rounded, text: _t('لا حضور مسجّل بعد.', 'No attendance recorded yet.')),
      );
    }
    final warn = staff ? (a?.atRisk ?? 0) > 0 : (a?.limit != null && (a?.absences ?? 0) > a!.limit!);
    final recent = staff ? (a?.recent ?? const <CoursePageAttendancePoint>[]) : const <CoursePageAttendancePoint>[];
    final ring = AppProgressRing(value: rate / 100, size: AppDashSize.ring + AppSpace.lg, stroke: AppSpace.xs + AppSpace.xxs, labelStyle: AppType.section(context));
    return AppSectionCard(
      title: _t('الحضور', 'Attendance'),
      actions: onOpen == null ? const [] : [_HeadLink(label: MediaQuery.sizeOf(context).width < AppWidth.form.max ? _t('افتح', 'Open') : _t('افتح الحضور', 'Open attendance'), onPressed: onOpen)],
      // Tea1Course: the last sessions as bars beside the ring (the bars appear when the server sends them), the line under both
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (recent.isEmpty)
            Align(alignment: AlignmentDirectional.centerStart, child: ring)
          else
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              ring,
              const SizedBox(width: AppSpace.md),
              Expanded(child: _AttendanceBars(points: recent)),
            ]),
          const SizedBox(height: AppSpace.sm),
          Text(
            staff
                ? ((a?.atRisk ?? 0) > 0
                    ? countText(a!.atRisk!, ar1: 'طالب واحد قريب من حد الغياب', ar2: 'طالبين قريبين من حد الغياب', arFew: '{n} طلاب قريبون من حد الغياب', arMany: '{n} طالب قريب من حد الغياب',
                        en1: '1 student near the absence limit', en: '{n} students near the absence limit')
                    : recent.isEmpty
                        ? _t('متوسط حضور الدورة', "The course's attendance rate")
                        : countText(recent.length, ar1: 'متوسط الحضور في آخر حصة', ar2: 'متوسط الحضور في آخر حصتين', arFew: 'متوسط الحضور في آخر {n} حصص', arMany: 'متوسط الحضور في آخر {n} حصة',
                            en1: 'The average of the last class', en: 'The average of the last {n} classes'))
                : _t('حضرت ${a?.attended ?? 0} من ${a?.expected ?? 0}', 'You attended ${a?.attended ?? 0} of ${a?.expected ?? 0}'),
            style: AppType.meta(context).copyWith(color: warn ? c.danger : c.textLight),
          ),
        ],
      ),
    );
  }
}

class _Person extends StatelessWidget {
  const _Person({required this.person, required this.role});

  final CoursePerson person;
  final String role;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final url = person.imageUrl ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Row(children: [
        CircleAvatar(
          radius: AppIconSize.md,
          backgroundColor: c.lightPrimary,
          foregroundImage: url.isNotEmpty ? NetworkImage(url) : null,
          child: Icon(Icons.person_rounded, size: AppIconSize.md, color: c.primary),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(person.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
            Text(role, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight)),
          ]),
        ),
      ]),
    );
  }
}

class CourseTeamCard extends StatelessWidget {
  const CourseTeamCard({super.key, required this.page, required this.staff, this.onOpen});

  final CoursePage page;
  final bool staff;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final t = page.team;
    final ar = AppConfig.lang == 'ar';
    String taOf(CoursePerson p) {
      final gs = page.sections.groups.where((g) => g.ta?.id == p.id).map((g) => g.labelFor(ar)).toList();
      return gs.isEmpty ? _t('مساعد تدريس', 'Teaching assistant') : '${_t('مساعد تدريس', 'Teaching assistant')} · ${gs.join((AppConfig.lang == 'ar' ? '، ' : ', '))}';
    }

    final people = <Widget>[
      if (t.instructor != null) _Person(person: t.instructor!, role: _t('المحاضر', 'Instructor')),
      if (staff) for (final a in t.assistants.take(4)) _Person(person: a, role: taOf(a)),
      if (!staff && t.myTa != null)
        _Person(person: t.myTa!, role: '${_t('معيد سكشنك', 'Your section’s assistant')} · ${_groupLabel(page, page.sections.myGroup)}'),
    ];
    return AppSectionCard(
      title: _t('الفريق', 'Team'),
      actions: onOpen == null ? const [] : [_HeadLink(label: _t('فتح', 'Open'), onPressed: onOpen)],
      child: people.isEmpty
          ? _Note(icon: Icons.groups_rounded, text: _t('المحاضر فقط حتى الآن.', 'Only the teacher so far.'))
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: people),
    );
  }
}

class CourseReviewsCard extends StatelessWidget {
  const CourseReviewsCard({super.key, required this.personal, this.onOpen});

  final CoursePagePersonal personal;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final star = AppAreaScope.of(context).role ? c.kit.accent(AppAccent.sun).color : c.accent2;
    final p = personal;
    final open = onOpen == null ? const <Widget>[] : [_HeadLink(label: _t('الكل', 'All'), onPressed: onOpen)];
    if (p.reviews == 0 || p.rating == null) {
      return AppSectionCard(
        title: _t('التقييمات', 'Reviews'),
        actions: open,
        child: _Note(icon: Icons.reviews_rounded, text: _t('لا تقييمات بعد.', 'No reviews yet.')),
      );
    }
    final peak = p.distribution.fold<int>(0, (m, v) => v > m ? v : m);
    return AppSectionCard(
      title: _t('التقييمات', 'Reviews'),
      actions: open,
      // the average and the review count are figures of the course's book (one home per figure): the card keeps the
      // bars
      child: Column(children: [
        for (final (i, n) in p.distribution.take(5).indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppBorder.focus),
            child: Row(children: [
              SizedBox(
                width: AppSpace.xl,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(appNumber(5 - i), style: AppType.meta(context).copyWith(color: c.textLight)),
                  Icon(Icons.star_rounded, size: AppIconSize.xs, color: star),
                ]),
              ),
              Expanded(child: CourseMeter(value: peak == 0 ? 0 : n / peak, color: star)),
              SizedBox(
                width: AppSpace.xl,
                child: Text(appNumber(n), textAlign: TextAlign.end, style: AppType.meta(context).copyWith(color: c.textLight)),
              ),
            ]),
          ),
      ]),
    );
  }
}

class CoursePathCard extends StatelessWidget {
  const CoursePathCard({super.key, required this.path, required this.staff, this.onOpen, this.onEdit});

  final List<CoursePathStep> path;
  final bool staff;
  final ValueChanged<int>? onOpen;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ar = AppConfig.lang == 'ar';
    final edit = staff && onEdit != null
        ? [_HeadLink(label: _t('تعديل المسار', 'Edit path'), onPressed: onEdit)]
        : const <Widget>[];
    // Tea1Course: this course (the selected chip), then each next course, a chevron between them
    Widget arrow() => Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textMedium);
    return AppSectionCard(
      title: _t('بعد هذه الدورة', 'After this course'),
      actions: edit,
      child: path.isEmpty
          ? _Note(
              icon: Icons.route_rounded,
              text: staff ? _t('اقترح الدورة التالية لطلابك.', 'Suggest the next course to your students.') : _t('لم يقترح المعلم دورة تالية بعد.', 'The teacher has not suggested a next course yet.'),
            )
          : Wrap(
              spacing: AppSpace.xs,
              runSpacing: AppSpace.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppChip(label: _t('هذه الدورة', 'This course'), selected: true),
                for (final s in path) ...[
                  arrow(),
                  AppChip(label: s.name(ar), onTap: onOpen == null ? null : () => onOpen!(s.id)),
                ],
              ],
            ),
    );
  }
}

/// The last counted sessions as slim bars (height = the share present), each with its date under it (Tea1Course's
/// attendance card).
class _AttendanceBars extends StatelessWidget {
  const _AttendanceBars({required this.points});

  final List<CoursePageAttendancePoint> points;

  static const double _max = AppDashSize.disc;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final shown = points.length > 6 ? points.sublist(points.length - 6) : points;
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final p in shown)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
            child: Semantics(
              label: '${AppTime.date(p.at, pattern: 'd MMM')} ${appPercent(p.rate)}',
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  constraints: const BoxConstraints(maxWidth: AppSpace.xl),
                  height: (_max * (p.rate / 100).clamp(0.04, 1)).toDouble(),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [set.btnB, Color.lerp(set.btnB, c.cardBg, .45)!]),
                    borderRadius: BorderRadius.circular(AppSpace.xxs + AppBorder.hairline),
                  ),
                ),
                const SizedBox(height: AppSpace.xxs),
                Text(AppTime.date(p.at, pattern: 'd/M'),
                    maxLines: 1, overflow: TextOverflow.clip, softWrap: false, style: AppType.meta(context).copyWith(color: c.textLight)),
              ]),
            ),
          ),
        ),
    ]);
  }
}

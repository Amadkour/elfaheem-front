// lib/features/home/teacher/classroom/teacher_classroom.dart — the teacher's people and their work (D-290, phase 7): three
// configurations of the shared list (entity_list_page.dart), nothing of their own.
//
//   My students    GET /entities/teachers/{me}/students      de-duplicated over my courses, who needs attention first
//   Submissions    GET /entities/teachers/{me}/submissions   every exam, engine result and assignment in my courses
//   Reviews        GET /entities/teachers/{me}/reviews       what students said about my courses
//
// A row opens the student's panel: their progress and history in THIS teacher's courses only (the server scopes it),
// with Message. The tabs live beside the course list ([TeacherCoursesScreen]). The app has no Q&A: reviews are the
// students' voice here.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/entities/entities_api.dart';
import 'package:flutter_education_app/core/entities/entity_models.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show ltrIsolate;
import 'package:flutter_education_app/design/app_data_table.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/master_detail/entity_chip.dart';
import 'package:flutter_education_app/design/master_detail/entity_detail_view.dart' show entityErrorText;
import 'package:flutter_education_app/design/master_detail/entity_list_page.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart';
import 'package:flutter_education_app/design/master_detail/entity_exports.dart';
import 'package:flutter_education_app/design/master_detail/entity_list_tools.dart';

/// The sub-list of [section] of teacher [teacherId], narrowed to the rows of type [T].
Future<EntityPage<T>> _rows<T extends EntityItem>(int teacherId, String section, EntityListQuery q) async {
  final p = await EntitiesApi.instance.page(EntityRef(EntityKind.teacher, teacherId), section, query: q);
  return EntityPage<T>(items: p.items.whereType<T>().toList(), total: p.total, page: p.page, size: p.size, pages: p.pages);
}

/// An avatar and a name, for a table cell.
Widget _personCell(BuildContext context, EntityRef? person, {String? sub}) {
  final name = person?.name ?? '—';
  return Row(children: [
    if (person != null) AppAvatar(name: name, url: person.imageUrl, size: 32),
    AppSpace.gapXs,
    Flexible(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
        if (sub != null) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      ]),
    ),
  ]);
}

/// The student's courses with this teacher by name ("الرياضيات ٣ث، القدرات"); the count when the server sends no names.
String teacherStudentCourses(PersonRow r) {
  final raw = r.json['course_titles'] ?? r.json['course_names'];
  final names = raw is List ? [for (final n in raw) if ('$n'.trim().isNotEmpty) '$n'.trim()] : const <String>[];
  return names.isEmpty ? mdCourses(r.courses) : names.join(AppConfig.lang == 'ar' ? '، ' : ', ');
}

/// The row's way in (the list opens the student's panel on a tap): a chevron that mirrors by itself.
Widget _chevron(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
      child: Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: context.colors.textLight),
    );

/// A student on a phone (Tea1Courses): name and @username, their courses with me by name, the progress bar with its
/// figure and the last activity, the on-track / needs-attention chip, and the chevron.
Widget _studentCard(BuildContext context, PersonRow r) => EntityRowFrame(
      ref: r.person,
      link: false,
      title: r.person.name.isEmpty ? '#${r.person.id}' : r.person.name,
      subtitle: r.username == null ? null : ltrIsolate('@${r.username}'),
      trailing: r.attention
          ? AppStatusBadge(label: 'md_p7_needs_attention'.tr, tone: AppTone.warning, dense: true)
          : AppStatusBadge(label: 'md_p7_on_track'.tr, tone: AppTone.success, dense: true),
      action: _chevron(context),
      body: [
        Text(teacherStudentCourses(r), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context)),
        Row(children: [
          Expanded(child: EntityProgress(r.avgProgress)),
          AppSpace.gapSm,
          Flexible(
            child: Text(r.lastActivityAt == null ? 'md_no_activity'.tr : mdAgo(r.lastActivityAt),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ),
        ]),
      ],
    );

/// A hand-in on a phone: the assessment, who handed it in and for which course, when, and the score or what it waits for.
Widget _submissionCard(BuildContext context, GradeRow g) => EntityRowFrame(
      ref: g.student ?? const EntityRef(EntityKind.student, 0),
      link: false,
      title: g.title.isEmpty ? 'md_p7_grade_untitled'.tr : g.title,
      subtitle: [?g.student?.name, ?g.course?.ref.name, mdDate(g.at)].where((s) => s.isNotEmpty).join(' · '),
      leading: entityToneIcon(context, gradeIcon(g.source), g.passed == false ? AppTone.warning : AppTone.info),
      trailing: gradeBadge(g),
    );

// ── My students ──────────────────────────────────────────────────────────────

EntityListConfig<PersonRow> teacherStudentsList(int teacherId) => EntityListConfig<PersonRow>(
      id: 'teacher_students',
      title: 'md_p7_my_students'.tr,
      rowKind: EntityKind.student,
      load: (q) => _rows<PersonRow>(teacherId, 'students', q),
      idOf: (r) => r.person.id,
      refOf: (r) => r.person,
      searchHint: 'md_p7_search_students'.tr,
      sorts: const ['activity_desc', 'progress_desc', 'name'],
      filter: EntityListFilter('attention', 'md_p7_status'.tr, [('true', 'md_p7_needs_attention'.tr)]),
      empty: EntityListEmpty(Icons.groups_outlined, 'md_p7_empty_students'.tr, message: 'md_p7_empty_students_hint'.tr),
      columns: [
        AppTableColumn(
          key: 'student',
          label: 'md_kind_student'.tr,
          primary: true,
          flex: 3,
          cell: (context, r) => _personCell(context, r.person, sub: r.username == null ? null : '@${r.username}'),
        ),
        AppTableColumn.text(key: 'courses', label: 'md_stat_courses'.tr, flex: 2, text: teacherStudentCourses),
        AppTableColumn(
          key: 'progress',
          label: 'md_stat_avg_progress'.tr,
          flex: 2,
          cell: (context, r) => EntityProgress(r.avgProgress),
        ),
        AppTableColumn.text(
          key: 'activity',
          label: 'md_stat_last_activity'.tr,
          flex: 2,
          text: (r) => r.lastActivityAt == null ? 'md_no_activity'.tr : mdAgo(r.lastActivityAt),
        ),
        AppTableColumn(
          key: 'attention',
          label: 'md_p7_status'.tr,
          flex: 2,
          cell: (context, r) => r.attention
              ? AppStatusBadge(label: 'md_p7_needs_attention'.tr, tone: AppTone.warning, dense: true)
              : AppStatusBadge(label: 'md_p7_on_track'.tr, tone: AppTone.success, dense: true),
        ),
        AppTableColumn(key: 'open', label: '', width: AppTouch.min, showOnPhone: false, cell: (context, r) => _chevron(context)),
      ],
      card: (context, r) => _studentCard(context, r),
      export: entityPersonExport(),
      bulk: [entityMessageBulk<PersonRow>((r) => r.person)],
    );

// ── Submissions ──────────────────────────────────────────────────────────────

EntityListConfig<GradeRow> teacherSubmissionsList(int teacherId) => EntityListConfig<GradeRow>(
      id: 'teacher_submissions',
      title: 'md_p7_sec_submissions'.tr,
      rowKind: EntityKind.student,
      load: (q) => _rows<GradeRow>(teacherId, 'submissions', q),
      idOf: (r) => '${r.source}:${r.id}',
      refOf: (r) => r.student,
      searchHint: 'md_p7_search_submissions'.tr,
      sorts: const ['newest', 'oldest', 'score_desc', 'score_asc'],
      filter: EntityListFilter('state', 'md_p7_status'.tr, [
        for (final s in gradeStates) (s, 'md_p7_grade_$s'.tr),
      ]),
      empty: EntityListEmpty(Icons.assignment_turned_in_outlined, 'md_p7_empty_submissions'.tr),
      columns: [
        AppTableColumn(
          key: 'title',
          label: 'md_p7_assessment'.tr,
          primary: true,
          flex: 3,
          cell: (context, r) => Row(children: [
            entityToneIcon(context, gradeIcon(r.source), r.passed == false ? AppTone.warning : AppTone.info),
            AppSpace.gapXs,
            Flexible(
              child: Text(r.title.isEmpty ? 'md_p7_grade_untitled'.tr : r.title,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
            ),
          ]),
        ),
        AppTableColumn(
          key: 'student',
          label: 'md_kind_student'.tr,
          flex: 2,
          cell: (context, r) => _personCell(context, r.student),
        ),
        AppTableColumn(
          key: 'course',
          label: 'md_kind_course'.tr,
          flex: 2,
          cell: (context, r) => r.course == null ? const SizedBox.shrink() : EntityChip(r.course!.ref),
        ),
        AppTableColumn(key: 'score', label: 'md_p7_score'.tr, cell: (context, r) => gradeBadge(r)),
        AppTableColumn.text(key: 'at', label: 'md_p7_date'.tr, text: (r) => mdDate(r.at)),
      ],
      card: (context, r) => _submissionCard(context, r),
      export: entityGradeExport(),
      bulk: [entityMessageBulk<GradeRow>((r) => r.student)],
    );

// ── Reviews ──────────────────────────────────────────────────────────────────

EntityListConfig<ReviewRow> teacherReviewsList(int teacherId) => EntityListConfig<ReviewRow>(
      id: 'teacher_reviews',
      title: 'md_p7_sec_reviews'.tr,
      rowKind: EntityKind.student,
      load: (q) => _rows<ReviewRow>(teacherId, 'reviews', q),
      idOf: (r) => r.id,
      refOf: (r) => r.student,
      searchHint: 'md_p7_search_reviews'.tr,
      sorts: const ['newest', 'lowest', 'highest'],
      filter: EntityListFilter('stars', 'md_p7_rating'.tr, [
        for (var i = 5; i >= 1; i--) ('$i', '$i ★'),
      ]),
      empty: EntityListEmpty(Icons.reviews_outlined, 'md_p7_empty_reviews'.tr),
      columns: [
        AppTableColumn(
          key: 'student',
          label: 'md_kind_student'.tr,
          primary: true,
          flex: 2,
          cell: (context, r) => _personCell(context, r.student),
        ),
        AppTableColumn(key: 'stars', label: 'md_p7_rating'.tr, cell: (context, r) => EntityStars(r.value)),
        AppTableColumn(
          key: 'course',
          label: 'md_kind_course'.tr,
          flex: 2,
          cell: (context, r) => r.course == null ? const SizedBox.shrink() : EntityChip(r.course!.ref),
        ),
        AppTableColumn.text(key: 'review', label: 'md_p7_review'.tr, flex: 3, text: (r) => r.review ?? '—'),
        AppTableColumn.text(key: 'at', label: 'md_p7_date'.tr, text: (r) => mdDate(r.at)),
      ],
      card: (context, r) => reviewRowFor(context, r, ownerKind: EntityKind.teacher, link: false),
      export: entityReviewExport(),
    );

// ── The tabs ─────────────────────────────────────────────────────────────────

/// What the teacher's "My courses" tab shows.
enum TeacherSpace {
  courses('t1_cs_tab_courses', Icons.auto_stories_rounded),
  students('md_p7_my_students', Icons.groups_rounded),
  submissions('md_p7_sec_submissions', Icons.assignment_turned_in_outlined),
  reviews('md_p7_sec_reviews', Icons.reviews_outlined);

  const TeacherSpace(this.labelKey, this.icon);

  final String labelKey;
  final IconData icon;

  static TeacherSpace? tryParse(String? name) {
    for (final s in values) {
      if (s.name == name) return s;
    }
    return null;
  }
}

/// The strip inside the hero: Courses · My students · Submissions · Reviews as glass chips, the chosen one paper
/// (Tea1Courses). It scrolls sideways when the four do not fit.
class TeacherSpaceTabs extends StatelessWidget {
  const TeacherSpaceTabs({super.key, required this.selected, required this.onSelect});

  final TeacherSpace selected;
  final ValueChanged<TeacherSpace> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    // Tea1Courses .tc-space: a glass track (5 padding, 4 between), 40-high pills, the chosen one white with navy ink
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        padding: const EdgeInsets.all(AppSpace.xxs + 1),
        decoration: BoxDecoration(
          color: c.heroGlass,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
        ),
        // hugs its pills from the start edge; a phone that cannot fit the four scrolls them sideways
        child: LayoutBuilder(builder: (context, box) {
          final pills = [
            for (final s in TeacherSpace.values)
              _SpacePill(
                key: ValueKey('teacher.space.${s.name}'),
                label: s.labelKey.tr,
                icon: s.icon,
                selected: s == selected,
                wide: wide,
                onTap: () => onSelect(s),
              ),
          ];
          final row = <Widget>[for (var i = 0; i < pills.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.xxs), pills[i]]];
          if (box.maxWidth >= 600) return Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: pills);
          return SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(mainAxisSize: MainAxisSize.min, children: row));
        }),
      ),
    );
  }
}

/// One pill of [TeacherSpaceTabs]: 40 high, 18 (13 on a phone) on each side, the row type (label on a phone) bold; white ink at .78 on the
/// glass, the chosen one on white with the navy text, its glyph in the area ink, and a soft shadow.
class _SpacePill extends StatelessWidget {
  const _SpacePill({super.key, required this.label, required this.icon, required this.selected, required this.wide, required this.onTap});

  final String label;
  final IconData icon;
  final bool selected, wide;
  final VoidCallback onTap;

  /// .tc-space a: height 40, padding 0 18 (phone 0 13).
  static const double _height = 40, _padWide = 18, _padPhone = 13;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = AppAreaScope.of(context);
    final ink = selected ? c.textDark : c.onHero.withValues(alpha: .78);
    final radius = BorderRadius.circular(_height / 2);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.onHero : c.onHero.withValues(alpha: 0),
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            height: _height,
            padding: EdgeInsets.symmetric(horizontal: wide ? _padWide : _padPhone),
            decoration: selected ? BoxDecoration(borderRadius: radius, boxShadow: AppShadow.card(context)) : null,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: AppIconSize.sm, color: selected ? area.ink : ink),
              const SizedBox(width: AppSpace.xs),
              Text(label,
                  maxLines: 1,
                  style: (wide ? AppType.row(context) : AppType.label(context))
                      .copyWith(fontWeight: FontWeight.w700, color: ink, height: 1.2)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The hero of the teacher's courses page and of its three lists: title, one line, [stats] (courses only), [action]
/// (wide only) and the space strip under them. [overlap] false: a list that scrolls on its own sits under it.
class TeacherSpaceHero extends StatelessWidget {
  const TeacherSpaceHero({
    super.key,
    required this.space,
    required this.onSelect,
    this.stats = const [],
    this.action,
    this.overlap = true,
    this.showTabs = true,
    this.teacherId,
  });

  /// Given on My students: the hero loads its four figures and offers Export (Tea1Courses students).
  final int? teacherId;

  final TeacherSpace space;
  final ValueChanged<TeacherSpace> onSelect;
  final List<AppHeroStat> stats;
  final Widget? action;
  final bool overlap;
  final bool showTabs;

  @override
  Widget build(BuildContext context) {
    final id = teacherId;
    if (space == TeacherSpace.students && id != null) {
      return TeacherStudentsHero(teacherId: id, overlap: overlap, bottom: showTabs ? TeacherSpaceTabs(selected: space, onSelect: onSelect) : null);
    }
    return AppHero(
        title: space.labelKey.tr,
        subtitle: 't1_cs_sub_${space.name}'.tr,
        stats: stats,
        // the design's head row on a wide screen (the button at the end of the title); under the figures on a phone
        headAction: MediaQuery.sizeOf(context).width >= Breakpoints.mobile ? action : null,
        actions: MediaQuery.sizeOf(context).width >= Breakpoints.mobile ? const [] : [?action],
        overlap: overlap,
        bottom: showTabs ? TeacherSpaceTabs(selected: space, onSelect: onSelect) : null,
      );
  }
}

/// What My students' hero shows: everyone, who was active in the last 30 days, the average progress, who needs a look.
typedef TeacherStudentsSummary = ({int total, int active, int attention, double? progress});

/// The summary from the first 100 rows when they are everyone; past 100 the two counts come from the server's own
/// filters and the average is left out (it would be the average of a page).
Future<TeacherStudentsSummary> loadTeacherStudentsSummary(int teacherId) async {
  final first = await _rows<PersonRow>(teacherId, 'students', const EntityListQuery(size: 100));
  final rows = first.items;
  if (first.total <= rows.length) {
    final since = DateTime.now().toUtc().subtract(const Duration(days: 30));
    final avg = rows.isEmpty ? null : rows.fold<double>(0, (a, r) => a + (r.avgProgress ?? 0)) / rows.length;
    return (
      total: first.total,
      active: rows.where((r) => r.lastActivityAt != null && r.lastActivityAt!.isAfter(since)).length,
      attention: rows.where((r) => r.attention).length,
      progress: avg,
    );
  }
  final counts = await Future.wait([
    _rows<PersonRow>(teacherId, 'students', const EntityListQuery(size: 1, filter: {'activity': 'active'})),
    _rows<PersonRow>(teacherId, 'students', const EntityListQuery(size: 1, filter: {'attention': 'true'})),
  ]);
  return (total: first.total, active: counts[0].total, attention: counts[1].total, progress: null);
}

/// My students' hero (Tea1Courses students): the title and its line, Export, the four figures, the space strip.
class TeacherStudentsHero extends StatefulWidget {
  const TeacherStudentsHero({super.key, required this.teacherId, this.overlap = true, this.bottom, this.loader});

  final int teacherId;
  final bool overlap;
  final Widget? bottom;

  /// The summary (the visual renders pass their own); default [loadTeacherStudentsSummary].
  final Future<TeacherStudentsSummary> Function()? loader;

  @override
  State<TeacherStudentsHero> createState() => _TeacherStudentsHeroState();
}

class _TeacherStudentsHeroState extends State<TeacherStudentsHero> {
  TeacherStudentsSummary? _sum;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await (widget.loader ?? () => loadTeacherStudentsSummary(widget.teacherId))();
      if (mounted) setState(() => _sum = s);
    } catch (_) {
      // the figures are a summary: the list below still loads and says what went wrong
    }
  }

  /// Every student (pages of 100, up to the export's limit) through the Export Studio, in both languages.
  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final e = entityPersonExport();
      final rows = <PersonRow>[];
      var page = 1;
      while (rows.length < e.maxRows) {
        final p = await _rows<PersonRow>(widget.teacherId, 'students', EntityListQuery(page: page, size: 100));
        rows.addAll(p.items);
        if (!p.hasMore) break;
        page++;
      }
      if (!mounted) return;
      await showAppExportSheet(
        context,
        bilingualExport(() => AppTableExport(
              id: 'md.teacher_students',
              title: 'md_p7_my_students'.tr,
              columns: entityPersonExport().columns,
              rows: [for (final r in rows) entityPersonExport().row(r)],
            )),
      );
    } catch (err) {
      showAppNotice(entityErrorText(err), error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _sum;
    return AppHero(
      title: TeacherSpace.students.labelKey.tr,
      subtitle: 't1_cs_sub_students'.tr,
      statsOnPhone: true,
      stats: s == null
          ? const []
          : [
              AppHeroStat(value: '${s.total}', label: 't1_st_students'.tr),
              AppHeroStat(value: '${s.active}', label: 't1_st_active'.tr),
              AppHeroStat(value: s.progress == null ? '—' : '${s.progress!.round()}%', label: 't1_st_progress'.tr),
              AppHeroStat(value: '${s.attention}', label: 't1_st_attention'.tr),
            ],
      actions: [
        AppButton.secondary(
          key: const ValueKey('teacher.students.export'),
          label: 't1_st_export'.tr,
          icon: Icons.file_download_outlined,
          busy: _exporting,
          onPressed: s == null || s.total == 0 || _exporting ? null : _export,
        ),
      ],
      overlap: widget.overlap,
      bottom: widget.bottom,
    );
  }
}

/// The list of [space] (courses are the screen's own).
class TeacherSpaceList extends StatelessWidget {
  const TeacherSpaceList({super.key, required this.space, required this.teacherId});

  final TeacherSpace space;
  final int teacherId;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final Widget list = switch (space) {
      TeacherSpace.students => EntityListPage<PersonRow>(
          key: const ValueKey('teacher.students'), config: teacherStudentsList(teacherId)),
      TeacherSpace.submissions => EntityListPage<GradeRow>(
          key: const ValueKey('teacher.submissions'), config: teacherSubmissionsList(teacherId)),
      TeacherSpace.reviews =>
        EntityListPage<ReviewRow>(key: const ValueKey('teacher.reviews'), config: teacherReviewsList(teacherId)),
      TeacherSpace.courses => const SizedBox.shrink(),
    };
    return ColoredBox(color: c.background, child: list);
  }
}

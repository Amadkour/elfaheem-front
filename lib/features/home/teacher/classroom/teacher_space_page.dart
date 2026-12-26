// lib/features/home/teacher/classroom/teacher_space_page.dart — My students, Submissions and Reviews as Tea1Courses
// draws them: the hero with its figures and Export, then ONE card with search, the filter, the sort, the rows and the
// page numbers.
//
// What to load, the search, the filter and the sorts are the shared configurations of teacher_classroom.dart; a row
// opens the student's panel (master_detail_scaffold.dart). "Full table" opens the shared list with its selection,
// saved views, columns and bulk messages.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/entities/entities_api.dart';
import 'package:flutter_education_app/core/entities/entity_models.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/core/entities/entity_search.dart';
import 'package:flutter_education_app/core/routing/web_history.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show ltrIsolate;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_refresh.dart';
import 'package:flutter_education_app/design/master_detail/entity_detail_view.dart' show entityErrorText;
import 'package:flutter_education_app/design/master_detail/entity_list_page.dart';
import 'package:flutter_education_app/design/master_detail/entity_panel_controller.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart';
import 'package:flutter_education_app/design/master_detail/master_detail_scaffold.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/course_list_card.dart' show CourseSearchField;
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show ExamReviewScreen;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';
import 'package:flutter_education_app/features/home/teacher/classroom/teacher_classroom.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// One column of a wide row.
class TeacherSpaceColumn<T> {
  const TeacherSpaceColumn(this.label, this.flex, this.cell);
  final String label;
  final int flex;
  final Widget Function(BuildContext context, T row) cell;
}

/// One space's page over its shared list configuration.
class TeacherSpaceSpec<T> {
  const TeacherSpaceSpec({
    required this.list,
    required this.columns,
    required this.phone,
    required this.stats,
    required this.allLabel,
    this.action,
  });

  final EntityListConfig<T> list;
  final List<TeacherSpaceColumn<T>> columns;

  /// The row on a phone.
  final Widget Function(BuildContext context, T row, Widget? action) phone;

  /// The hero's figures.
  final Future<List<TeaStat>> Function() stats;

  /// The filter pill while nothing is chosen.
  final String allLabel;

  /// The button at a row's end; the chevron without one.
  final Widget Function(BuildContext context, T row, VoidCallback open)? action;
}

Future<EntityPage<T>> _page<T extends EntityItem>(int teacherId, String section, EntityListQuery q) async {
  final p = await EntitiesApi.instance.page(EntityRef(EntityKind.teacher, teacherId), section, query: q);
  return EntityPage<T>(items: p.items.whereType<T>().toList(), total: p.total, page: p.page, size: p.size, pages: p.pages, summary: p.summary);
}

String _ago(DateTime? at) => at == null ? '—' : appDigits(mdAgo(at));

// ── My students ──────────────────────────────────────────────────────────────

Widget _person(BuildContext context, EntityRef? p, {String? sub}) {
  final name = (p?.name ?? '').isEmpty ? '—' : p!.name;
  return Row(mainAxisSize: MainAxisSize.min, children: [
    TeaFace(name: name, url: p?.imageUrl),
    AppSpace.gapSm,
    Flexible(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
        if (sub != null) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      ]),
    ),
  ]);
}

Widget _plain(BuildContext context, String s, {int lines = 1}) => Text(s,
    maxLines: lines, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w500));

/// The progress: a short bar (the warm tone when the student needs a look) and its figure.
class TeacherProgressBar extends StatelessWidget {
  const TeacherProgressBar(this.value, {super.key, this.low = false});
  final double? value;
  final bool low;

  static const double _width = 90;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (value == null) return Text('—', style: AppType.label(context));
    final v = value!.clamp(0.0, 100.0);
    final area = AppAreaScope.of(context);
    final colors = low ? [c.kit.warmTone.color, Color.lerp(c.kit.warmTone.color, c.onHero, .25)!] : [area.a, area.b];
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _width, maxHeight: AppSpace.xs),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.chip),
            child: ColoredBox(
              color: c.kit.track,
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: v / 100,
                child: DecoratedBox(
                    decoration: BoxDecoration(gradient: LinearGradient(colors: colors), borderRadius: BorderRadius.circular(AppRadius.chip)),
                    child: const SizedBox.expand()),
              ),
            ),
          ),
        ),
      ),
      AppSpace.gapXs,
      Text(appPercent(v.round()), style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
    ]);
  }
}

Widget _attention(BuildContext context, bool on) =>
    TeaTag(on ? 'md_p7_needs_attention'.tr : 'md_p7_on_track'.tr, tone: on ? context.colors.kit.warmTone : context.colors.kit.ok);

TeacherSpaceSpec<PersonRow> teacherStudentsSpec(int teacherId) {
  String? sub(PersonRow r) => r.username == null ? null : ltrIsolate('@${r.username}');
  String last(PersonRow r) => r.lastActivityAt == null ? 'md_no_activity'.tr : _ago(r.lastActivityAt);
  return TeacherSpaceSpec(
    list: teacherStudentsList(teacherId),
    allLabel: t('كل الطلاب', 'All students'),
    stats: () async {
      final s = await loadTeacherStudentsSummary(teacherId);
      return [
        (value: appNumber(s.total), label: 't1_st_students'.tr),
        (value: appNumber(s.active), label: 't1_st_active'.tr),
        if (s.progress != null) (value: appPercent(s.progress!.round()), label: 't1_st_progress'.tr),
        (value: appNumber(s.attention), label: 't1_st_attention'.tr),
      ];
    },
    columns: [
      TeacherSpaceColumn('md_kind_student'.tr, 5, (c, r) => _person(c, r.person, sub: sub(r))),
      TeacherSpaceColumn('md_stat_courses'.tr, 4, (c, r) => _plain(c, teacherStudentCourses(r), lines: 2)),
      TeacherSpaceColumn('md_stat_avg_progress'.tr, 4, (c, r) => TeacherProgressBar(r.avgProgress, low: r.attention)),
      TeacherSpaceColumn('md_stat_last_activity'.tr, 3, (c, r) => Text(last(r), style: AppType.meta(c))),
      TeacherSpaceColumn('md_p7_status'.tr, 3, (c, r) => _attention(c, r.attention)),
    ],
    phone: (c, r, action) => _PhoneRow(head: _person(c, r.person, sub: sub(r)), action: action, line: [
      _plain(c, teacherStudentCourses(r)),
      TeacherProgressBar(r.avgProgress, low: r.attention),
      Text(last(r), style: AppType.meta(c)),
      _attention(c, r.attention),
    ]),
  );
}

// ── Submissions ──────────────────────────────────────────────────────────────

Widget _mark(BuildContext context, GradeRow g) {
  final kit = context.colors.kit;
  final p = g.percentage;
  if (p == null) return TeaTag(g.held ? 'md_p7_grade_held'.tr : t('ما تصحّحت', 'Not graded'));
  return TeaTag(appPercent(p.round()), tone: g.passed == false || p < 50 ? kit.error : (p < 75 ? kit.warn : kit.ok));
}

Widget _assessment(BuildContext context, GradeRow g) {
  final homework = g.source == 'assignment' || g.source == 'project';
  return Row(mainAxisSize: MainAxisSize.min, children: [
    AppIconBox(
        icon: homework ? Icons.format_list_bulleted_rounded : Icons.check_box_outlined,
        tone: homework ? context.colors.kit.primaryTone : AppAreaScope.of(context).tone,
        size: TeaRow.glyph),
    AppSpace.gapSm,
    Flexible(child: Text(g.title.isEmpty ? 'md_p7_grade_untitled'.tr : g.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context))),
  ]);
}

/// The figures of Submissions: all of them, those waiting, and the average mark while every row is in hand (the
/// average of one page would say nothing).
Future<List<TeaStat>> _submissionStats(int teacherId) async {
  final first = await _page<GradeRow>(teacherId, 'submissions', const EntityListQuery(size: 100));
  final rows = first.items;
  final whole = first.total <= rows.length;
  final waiting = whole
      ? rows.where((r) => r.needsReview).length
      : (await _page<GradeRow>(teacherId, 'submissions', const EntityListQuery(size: 1, filter: {'state': 'needs_review'}))).total;
  final marks = [for (final r in rows) ?r.percentage];
  return [
    (value: appNumber(first.total), label: t('تسليم', 'Submissions')),
    (value: appNumber(waiting), label: t('تنتظر التصحيح', 'To grade')),
    if (first.summary['late'] case final num late) (value: appNumber(late), label: t('تسليم متأخر', 'Late')),
    if (whole && marks.isNotEmpty) (value: appPercent((marks.reduce((a, b) => a + b) / marks.length).round()), label: t('متوسط الدرجات', 'Average mark')),
  ];
}

TeacherSpaceSpec<GradeRow> teacherSubmissionsSpec(int teacherId) => TeacherSpaceSpec(
      list: teacherSubmissionsList(teacherId),
      allLabel: t('حالة التصحيح: الكل', 'Grading: all'),
      stats: () => _submissionStats(teacherId),
      columns: [
        TeacherSpaceColumn('md_p7_assessment'.tr, 5, _assessment),
        TeacherSpaceColumn('md_kind_student'.tr, 4, (c, r) => _person(c, r.student)),
        TeacherSpaceColumn('md_kind_course'.tr, 4, (c, r) => _plain(c, r.course?.ref.name ?? '—')),
        TeacherSpaceColumn('md_p7_score'.tr, 3, _mark),
        TeacherSpaceColumn('md_p7_date'.tr, 3, (c, r) => Text(_ago(r.at), style: AppType.meta(c))),
      ],
      phone: (c, r, action) => _PhoneRow(head: _assessment(c, r), action: action, line: [
        _person(c, r.student),
        _plain(c, r.course?.ref.name ?? '—'),
        _mark(c, r),
        Text(_ago(r.at), style: AppType.meta(c)),
      ]),
      // an exam that names itself opens its grading (need_exams.md); anything else opens the student
      action: (context, r, open) {
        final exam = r.needsReview && r.source == 'engine' ? entityIntOrNull(r.json['exam_id']) : null;
        return AppButton.secondary(
          key: ValueKey('teacher.submissions.open.${r.source}.${r.id}'),
          label: exam == null ? t('افتح', 'Open') : t('صحّح', 'Grade'),
          size: AppButtonSize.sm,
          onPressed: exam == null ? open : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ExamReviewScreen(examId: exam, examTitle: r.title))),
        );
      },
    );

// ── Reviews ──────────────────────────────────────────────────────────────────

/// All, the average, the share of five stars and those of the last week; past 100 reviews the counts come from the
/// server's own star filter.
Future<List<TeaStat>> _reviewStats(int teacherId) async {
  final first = await _page<ReviewRow>(teacherId, 'reviews', const EntityListQuery(size: 100));
  final rows = first.items;
  if (first.total == 0) return const [];
  final Map<int, int> stars;
  if (first.total <= rows.length) {
    stars = {for (var i = 1; i <= 5; i++) i: rows.where((r) => r.value == i).length};
  } else {
    final counts = await Future.wait([
      for (var i = 1; i <= 5; i++) _page<ReviewRow>(teacherId, 'reviews', EntityListQuery(size: 1, filter: {'stars': '$i'})),
    ]);
    stars = {for (var i = 1; i <= 5; i++) i: counts[i - 1].total};
  }
  final n = stars.values.fold<int>(0, (a, b) => a + b);
  final since = DateTime.now().toUtc().subtract(const Duration(days: 7));
  return [
    (value: appNumber(first.total), label: t('تقييم', 'Reviews')),
    if (n > 0) (value: appNumber(stars.entries.fold<int>(0, (a, e) => a + e.key * e.value) / n, decimals: 1, fixed: true), label: t('المتوسط', 'Average')),
    if (n > 0) (value: appPercent((100 * stars[5]! / n).round()), label: t('٥ نجوم', '5 stars')),
    (value: appNumber(rows.where((r) => r.at != null && r.at!.isAfter(since)).length), label: t('جديدة', 'New')),
  ];
}

TeacherSpaceSpec<ReviewRow> teacherReviewsSpec(int teacherId) => TeacherSpaceSpec(
      list: teacherReviewsList(teacherId),
      allLabel: t('كل النجوم', 'All stars'),
      stats: () => _reviewStats(teacherId),
      columns: [
        TeacherSpaceColumn('md_kind_student'.tr, 5, (c, r) => _person(c, r.student)),
        TeacherSpaceColumn('md_p7_rating'.tr, 3, (c, r) => _Stars(r.value)),
        TeacherSpaceColumn('md_kind_course'.tr, 4, (c, r) => _plain(c, r.course?.ref.name ?? '—')),
        TeacherSpaceColumn('md_p7_review'.tr, 8, (c, r) => _plain(c, r.review ?? '—', lines: 3)),
        TeacherSpaceColumn('md_p7_date'.tr, 3, (c, r) => Text(_ago(r.at), style: AppType.meta(c))),
      ],
      phone: (c, r, action) => _PhoneRow(head: _person(c, r.student), action: action, line: [
        _Stars(r.value),
        Text(r.course?.ref.name ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(c)),
        if ((r.review ?? '').isNotEmpty)
          Text(r.review!, style: AppType.label(c).copyWith(color: c.colors.textDark, fontWeight: FontWeight.w500, height: 1.6)),
        Text(_ago(r.at), style: AppType.meta(c)),
      ]),
    );

/// Five stars, the given ones in gold.
class _Stars extends StatelessWidget {
  const _Stars(this.value);
  final int value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: appDigits(t('$value من 5 نجوم', '$value of 5 stars')),
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 1; i <= 5; i++) Icon(Icons.star_rounded, size: AppIconSize.sm, color: i <= value ? c.kit.warn.color : c.kit.track),
        ]),
      ),
    );
  }
}

// ── The page ─────────────────────────────────────────────────────────────────

/// A phone row: the head, what it says on a wrapping line, the action at the end.
class _PhoneRow extends StatelessWidget {
  const _PhoneRow({required this.head, required this.line, this.action});
  final Widget head;
  final List<Widget> line;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        head,
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [...line, ?action]),
      ]);
}

/// A space of the teacher's courses page other than the courses themselves.
class TeacherSpacePage extends StatelessWidget {
  const TeacherSpacePage({super.key, required this.space, required this.teacherId, required this.onSelect});

  final TeacherSpace space;
  final int teacherId;
  final ValueChanged<TeacherSpace> onSelect;

  @override
  Widget build(BuildContext context) => switch (space) {
        TeacherSpace.students =>
          TeacherSpaceView<PersonRow>(key: const ValueKey('teacher.students'), space: space, spec: teacherStudentsSpec(teacherId), onSelect: onSelect),
        TeacherSpace.submissions =>
          TeacherSpaceView<GradeRow>(key: const ValueKey('teacher.submissions'), space: space, spec: teacherSubmissionsSpec(teacherId), onSelect: onSelect),
        TeacherSpace.reviews =>
          TeacherSpaceView<ReviewRow>(key: const ValueKey('teacher.reviews'), space: space, spec: teacherReviewsSpec(teacherId), onSelect: onSelect),
        TeacherSpace.courses => const SizedBox.shrink(),
      };
}

class TeacherSpaceView<T> extends StatefulWidget {
  const TeacherSpaceView({super.key, required this.space, required this.spec, required this.onSelect});

  final TeacherSpace space;
  final TeacherSpaceSpec<T> spec;
  final ValueChanged<TeacherSpace> onSelect;

  /// Rows on a page (Tea1Courses).
  static const int pageSize = 8;

  @override
  State<TeacherSpaceView<T>> createState() => _TeacherSpaceViewState<T>();
}

class _TeacherSpaceViewState<T> extends State<TeacherSpaceView<T>> {
  late final _panel = EntityPanelController(rowKind: _c.rowKind);
  final _search = TextEditingController();
  late EntityListQuery _query = _base;
  EntityPage<T>? _data;
  List<TeaStat> _stats = const [];
  bool _loading = true, _exporting = false;
  Object? _error;
  int _ticket = 0;
  Timer? _typing;

  /// The server searches: one request when the typing rests.
  static const _typingPause = Duration(milliseconds: 350);

  EntityListConfig<T> get _c => widget.spec.list;
  EntityListQuery get _base => EntityListQuery(sort: _c.sorts.isEmpty ? null : _c.sorts.first, size: TeacherSpaceView.pageSize);

  @override
  void initState() {
    super.initState();
    final asked = entityQueryFromParams(entityListParams(EntityLinkRequest.takeList()), _base, sorts: _c.sorts, filterKeys: {?_c.filter?.key});
    if (asked != null) {
      _query = asked;
      _search.text = asked.search;
    }
    _load();
    _loadStats();
  }

  @override
  void dispose() {
    WebHistory.instance.setPageQuery(this, 'list', null);
    _typing?.cancel();
    _panel.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadStats() async {
    try {
      final s = await widget.spec.stats();
      if (mounted) setState(() => _stats = s);
    } catch (_) {
      // a summary: the list below still loads and says what went wrong
    }
  }

  Future<void> _load({int page = 1}) async {
    final n = ++_ticket;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final q = _query.copyWith(page: page);
      final p = await _c.load(q);
      if (!mounted || n != _ticket) return;
      setState(() {
        _query = q;
        _data = p;
        _loading = false;
      });
      _panel.siblings = [for (final r in p.items) ?_c.refOf(r)];
      WebHistory.instance.setPageQuery(this, 'list', entityListToken(q, defaultSort: _base.sort));
    } catch (e) {
      if (!mounted || n != _ticket) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  Future<void> _refresh() => Future.wait([_load(page: _query.page), _loadStats()]);

  void _change(EntityListQuery q) {
    _query = q;
    _load();
  }

  void _open(T row) {
    final ref = _c.refOf(row);
    if (ref != null) _panel.open(ref);
  }

  /// Every row of the query (pages of 100, up to the export's limit) through the Export Studio.
  Future<void> _export() async {
    final e = _c.export;
    if (e == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final rows = <T>[];
      for (var page = 1; rows.length < e.maxRows; page++) {
        final p = await _c.load(_query.copyWith(page: page, size: 100));
        rows.addAll(p.items);
        if (!p.hasMore) break;
      }
      if (!mounted) return;
      await showAppExportSheet(
        context,
        bilingualExport(() => AppTableExport(id: 'md.${_c.id}', title: widget.space.labelKey.tr, columns: e.columns, rows: [for (final r in rows) e.row(r)])),
      );
    } catch (err) {
      showAppNotice(entityErrorText(err), error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _fullTable() => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => T2Scope(
            child: BasePage(
              enableFooterWidget: false,
              width: AppWidth.wide,
              appBar: ScreenAppBar(title: widget.space.labelKey.tr),
              child: EntityListPage<T>(config: _c, deepLinks: false),
            ),
          )));

  Widget _filterPill() {
    final f = _c.filter!;
    final v = _query.filter[f.key];
    return TeacherMenuPill<String>(
      key: ValueKey('${_c.id}.filter'),
      icon: Icons.filter_alt_outlined,
      label: f.options.where((o) => o.$1 == v).firstOrNull?.$2 ?? widget.spec.allLabel,
      filled: true,
      value: v ?? '',
      options: [('', widget.spec.allLabel), ...f.options],
      onSelected: (x) => _change(_query.copyWith(filter: x.isEmpty ? const {} : {f.key: x})),
    );
  }

  Widget _sortPill() => TeacherMenuPill<String>(
        key: ValueKey('${_c.id}.sort'),
        icon: Icons.swap_vert_rounded,
        label: mdSortLabel(_query.sort ?? _c.sorts.first),
        value: _query.sort ?? _c.sorts.first,
        options: [for (final s in _c.sorts) (s, mdSortLabel(s))],
        onSelected: (x) => _change(_query.copyWith(sort: x)),
      );

  Widget _tools(bool wide) {
    final search = CourseSearchField(
        controller: _search,
        hint: _c.searchHint ?? 'md_search',
        onChanged: (q) {
          _typing?.cancel();
          _typing = Timer(_typingPause, () {
            if (mounted && q.trim() != _query.search) _change(_query.copyWith(search: q.trim()));
          });
        });
    final pills = [
      if (_c.filter != null) _filterPill(),
      if (_c.sorts.length > 1) _sortPill(),
      TeaRound(
          key: ValueKey('${_c.id}.full'),
          icon: Icons.table_rows_outlined,
          tooltip: t('الجدول الكامل: تحديد ورسائل وأعمدة', 'Full table: select, message, columns'),
          onTap: _fullTable),
    ];
    if (!wide) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        search,
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: pills),
      ]);
    }
    return Row(children: [
      Expanded(child: search),
      for (final p in pills) ...[AppSpace.gapXs, p],
    ]);
  }

  static const double _actionWidth = 92;
  double get _endWidth => widget.spec.action == null ? AppSpace.xl : _actionWidth;

  Widget _rowOf(BuildContext context, T r, {required bool wide}) {
    final c = context.colors;
    final ref = _c.refOf(r);
    final end = widget.spec.action?.call(context, r, () => _open(r)) ??
        (ref == null ? null : Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textDark));
    return InkWell(
      key: ValueKey('${_c.id}.row.${_c.idOf(r)}'),
      onTap: ref == null ? null : () => _open(r),
      onHover: ref == null
          ? null
          : (on) {
              if (on) EntitiesApi.instance.prefetch(ref);
            },
      child: Container(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.strong))),
        child: wide
            ? Row(children: [
                for (final col in widget.spec.columns)
                  Expanded(
                    flex: col.flex,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(end: AppSpace.sm),
                      child: Align(alignment: AlignmentDirectional.centerStart, child: col.cell(context, r)),
                    ),
                  ),
                SizedBox(
                  width: _endWidth,
                  child: end == null ? null : Align(alignment: AlignmentDirectional.centerEnd, child: FittedBox(fit: BoxFit.scaleDown, child: end)),
                ),
              ])
            : widget.spec.phone(context, r, end),
      ),
    );
  }

  Widget _head(BuildContext context) => Container(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.colors.kit.line, width: AppBorder.strong))),
        child: Row(children: [
          for (final col in widget.spec.columns)
            Expanded(
              flex: col.flex,
              child: Text(col.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700)),
            ),
          SizedBox(width: _endWidth),
        ]),
      );

  Widget _body(BuildContext context, bool wide) {
    final d = _data;
    if (_error != null) return AppErrorState(message: entityErrorText(_error), onRetry: () => _load(page: _query.page));
    if (d == null) return const AppListSkeleton(items: 6, padding: EdgeInsets.zero);
    if (d.items.isEmpty) {
      if (_query.search.isEmpty && _query.filter.isEmpty) return AppEmpty(icon: _c.empty.icon, title: _c.empty.title, message: _c.empty.message);
      return AppEmpty(
        icon: Icons.search_off_rounded,
        title: t('ما فيه نتائج', 'No results'),
        actionLabel: t('امسح البحث والتصفية', 'Clear the search and filter'),
        onAction: () {
          _search.clear();
          _change(_query.copyWith(search: '', filter: const {}));
        },
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (wide) _head(context),
      for (final r in d.items) _rowOf(context, r, wide: wide),
      AppSpace.gapSm,
      TeacherPager(
        text: t('نعرض ${appNumber(d.items.length)} من ${appNumber(d.total)}', 'Showing ${d.items.length} of ${d.total}'),
        page: _query.page,
        pages: (d.total / TeacherSpaceView.pageSize).ceil(),
        onPage: (p) => _load(page: p),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => MasterDetailScaffold(
        controller: _panel,
        rootLabel: _c.title,
        deepLinks: true,
        list: AppRefresh(
          onRefresh: _refresh,
          child: T2HeroScroll(
            hero: TeaHero(
              title: widget.space.labelKey.tr,
              subtitle: 't1_cs_sub_${widget.space.name}'.tr,
              keepSubtitle: true,
              ghosts: [
                if (_c.export != null)
                  TeaGlass(
                      key: ValueKey('teacher.${widget.space.name}.export'),
                      label: 't1_st_export'.tr,
                      icon: Icons.file_download_outlined,
                      busy: _exporting,
                      onTap: (_data?.total ?? 0) == 0 || _exporting ? null : _export),
              ],
              phoneGhosts: true,
              stats: _stats,
              tail: TeacherSpaceTabs(selected: widget.space, onSelect: widget.onSelect),
            ),
            children: [
              AppCard(
                child: LayoutBuilder(builder: (context, box) {
                  final wide = box.maxWidth >= 680;
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _tools(wide),
                    AppSpace.gapMd,
                    AnimatedOpacity(opacity: _loading && _data != null ? .5 : 1, duration: AppMotion.of(context).fast, child: _body(context, wide)),
                  ]);
                }),
              ),
            ],
          ),
        ),
      );
}

/// A pill that opens a menu: the filter (filled with the area's colour) or the sort (outlined).
class TeacherMenuPill<V> extends StatelessWidget {
  const TeacherMenuPill({super.key, required this.icon, required this.label, required this.value, required this.options, required this.onSelected, this.filled = false});
  final IconData icon;
  final String label;
  final V value;
  final List<(V, String)> options;
  final ValueChanged<V> onSelected;
  final bool filled;

  static const double _maxLabel = 170;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = AppAreaScope.of(context);
    final ink = filled ? c.onHero : c.textDark;
    return PopupMenuButton<V>(
      tooltip: '',
      initialValue: value,
      onSelected: onSelected,
      color: c.cardBg,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll, side: BorderSide(color: c.divider, width: AppBorder.hairline)),
      itemBuilder: (_) => [for (final (v, l) in options) PopupMenuItem(value: v, child: Text(appDigits(l)))],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
            decoration: BoxDecoration(
              color: filled ? area.a : c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: filled ? area.a : c.kit.line, width: AppBorder.strong),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: AppIconSize.sm, color: ink),
              AppSpace.gapXs,
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxLabel),
                child: Text(appDigits(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "Showing 8 of 74" and the page numbers: previous, up to three around the open one, next.
class TeacherPager extends StatelessWidget {
  const TeacherPager({super.key, required this.text, required this.page, required this.pages, required this.onPage});
  final String text;
  final int page, pages;
  final ValueChanged<int> onPage;

  static const double _box = 36;

  Widget _cell(BuildContext context, {required Widget child, required String label, VoidCallback? onTap, bool on = false}) {
    final c = context.colors;
    final a = AppAreaScope.of(context).a;
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        child: SizedBox(
          width: AppTouch.min - AppSpace.xxs,
          height: AppTouch.min,
          child: Center(
            child: Container(
              width: _box,
              height: _box,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? a : c.cardBg,
                borderRadius: BorderRadius.circular(AppRadius.tile),
                border: Border.all(color: on ? a : c.kit.line, width: AppBorder.strong),
              ),
              child: Opacity(opacity: onTap == null && !on ? .4 : 1, child: child),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = Text(text, style: AppType.meta(context));
    if (pages < 2) return line;
    final from = (page - 1).clamp(1, pages < 3 ? 1 : pages - 2);
    return Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: AppSpace.xs, children: [
      line,
      Row(mainAxisSize: MainAxisSize.min, children: [
        _cell(context,
            label: t('الصفحة اللي قبل', 'Previous page'),
            onTap: page > 1 ? () => onPage(page - 1) : null,
            child: Icon(Icons.chevron_left_rounded, size: AppIconSize.md, color: c.textDark)),
        for (var n = from; n <= pages && n < from + 3; n++)
          _cell(context,
              label: t('صفحة $n', 'Page $n'),
              on: n == page,
              onTap: n == page ? null : () => onPage(n),
              child: Text(appNumber(n),
                  textScaler: TextScaler.noScaling,
                  style: AppType.label(context).copyWith(color: n == page ? c.onHero : c.textDark, fontWeight: FontWeight.w700))),
        _cell(context,
            label: t('الصفحة اللي بعد', 'Next page'),
            onTap: page < pages ? () => onPage(page + 1) : null,
            child: Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textDark)),
      ]),
    ]);
  }
}

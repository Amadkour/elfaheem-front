// "Get result" (Exam Hub, F5): writing the results to a Data Lab column the teacher chooses (contract 1.4: choose or create,
// preview, a plain before / after, confirm). [ResultLabDiff] takes plain values for the layout harness. Totals from Excel are
// the Hub's one import, `../hub_degrees_import_sheet.dart`. A shared exam first asks which courses' Data Lab gets the
// column ([ResultLabCourses], all ticked; D-2890): the server writes each course's own students under the same name.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/paper/review/omr_review.dart' show omrLtr, omrNum;
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show SharedCourse;
import '../tea_sections.dart';

String _v(double? v) => v == null ? '—' : omrNum(v);

class _Count extends StatelessWidget {
  const _Count(this.label, this.value, {this.color});
  final String label;
  final int value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(color: (color ?? c.textMedium).withValues(alpha: .10), borderRadius: BorderRadius.circular(AppRadius.chip)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(teaDigits('$value'), style: AppType.section(context)),
        Text(label, style: AppType.meta(context)),
      ]),
    );
  }
}

/// «في أي دورة؟»: the courses of a shared exam, each with a tick, and «كل الدورات» above them.
class ResultLabCourses extends StatelessWidget {
  const ResultLabCourses({super.key, required this.courses, required this.selected, required this.onChanged});
  final List<SharedCourse> courses;
  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  Widget _row(BuildContext context, {required Key key, required String label, required bool? checked, required VoidCallback onTap, bool strong = false}) => Semantics(
        checked: checked ?? false,
        mixed: checked == null,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.chip),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Row(children: [
              Checkbox(value: checked, tristate: true, onChanged: (_) => onTap()),
              Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: strong ? AppType.bodyStrong(context) : AppType.body(context))),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final all = selected.length == courses.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(t('في Data Lab أي دورة تُكتب الدرجات؟', 'Which course\'s Data Lab should get the marks?'), style: AppType.bodyStrong(context)),
      const SizedBox(height: AppSpace.xxs),
      Text(t('هذا الاختبار مشترك بين عدة دورات. يظهر العمود في كل دورة تختارها، وفيه درجات طلابها فقط.',
          'This exam is shared by several courses. The column appears in every course you choose, with that course\'s own students only.'),
          style: AppType.meta(context)),
      const SizedBox(height: AppSpace.xs),
      _row(context,
          key: const ValueKey('result.lab.course.all'),
          label: t('كل الدورات', 'All courses'),
          checked: all ? true : (selected.isEmpty ? false : null),
          strong: true,
          onTap: () => onChanged(all ? <int>{} : {for (final x in courses) x.id})),
      for (final x in courses)
        _row(context,
            key: ValueKey('result.lab.course.${x.id}'),
            label: x.title,
            checked: selected.contains(x.id),
            onTap: () => onChanged(selected.contains(x.id) ? ({...selected}..remove(x.id)) : {...selected, x.id})),
    ]);
  }
}

/// What each chosen course gets, under the preview of a shared exam.
class ResultLabCourseLines extends StatelessWidget {
  const ResultLabCourseLines({super.key, required this.preview, required this.courses});
  final LabPreviewData preview;
  final List<SharedCourse> courses;

  @override
  Widget build(BuildContext context) {
    String title(int id) => courses.where((x) => x.id == id).firstOrNull?.title ?? '#$id';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final x in preview.courses)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xxs),
          child: Row(children: [
            Expanded(child: Text(title(x.courseId), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body(context))),
            const SizedBox(width: AppSpace.xs),
            Flexible(
              child: Text(
                teaDigits([
                  countText(x.changes, ar1: 'درجة واحدة', ar2: 'درجتان', arFew: '{n} درجات', arMany: '{n} درجة', en1: '1 mark', en: '{n} marks', ar0: 'لا تغيير', en0: 'No change'),
                  if (x.newColumn) t('عمود جديد', 'new column'),
                ].join(' · ')),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: AppType.meta(context),
              ),
            ),
          ]),
        ),
    ]);
  }
}

/// Before and after: who changes and how, what stays, what is held back, who is not in the course, and any scaling.
class ResultLabDiff extends StatelessWidget {
  const ResultLabDiff({super.key, required this.preview});
  final LabPreviewData preview;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = preview;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(teaDigits(t('العمود: «${p.label}»${p.max == null ? '' : ' من ${omrLtr(_v(p.max))}'}', 'Column: "${p.label}"${p.max == null ? '' : ' out of ${_v(p.max)}'}')), style: AppType.bodyStrong(context)),
      const SizedBox(height: AppSpace.xs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        _Count(t('ستتغير', 'Will change'), p.changes.length, color: AppAreaScope.of(context).ink),
        _Count(t('بلا تغيير', 'Unchanged'), p.unchanged),
        if (p.held > 0) _Count(t('محجوزة حتى التصحيح', 'Held until marked'), p.held, color: c.warning),
        if (p.unmatched.isNotEmpty) _Count(p.courses.isEmpty ? t('خارج المقرر', 'Not in the course') : t('خارج الدورات المختارة', 'In none of the chosen courses'), p.unmatched.length, color: c.danger),
      ]),
      if (p.scaled) ...[
        const SizedBox(height: AppSpace.sm),
        TeaBanner(
          icon: Icons.straighten_rounded,
          text: teaDigits(t('الاختبار من ${omrLtr(_v(p.examMax))} والعمود من ${omrLtr(_v(p.max))}، فتُحوَّل كل درجة بالنسبة نفسها.', 'The exam is out of ${_v(p.examMax)} and the column out of ${_v(p.max)}, so every mark is scaled by the same ratio.')),
        ),
      ],
      if (p.overwrites > 0) ...[
        const SizedBox(height: AppSpace.sm),
        TeaBanner(
          icon: Icons.warning_amber_rounded,
          color: c.warning,
          text: teaDigits(t('ستُستبدل ${p.overwrites} من الدرجات الموجودة في هذا العمود.', '${p.overwrites} existing marks in this column will be replaced.')),
        ),
      ],
      if (p.changes.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        Container(
          constraints: const BoxConstraints(maxHeight: 260),
          decoration: BoxDecoration(color: c.inputBg, borderRadius: BorderRadius.circular(AppRadius.chip)),
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
            itemCount: p.changes.length,
            separatorBuilder: (_, _) => Divider(height: 1, color: c.divider.withValues(alpha: .6)),
            itemBuilder: (_, i) {
              final x = p.changes[i];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                child: Row(children: [
                  Expanded(child: Text(x.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textDark))),
                  const SizedBox(width: AppSpace.xs),
                  Text(omrLtr(_v(x.oldValue)), style: AppType.label(context)),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs), child: Icon(Icons.arrow_forward_rounded, size: 14, color: c.textLight)),
                  Text(omrLtr(_v(x.newValue)), style: AppType.bodyStrong(context)),
                ]),
              );
            },
          ),
        ),
      ],
      if (p.unmatched.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        Text(teaDigits(p.courses.isEmpty
            ? t('ليسوا في هذا المقرر ولن تُكتب درجاتهم: ${p.unmatched.take(6).join('، ')}${p.unmatched.length > 6 ? '…' : ''}', 'Not in this course, so not written: ${p.unmatched.take(6).join(', ')}${p.unmatched.length > 6 ? '…' : ''}')
            : t('ليسوا في أي دورة مختارة ولن تُكتب درجاتهم: ${p.unmatched.take(6).join('، ')}${p.unmatched.length > 6 ? '…' : ''}', 'In none of the chosen courses, so not written: ${p.unmatched.take(6).join(', ')}${p.unmatched.length > 6 ? '…' : ''}')),
            style: AppType.meta(context).copyWith(height: 1.45)),
      ],
    ]);
  }
}

/// Opens the Data Lab sheet; true when marks were written. [courses]: a shared exam's courses by name: with more than
/// one the sheet asks which courses' Data Lab to write (all ticked); one course keeps the plain flow.
Future<bool> showResultDataLabSheet(BuildContext context,
        {required ResultsBoard board, required List<LabColumnChoice> columns, ResultsHubApi? api, List<SharedCourse> courses = const []}) async =>
    await showAppSheet<bool>(context, (_) => _DataLabSheet(board: board, columns: columns, api: api ?? ResultsHubApi(), courses: labCourseChoices(board, courses))) ?? false;

class _DataLabSheet extends StatefulWidget {
  const _DataLabSheet({required this.board, required this.columns, required this.api, this.courses = const []});
  final ResultsBoard board;
  final List<LabColumnChoice> columns;
  final ResultsHubApi api;
  final List<SharedCourse> courses;

  @override
  State<_DataLabSheet> createState() => _DataLabSheetState();
}

class _DataLabSheetState extends State<_DataLabSheet> {
  static const _newKey = '__new__';
  late String _pick = labDefaultColumn(widget.columns, lastWritten: widget.board.dataLabColumn, title: widget.board.title) ?? _newKey;
  late final _label = TextEditingController(text: widget.board.title);
  late final _max = TextEditingController(text: omrNum(_examMax));
  late Set<int> _courses = {for (final x in widget.courses) x.id};
  LabPreviewData? _preview;
  bool _busy = false;
  String? _error;

  double? get _examMax => widget.board.stats.gradedEntries.isEmpty ? null : widget.board.stats.gradedEntries.first.maxScore;
  bool get _isNew => _pick == _newKey;

  @override
  void dispose() {
    _label.dispose();
    _max.dispose();
    super.dispose();
  }

  /// The ticked courses in the exam's order; null when the exam has one course (the body an older server knows).
  List<int>? get _courseIds => widget.courses.isEmpty ? null : [for (final x in widget.courses) if (_courses.contains(x.id)) x.id];

  Map<String, dynamic>? _body() {
    final ids = _courseIds;
    if (ids != null && ids.isEmpty) {
      setState(() => _error = t('اختر دورة واحدة على الأقل', 'Choose at least one course'));
      return null;
    }
    if (!_isNew) return {...labBody(columnKey: _pick, courseIds: ids), ...resultLabScopeBody(widget.board)};
    final label = _label.text.trim();
    final max = double.tryParse(_max.text.trim().replaceAll(',', '.'));
    if (label.isEmpty) {
      setState(() => _error = t('اكتب اسم العمود', 'Enter the column\'s name'));
      return null;
    }
    if (max == null || max <= 0) {
      setState(() => _error = t('اكتب الدرجة العظمى للعمود', 'Enter the column\'s full mark'));
      return null;
    }
    return {...labBody(newLabel: label, newMax: max, courseIds: ids), ...resultLabScopeBody(widget.board)};
  }

  Future<void> _previewNow() async {
    final body = _body();
    if (body == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.api.labPreview(widget.board.examId, body);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.ok) {
        _preview = LabPreviewData.fromJson(r.map);
      } else {
        _error = resultErrorText(r);
      }
    });
  }

  Future<void> _apply() async {
    final p = _preview;
    final body = _body();
    if (p == null || body == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.api.labApply(widget.board.examId, body);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      setState(() => _error = resultErrorText(r));
      return;
    }
    final per = r.map['courses'] is List ? [for (final x in r.map['courses'] as List) if (x is Map) x] : const <Map>[];
    final many = per.length > 1;
    final written = many ? per.fold<int>(0, (n, x) => n + ((x['written'] as num?)?.toInt() ?? 0)) : (r.map['written'] as num?)?.toInt() ?? 0;
    final skipped = many ? per.fold<int>(0, (n, x) => n + ((x['skipped'] as num?)?.toInt() ?? 0)) : (r.map['skipped'] as num?)?.toInt() ?? 0;
    final done = countText(written, ar1: 'كُتبت درجة واحدة', ar2: 'كُتبت درجتان', arFew: 'كُتبت {n} درجات', arMany: 'كُتبت {n} درجة', en1: '1 mark written', en: '{n} marks written', ar0: 'لم تُكتب أي درجة', en0: 'No marks written');
    final where = many
        ? countText(per.length, ar1: 'في دورة واحدة', ar2: 'في دورتين', arFew: 'في {n} دورات', arMany: 'في {n} دورة', en1: 'in 1 course', en: 'in {n} courses')
        : '';
    final head = many ? t('$done في «${p.label}» $where', '$done to "${p.label}" $where') : t('$done في «${p.label}»', '$done to "${p.label}"');
    showAppNotice(skipped == 0 ? head : t('$head، وتعذّرت كتابة $skipped', '$head, $skipped not written'));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = _preview;
    final scope = resultLabScopeLine(widget.board);
    return AppSheetContent(icon: Icons.table_chart_rounded, title: t('الكتابة في Data Lab', 'Write to the Data Lab'), children: [
      if (scope != null) ...[
        TeaBanner(key: const ValueKey('result.lab.scope'), icon: Icons.layers_outlined, text: scope),
        const SizedBox(height: AppSpace.sm),
      ],
      if (p == null) ...[
        if (widget.courses.isNotEmpty) ...[
          ResultLabCourses(
              courses: widget.courses,
              selected: _courses,
              onChanged: (v) => setState(() {
                    _courses = v;
                    _error = null;
                  })),
          const SizedBox(height: AppSpace.sm),
        ],
        Text(t('أين تُكتب الدرجات؟', 'Where should the marks go?'), style: AppType.bodyStrong(context)),
        const SizedBox(height: AppSpace.xs),
        Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
          for (final x in widget.columns)
            AppChoiceChip(key: ValueKey('result.lab.${x.key}'), label: '${x.label} (${omrLtr(omrNum(x.max))})', selected: _pick == x.key, onTap: () => setState(() => _pick = x.key)),
          AppChoiceChip(key: const ValueKey('result.lab.new'), label: t('عمود جديد', 'New column'), icon: Icons.add_rounded, selected: _isNew, onTap: () => setState(() => _pick = _newKey)),
        ]),
        if (_isNew) ...[
          const SizedBox(height: AppSpace.sm),
          AppField(controller: _label, label: t('اسم العمود', 'Column name')),
          const SizedBox(height: AppSpace.xs),
          Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: AppNumberField(controller: _max, label: t('الدرجة العظمى', 'Full mark'), min: 0, decimals: 2)),
        ],
      ] else ...[
        ResultLabDiff(preview: p),
        if (p.courses.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          ResultLabCourseLines(preview: p, courses: widget.courses),
        ],
      ],
      if (_error != null) ...[
        const SizedBox(height: AppSpace.sm),
        TeaBanner(icon: Icons.error_outline_rounded, color: c.danger, text: _error!),
      ],
      const SizedBox(height: AppSpace.md),
      if (p == null)
        AppPrimaryButton(key: const ValueKey('result.lab.preview'), label: t('معاينة التغييرات', 'Preview the changes'), icon: Icons.visibility_outlined, busy: _busy, onPressed: _busy ? null : _previewNow)
      else ...[
        AppPrimaryButton(
          key: const ValueKey('result.lab.apply'),
          label: p.changes.isEmpty ? t('لا يوجد ما يُكتب', 'Nothing to write') : countText(p.changes.length, ar1: 'كتابة درجة واحدة', ar2: 'كتابة درجتين', arFew: 'كتابة {n} درجات', arMany: 'كتابة {n} درجة', en1: 'Write 1 mark', en: 'Write {n} marks'),
          icon: Icons.check_rounded,
          busy: _busy,
          onPressed: _busy || p.changes.isEmpty ? null : _apply,
        ),
        AppButton.link(label: t('اختيار عمود آخر', 'Choose another column'), onPressed: _busy ? null : () => setState(() => _preview = null)),
      ],
    ]);
  }
}

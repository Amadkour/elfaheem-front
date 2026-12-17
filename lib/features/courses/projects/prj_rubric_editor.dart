// lib/features/courses/projects/prj_rubric_editor.dart — step 5 of the project editor: «معايير التقييم». Each criterion
// is a title, an optional description and its points; the project's grade is their sum. With no criteria the teacher
// gives one total (`max_points`). The editor owns its text controllers and reports every change through [onChanged]
// as plain [PrjCriterion]s (a PUT replaces the whole list, so ids are not kept).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import 'prj_models.dart';
import 'prj_texts.dart';

/// The most points one criterion (or the whole project) can carry.
const double kPrjMaxPoints = 1000;

/// Where a criterion row puts its points beside the title instead of under it.
const double _kRowSideBySide = 560;

/// A ready start for an empty rubric.
List<PrjCriterion> prjStarterRubric() => [
      PrjCriterion(title: t('صحة الحل', 'Correctness'), description: t('يعمل كما هو مطلوب', 'Works as asked'), points: 8),
      PrjCriterion(title: t('جودة العمل', 'Quality'), description: t('منظم وواضح وسهل القراءة', 'Organised, clear and readable'), points: 6),
      PrjCriterion(title: t('التوثيق', 'Documentation'), description: t('شرح الخطوات والقرارات', 'Explains the steps and choices'), points: 3),
      PrjCriterion(title: t('العرض', 'Presentation'), description: t('تسليم مرتب في موعده', 'A tidy delivery on time'), points: 3),
    ];

/// The sum of [criteria]'s points.
double prjRubricTotal(List<PrjCriterion> criteria) => criteria.fold(0.0, (a, c) => a + c.points);

/// The first problem of a rubric, or null (also used by the editor's «التالي»).
String? prjRubricError(List<PrjCriterion> criteria, double maxPoints) {
  if (criteria.isEmpty) {
    return maxPoints > 0 && maxPoints <= kPrjMaxPoints ? null : t('اكتب درجة المشروع، أو أضف معايير', 'Give the project a total, or add criteria');
  }
  for (var i = 0; i < criteria.length; i++) {
    final c = criteria[i];
    if (c.title.trim().isEmpty) return t('اكتب اسم المعيار ${i + 1}', 'Name criterion ${i + 1}');
    if (c.points <= 0 || c.points > kPrjMaxPoints) return t('اكتب درجة المعيار ${i + 1}', 'Give criterion ${i + 1} its points');
  }
  return null;
}

class PrjRubricEditor extends StatefulWidget {
  const PrjRubricEditor({
    super.key,
    required this.criteria,
    required this.maxPoints,
    required this.onChanged,
    required this.onMaxPoints,
    this.enabled = true,
  });

  final List<PrjCriterion> criteria;
  final double maxPoints;
  final ValueChanged<List<PrjCriterion>> onChanged;
  final ValueChanged<double> onMaxPoints;
  final bool enabled;

  @override
  State<PrjRubricEditor> createState() => _PrjRubricEditorState();
}

class _Row {
  _Row(PrjCriterion c, this.key)
      : title = TextEditingController(text: c.title),
        description = TextEditingController(text: c.description ?? ''),
        points = TextEditingController(text: c.points > 0 ? prjNum(c.points) : '');
  final int key;
  final TextEditingController title;
  final TextEditingController description;
  final TextEditingController points;

  PrjCriterion get value => PrjCriterion(
        title: title.text.trim(),
        description: description.text.trim().isEmpty ? null : description.text.trim(),
        points: double.tryParse(points.text.trim().replaceAll(',', '.')) ?? 0,
      );

  void dispose() {
    title.dispose();
    description.dispose();
    points.dispose();
  }
}

class _PrjRubricEditorState extends State<PrjRubricEditor> {
  final _rows = <_Row>[];
  var _next = 0;
  late final TextEditingController _max = TextEditingController(text: widget.maxPoints > 0 ? prjNum(widget.maxPoints) : '');

  @override
  void initState() {
    super.initState();
    for (final c in widget.criteria) {
      _rows.add(_Row(c, _next++));
    }
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    _max.dispose();
    super.dispose();
  }

  void _emit() {
    widget.onChanged([for (final r in _rows) r.value]);
    setState(() {});
  }

  void _add([List<PrjCriterion>? many]) {
    for (final c in many ?? [const PrjCriterion(title: '', points: 0)]) {
      _rows.add(_Row(c, _next++));
    }
    _emit();
  }

  void _remove(int i) {
    _rows.removeAt(i).dispose();
    _emit();
  }

  void _move(int i, int by) {
    final j = i + by;
    if (j < 0 || j >= _rows.length) return;
    final r = _rows.removeAt(i);
    _rows.insert(j, r);
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = prjRubricTotal([for (final r in _rows) r.value]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_rows.isEmpty) ...[
        AppNumberField.plain(
          key: const ValueKey('prj.rubric.max'),
          controller: _max,
          label: t('درجة المشروع', 'The project\'s total'),
          min: 0,
          max: kPrjMaxPoints,
          decimals: 1,
          enabled: widget.enabled,
          helper: t('أو أضف معايير لتكون الدرجة مجموعها', 'Or add criteria: the total is then their sum'),
          onChanged: (v) => widget.onMaxPoints((v ?? 0).toDouble()),
        ),
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppButton.tonal(
            key: const ValueKey('prj.rubric.add'),
            label: t('أضف معيارًا', 'Add a criterion'),
            icon: Icons.add_rounded,
            onPressed: widget.enabled ? () => _add() : null,
          ),
          AppButton.ghost(
            key: const ValueKey('prj.rubric.starter'),
            label: t('معايير جاهزة', 'Ready rubric'),
            icon: Icons.auto_awesome_outlined,
            onPressed: widget.enabled ? () => _add(prjStarterRubric()) : null,
          ),
        ]),
      ] else ...[
        for (var i = 0; i < _rows.length; i++) ...[
          if (i > 0) AppSpace.gapSm,
          _CriterionCard(
            key: ValueKey('prj.rubric.row.${_rows[i].key}'),
            row: _rows[i],
            index: i,
            count: _rows.length,
            enabled: widget.enabled,
            onChanged: _emit,
            onRemove: () => _remove(i),
            onUp: () => _move(i, -1),
            onDown: () => _move(i, 1),
          ),
        ],
        AppSpace.gapSm,
        AppCard(
          variant: AppCardVariant.tint,
          child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.sm, children: [
            Text(t('مجموع الدرجات', 'Total'), style: AppType.bodyStrong(context)),
            Text(
              t('${prjNum(total)} درجة', '${prjNum(total)} points'),
              key: const ValueKey('prj.rubric.total'),
              style: AppType.figure(context).copyWith(color: c.textDark),
            ),
          ]),
        ),
        AppSpace.gapSm,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.tonal(
            key: const ValueKey('prj.rubric.add'),
            label: t('أضف معيارًا', 'Add a criterion'),
            icon: Icons.add_rounded,
            onPressed: widget.enabled ? () => _add() : null,
          ),
        ),
      ],
    ]);
  }
}

class _CriterionCard extends StatelessWidget {
  const _CriterionCard({
    super.key,
    required this.row,
    required this.index,
    required this.count,
    required this.enabled,
    required this.onChanged,
    required this.onRemove,
    required this.onUp,
    required this.onDown,
  });

  final _Row row;
  final int index;
  final int count;
  final bool enabled;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final VoidCallback onUp;
  final VoidCallback onDown;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = AppField(
      key: ValueKey('prj.rubric.$index.title'),
      controller: row.title,
      label: t('المعيار ${index + 1}', 'Criterion ${index + 1}'),
      hint: t('مثل: صحة الحل', 'e.g. Correctness'),
      maxLength: 120,
      enabled: enabled,
      onChanged: (_) => onChanged(),
    );
    final points = AppNumberField.plain(
      key: ValueKey('prj.rubric.$index.points'),
      controller: row.points,
      label: t('الدرجة', 'Points'),
      min: 0,
      max: kPrjMaxPoints,
      decimals: 1,
      enabled: enabled,
      onChanged: (_) => onChanged(),
    );
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, box) {
          if (box.maxWidth < _kRowSideBySide) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [title, points]);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 3, child: title),
            AppSpace.gapSm,
            Expanded(child: points),
          ]);
        }),
        AppField(
          key: ValueKey('prj.rubric.$index.description'),
          controller: row.description,
          label: t('الوصف (اختياري)', 'Description (optional)'),
          hint: t('وش اللي يستاهل الدرجة كاملة؟', 'What earns the full points?'),
          maxLines: 2,
          maxLength: 500,
          enabled: enabled,
          onChanged: (_) => onChanged(),
        ),
        Row(children: [
          Expanded(
            child: Text(t('المعيار ${index + 1} من $count', 'Criterion ${index + 1} of $count'), style: AppType.meta(context).copyWith(color: c.textLight)),
          ),
          AppIconButton(
            icon: Icons.arrow_upward_rounded,
            tooltip: t('انقله لأعلى', 'Move up'),
            onPressed: enabled && index > 0 ? onUp : null,
          ),
          AppIconButton(
            icon: Icons.arrow_downward_rounded,
            tooltip: t('انقله لأسفل', 'Move down'),
            onPressed: enabled && index < count - 1 ? onDown : null,
          ),
          AppIconButton(
            key: ValueKey('prj.rubric.$index.remove'),
            icon: Icons.delete_outline_rounded,
            tooltip: t('احذف المعيار', 'Remove the criterion'),
            danger: true,
            onPressed: enabled ? onRemove : null,
          ),
        ]),
      ]),
    );
  }
}

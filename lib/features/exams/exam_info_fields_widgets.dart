// Information fields (back D-2730), the widgets: [ExamInfoFieldsEditor] is the teacher's list (the wizard's Settings
// step and «إعدادات الاختبار»), [ExamInfoFieldsForm] is what the student fills in before the first question (under the
// rules on the start page). Both take plain values; the pure part is exam_info_fields.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_info_fields.dart';

// ── the teacher's list ─────────────────────────────────────────────────────────────────────────────────────────────

class _Row {
  _Row(ExamInfoField f)
      : key = f.key,
        label = TextEditingController(text: f.label),
        kind = f.kind,
        required = f.required;
  final String key;
  final TextEditingController label;
  InfoKind kind;
  bool required;

  ExamInfoField get field => ExamInfoField(key: key, label: label.text.trim(), kind: kind, required: required);
}

/// «بيانات يكتبها الطالب»: up to five fields, each a name, a kind and required or not. Reports every change through
/// [onChanged]; [fields] is read once (the editor owns the rows afterwards).
class ExamInfoFieldsEditor extends StatefulWidget {
  const ExamInfoFieldsEditor({super.key, required this.fields, required this.onChanged, this.enabled = true, this.showTitle = true});
  final List<ExamInfoField> fields;
  final ValueChanged<List<ExamInfoField>> onChanged;
  final bool enabled;
  final bool showTitle;

  @override
  State<ExamInfoFieldsEditor> createState() => _ExamInfoFieldsEditorState();
}

class _ExamInfoFieldsEditorState extends State<ExamInfoFieldsEditor> {
  late final List<_Row> _rows = [for (final f in widget.fields) _Row(f)];

  @override
  void dispose() {
    for (final r in _rows) {
      r.label.dispose();
    }
    super.dispose();
  }

  void _emit() => widget.onChanged([for (final r in _rows) r.field]);

  void _add(ExamInfoField f) {
    if (_rows.length >= kMaxInfoFields) return;
    setState(() => _rows.add(_Row(f)));
    _emit();
  }

  void _remove(int i) {
    final r = _rows.removeAt(i);
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => r.label.dispose());
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = widget.enabled;
    final used = {for (final r in _rows) r.label.text.trim()};
    final presets = infoFieldPresets().where((p) => !used.contains(p.label)).toList();
    final full = _rows.length >= kMaxInfoFields;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (widget.showTitle)
        AppSectionTitle(t('بيانات يكتبها الطالب', 'Details students fill in'),
            subtitle: t('تُطلب قبل السؤال الأول ولا درجة لها، وتظهر أعمدةً في النتائج',
                'Asked before the first question, never graded; they show as columns in the results')),
      for (var i = 0; i < _rows.length; i++) ...[
        AppCard(
          key: ValueKey('info.row.$i'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            AppField(
              key: ValueKey('info.label.$i'),
              controller: _rows[i].label,
              label: t('اسم الحقل', 'Field name'),
              hint: t('مثل: البريد الأكاديمي', 'e.g. Academic e-mail'),
              enabled: on,
              maxLength: 80,
              errorText: _rows[i].label.text.trim().isEmpty ? t('اكتب اسم الحقل', 'Name the field') : null,
              onChanged: (_) {
                setState(() {});
                _emit();
              },
            ),
            AppSpace.gapXs,
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final k in InfoKind.values)
                AppChip(
                    key: ValueKey('info.kind.$i.${k.name}'),
                    label: infoKindLabel(k),
                    selected: _rows[i].kind == k,
                    onTap: on
                        ? () {
                            setState(() => _rows[i].kind = k);
                            _emit();
                          }
                        : null),
            ]),
            Row(children: [
              Expanded(
                child: AppSwitchTile(
                  key: ValueKey('info.required.$i'),
                  title: t('مطلوب', 'Required'),
                  subtitle: t('لا يبدأ الطالب قبل كتابته', 'The student cannot start without it'),
                  value: _rows[i].required,
                  onChanged: on
                      ? (v) {
                          setState(() => _rows[i].required = v);
                          _emit();
                        }
                      : null,
                ),
              ),
              AppIconButton(
                key: ValueKey('info.remove.$i'),
                icon: Icons.delete_outline_rounded,
                tooltip: t('حذف الحقل', 'Remove the field'),
                danger: true,
                onPressed: on ? () => _remove(i) : null,
              ),
            ]),
          ]),
        ),
        AppSpace.gapSm,
      ],
      if (_rows.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: Text(t('لا حقول: يبدأ الطالب مباشرة.', 'No fields: students start straight away.'),
              style: AppType.meta(context).copyWith(color: c.textMedium)),
        ),
      if (on && !full)
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppButton.secondary(
              key: const ValueKey('info.add'),
              label: t('إضافة حقل', 'Add a field'),
              icon: Icons.add_rounded,
              size: AppButtonSize.sm,
              onPressed: () => _add(ExamInfoField(label: ''))),
          for (final p in presets)
            AppChip(key: ValueKey('info.preset.${p.kind.name}'), label: p.label, icon: Icons.add_rounded, onTap: () => _add(p)),
        ])
      else if (full)
        Text(t('خمسة حقول على الأكثر', 'At most $kMaxInfoFields fields'), style: AppType.meta(context).copyWith(color: c.textMedium)),
    ]);
  }
}

// ── the student's form ─────────────────────────────────────────────────────────────────────────────────────────────

/// The fields before the first question. [showErrors] turns on the "required" messages (after a tap on Start).
class ExamInfoFieldsForm extends StatefulWidget {
  const ExamInfoFieldsForm({super.key, required this.fields, required this.values, required this.onChanged, this.showErrors = false});
  final List<ExamInfoField> fields;
  final Map<String, String> values;
  final ValueChanged<Map<String, String>> onChanged;
  final bool showErrors;

  @override
  State<ExamInfoFieldsForm> createState() => _ExamInfoFieldsFormState();
}

class _ExamInfoFieldsFormState extends State<ExamInfoFieldsForm> {
  late final Map<String, TextEditingController> _c = {
    for (final f in widget.fields) f.key: TextEditingController(text: widget.values[f.key] ?? ''),
  };

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextInputType _keyboard(InfoKind k) => switch (k) {
        InfoKind.email => TextInputType.emailAddress,
        InfoKind.number => TextInputType.number,
        InfoKind.text => TextInputType.text,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(t('بياناتك', 'Your details'), style: AppType.label(context).copyWith(color: c.textDark)),
      const SizedBox(height: AppSpace.xxs),
      Text(t('يطلبها المعلم قبل الاختبار، ولا درجة لها.', 'Your teacher asks for these before the exam; they carry no grade.'),
          style: AppType.meta(context).copyWith(color: c.textMedium, height: 1.5)),
      AppSpace.gapSm,
      for (final f in widget.fields) ...[
        AppField(
          key: ValueKey('info.value.${f.key}'),
          controller: _c[f.key] ??= TextEditingController(),
          label: f.label,
          required: f.required,
          keyboard: _keyboard(f.kind),
          ltr: f.kind != InfoKind.text,
          maxLength: 200,
          autofillHints: f.kind == InfoKind.email ? const [AutofillHints.email] : null,
          textInputAction: TextInputAction.next,
          errorText: infoValueProblem(f, _c[f.key]!.text, strict: widget.showErrors),
          onChanged: (_) {
            setState(() {});
            widget.onChanged({for (final e in _c.entries) e.key: e.value.text});
          },
        ),
        AppSpace.gapSm,
      ],
    ]);
  }
}

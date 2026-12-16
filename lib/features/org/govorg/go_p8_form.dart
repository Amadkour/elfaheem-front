// lib/features/org/govorg/go_p8_form.dart — the one small form every Phase 8 sheet uses: a title, fields of four kinds
// (text, number, date, choice, switch) and one primary button. It returns plain values; the page sends them.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'go_models.dart';

enum GoFieldKind { text, number, date, choice, flag }

class GoField {
  const GoField(this.key, this.label, {this.kind = GoFieldKind.text, this.required = false, this.initial, this.options = const [], this.multiline = false});

  final String key, label;
  final GoFieldKind kind;
  final bool required, multiline;
  final String? initial;
  final List<({String value, String label})> options;
}

final _dateRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');

class GoFormSheet extends StatefulWidget {
  const GoFormSheet({super.key, required this.title, required this.fields, this.subtitle, this.submitLabel});

  final String title;
  final String? subtitle, submitLabel;
  final List<GoField> fields;

  @override
  State<GoFormSheet> createState() => _GoFormSheetState();
}

class _GoFormSheetState extends State<GoFormSheet> {
  late final Map<String, TextEditingController> _text = {
    for (final f in widget.fields)
      if (f.kind == GoFieldKind.text || f.kind == GoFieldKind.number || f.kind == GoFieldKind.date) f.key: TextEditingController(text: f.initial ?? ''),
  };
  late final Map<String, String?> _choice = {for (final f in widget.fields) if (f.kind == GoFieldKind.choice) f.key: f.initial ?? (f.required ? null : '')};
  late final Map<String, bool> _flag = {for (final f in widget.fields) if (f.kind == GoFieldKind.flag) f.key: f.initial == 'true'};

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool _valid(GoField f) {
    final v = _text[f.key]?.text.trim() ?? '';
    switch (f.kind) {
      case GoFieldKind.text:
        return !f.required || v.isNotEmpty;
      case GoFieldKind.number:
        return v.isEmpty ? !f.required : num.tryParse(v.replaceAll(',', '')) != null;
      case GoFieldKind.date:
        return v.isEmpty ? !f.required : (_dateRe.hasMatch(v) && DateTime.tryParse(v) != null);
      case GoFieldKind.choice:
        return !f.required || (_choice[f.key] ?? '').isNotEmpty;
      case GoFieldKind.flag:
        return true;
    }
  }

  Map<String, dynamic> _values() => {
        for (final f in widget.fields)
          if (f.kind == GoFieldKind.flag)
            f.key: _flag[f.key] ?? false
          else if (f.kind == GoFieldKind.choice)
            f.key: _choice[f.key] ?? ''
          else if (f.kind == GoFieldKind.number)
            f.key: _text[f.key]!.text.trim().isEmpty ? null : num.parse(_text[f.key]!.text.trim().replaceAll(',', ''))
          else
            f.key: _text[f.key]!.text.trim(),
      };

  @override
  Widget build(BuildContext context) {
    final ok = widget.fields.every(_valid);
    return AppSheetContent(
      title: widget.title,
      subtitle: widget.subtitle,
      children: [
        for (final f in widget.fields) ...[
          switch (f.kind) {
            GoFieldKind.choice => AppDropdown<String>(
                value: _choice[f.key],
                decoration: InputDecoration(labelText: f.label),
                items: [for (final o in f.options) DropdownMenuItem(value: o.value, child: Text(o.label))],
                onChanged: (v) => setState(() => _choice[f.key] = v),
              ),
            GoFieldKind.flag => AppSwitchTile(title: f.label, value: _flag[f.key] ?? false, onChanged: (v) => setState(() => _flag[f.key] = v)),
            _ => AppField(
                controller: _text[f.key]!,
                label: f.label,
                required: f.required,
                maxLines: f.multiline ? 3 : 1,
                keyboard: f.kind == GoFieldKind.number ? const TextInputType.numberWithOptions(decimal: true) : (f.kind == GoFieldKind.date ? TextInputType.datetime : null),
                ltr: f.kind != GoFieldKind.text,
                hint: f.kind == GoFieldKind.date ? gs('p8_date_hint') : null,
                onChanged: (_) => setState(() {}),
              ),
          },
          const SizedBox(height: AppSpace.sm),
        ],
        AppButtonRow(primary: AppButton(label: widget.submitLabel ?? gs('p8_save'), onPressed: ok ? () => Navigator.of(context).pop(_values()) : null)),
      ],
    );
  }
}

/// Shows the form as a sheet; null when dismissed.
Future<Map<String, dynamic>?> goForm(BuildContext context, {required String title, required List<GoField> fields, String? subtitle, String? submitLabel}) =>
    showAppSheet<Map<String, dynamic>>(context, (_) => GoFormSheet(title: title, subtitle: subtitle, fields: fields, submitLabel: submitLabel));

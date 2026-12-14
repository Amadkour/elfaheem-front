// Grade Cam: the session's setup. Subject, how many questions (1 to 10, a stepper), the max of a question (one value
// for all, or a different one for each), the coursework max, the practical / oral mark and half marks. It produces a
// GcSetup and checks it with GcSetup.problem. In review mode a step comes first: upload the sheet (the caller picks
// the file; this form only asks for it and shows its name).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import '../grade_cam_rules.dart';
import '../grade_cam_session.dart' show GcMode;

/// The words for a [GcSetup.problem] key.
String gcSetupProblemText(String key) => switch (key) {
      'questions_range' => t('عدد الأسئلة من ١ إلى ١٠', 'Questions: 1 to 10'),
      'question_max_count' => t('اكتب الدرجة العظمى لكل سؤال', 'Enter the maximum of every question'),
      'question_max_positive' => t('الدرجة العظمى للسؤال أكبر من صفر', 'A question\'s maximum must be above zero'),
      'max_positive' => t('الدرجات العظمى لا تكون سالبة، والعملي أكبر من صفر', 'Maximums cannot be negative; the practical mark must be above zero'),
      _ => t('راجع الأرقام', 'Check the numbers'),
    };

class GcSetupForm extends StatefulWidget {
  const GcSetupForm({super.key, required this.mode, this.sheetName, this.onUploadSheet, this.initial, required this.onContinue});

  final GcMode mode;

  /// Review mode: the uploaded sheet's file name; null = not uploaded yet, so the upload step shows first.
  final String? sheetName;
  final VoidCallback? onUploadSheet;
  final GcSetup? initial;
  final ValueChanged<GcSetup> onContinue;

  @override
  State<GcSetupForm> createState() => _GcSetupFormState();
}

class _GcSetupFormState extends State<GcSetupForm> {
  late final TextEditingController _subject = TextEditingController(text: widget.initial?.subject ?? '');
  late int _questions = widget.initial?.questions ?? 5;
  late bool _different = (widget.initial?.questionMax.length ?? 1) > 1;
  late List<num?> _maxes = [
    if (widget.initial != null) ...widget.initial!.questionMax else 10,
  ];
  late num? _courseworkMax = widget.initial?.courseworkMax ?? 20;
  late bool _practical = widget.initial?.practical ?? false;
  late num? _practicalMax = (widget.initial?.practical ?? false) ? widget.initial!.practicalMax : 10;
  late bool _half = widget.initial?.halfMarks ?? false;

  @override
  void dispose() {
    _subject.dispose();
    super.dispose();
  }

  num? get _one => _maxes.isEmpty ? null : _maxes.first;

  GcSetup get _setup {
    final list = _different ? [for (var i = 0; i < _questions; i++) (i < _maxes.length ? _maxes[i] : _one) ?? 0] : [_one ?? 0];
    return GcSetup(
      subject: _subject.text.trim(),
      questions: _questions,
      questionMax: list,
      courseworkMax: _courseworkMax ?? 0,
      practical: _practical,
      practicalMax: _practical ? (_practicalMax ?? 0) : 0,
      halfMarks: _half,
    );
  }

  void _setQuestions(int n) => setState(() {
        _questions = n.clamp(1, 10);
        while (_maxes.length < _questions) {
          _maxes.add(_one ?? 10);
        }
      });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final review = widget.mode == GcMode.review;
    final needSheet = review && widget.sheetName == null;
    if (needSheet) return _uploadStep(context);
    final setup = _setup;
    final problem = setup.problem ?? (setup.subject.isEmpty ? 'subject' : null);
    return SingleChildScrollView(
      child: AppWidthBox(
        width: AppWidth.form,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (review) ...[
              AppCard(
                child: Row(children: [
                  Icon(Icons.table_chart_outlined, color: c.primary),
                  AppSpace.gapSm,
                  Expanded(child: Text(widget.sheetName!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark))),
                  AppButton.link(key: const ValueKey('gc.setup.change_sheet'), label: t('تغيير', 'Change'), onPressed: widget.onUploadSheet),
                ]),
              ),
              AppSpace.gapMd,
            ],
            AppField(controller: _subject, label: t('اسم المادة', 'Subject name'), icon: Icons.menu_book_outlined, onChanged: (_) => setState(() {})),
            AppSpace.gapMd,
            Text(t('عدد الأسئلة', 'Number of questions'), style: AppType.section(context).copyWith(color: c.textDark)),
            AppSpace.gapXs,
            _Stepper(value: _questions, min: 1, max: 10, onChanged: _setQuestions),
            AppSpace.gapMd,
            Text(t('الدرجة العظمى للسؤال', 'Maximum per question'), style: AppType.section(context).copyWith(color: c.textDark)),
            AppSpace.gapXs,
            if (!_different)
              AppNumberField(
                key: const ValueKey('gc.setup.qmax'),
                initialValue: _one,
                label: t('لكل الأسئلة', 'For every question'),
                min: 0.5,
                max: 100,
                decimals: 1,
                onChanged: (v) => setState(() => _maxes = [v, ..._maxes.skip(1)]),
              ),
            AppSwitchTile(
              key: const ValueKey('gc.setup.different'),
              title: t('درجة مختلفة لكل سؤال', 'A different maximum per question'),
              value: _different,
              onChanged: (v) => setState(() {
                _different = v;
                if (v) {
                  final first = _one ?? 10;
                  _maxes = [for (var i = 0; i < 10; i++) i < _maxes.length ? _maxes[i] : first];
                }
              }),
            ),
            if (_different)
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                for (var i = 0; i < _questions; i++)
                  SizedBox(
                    width: AppSpace.xxl * 3,
                    child: AppNumberField(
                      key: ValueKey('gc.setup.q$i'),
                      initialValue: _maxes[i],
                      label: t('السؤال ${appNumber(i + 1)}', 'Question ${appNumber(i + 1)}'),
                      min: 0.5,
                      max: 100,
                      decimals: 1,
                      onChanged: (v) => setState(() => _maxes[i] = v),
                    ),
                  ),
              ]),
            AppSpace.gapMd,
            AppNumberField(
              key: const ValueKey('gc.setup.cw'),
              initialValue: _courseworkMax,
              label: t('الدرجة العظمى لأعمال السنة', 'Coursework maximum'),
              min: 0,
              max: 100,
              decimals: 1,
              onChanged: (v) => setState(() => _courseworkMax = v),
            ),
            AppSwitchTile(key: const ValueKey('gc.setup.practical'), title: t('يوجد عملي / شفوي', 'Practical / oral mark'), value: _practical, onChanged: (v) => setState(() => _practical = v)),
            if (_practical)
              AppNumberField(
                key: const ValueKey('gc.setup.pmax'),
                initialValue: _practicalMax,
                label: t('الدرجة العظمى للعملي / الشفوي', 'Practical / oral maximum'),
                min: 0.5,
                max: 100,
                decimals: 1,
                onChanged: (v) => setState(() => _practicalMax = v),
              ),
            AppSwitchTile(
              key: const ValueKey('gc.setup.half'),
              title: t('درجات بنصف', 'Half marks'),
              subtitle: t('مثل ٧٫٥', 'Like 7.5'),
              value: _half,
              onChanged: (v) => setState(() => _half = v),
            ),
            AppSpace.gapSm,
            Text(
              t('درجة التحريري ${gcNum(setup.writtenMax)}، المجموع ${gcNum(setup.totalMax)}', 'Written ${gcNum(setup.writtenMax)}, Total ${gcNum(setup.totalMax)}'),
              key: const ValueKey('gc.setup.sum'),
              style: AppType.meta(context).copyWith(color: c.textMedium),
            ),
            if (problem != null && problem != 'subject') ...[
              AppSpace.gapXs,
              Text(gcSetupProblemText(problem), key: const ValueKey('gc.setup.problem'), style: AppType.meta(context).copyWith(color: c.danger)),
            ],
            AppSpace.gapMd,
            AppButton.primary(
              key: const ValueKey('gc.setup.continue'),
              label: t('متابعة', 'Continue'),
              size: AppButtonSize.lg,
              expand: true,
              onPressed: problem == null ? () => widget.onContinue(setup) : null,
            ),
          ]),
        ),
      ),
    );
  }

  Widget _uploadStep(BuildContext context) {
    final c = context.colors;
    return SingleChildScrollView(
      child: AppWidthBox(
        width: AppWidth.form,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('الخطوة ١ من ٢', 'Step 1 of 2'), style: AppType.overline(context).copyWith(color: c.textMedium)),
            AppSpace.gapXs,
            Text(t('ارفع شيت الدرجات', 'Upload the grades sheet'), style: AppType.headline(context).copyWith(color: c.textDark)),
            AppSpace.gapXs,
            Text(t('ملف Excel أو CSV يحوي أرقام الجلوس والدرجات. سأقارن كل غلاف به.', 'An Excel or CSV file with the seat numbers and marks. I compare every cover with it.'),
                style: AppType.body(context).copyWith(color: c.textMedium)),
            AppSpace.gapLg,
            AppButton.primary(key: const ValueKey('gc.setup.upload'), label: t('اختر الملف', 'Choose the file'), icon: Icons.upload_file_rounded, size: AppButtonSize.lg, expand: true, onPressed: widget.onUploadSheet),
          ]),
        ),
      ),
    );
  }
}

String gcNum(num v) => appNumber(v, decimals: v == v.roundToDouble() ? 0 : 1);

/// A big − value + stepper.
class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.min, required this.max, required this.onChanged});
  final int value, min, max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      AppIconButton(key: const ValueKey('gc.setup.minus'), icon: Icons.remove_rounded, tooltip: t('أقل', 'Less'), onPressed: value > min ? () => onChanged(value - 1) : null),
      SizedBox(width: AppSpace.xxl, child: Center(child: Text(appNumber(value), key: const ValueKey('gc.setup.count'), style: AppType.display(context).copyWith(color: c.textDark)))),
      AppIconButton(key: const ValueKey('gc.setup.plus'), icon: Icons.add_rounded, tooltip: t('أكثر', 'More'), onPressed: value < max ? () => onChanged(value + 1) : null),
    ]);
  }
}

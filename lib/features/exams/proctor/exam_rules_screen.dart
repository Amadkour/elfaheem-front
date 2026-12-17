// The strict exam hall's rules page (D-2490): a full page before the exam starts (before the device check), one round
// checkbox per rule, «ابدأ الاختبار» off until every rule is ticked. It pops with the ticked rules (the start sends them
// as `rules_ack`), or null when the student goes back. The words and the rules are in exam_rules.dart; the body is a
// plain-values widget ([ExamRulesBody]) the layout harness pumps.
// The same page asks the exam's information fields (back D-2730) under the rules, or alone when the exam has no rules:
// [ExamRulesScreen.openStart] pops with both.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_info_fields.dart';
import 'package:flutter_education_app/features/exams/exam_info_fields_widgets.dart';
import 'package:flutter_education_app/features/exams/exam_page_width.dart';
import 'package:flutter_education_app/features/exams/proctor/exam_rules.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// What the start page gives back: the ticked rules and the information fields' values.
typedef ExamStartAnswers = ({List<ExamRule> rules, Map<String, String> info});

class ExamRulesScreen extends StatefulWidget {
  const ExamRulesScreen({super.key, required this.rules, this.examTitle = '', this.infoFields = const [], this.initialInfo = const {}});
  final List<ExamRule> rules;
  final String examTitle;
  final List<ExamInfoField> infoFields;
  final Map<String, String> initialInfo;

  /// → the accepted rules, or null (the student went back).
  static Future<List<ExamRule>?> open(BuildContext context, {required List<ExamRule> rules, String examTitle = ''}) async =>
      (await openStart(context, rules: rules, examTitle: examTitle))?.rules;

  /// The rules and the information fields on one page → both, or null (the student went back).
  static Future<ExamStartAnswers?> openStart(BuildContext context,
          {required List<ExamRule> rules, String examTitle = '', List<ExamInfoField> infoFields = const [], Map<String, String> initialInfo = const {}}) =>
      Navigator.of(context, rootNavigator: true).push<ExamStartAnswers>(MaterialPageRoute(
        fullscreenDialog: true,
        settings: const RouteSettings(name: '/exam_rules'),
        builder: (_) => ExamRulesScreen(rules: rules, examTitle: examTitle, infoFields: infoFields, initialInfo: initialInfo),
      ));

  @override
  State<ExamRulesScreen> createState() => _ExamRulesScreenState();
}

class _ExamRulesScreenState extends State<ExamRulesScreen> {
  late final RulesTicks _ticks = RulesTicks(widget.rules);
  late Map<String, String> _info = Map.of(widget.initialInfo);
  bool _showErrors = false;

  @override
  Widget build(BuildContext context) {
    final fields = widget.infoFields;
    return BasePage(
      key: const ValueKey('exam.rules'),
      appBar: AppHeader(title: widget.rules.isEmpty ? t('قبل ما تبدأ', 'Before you start') : t('قواعد الاختبار', 'Exam rules')),
      child: ExamRulesBody(
        rules: widget.rules,
        ticked: {for (final r in widget.rules) if (_ticks.ticked(r.id)) r.id},
        examTitle: widget.examTitle,
        infoForm: fields.isEmpty
            ? null
            : ExamInfoFieldsForm(fields: fields, values: _info, showErrors: _showErrors, onChanged: (v) => setState(() => _info = v)),
        infoReady: infoValuesReady(fields, _info),
        onToggle: (id) => setState(() => _ticks.toggle(id)),
        onStart: () {
          if (!infoValuesReady(fields, _info)) {
            setState(() => _showErrors = true);
            return;
          }
          Navigator.of(context).pop<ExamStartAnswers>((rules: widget.rules, info: _info));
        },
        onBack: () => Navigator.of(context).maybePop(),
      ),
    );
  }
}

IconData _ruleIcon(String id) => switch (id) {
      'fullscreen' => Icons.fullscreen_rounded,
      'no_leave' => Icons.tab_unselected_rounded,
      'camera' => Icons.videocam_outlined,
      'mic' => Icons.mic_none_rounded,
      'pin_screen' => Icons.push_pin_outlined,
      _ => Icons.rule_rounded,
    };

/// One rule: the whole card is the checkbox (one round tick, nothing else to tap).
class ExamRuleTile extends StatelessWidget {
  const ExamRuleTile({super.key, required this.rule, required this.ticked, this.onToggle});
  final ExamRule rule;
  final bool ticked;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final tick = ticked ? k.ok.ink : c.textMedium;
    return Semantics(
      checked: ticked,
      button: true,
      label: rule.title,
      excludeSemantics: true,
      child: AppCard(
        key: ValueKey('rules.${rule.id}'),
        highlight: ticked,
        onTap: onToggle == null ? null : () => onToggle!(),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(_ruleIcon(rule.id), size: AppIconSize.md, color: rule.locks ? k.error.ink : k.warn.ink),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(rule.title, style: AppType.label(context).copyWith(color: c.textDark)),
              const SizedBox(height: AppSpace.xxs),
              Text(rule.detail, style: AppType.body(context).copyWith(color: c.textMedium, height: 1.55)),
            ]),
          ),
          const SizedBox(width: AppSpace.sm),
          AnimatedSwitcher(
            duration: AppMotion.of(context).fast,
            child: Icon(ticked ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                key: ValueKey(ticked), size: AppIconSize.lg, color: tick),
          ),
        ]),
      ),
    );
  }
}

/// The page body (plain values).
class ExamRulesBody extends StatelessWidget {
  const ExamRulesBody({
    super.key,
    required this.rules,
    required this.ticked,
    this.examTitle = '',
    this.onToggle,
    this.onStart,
    this.onBack,
    this.infoForm,
    this.infoReady = true,
  });
  final List<ExamRule> rules;
  final Set<String> ticked;
  final String examTitle;
  final ValueChanged<String>? onToggle;
  final VoidCallback? onStart, onBack;

  /// The information fields' form (D-2730) under the rules, or null.
  final Widget? infoForm;

  /// Every required information field filled (the Start tap shows what is missing otherwise).
  final bool infoReady;

  bool get _all => (rules.isNotEmpty || infoForm != null) && rules.every((r) => ticked.contains(r.id));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = rules.where((r) => ticked.contains(r.id)).length;
    final toggle = onToggle;
    return AppAreaScope(
      area: AppArea.exam,
      child: ExamPageWidth(
        width: AppWidth.reading,
        builder: (side) => ListView(
          padding: EdgeInsets.fromLTRB(side, AppSpace.md, side, AppSpace.xl),
          children: [
            Text(t('قبل ما تبدأ', 'Before you start'), style: AppType.section(context).copyWith(fontSize: 22)),
            if (examTitle.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xxs),
              Text(examTitle, style: AppType.label(context).copyWith(color: c.textMedium)),
            ],
            const SizedBox(height: AppSpace.xxs),
            if (rules.isNotEmpty)
              Text(
                t('هذا الاختبار مراقَب. اقرأ كل قاعدة وأكّدها بعلامة؛ الاختبار ما يبدأ لين تأكّدها كلها.',
                    'This exam is proctored. Read each rule and tick it; the exam starts only once every rule is ticked.'),
                style: AppType.body(context).copyWith(color: c.textMedium, height: 1.6),
              ),
            AppSpace.gapMd,
            for (final r in rules) ...[
              ExamRuleTile(rule: r, ticked: ticked.contains(r.id), onToggle: toggle == null ? null : () => toggle(r.id)),
              AppSpace.gapSm,
            ],
            if (infoForm != null) ...[
              if (rules.isNotEmpty) AppSpace.gapSm,
              AppCard(key: const ValueKey('rules.info'), child: infoForm!),
              AppSpace.gapMd,
            ],
            if (rules.isNotEmpty) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.lock_outline_rounded, size: AppIconSize.sm, color: c.textMedium),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Text(
                  t('إذا انقفل الاختبار ما يفتحه إلا معلمك، وإجاباتك المحفوظة تبقى مثل ما هي.',
                      'A locked exam can be reopened only by your teacher; your saved answers stay as they are.'),
                  style: AppType.meta(context).copyWith(color: c.textMedium, height: 1.5),
                ),
              ),
            ]),
            AppSpace.gapMd,
            AppButton.hot(
              key: const ValueKey('rules.start'),
              label: t('ابدأ الاختبار', 'Start the exam'),
              icon: Icons.play_arrow_rounded,
              size: AppButtonSize.lg,
              expand: true,
              onPressed: _all && onStart != null ? () async => onStart!() : null,
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              !_all
                  ? t('أكّدت $done من ${rules.length}', '$done of ${rules.length} ticked')
                  : !infoReady
                      ? t('كمّل البيانات المطلوبة', 'Fill in the required details')
                      : rules.isEmpty
                          ? t('بياناتك جاهزة', 'Your details are ready')
                          : t('أكّدت كل القواعد', 'Every rule is ticked'),
              textAlign: TextAlign.center,
              style: AppType.meta(context).copyWith(color: c.textMedium),
            ),
            if (onBack != null) AppButton.link(label: t('رجوع', 'Back'), expand: true, onPressed: () async => onBack!()),
          ],
        ),
      ),
    );
  }
}

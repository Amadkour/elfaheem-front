// lib/features/admin/admin_exam_policy_page.dart
//
// The super admin's ONE exam settings page (D-1130): the platform's exam policy and every exam switch together.
//
//   At a glance   four soft stat cards: methods on, the default length, attempts, when results show
//   New exams     the defaults every creation flow starts from (wizard, quick exam): duration, attempts, shuffle, when
//                 results show, what students see, pass mark, class exam vs high stakes
//   Limits        what the engine refuses (422 policy_*): longest duration, most attempts, unlimited attempts, most
//                 questions, the answer key shown to students. 0 = no limit
//   Methods       the creation / grading / results methods, each an existing kill-switch key switched on every platform
//   More          the exam pages that already existed elsewhere (bubble sheet types, parents and grades, the grading
//                 feedback store, AI controls on the Features page), linked from here so exams have one home
//
// GET / PUT /api/v1/admin/exam-policy · PUT /api/v1/admin/exam-policy/methods/{key} {on}. [ExamPolicyBody] takes plain
// values (the layout harness pumps it); the page owns the calls.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredExamHub;
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/features/exams/exam_policy.dart';

import '../org/org_v3.dart';
import 'admin_common.dart' show asMapList, t;
import 'admin_flags_settings_page.dart' show AdminFlagsSettingsPage;
import 'cfg_common.dart';
import 'sup/sup_kit.dart';
import 'sup/sup_parts_e.dart' show SupBox;

/// One method switch as the server lists it.
class ExamMethod {
  const ExamMethod({required this.key, required this.group, required this.title, required this.about, required this.on, this.partial = false});

  final String key;
  final String group;
  final String title;
  final String about;
  final bool on;
  final bool partial;

  static ExamMethod from(Map<String, dynamic> m) => ExamMethod(
        key: '${m['key']}',
        group: '${m['group'] ?? 'create'}',
        title: t('${m['title_ar'] ?? m['key']}', '${m['title_en'] ?? m['key']}'),
        about: t('${m['about_ar'] ?? ''}', '${m['about_en'] ?? ''}'),
        on: m['on'] != false,
        partial: m['partial'] == true,
      );
}

IconData examMethodIcon(String key) => switch (key) {
      'exam.auto_create' => Icons.auto_awesome_rounded,
      'exam.google_forms_import' => Icons.dynamic_form_rounded,
      'exam.omr' => Icons.grid_on_rounded,
      'exam.answer_sheet' => Icons.border_color_rounded,
      'exam.paper_designer' => Icons.design_services_rounded,
      'exam.auto_grade' => Icons.rate_review_rounded,
      'exam.auto_correct' => Icons.document_scanner_rounded,
      'exam.essay_run' => Icons.history_edu_rounded,
      'exam.results.import' => Icons.upload_file_rounded,
      'exam.question_void' => Icons.block_rounded,
      'exam.deliver_email' => Icons.forward_to_inbox_rounded,
      _ => Icons.fact_check_rounded,
    };

String _groupTitle(String g) => switch (g) {
      'grade' => t('التصحيح', 'Grading'),
      'results' => t('النتائج', 'Results'),
      _ => t('إنشاء الاختبار', 'Creating exams'),
    };



/// The page's tabs (the reference's SupSystems exams: defaults · limits · methods · parents, sheets and data).
List<AppTabItem> examPolicyTabs() => [
      supTab('a2e_sys_ex_tab_def'.tr),
      supTab('a2e_sys_ex_tab_lim'.tr),
      supTab('a2e_sys_ex_tab_meth'.tr),
      supTab('a2e_sys_ex_tab_more'.tr),
    ];

/// The hero's four figures: methods on, the new exam's length, attempts, when results show.
List<AppHeroStat> examPolicyStats(ExamPolicy p, List<ExamMethod> methods) => [
      AppHeroStat(
          value: t('${methods.where((m) => m.on).length} من ${methods.length}', '${methods.where((m) => m.on).length} of ${methods.length}'),
          label: t('طرق مفعّلة', 'Methods on')),
      AppHeroStat(value: p.durationMinutes <= 0 ? t('بلا حد', 'No limit') : t('${p.durationMinutes} د', '${p.durationMinutes} min'), label: t('مدة الاختبار الجديد', 'New exam length')),
      AppHeroStat(value: p.maxAttempts == 0 ? '∞' : '${p.maxAttempts}', label: t('محاولة', 'Attempts')),
      AppHeroStat(value: examResultsWhenShort(p.resultsPolicy), label: t('ظهور النتائج', 'Results show')),
    ];

/// When results show, in the reference's short words (the segmented control and the hero).
String examResultsWhenShort(String v) => switch (v) {
      'after_submit' => t('فورًا', 'At once'),
      'when_published' => t('عند النشر', 'On publish'),
      _ => t('مخفية', 'Hidden'),
    };

/// The page body from plain values: one tab ([tab] 0 – 3), or every part stacked when [tab] is null.
class ExamPolicyBody extends StatelessWidget {
  const ExamPolicyBody({
    super.key,
    required this.policy,
    required this.methods,
    required this.onChanged,
    required this.onToggle,
    this.busy = const {},
    this.links = const [],
    this.tab,
  });

  final ExamPolicy policy;
  final List<ExamMethod> methods;
  final ValueChanged<ExamPolicy> onChanged;
  final void Function(ExamMethod m, bool on) onToggle;
  final Set<String> busy;

  /// The related exam pages: (icon, title, subtitle, onTap).
  final List<(IconData, String, String, VoidCallback)> links;
  final int? tab;

  List<Widget> _tab(BuildContext context, int i) {
    final p = policy;
    switch (i) {
      case 0:
        return [
          SupBox(title: t('افتراضيات الاختبار الجديد', 'A new exam starts with'), children: [_Defaults(policy: p, onChanged: onChanged)]),
          SupBox(title: t('خيارات', 'Options'), children: [_Options(policy: p, onChanged: onChanged)]),
        ];
      case 1:
        return [
          SupBox(title: t('الحدود القصوى', 'Upper limits'), children: [_Limits(policy: p, onChanged: onChanged)]),
          SupBox(title: t('استثناءات', 'Exceptions'), children: [_Exceptions(policy: p, onChanged: onChanged)]),
        ];
      case 2:
        return [
          for (final g in const ['create', 'grade', 'results'])
            if (methods.any((m) => m.group == g))
              SupBox(title: _groupTitle(g), children: [
                for (final m in methods.where((m) => m.group == g))
                  AppSwitchTile(
                    title: m.title,
                    subtitle: m.about.isEmpty ? null : m.about,
                    subtitleWidget: m.partial
                        ? AppStatusBadge(
                            label: t('مخفية على بعض المنصات فقط', 'Hidden on some platforms only'),
                            tone: AppTone.warning,
                            icon: Icons.devices_rounded,
                            dense: true)
                        : null,
                    value: m.on,
                    onChanged: busy.contains(m.key) ? null : (v) => onToggle(m, v),
                  ),
              ]),
        ];
      default:
        return [
          for (final l in links)
            SupBox(title: l.$2, icon: l.$1, children: [
              Text(l.$3, style: AppType.meta(context)),
              AppSpace.gapSm,
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton.secondary(label: t('افتح', 'Open'), icon: Icons.open_in_new_rounded, size: AppButtonSize.sm, onPressed: l.$4),
              ),
            ]),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = tab == null ? const [0, 1, 2, 3] : [tab!];
    final cards = [for (final i in tabs) ..._tab(context, i)];
    final cols = tab == 2 ? 3 : 2;
    return LayoutBuilder(builder: (context, box) {
      final n = box.maxWidth >= AppWidth.control * cols ? cols : (box.maxWidth >= AppWidth.control * 2 ? 2 : 1);
      if (n == 1) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < cards.length; i++) ...[if (i > 0) AppSpace.gapMd, cards[i]],
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var r = 0; r < cards.length; r += n) ...[
          if (r > 0) AppSpace.gapMd,
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var j = r; j < r + n; j++) ...[
              if (j > r) AppSpace.gapMd,
              Expanded(child: j < cards.length ? cards[j] : const SizedBox.shrink()),
            ],
          ]),
        ],
      ]);
    });
  }
}

class _Defaults extends StatelessWidget {
  const _Defaults({required this.policy, required this.onChanged});

  final ExamPolicy policy;
  final ValueChanged<ExamPolicy> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = policy;
    final views = [for (final v in kResultsViews) if (v != 'answers_key' || p.allowAnswerKey || p.resultsView == v) v];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Pair(
        AppNumberField(
          key: ValueKey('d-dur-${p.maxDurationMinutes}'),
          label: t('المدة (دقيقة)', 'Duration (minutes)'),
          initialValue: p.durationMinutes,
          min: 1,
          max: p.maxDurationMinutes > 0 ? p.maxDurationMinutes : 24 * 60,
          step: 5,
          onChanged: (v) => v == null ? null : onChanged(p.copyWith(durationMinutes: v.toInt())),
        ),
        AppNumberField(
          key: ValueKey('d-att-${p.attemptsCap}-${p.allowUnlimitedAttempts}'),
          label: t('المحاولات', 'Attempts'),
          helper: p.allowUnlimitedAttempts ? t('0 = غير محدودة', '0 = unlimited') : null,
          initialValue: p.maxAttempts,
          min: p.allowUnlimitedAttempts ? 0 : 1,
          max: p.attemptsCap,
          onChanged: (v) => v == null ? null : onChanged(p.copyWith(maxAttempts: v.toInt())),
        ),
      ),
      AppSpace.gapMd,
      AppNumberField(
        label: t('درجة النجاح (%)', 'Pass mark (%)'),
        initialValue: p.passingPercent.round(),
        min: 0,
        max: 100,
        step: 5,
        onChanged: (v) => v == null ? null : onChanged(p.copyWith(passingPercent: v.toDouble())),
      ),
      AppSpace.gapMd,
      Text(t('متى تظهر النتيجة', 'When results show'), style: AppType.label(context)),
      AppSpace.gapXs,
      AppTabs(
        items: [for (final v in kResultsPolicies) AppTabItem(examResultsWhenShort(v))],
        index: kResultsPolicies.indexOf(p.resultsPolicy).clamp(0, kResultsPolicies.length - 1),
        onChanged: (i) => onChanged(p.copyWith(resultsPolicy: kResultsPolicies[i])),
      ),
      AppSpace.gapMd,
      Text(t('وش يشوف الطالب بعد النتيجة', 'What students see after the result'), style: AppType.label(context)),
      AppSpace.gapXs,
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final v in views)
          AppChoiceChip(label: resultsViewLabel(v), selected: p.resultsView == v, onTap: () => onChanged(p.copyWith(resultsView: v))),
      ]),
    ]);
  }
}

class _Options extends StatelessWidget {
  const _Options({required this.policy, required this.onChanged});

  final ExamPolicy policy;
  final ValueChanged<ExamPolicy> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = policy;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppSwitchTile(
        title: t('خلط الأسئلة والاختيارات', 'Shuffle questions and choices'),
        subtitle: t('كل طالب يشوف ترتيب مختلف في الاختبار الإلكتروني.', 'Each student gets their own order in an online exam.'),
        value: p.shuffle,
        onChanged: (v) => onChanged(p.copyWith(shuffle: v)),
      ),
      AppSwitchTile(
        title: t('اختبار عالي الأهمية', 'High-stakes exam'),
        subtitle: t('يراجع المعلم كل درجة قبل ظهورها. عند الإيقاف: اختبار فصلي تظهر درجاته تلقائيًا.',
            'The teacher approves every grade before it shows. Off: a class exam whose grades show by themselves.'),
        value: p.highStakes,
        onChanged: (v) => onChanged(p.copyWith(highStakes: v)),
      ),
    ]);
  }
}

class _Limits extends StatelessWidget {
  const _Limits({required this.policy, required this.onChanged});

  final ExamPolicy policy;
  final ValueChanged<ExamPolicy> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = policy;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Pair(
        AppNumberField(
          label: t('أطول مدة (دقيقة)', 'Longest duration (minutes)'),
          helper: t('0 = بلا حد', '0 = no limit'),
          initialValue: p.maxDurationMinutes,
          min: 0,
          max: 24 * 60,
          step: 15,
          onChanged: (v) => v == null ? null : onChanged(fitPolicyDefaults(p.copyWith(maxDurationMinutes: v.toInt()))),
        ),
        AppNumberField(
          label: t('أقصى عدد محاولات', 'Most attempts'),
          initialValue: p.attemptsCap,
          min: 1,
          max: 100,
          onChanged: (v) => v == null ? null : onChanged(fitPolicyDefaults(p.copyWith(attemptsCap: v.toInt()))),
        ),
      ),
      AppSpace.gapMd,
      AppNumberField(
        label: t('أقصى عدد أسئلة في الاختبار', 'Most questions in an exam'),
        helper: t('0 = بلا حد', '0 = no limit'),
        initialValue: p.maxQuestions,
        min: 0,
        max: 1000,
        step: 10,
        onChanged: (v) => v == null ? null : onChanged(p.copyWith(maxQuestions: v.toInt())),
      ),
    ]);
  }
}

class _Exceptions extends StatelessWidget {
  const _Exceptions({required this.policy, required this.onChanged});

  final ExamPolicy policy;
  final ValueChanged<ExamPolicy> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = policy;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppSwitchTile(
        title: t('السماح بمحاولات غير محدودة', 'Allow unlimited attempts'),
        subtitle: t('للتدريب، والمعلّم يختارها لكل اختبار.', 'For practice; the teacher picks it per exam.'),
        value: p.allowUnlimitedAttempts,
        onChanged: (v) => onChanged(fitPolicyDefaults(p.copyWith(allowUnlimitedAttempts: v))),
      ),
      AppSwitchTile(
        title: t('السماح بإظهار الإجابات النموذجية للطلاب', 'Allow showing the answer key to students'),
        subtitle: t('تظهر بعد انتهاء الاختبار أو نشر النتائج فقط.', 'Only after the exam ends or results are published.'),
        value: p.allowAnswerKey,
        onChanged: (v) => onChanged(fitPolicyDefaults(p.copyWith(allowAnswerKey: v))),
      ),
    ]);
  }
}

/// A tighter limit pulls the defaults inside it, so the page never saves a default the server refuses.
ExamPolicy fitPolicyDefaults(ExamPolicy p) => p.copyWith(
      durationMinutes: p.clampDuration(p.durationMinutes),
      maxAttempts: p.clampAttempts(p.maxAttempts),
      resultsView: p.resultsView == 'answers_key' && !p.allowAnswerKey ? 'answers' : p.resultsView,
    );

/// Two fields side by side on a wide box, stacked on a phone.
class _Pair extends StatelessWidget {
  const _Pair(this.a, this.b);

  final Widget a;
  final Widget b;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => box.maxWidth < AppWidth.control + AppSpace.xxl
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, AppSpace.gapMd, b])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: a),
                AppSpace.gapMd,
                Expanded(child: b),
              ]),
      );
}

/// The 422 codes of a save, in words.
String examPolicySaveError(String? code) => switch (code) {
      'policy_default_outside_limit' => t('قيمة افتراضية خارج حدود المنصة', 'A default is outside the platform limits'),
      'bad_policy_value' => t('قيمة غير صالحة', 'A value is not valid'),
      _ => t('تعذّر الحفظ', 'Could not save'),
    };

class AdminExamPolicyPage extends StatefulWidget {
  const AdminExamPolicyPage({super.key, this.links = const [], this.initialTab = 0});

  /// The related pages, built by the caller (they live in other files).
  final List<(IconData, String, String, VoidCallback)> links;

  /// The tab it opens on (0 defaults · 1 limits · 2 methods · 3 parents, sheets and data).
  final int initialTab;

  @override
  State<AdminExamPolicyPage> createState() => _AdminExamPolicyPageState();
}

class _AdminExamPolicyPageState extends State<AdminExamPolicyPage> {
  ExamPolicy? _saved;
  ExamPolicy? _draft;
  List<ExamMethod> _methods = const [];
  ApiException? _error;
  bool _saving = false;
  final Set<String> _busy = {};
  late int _tab = widget.initialTab.clamp(0, 3);

  bool get _dirty =>
      _saved != null && _draft != null && ('${_saved!.defaultsJson()}${_saved!.limitsJson()}' != '${_draft!.defaultsJson()}${_draft!.limitsJson()}');

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _take(Map<String, dynamic> m) {
    final p = ExamPolicy.fromJson(m);
    _saved = p;
    _draft = p;
    _methods = [for (final x in asMapList(m['methods'])) ExamMethod.from(x)];
    ExamPolicy.current = p;
  }

  Future<void> _load() async {
    final r = await orgCall(() => ApiClient().get(kAdminExamPolicyPath), quiet: true);
    if (!mounted) return;
    setState(() {
      _error = r.error;
      if (r.ok) _take(r.map);
    });
  }

  Future<void> _save() async {
    final d = _draft;
    if (d == null) return;
    setState(() => _saving = true);
    final r = await orgCall(() => ApiClient().put(kAdminExamPolicyPath, body: {'defaults': d.defaultsJson(), 'limits': d.limitsJson()}),
        quiet: true);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (r.ok) _take(r.map);
    });
    showAppNotice(r.ok ? t('حُفظت إعدادات الاختبارات', 'Exam settings saved') : examPolicySaveError(r.code), error: !r.ok);
  }

  Future<void> _toggle(ExamMethod m, bool on) async {
    if (!on) {
      final ok = await appConfirm(context,
          danger: true,
          confirmLabel: t('إيقاف', 'Switch off'),
          message: t('إيقاف «${m.title}» على المنصة كلها؟', 'Switch off "${m.title}" for the whole platform?'));
      if (!ok || !mounted) return;
    }
    setState(() => _busy.add(m.key));
    final r = await orgCall(() => ApiClient().put('$kAdminExamPolicyPath/methods/${Uri.encodeComponent(m.key)}', body: {'on': on}),
        ok: on ? t('تم تشغيل «${m.title}»', '"${m.title}" is on') : t('تم إيقاف «${m.title}»', '"${m.title}" is off'));
    if (!mounted) return;
    setState(() {
      _busy.remove(m.key);
      if (r.ok) _methods = [for (final x in asMapList(r.map['methods'])) ExamMethod.from(x)];
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = _draft;
    Widget tabBody(int i) => AppRefresh(
          onRefresh: _load,
          child: ListView(padding: SupPage.bodyPadding(context), children: [
            ExamPolicyBody(
              tab: i,
              policy: d!,
              methods: _methods,
              busy: _busy,
              // the reference's fourth card: the students' review and read flags (their own page, Features group)
              links: [
                ...widget.links,
                (Icons.flag_rounded, t('علامات المراجعة والقراءة', 'Review and read flags'),
                    t('الطالب يعلّم سؤال يرجع له، والحدود لكل اختبار ولكل دورة', 'Students mark questions to come back to; the limits per exam and per course'),
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminFlagsSettingsPage()))),
              ],
              onChanged: (p) => setState(() => _draft = p),
              onToggle: _toggle,
            ),
          ]),
        );
    return SupPage(
      kicker: 'a2e_sys_ex_kicker'.tr,
      headline: 'a2e_sys_ex_head'.tr,
      line: 'a2e_sys_ex_line'.tr,
      width: AppWidth.wide,
      title: t('إعدادات الاختبارات', 'Exam settings'),
      onRefresh: _load,
      dirty: _dirty,
      tabs: examPolicyTabs(),
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      stats: d == null ? const [] : examPolicyStats(d, _methods),
      body: _error != null && d == null
          ? cfgErrorState(_error, onRetry: _load)
          : d == null
              ? const AppListSkeleton(items: 5)
              : SupTabStack(index: _tab, children: [for (var i = 0; i < 4; i++) tabBody(i)]),
      actions: [
        if (!AppConfig.disableList.contains('exam.hub'))
          SupHeroButton(
            icon: Icons.fact_check_rounded,
            label: 'a2e_sys_ex_hub'.tr,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => deferredExamHub())),
          ),
        if (d != null && (_dirty || _saving)) cfgSaveButton(dirty: _dirty, busy: _saving, onSave: _save),
      ],
    );
  }
}

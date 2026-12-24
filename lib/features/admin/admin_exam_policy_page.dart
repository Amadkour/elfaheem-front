// lib/features/admin/admin_exam_policy_page.dart
//
// The super admin's ONE exam settings page (D-1130): the platform's exam policy and every exam switch together.
//
//   At a glance   four soft stat cards: methods on, the default length, attempts, when results show
//   New exams     the defaults every creation flow starts from (wizard, quick exam): duration, attempts, shuffle, when
//                 results show, what students see, pass mark, class exam vs high stakes
//   Limits        what the engine refuses (422 policy_*): longest duration, most attempts, unlimited attempts, most
//                 questions, the answer key shown to students. 0 = no limit. And what leaves the platform (D-2900,
//                 D-2901): whole e-mail and phone in a results export, the mailed answer-key link and its life
//   Methods       the creation / grading / results methods, each an existing kill-switch key switched on every platform;
//                 the guest invites switch with a line saying whether the server can send e-mail at all (D-2902)
//   More          what parents see, the bubble sheet types, the grading data and the students' marks, each saved on its
//                 own (admin_exam_more.dart)
//
// GET / PUT /api/v1/admin/exam-policy · PUT /api/v1/admin/exam-policy/methods/{key} {on}. [ExamPolicyBody] takes plain
// values (the layout harness pumps it); the page owns the calls.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredExamHub;
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits, appNumber;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/features/exams/exam_policy.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings_form.dart';

import '../org/org_v3.dart';
import 'admin_common.dart' show asMapList, t;
import 'admin_exam_more.dart' show ExamMoreTab;
import 'cfg_common.dart';
import 'sup/sup_kit.dart';
import 'sup/sup_parts_d.dart';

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
      'exam.guest_invites' => Icons.person_add_alt_1_rounded,
      _ => Icons.fact_check_rounded,
    };

String _groupTitle(String g) => switch (g) {
      'grade' => t('التصحيح', 'Grading'),
      'results' => t('النتائج', 'Results'),
      'invite' => t('الدعوات', 'Invites'),
      _ => t('الإنشاء', 'Creating'),
    };

/// Whether the server can send e-mail at all, in words (D-2902). The values are set on the server, never here.
String examMailStatusText(bool configured) => configured
    ? t('إرسال البريد مضبوط على الخادم: دعوات الضيوف ورسائل نموذج الإجابة توصل بالبريد.',
        'E-mail sending is set up on the server: guest invites and answer-key mails go out.')
    : t('إرسال البريد مو مضبوط على الخادم، فما تنرسل دعوات الضيوف ولا رسائل نموذج الإجابة. يضبطه مسؤول الخادم في إعدادات البريد (SMTP) على الخادم نفسه، مو من التطبيق.',
        'E-mail sending is not set up on the server, so guest invites and answer-key mails are not sent. The server administrator sets it in the mail (SMTP) settings on the server itself, not in the app.');

/// The page's tabs (the reference's SupSystems exams: defaults · limits · methods · parents, sheets and data).
/// [short]: a phone's strip, where the last name is cut otherwise.
List<AppTabItem> examPolicyTabs({bool short = false}) => [
      supTab('a2e_sys_ex_tab_def'.tr),
      supTab('a2e_sys_ex_tab_lim'.tr),
      supTab('a2e_sys_ex_tab_meth'.tr),
      supTab(short ? t('الأهل والأوراق', 'Parents, sheets') : 'a2e_sys_ex_tab_more'.tr),
    ];

/// The hero's four figures: methods on, the new exam's length, attempts, when results show.
List<AppHeroStat> examPolicyStats(ExamPolicy p, List<ExamMethod> methods) => [
      AppHeroStat(
          value: t('${appNumber(methods.where((m) => m.on).length)} من ${appNumber(methods.length)}', '${methods.where((m) => m.on).length} of ${methods.length}'),
          label: t('طرق مفعّلة', 'Methods on')),
      AppHeroStat(value: p.durationMinutes <= 0 ? t('بلا حد', 'No limit') : t('${appNumber(p.durationMinutes)} د', '${p.durationMinutes} min'), label: t('مدة الاختبار الجديد', 'New exam length')),
      AppHeroStat(value: p.maxAttempts == 0 ? '∞' : appNumber(p.maxAttempts), label: t('محاولة', 'Attempts')),
      AppHeroStat(value: examResultsWhenShort(p.resultsPolicy), label: t('ظهور النتائج', 'Results show')),
    ];

/// When results show, in the reference's short words (the segmented control and the hero).
String examResultsWhenShort(String v) => switch (v) {
      'after_submit' => t('فورًا', 'At once'),
      'when_published' => t('عند النشر', 'On publish'),
      _ => t('مخفية', 'Hidden'),
    };

/// The page body from plain values: one tab ([tab] 0 – 2), or every part stacked when [tab] is null.
class ExamPolicyBody extends StatelessWidget {
  const ExamPolicyBody({
    super.key,
    required this.policy,
    required this.methods,
    required this.onChanged,
    required this.onToggle,
    this.busy = const {},
    this.tab,
    this.mailConfigured,
  });

  final ExamPolicy policy;
  final List<ExamMethod> methods;
  final ValueChanged<ExamPolicy> onChanged;
  final void Function(ExamMethod m, bool on) onToggle;
  final Set<String> busy;
  final int? tab;

  /// Can the server send e-mail (`mail_configured`)? null = an older server that does not say: no line is drawn.
  final bool? mailConfigured;

  @override
  Widget build(BuildContext context) {
    final at = tab;
    if (at != null) return _tab(context, at);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < 3; i++) ...[if (i > 0) AppSpace.gapMd, _tab(context, i)],
    ]);
  }

  Widget _tab(BuildContext context, int i) {
    final p = policy;
    switch (i) {
      case 0:
        return SupGrid(children: [
          SupPanel(
              title: t('افتراضيات الاختبار الجديد', 'A new exam starts with'),
              gap: AppSpace.xs,
              children: _defaults(p)),
          SupPanel(title: t('خيارات', 'Options'), gap: AppSpace.xs, children: [
            SupSwitchRow(
              title: t('خلط ترتيب الأسئلة', 'Shuffle the questions'),
              subtitle: t('يرى كل طالب ترتيبًا مختلفًا', 'Each student sees a different order'),
              value: p.shuffle,
              onChanged: (v) => onChanged(p.copyWith(shuffle: v)),
            ),
            SupSwitchRow(
              key: const ValueKey('exam.shuffle_choices'),
              title: t('خلط الاختيارات', 'Shuffle the choices'),
              subtitle: t('داخل كل سؤال', 'Inside each question'),
              value: p.shuffleChoices,
              onChanged: (v) => onChanged(p.copyWith(shuffleChoices: v)),
            ),
            SupSwitchRow(
              title: t('اختبار عالي الأهمية', 'High-stakes exam'),
              subtitle: t('يراجع المعلم كل درجة قبل ظهورها للطالب', 'The teacher approves every grade before it shows'),
              value: p.highStakes,
              last: true,
              onChanged: (v) => onChanged(p.copyWith(highStakes: v)),
            ),
          ]),
          SupPanel(
            key: const ValueKey('proctor.defaults'),
            title: t('قاعة الاختبار: ما يبدأ به الاختبار الجديد', 'Exam hall: what a new exam starts with'),
            gap: AppSpace.xs,
            children: [
              ProctorSettingsForm(
                options: p.proctor.defaults,
                limits: p.proctor.limits.copyWith(teacherCanChange: true),
                onChanged: (o) => onChanged(p.copyWith(proctor: p.proctor.copyWith(defaults: o))),
              ),
            ],
          ),
        ]);
      case 1:
        return SupGrid(children: [
          SupPanel(title: t('الحدود القصوى', 'Upper limits'), gap: AppSpace.xs, children: [_limits(p)]),
          SupPanel(title: t('استثناءات', 'Exceptions'), gap: AppSpace.xs, children: [
            SupSwitchRow(
              title: t('السماح بمحاولات غير محدودة', 'Allow unlimited attempts'),
              subtitle: t('للتدريب، ويختارها المعلم لكل اختبار', 'For practice; the teacher picks it per exam'),
              value: p.allowUnlimitedAttempts,
              onChanged: (v) => onChanged(fitPolicyDefaults(p.copyWith(allowUnlimitedAttempts: v))),
            ),
            SupSwitchRow(
              title: t('السماح بإظهار الإجابات النموذجية', 'Allow showing the answer key'),
              subtitle: t('بعد انتهاء الاختبار أو نشر النتائج فقط', 'Only after the exam ends or results are published'),
              value: p.allowAnswerKey,
              last: true,
              onChanged: (v) => onChanged(fitPolicyDefaults(p.copyWith(allowAnswerKey: v))),
            ),
          ]),
          SupPanel(key: const ValueKey('exam.sharing'), title: t('بيانات الطلاب والروابط', 'Student data and links'), gap: AppSpace.xs, children: [
            SupSwitchRow(
              key: const ValueKey('exam.full_contact_export'),
              title: t('البريد والهاتف كاملين في تصدير النتائج', 'Whole e-mail and phone in result exports'),
              subtitle: t('إذا كان متوقف يطلع آخر أربعة أحرف بس. للمعلمين والمشرفين وحدهم، وما يشمل الاختبارات مجهولة الأسماء.',
                  'Off shows the last four characters only. Staff only, and never for an anonymous exam.'),
              value: p.allowFullContactExport,
              onChanged: (v) => onChanged(p.copyWith(allowFullContactExport: v)),
            ),
            SupSwitchRow(
              key: const ValueKey('exam.answer_key_link'),
              title: t('فتح نموذج الإجابة من البريد دون تسجيل دخول', 'Open the answer key from the e-mail without sign-in'),
              subtitle: t('إذا كان متوقف يطلب الرابط تسجيل الدخول أول. روابط الضيوف ما تتأثر، لأن ما لهم حساب.',
                  'Off makes the link ask for sign-in first. Guest links are not affected: a guest has no account.'),
              value: p.allowAnswerKeyLink,
              last: true,
              onChanged: (v) => onChanged(p.copyWith(allowAnswerKeyLink: v)),
            ),
            _fields([
              AppNumberField.plain(
                key: const ValueKey('l-link-days'),
                label: t('صلاحية رابط نموذج الإجابة', 'Answer-key link lifetime'),
                unit: t('يوم', 'days'),
                helper: t('من ${appNumber(1)} إلى ${appNumber(kKeyLinkDaysMax)}. الروابط اللي انرسلت قبل تبقى على مدتها.',
                    '1 to $kKeyLinkDaysMax. Links already sent keep their own.'),
                initialValue: p.answerKeyLinkDays,
                min: 1,
                max: kKeyLinkDaysMax,
                onChanged: (v) => v == null ? null : onChanged(p.copyWith(answerKeyLinkDays: v.toInt())),
              ),
            ]),
          ]),
          SupPanel(
            key: const ValueKey('proctor.limits'),
            title: t('قاعة الاختبار: ما يملكه المعلم', 'Exam hall: what teachers may do'),
            gap: AppSpace.xs,
            children: [
              AppBanner(
                icon: Icons.policy_rounded,
                text: t('تُحفظ صور الأدلة ${p.proctor.limits.retentionDays} يومًا ثم تُحذف تلقائيًا. تضيّق المؤسسة هذه الحدود ولا توسّعها.',
                    'Evidence photos are kept ${p.proctor.limits.retentionDays} days, then deleted automatically. An organization can only tighten these limits.'),
              ),
              AppSpace.gapSm,
              ProctorLimitsForm(
                limits: p.proctor.limits,
                onChanged: (l) => onChanged(p.copyWith(proctor: p.proctor.copyWith(limits: l).fit())),
              ),
            ],
          ),
        ]);
      default:
        final groups = [
          for (final g in const ['create', 'grade', 'results', 'invite'])
            if (methods.any((m) => m.group == g)) (g, methods.where((m) => m.group == g).toList()),
        ];
        final mail = mailConfigured;
        // four panels read better two by two than three and one
        return SupGrid(columns: groups.length == 4 ? 2 : groups.length.clamp(1, 3), children: [
          for (final (g, list) in groups)
            SupPanel(title: _groupTitle(g), gap: AppSpace.xs, children: [
              for (final m in list)
                SupSwitchRow(
                  key: ValueKey('exam.method.${m.key}'),
                  title: m.title,
                  subtitle: m.about.isEmpty ? null : m.about,
                  value: m.on,
                  last: m == list.last,
                  badges: [
                    if (m.partial) SupTag(t('مخفية على بعض المنصات', 'Hidden on some platforms'), tone: context.colors.kit.warn),
                  ],
                  onChanged: busy.contains(m.key) ? null : (v) => onToggle(m, v),
                ),
              if (g == 'invite' && mail != null) ...[
                AppSpace.gapSm,
                AppBanner(
                  key: const ValueKey('exam.mail_status'),
                  icon: mail ? Icons.mark_email_read_rounded : Icons.unsubscribe_rounded,
                  color: mail ? context.colors.kit.ok.color : context.colors.kit.warn.color,
                  text: examMailStatusText(mail),
                ),
              ],
            ]),
        ]);
    }
  }

  static Widget _fields(List<Widget> children) =>
      SupGrid(stretch: false, gap: AppSpace.sm, runGap: 0, min: AppWidth.control, children: children);

  List<Widget> _defaults(ExamPolicy p) {
    final answers = p.resultsView != 'score', key = p.resultsView == 'answers_key';
    return [
      _fields([
        AppNumberField.plain(
          key: ValueKey('d-dur-${p.maxDurationMinutes}'),
          label: t('المدة', 'Duration'),
          unit: t('دقيقة', 'minutes'),
          initialValue: p.durationMinutes,
          min: 1,
          max: p.maxDurationMinutes > 0 ? p.maxDurationMinutes : 24 * 60,
          onChanged: (v) => v == null ? null : onChanged(p.copyWith(durationMinutes: v.toInt())),
        ),
        AppNumberField.plain(
          key: ValueKey('d-att-${p.attemptsCap}-${p.allowUnlimitedAttempts}'),
          label: t('المحاولات', 'Attempts'),
          helper: p.allowUnlimitedAttempts ? t('${appNumber(0)} = غير محدودة', '0 = unlimited') : null,
          initialValue: p.maxAttempts,
          min: p.allowUnlimitedAttempts ? 0 : 1,
          max: p.attemptsCap,
          onChanged: (v) => v == null ? null : onChanged(p.copyWith(maxAttempts: v.toInt())),
        ),
        AppNumberField.plain(
          key: const ValueKey('d-pass'),
          label: t('درجة النجاح', 'Pass mark'),
          unit: appDigits('%'),
          initialValue: p.passingPercent.round(),
          min: 0,
          max: 100,
          onChanged: (v) => v == null ? null : onChanged(p.copyWith(passingPercent: v.toDouble())),
        ),
      ]),
      SupField(
        label: t('متى تظهر النتيجة', 'When results show'),
        child: SupSegment<String>(
          key: const ValueKey('exam.results_when'),
          options: {for (final v in kResultsPolicies) v: examResultsWhenShort(v)},
          value: p.resultsPolicy,
          onChanged: (v) => onChanged(p.copyWith(resultsPolicy: v)),
        ),
      ),
      // each step adds to the one before it: the score always, then the answers, then the right ones
      SupField(
        label: t('ما يراه الطالب بعد النتيجة', 'What students see after the result'),
        child: Wrap(spacing: AppSpace.xs, children: [
          AppChoiceChip(label: t('الدرجة', 'The score'), selected: true, onTap: () => onChanged(p.copyWith(resultsView: 'score'))),
          AppChoiceChip(
              label: t('إجاباته', 'Their answers'),
              selected: answers,
              onTap: () => onChanged(p.copyWith(resultsView: answers ? 'score' : 'answers'))),
          if (p.allowAnswerKey || key)
            AppChoiceChip(
                label: t('الإجابات الصحيحة', 'The right answers'),
                selected: key,
                onTap: () => onChanged(p.copyWith(resultsView: key ? 'answers' : 'answers_key'))),
          // the explanation gives the answer away, so it goes with the key only
          if (key)
            AppChoiceChip(
                key: const ValueKey('exam.show_explanations'),
                label: t('الشرح', 'The explanation'),
                selected: p.showExplanations,
                onTap: () => onChanged(p.copyWith(showExplanations: !p.showExplanations))),
        ]),
      ),
    ];
  }

  Widget _limits(ExamPolicy p) => _fields([
        AppNumberField.plain(
          key: const ValueKey('l-dur'),
          label: t('أطول مدة', 'Longest duration'),
          unit: t('دقيقة', 'minutes'),
          initialValue: p.maxDurationMinutes,
          min: 0,
          max: 24 * 60,
          onChanged: (v) => v == null ? null : onChanged(fitPolicyDefaults(p.copyWith(maxDurationMinutes: v.toInt()))),
        ),
        AppNumberField.plain(
          key: const ValueKey('l-att'),
          label: t('أقصى محاولات', 'Most attempts'),
          initialValue: p.attemptsCap,
          min: 1,
          max: 100,
          onChanged: (v) => v == null ? null : onChanged(fitPolicyDefaults(p.copyWith(attemptsCap: v.toInt()))),
        ),
        AppNumberField.plain(
          key: const ValueKey('l-q'),
          label: t('أقصى أسئلة', 'Most questions'),
          initialValue: p.maxQuestions,
          min: 0,
          max: 1000,
          onChanged: (v) => v == null ? null : onChanged(p.copyWith(maxQuestions: v.toInt())),
        ),
      ]);
}

/// A tighter limit pulls the defaults inside it, so the page never saves a default the server refuses.
ExamPolicy fitPolicyDefaults(ExamPolicy p) => p.copyWith(
      durationMinutes: p.clampDuration(p.durationMinutes),
      maxAttempts: p.clampAttempts(p.maxAttempts),
      resultsView: p.resultsView == 'answers_key' && !p.allowAnswerKey ? 'answers' : p.resultsView,
      proctor: p.proctor.fit(),
    );

/// The 422 codes of a save, in words.
String examPolicySaveError(String? code) => switch (code) {
      'policy_default_outside_limit' => t('قيمة افتراضية خارج حدود المنصة', 'A default is outside the platform limits'),
      'bad_policy_value' => t('قيمة غير صالحة', 'A value is not valid'),
      _ when proctorPolicyCodeText(code) != null => proctorPolicyCodeText(code)!,
      _ => t('تعذّر الحفظ', 'Could not save'),
    };

class AdminExamPolicyPage extends StatefulWidget {
  const AdminExamPolicyPage({super.key, this.initialTab = 0});

  /// The tab it opens on (0 defaults · 1 limits · 2 methods · 3 parents, sheets and data).
  final int initialTab;

  @override
  State<AdminExamPolicyPage> createState() => _AdminExamPolicyPageState();
}

class _AdminExamPolicyPageState extends State<AdminExamPolicyPage> {
  ExamPolicy? _saved;
  ExamPolicy? _draft;
  List<ExamMethod> _methods = const [];
  bool? _mail;
  ApiException? _error;
  bool _saving = false;
  final Set<String> _busy = {};
  late int _tab = widget.initialTab.clamp(0, 3);
  late bool _moreSeen = _tab == 3;

  /// Counts the undos: the fields take their values again.
  int _rev = 0;

  int get _changes {
    final a = _saved, b = _draft;
    if (a == null || b == null) return 0;
    final x = {...a.defaultsJson(), for (final e in a.limitsJson().entries) 'limit.${e.key}': e.value};
    final y = {...b.defaultsJson(), for (final e in b.limitsJson().entries) 'limit.${e.key}': e.value};
    final proc = '${a.proctor.toJson()}' != '${b.proctor.toJson()}' ? 1 : 0;
    return proc + y.entries.where((e) => '${x[e.key]}' != '${e.value}').length;
  }

  bool get _dirty => _changes > 0;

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
    _mail = m['mail_configured'] is bool ? m['mail_configured'] as bool : null;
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
    final r = await orgCall(() => ApiClient().put(kAdminExamPolicyPath, body: {'defaults': d.defaultsJson(), 'limits': d.limitsJson(), 'proctoring': d.proctor.toJson()}),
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
          child: ListView(padding: SupPage.bodyPadding(context, fab: true, edge: true), children: [
            if (i == 3)
              // loaded when it is opened first
              _moreSeen ? const ExamMoreTab() : const SizedBox.shrink()
            else
              ExamPolicyBody(
                key: ValueKey('exam-policy-$i-$_rev'),
                tab: i,
                policy: d!,
                methods: _methods,
                mailConfigured: _mail,
                busy: _busy,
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
      tabs: examPolicyTabs(short: MediaQuery.sizeOf(context).width < AppWidth.phoneMax),
      tab: _tab,
      onTab: (i) => setState(() {
        _tab = i;
        _moreSeen = _moreSeen || i == 3;
      }),
      stats: d == null ? const [] : examPolicyStats(d, _methods),
      body: _error != null && d == null
          ? cfgErrorState(_error, onRetry: _load)
          : d == null
              ? const AppListSkeleton(items: 5)
              : SupSaveDock(
                  bar: _dirty
                      ? SupSaveBar(
                          count: _changes,
                          busy: _saving,
                          note: t('تنطبق على الاختبارات الجديدة', 'They apply to new exams'),
                          onUndo: _saving
                              ? null
                              : () => setState(() {
                                    _draft = _saved;
                                    _rev++;
                                  }),
                          onSave: _saving ? null : _save,
                        )
                      : null,
                  child: SupTabStack(index: _tab, children: [for (var i = 0; i < 4; i++) tabBody(i)]),
                ),
      actions: [
        if (!AppConfig.disableList.contains('exam.hub'))
          SupHeroButton(
            icon: Icons.fact_check_rounded,
            label: 'a2e_sys_ex_hub'.tr,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => deferredExamHub())),
          ),
      ],
    );
  }
}

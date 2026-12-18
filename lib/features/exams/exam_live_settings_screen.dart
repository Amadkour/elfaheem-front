// «إعدادات الاختبار» (D-2480): the page. Opened from the Exam Hub's exam detail (wide tracker and phone page) and from
// both results screens, for a draft, a running and a finished exam. `ExamLiveSettingsBody` takes plain values (the
// layout harness pumps it); `ExamLiveSettingsScreen` loads, keeps the draft and saves. Proctoring is the existing
// form saved through `PUT /exams/{id}/proctoring`; students and courses open the hub's own drawers.
library;

import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap, t;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi, ProctoringDraft, resultsPolicyLabel;
import 'package:flutter_education_app/features/exams/exam_authoring_screen.dart' show pickEngineDateTime;
import 'package:flutter_education_app/features/exams/exam_grading.dart' show ExamGradingApi, resultsViewLabel, resultsViews;
import 'package:flutter_education_app/features/exams/exam_info_fields_widgets.dart' show ExamInfoFieldsEditor;
import 'package:flutter_education_app/features/exams/exam_live_settings.dart';
import 'package:flutter_education_app/features/exams/exam_page_width.dart';
import 'package:flutter_education_app/features/exams/exam_run_control.dart' show ExamRunControlButton, ExamRunInfo, ExamRunState, examRunState;
import 'package:flutter_education_app/features/exams/hub/tea_sections.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings_form.dart' show ProctorSettingsForm;
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// Opens the page; true when something was saved (the caller reads its list again).
Future<bool> openExamLiveSettings(BuildContext context,
    {required int examId, required String title, VoidCallback? onStudents, VoidCallback? onCourses, ExamLiveSettingsApi? api}) async {
  final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ExamLiveSettingsScreen(examId: examId, title: title, onStudents: onStudents, onCourses: onCourses, api: api)));
  return saved == true;
}

/// The labelled button every caller shows.
class ExamSettingsButton extends StatelessWidget {
  const ExamSettingsButton({super.key, required this.onPressed, this.size = AppButtonSize.sm});
  final VoidCallback? onPressed;
  final AppButtonSize size;

  @override
  Widget build(BuildContext context) => AppButton.ghost(
      key: const ValueKey('exam.settings.open'), label: t('إعدادات الاختبار', 'Exam settings'), icon: Icons.tune_rounded, size: size, onPressed: onPressed);
}

const _durStep = 5;
const _extraChoices = [5, 10, 15, 30];

class ExamLiveSettingsBody extends StatelessWidget {
  const ExamLiveSettingsBody({
    super.key,
    required this.settings,
    required this.draft,
    required this.onChanged,
    required this.onSave,
    this.onPickStart,
    this.onPickEnd,
    this.onSetCode,
    this.onStudents,
    this.onCourses,
    this.onResults,
    this.proctoring,
    this.proctorChanged = false,
    this.busy = false,
    this.error,
  });

  final LiveSettings settings;
  final LiveSettingsDraft draft;

  /// After the body changed [draft] in place.
  final VoidCallback onChanged;
  final VoidCallback onSave;
  final VoidCallback? onPickStart, onPickEnd, onSetCode, onStudents, onCourses;

  /// Publish (or withdraw) the results now; null hides the button.
  final VoidCallback? onResults;

  /// The proctoring form (null: the engine sends none, or the section is off).
  final Widget? proctoring;
  final bool proctorChanged;
  final bool busy;
  final String? error;

  String _when(DateTime? d) => d == null ? t('غير محدد', 'Not set') : AppTime.dateTime(d);

  @override
  Widget build(BuildContext context) {
    final s = settings, d = draft;
    final body = liveSettingsBody(s, d);
    final problem = liveSettingsProblem(s, d);
    final dirty = body.isNotEmpty || proctorChanged;
    final lines = liveApplyLines(s, d, body);
    void set(void Function() f) {
      f();
      onChanged();
    }

    final dur = d.durationMinutes;
    final children = <Widget>[
      if (s.closed)
        TeaBanner(icon: Icons.lock_outline_rounded, text: t('الاختبار مغلق: تُعدَّل إعدادات النتائج فقط.', 'The exam is closed: only its results settings change.'))
      else if (s.sitting > 0)
        TeaBanner(
            icon: Icons.groups_2_outlined,
            text: t('يختبر الحين ${s.sitting} من الطلاب. التعديل يوصلهم على طول بدون ما ينقص وقتهم فجأة.',
                '${s.sitting} students are sitting it now. They get the change at once and are never cut short.')),
      if (!s.closed) ...[
        AppSectionTitle(t('الموعد والوقت', 'Time'), subtitle: t('موعد البداية والنهاية ومدة كل طالب', 'When it opens and closes, and each student\'s time')),
        if (s.can('starts_at'))
          TeaPick(
              key: const ValueKey('live.starts'),
              label: t('يبدأ', 'Opens'),
              icon: Icons.event_rounded,
              value: d.startsAt == null ? null : AppTime.dateTime(d.startsAt!),
              hint: t('أول ما يتنشر', 'As soon as it is sent'),
              onTap: onPickStart,
              onClear: () => set(() => d.startsAt = null))
        else
          TeaKv(label: t('بدأ', 'Opened'), value: _when(s.startsAt)),
        AppSpace.gapSm,
        if (s.can('ends_at'))
          TeaPick(
              key: const ValueKey('live.ends'),
              label: t('ينتهي', 'Closes'),
              icon: Icons.event_busy_rounded,
              value: d.endsAt == null ? null : AppTime.dateTime(d.endsAt!),
              hint: t('بدون موعد انتهاء', 'No closing time'),
              onTap: onPickEnd,
              onClear: () => set(() => d.endsAt = null)),
        AppSpace.gapSm,
        if (s.can('duration_minutes'))
          _Line(
            label: t('مدة الطالب', 'Each student\'s time'),
            hint: dur == null ? t('حتى موعد الانتهاء', 'Until the closing time') : null,
            trailing: TeaStepper(
              valueKey: const ValueKey('live.duration'),
              value: dur == null ? '—' : t('$dur د', '$dur min'),
              width: AppTouch.min + AppSpace.lg,
              label: t('المدة بالدقائق', 'Duration in minutes'),
              less: t('أقل', 'Less'),
              more: t('أكثر', 'More'),
              onMinus: dur == null ? null : () => set(() => d.durationMinutes = dur - _durStep <= 0 ? (s.draft || d.endsAt != null ? null : dur) : dur - _durStep),
              onPlus: () => set(() => d.durationMinutes = (dur ?? 0) + _durStep),
            ),
          ),
        if (s.can('extra_minutes')) ...[
          AppSpace.gapSm,
          AppFieldLabel(t('وقت إضافي للجميع', 'Extra time for everyone')),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final m in _extraChoices)
              AppChip(
                  key: ValueKey('live.extra.$m'),
                  label: t('+$m د', '+$m min'),
                  selected: d.extraMinutes == m,
                  onTap: () => set(() => d.extraMinutes = d.extraMinutes == m ? 0 : m)),
          ]),
        ],
        AppSectionTitle(t('رمز الدخول', 'Access code'),
            subtitle: switch (d.code) {
              CodeChange.set => t('بيتعيّن رمز جديد', 'A new code will be set'),
              CodeChange.remove => t('بينشال الرمز', 'The code will be removed'),
              CodeChange.keep => s.hasPasscode ? t('للاختبار رمز دخول', 'The exam has an access code') : t('بدون رمز: يدخل كل اللي يحق لهم', 'No code: everyone allowed can enter'),
            }),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppButton.secondary(
              key: const ValueKey('live.code.set'),
              label: s.hasPasscode ? t('تغيير الرمز', 'Change the code') : t('تعيين رمز', 'Set a code'),
              icon: Icons.password_rounded,
              size: AppButtonSize.sm,
              onPressed: onSetCode),
          if (s.hasPasscode || d.code != CodeChange.keep)
            AppButton.ghost(
                key: const ValueKey('live.code.remove'),
                label: d.code == CodeChange.keep ? t('إزالة الرمز', 'Remove the code') : t('تراجع', 'Undo'),
                size: AppButtonSize.sm,
                onPressed: () => set(() {
                      d.code = d.code == CodeChange.keep ? CodeChange.remove : CodeChange.keep;
                      d.newCode = '';
                    })),
        ]),
        AppSectionTitle(t('المحاولات', 'Attempts')),
        _Line(
          label: t('عدد المحاولات لكل طالب', 'Attempts per student'),
          trailing: TeaStepper(
            valueKey: const ValueKey('live.attempts'),
            value: d.maxAttempts == 0 ? t('بلا حد', 'No limit') : '${d.maxAttempts}',
            width: AppTouch.min + AppSpace.lg,
            label: t('عدد المحاولات', 'Attempts'),
            less: t('أقل', 'Less'),
            more: t('أكثر', 'More'),
            onMinus: d.maxAttempts == 1 ? null : () => set(() => d.maxAttempts = d.maxAttempts == 0 ? 100 : d.maxAttempts - 1),
            onPlus: d.maxAttempts == 0 ? null : () => set(() => d.maxAttempts = d.maxAttempts >= 100 ? 0 : d.maxAttempts + 1),
          ),
        ),
      ],
      AppSectionTitle(t('النتائج', 'Results'), subtitle: s.resultsPublished ? t('النتائج منشورة للطلاب', 'Results are published to students') : null),
      AppDropdown<String>(
        key: const ValueKey('live.results.policy'),
        value: d.resultsPolicy,
        decoration: InputDecoration(labelText: t('متى يشوف الطلاب النتيجة', 'When students see the result')),
        items: [for (final p in const ['when_published', 'after_submit', 'hidden']) DropdownMenuItem(value: p, child: Text(resultsPolicyLabel(p), overflow: TextOverflow.ellipsis))],
        onChanged: (v) => set(() => d.resultsPolicy = v ?? d.resultsPolicy),
      ),
      AppSpace.gapSm,
      AppDropdown<String>(
        key: const ValueKey('live.results.view'),
        value: resultsViews.contains(d.resultsView) ? d.resultsView : 'score',
        decoration: InputDecoration(labelText: t('وش يشوف الطالب', 'What students see')),
        items: [for (final v in resultsViews) DropdownMenuItem(value: v, child: Text(resultsViewLabel(v), overflow: TextOverflow.ellipsis))],
        onChanged: (v) => set(() => d.resultsView = v ?? d.resultsView),
      ),
      AppSwitchTile(
          title: t('إظهار شرح الإجابات', 'Show the explanations'), value: d.showExplanations, onChanged: (v) => set(() => d.showExplanations = v)),
      if (onResults != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.secondary(
              key: const ValueKey('live.results.release'),
              label: s.resultsPublished ? t('سحب النتائج من الطلاب', 'Withdraw the results') : t('نشر النتائج الآن', 'Publish the results now'),
              icon: s.resultsPublished ? Icons.visibility_off_outlined : Icons.campaign_outlined,
              size: AppButtonSize.sm,
              onPressed: busy ? null : onResults),
        ),
      if (!s.closed && s.hasOnlineSections && s.can('shuffle_questions')) ...[
        AppSectionTitle(t('ترتيب الأسئلة', 'Question order'), subtitle: t('يسري على المحاولات الجديدة', 'Applies to new attempts')),
        AppSwitchTile(title: t('خلط ترتيب الأسئلة', 'Shuffle the questions'), value: d.shuffleQuestions, onChanged: (v) => set(() => d.shuffleQuestions = v)),
        AppSwitchTile(title: t('خلط ترتيب الخيارات', 'Shuffle the choices'), value: d.shuffleOptions, onChanged: (v) => set(() => d.shuffleOptions = v)),
      ],
      if (s.can('info_fields')) ...[
        const SizedBox(height: AppSpace.md),
        ExamInfoFieldsEditor(
          key: ValueKey('live.info_fields.${s.version}'),
          fields: d.infoFields,
          onChanged: (v) => set(() => d.infoFields = v),
        ),
      ],
      if (!s.closed && (onStudents != null || onCourses != null)) ...[
        AppSectionTitle(t('الطلاب والدورات', 'Students and courses')),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (onStudents != null)
            AppButton.secondary(
                key: const ValueKey('live.students'), label: t('إضافة طلاب', 'Add students'), icon: Icons.person_add_alt_1_outlined, size: AppButtonSize.sm, onPressed: onStudents),
          if (onCourses != null)
            AppButton.secondary(
                key: const ValueKey('live.courses'), label: t('الظهور في الدورات', 'Shown in courses'), icon: Icons.hub_outlined, size: AppButtonSize.sm, onPressed: onCourses),
        ]),
      ],
      if (!s.closed && proctoring != null) ...[
        AppSectionTitle(t('المراقبة', 'Proctoring'), subtitle: t('تمشي على اللي يبدأ بعد الحفظ', 'Applies to students who start after saving')),
        proctoring!,
      ],
    ];
    return TeaSections(tail: [
      for (final (i, l) in lines.indexed) Text(l, key: ValueKey('live.apply.$i'), style: AppType.meta(context)),
      if ((error ?? problem) != null) Text(error ?? problem!, key: const ValueKey('live.error'), style: AppType.meta(context).copyWith(color: context.colors.danger)),
      AppButton.primary(
          key: const ValueKey('live.save'),
          label: t('حفظ التعديلات', 'Save changes'),
          icon: Icons.check_rounded,
          expand: true,
          busy: busy,
          onPressed: !dirty || problem != null || busy ? null : onSave),
    ], children: children);
  }
}

/// A label on the start, a control at the end (wraps under it when narrow).
class _Line extends StatelessWidget {
  const _Line({required this.label, required this.trailing, this.hint});
  final String label;
  final String? hint;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpace.sm,
        runSpacing: AppSpace.xs,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: AppType.row(context)),
            if (hint != null) Text(hint!, style: AppType.meta(context)),
          ]),
          trailing,
        ],
      );
}

class ExamLiveSettingsScreen extends StatefulWidget {
  const ExamLiveSettingsScreen({super.key, required this.examId, required this.title, this.onStudents, this.onCourses, this.api});
  final int examId;
  final String title;
  final VoidCallback? onStudents, onCourses;
  final ExamLiveSettingsApi? api;

  @override
  State<ExamLiveSettingsScreen> createState() => _ExamLiveSettingsScreenState();
}

class _ExamLiveSettingsScreenState extends State<ExamLiveSettingsScreen> {
  late final ExamLiveSettingsApi _api = widget.api ?? ExamLiveSettingsApi();
  LiveSettings? _s;

  /// The view as loaded: the stop / open control reads its `status`, `ends_at`, `paused`, `sitting`.
  Map<String, dynamic> _raw = const {};
  LiveSettingsDraft? _d;
  ProctoringDraft? _proctor;
  String _proctorBase = '';
  bool _busy = false, _saved = false;
  String? _error, _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _api.load(widget.examId);
    if (!mounted) return;
    if (!r.ok) {
      setState(() => _loadError = liveSettingsError(r));
      return;
    }
    final s = LiveSettings.fromJson(r.map);
    _raw = r.map;
    setState(() {
      _s = s;
      _d = LiveSettingsDraft.from(s);
      _loadError = null;
      _error = null;
    });
    if (widget.api != null) return;          // a test's fake: no proctoring call
    final p = await ExamAuthoringApi().proctoring(widget.examId);
    if (!mounted || !p.ok) return;
    final draft = ProctoringDraft.fromJson(asMap(p.map));
    if (draft.options == null) return;
    setState(() {
      _proctor = draft;
      _proctorBase = jsonEncode(draft.toBody());
    });
  }

  ExamRunInfo _runInfo(LiveSettings s) => ExamRunInfo.fromJson({..._raw, 'id': widget.examId, 'title': widget.title, 'status': s.status});

  bool get _proctorChanged => _proctor != null && jsonEncode(_proctor!.toBody()) != _proctorBase;

  Future<void> _pick(bool start) async {
    final d = _d!;
    final v = await pickEngineDateTime(context, start ? d.startsAt : d.endsAt);
    if (v == null || !mounted) return;
    setState(() => start ? d.startsAt = v : d.endsAt = v);
  }

  Future<void> _setCode() async {
    final v = await teaPrompt(context,
        title: t('رمز الدخول', 'Access code'),
        label: t('من 3 إلى 32 حرف', '3 to 32 characters'),
        message: t('الاختبار يطلبه من اللي يبدأ بعد الحفظ، وما يطلّع اللي دخلوا.', 'Students who start after saving need it; anyone already in stays in.'),
        confirmLabel: t('تم', 'Done'),
        cancelLabel: t('إلغاء', 'Cancel'));
    if (v == null || !mounted) return;
    setState(() {
      _d!.code = v.trim().isEmpty ? CodeChange.keep : CodeChange.set;
      _d!.newCode = v.trim();
    });
  }

  Future<void> _results() async {
    final s = _s!;
    final ok = await appConfirm(context,
        message: s.resultsPublished
            ? t('تسحب النتائج؟ الطلاب ما بيشوفونها لين تنشرها من جديد.', 'Withdraw the results? Students will not see them until you publish again.')
            : t('تنشر النتائج للطلاب الحين؟', 'Publish the results to students now?'),
        confirmLabel: s.resultsPublished ? t('اسحب', 'Withdraw') : t('انشر', 'Publish'));
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final api = ExamGradingApi();
    final r = s.resultsPublished ? await api.unpublishResults(widget.examId) : await api.publishResults(widget.examId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      showAppNotice(r.code == 'review_pending' || r.code == 'review_items_open'
          ? t('فيه إجابات تنتظر التصحيح: كمّلها أو انشر من صفحة النتائج', 'Some answers still wait for grading: finish them or publish from the results page')
          : liveSettingsError(r), error: true);
      return;
    }
    _saved = true;
    showAppNotice(s.resultsPublished ? t('سُحبت النتائج', 'The results are withdrawn') : t('نُشرت النتائج', 'The results are published'));
    await _load();
  }

  Future<void> _save() async {
    final s = _s!, d = _d!;
    final body = liveSettingsBody(s, d);
    setState(() {
      _busy = true;
      _error = null;
    });
    if (body.isNotEmpty) {
      final r = await _api.save(widget.examId, body);
      if (!mounted) return;
      if (!r.ok) {
        setState(() {
          _busy = false;
          _error = r.code == 'exam_paused' ? t('كمّل الاختبار أول، وبعدين غيّر المواعيد', 'Resume the exam first, then change the times') : liveSettingsError(r);
        });
        return;
      }
    }
    if (_proctorChanged) {
      final r = await ExamAuthoringApi().setProctoring(widget.examId, _proctor!.toBody());
      if (!mounted) return;
      if (!r.ok) {
        setState(() {
          _busy = false;
          _error = r.message.isNotEmpty ? r.message : t('ما قدرنا نحفظ المراقبة', 'Proctoring could not be saved');
        });
        return;
      }
    }
    _saved = true;
    setState(() => _busy = false);
    showAppNotice(t('حُفظت الإعدادات', 'Settings saved'));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = _s, d = _d;
    final p = _proctor;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_saved);
      },
      child: BasePage(
        key: ValueKey('exam.live_settings.${widget.examId}'),
        enableFooterWidget: false,
        appBar: AppHeader(title: t('إعدادات الاختبار', 'Exam settings')),
        child: ExamPageWidth(
          width: AppWidth.form,
          builder: (side) => ListView(padding: EdgeInsets.fromLTRB(side, AppSpace.md, side, AppSpace.xl), children: [
            Text(widget.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
            // the one stop / open control on top (D-2800); a paused exam shows its banner with resume
            if (s != null && widget.api == null && examRunState(_runInfo(s)) != ExamRunState.hidden) ...[
              AppSpace.gapSm,
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ExamRunControlButton(
                  key: ValueKey('exam.live_settings.run.${s.status}.${_raw['paused'] is Map}'),
                  exam: _runInfo(s),
                  banner: true,
                  onChanged: () {
                    _saved = true;
                    _load();
                  },
                ),
              ),
            ],
            AppSpace.gapMd,
            if (_loadError != null)
              AppEmpty(icon: Icons.cloud_off_rounded, title: _loadError!, actionLabel: t('أعد المحاولة', 'Try again'), onAction: _load)
            else if (s == null || d == null)
              const AppListSkeleton(items: 4)
            else
              ExamLiveSettingsBody(
                settings: s,
                draft: d,
                busy: _busy,
                error: _error,
                proctorChanged: _proctorChanged,
                onChanged: () => setState(() {}),
                onSave: _save,
                onPickStart: () => _pick(true),
                onPickEnd: () => _pick(false),
                onSetCode: _setCode,
                onStudents: widget.onStudents,
                onCourses: widget.onCourses,
                onResults: s.draft ? null : _results,
                proctoring: p == null
                    ? null
                    : ProctorSettingsForm(
                        key: ValueKey('live.proctor.${p.options!.preset}'),
                        options: p.options!,
                        limits: p.limits,
                        onChanged: (o) => setState(() => p.options = o),
                      ),
              ),
          ]),
        ),
      ),
    );
  }
}

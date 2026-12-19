// «إعدادات الاختبار» of the workspace (exams redesign P3, T14): every setting of one exam on one page, grouped in
// sections. It edits the live-settings draft (`exam_live_settings.dart`), the proctoring form and the scope /
// certificate; nothing is sent before «احفظ التغييرات», and what the server would refuse is locked with its reason
// (`wsFieldLock`). Each save goes to its own route, in this order: scope (PUT /exams/{id}), live-settings, proctoring.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap;
import 'package:flutter_education_app/features/exams/exam_all.dart' show examCourseNames;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi, ExamDraft, ProctoringDraft, authoringError;
import 'package:flutter_education_app/features/exams/exam_authoring_screen.dart' show ExamEditorScreen, pickEngineDateTime;
import 'package:flutter_education_app/features/exams/exam_grading.dart' show ExamGradingApi, resultsViewLabel, resultsViews;
import 'package:flutter_education_app/features/exams/exam_info_fields_widgets.dart' show ExamInfoFieldsEditor;
import 'package:flutter_education_app/features/exams/exam_live_settings.dart';
import 'package:flutter_education_app/features/exams/exam_paper_sheet.dart' show openExamPaper;
import 'package:flutter_education_app/features/exams/exam_policy.dart' show ExamPolicy;
import 'package:flutter_education_app/features/exams/hub/create/exam_invites.dart' show openExamStudentsSheet;
import 'package:flutter_education_app/features/exams/hub/create/exam_scope.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_scope_step.dart';
import 'package:flutter_education_app/features/exams/hub/tea_sections.dart' show teaPrompt;
import 'package:flutter_education_app/features/exams/proctor/proctor_settings_form.dart' show ProctorSettingsForm;
import 'package:flutter_education_app/features/exams/shared/exam_courses_drawer.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/settings_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/settings_parts.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/window_sheet.dart' show WsFormError;
import 'package:flutter_education_app/features/exams/workspace/frame/ws_layout.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_logic.dart' show wsExamView, wsResultsWhen;
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart' show ExamStatePill;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// Opens the page, then the workspace reads the exam again.
Future<void> openWsSettings(BuildContext context, ExamWsContext ws, {WsSettingsSection? section}) async {
  await Navigator.of(context).push<void>(MaterialPageRoute(
      settings: const RouteSettings(name: '/exam-workspace-settings'), builder: (_) => T2Scope(child: WsSettingsPage(ws: ws, initial: section))));
  await ws.refresh();
}

class WsSettingsPage extends StatefulWidget {
  const WsSettingsPage({super.key, required this.ws, this.initial, this.api, this.authoring, this.scopeApi});
  final ExamWsContext ws;
  final WsSettingsSection? initial;
  final ExamLiveSettingsApi? api;
  final ExamAuthoringApi? authoring;
  final ExamScopeApi? scopeApi;

  @override
  State<WsSettingsPage> createState() => _WsSettingsPageState();
}

bool _on(String key) => !AppConfig.disableList.contains(key);

class _WsSettingsPageState extends State<WsSettingsPage> {
  static const _durations = [30, 45, 60, 90, 120];
  static const _extras = [0, 5, 10, 15, 30];

  late final _api = widget.api ?? ExamLiveSettingsApi();
  late final _authoring = widget.authoring ?? ExamAuthoringApi();
  late final _scopeApi = widget.scopeApi ?? ExamScopeApi();
  late ExamWsFacts _f = widget.ws.facts;
  final _scroll = ScrollController();
  final _keys = {for (final s in WsSettingsSection.values) s: GlobalKey(debugLabel: 'xw.set.${s.name}')};

  LiveSettings? _s;
  late LiveSettingsDraft _d;
  ProctoringDraft? _proctor;

  /// The proctoring could not be read: the section says so, with a retry, instead of vanishing.
  String? _proctorError;

  /// The exam's version after the last answer (every successful save moves it, whichever route it took).
  int _version = 0;
  String _proctorBase = '';
  ExamPolicy _policy = ExamPolicy.current;

  ExamDraft? _exam;
  ExamScopeRef _scope = const ExamScopeRef.course();
  ExamRole _role = ExamRole.regular;
  int? _cert;
  List<ScopeSession> _sessions = const [];
  List<ScopeVideo> _videos = const [];
  List<ScopeCertificate> _certs = const [];
  bool _loadingVideos = false;

  late WsSettingsSection _at = widget.initial ?? WsSettingsSection.time;
  bool _busy = false, _jumping = false;
  String? _error, _loadError;

  bool get _scopeOn => _exam != null && _f.exam.courseId != null && !_f.exam.shared && (_on(kExamScopeFeatureKey) || _on(kExamCertificateLinkFeatureKey));

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_follow);
    unawaited(_load(first: true));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool first = false}) async {
    final raw = _f.exam.raw;
    final r = await _api.load(_f.id);
    if (!mounted) return;
    if (!r.ok) return setState(() => _loadError = liveSettingsError(r));
    setState(() {
      _takeLive(r.map);
      _loadError = _error = null;
      if (first) _resetScope(wsExamView(raw)?.exam);
    });
    if (!first) return;
    if (widget.initial != null) WidgetsBinding.instance.addPostFrameCallback((_) => _goTo(widget.initial!));
    await Future.wait([
      _loadPolicy(),
      if (!_f.paper) _loadProctor(),
      if (_scopeOn) _loadScope(),
    ]);
  }

  void _takeLive(Map<String, dynamic> live) {
    _s = LiveSettings.fromJson(live);
    _d = LiveSettingsDraft.from(_s!);
    _version = _s!.version;
  }

  void _resetScope(ExamDraft? e) {
    _exam = e;
    if (e == null) return;
    _scope = ExamScopeRef.fromSettings(e.settings);
    _role = e.isEntry ? ExamRole.entry : ExamRole.regular;
    _cert = wsCertificateOf(e);
  }

  Future<void> _loadPolicy() async {
    final p = await ExamPolicy.load(orgId: _f.exam.orgId);
    if (mounted) setState(() => _policy = p);
  }

  Future<void> _loadProctor() async {
    final r = await _authoring.proctoring(_f.id);
    if (!mounted) return;
    if (!r.ok) {
      // an older engine or the feature switched off has no section at all
      final none = r.unavailable || r.code == 'feature_disabled';
      return setState(() => _proctorError = none ? null : authoringError(r));
    }
    final p = ProctoringDraft.fromJson(asMap(r.map));
    if (p.options == null) return setState(() => _proctorError = null);
    setState(() {
      _proctorError = null;
      _proctor = p;
      _proctorBase = jsonEncode(p.toBody());
    });
  }

  Future<void> _loadScope() async {
    final course = _f.exam.courseId!;
    final (s, c) = await (
      _on(kExamScopeFeatureKey) ? _scopeApi.sessions(course) : Future.value(const <ScopeSession>[]),
      _on(kExamCertificateLinkFeatureKey) ? _scopeApi.certificates(course) : Future.value(const <ScopeCertificate>[]),
    ).wait;
    if (!mounted) return;
    setState(() {
      _sessions = s;
      _certs = c;
    });
    await _loadVideos();
  }

  Future<void> _loadVideos() async {
    final id = _scope.sessionId;
    if (_scope.kind != ExamScopeKind.material || id == null) return;
    setState(() => _loadingVideos = true);
    final v = await _scopeApi.videos(id);
    if (mounted && _scope.sessionId == id) {
      setState(() {
        _videos = v;
        _loadingVideos = false;
      });
    }
  }

  // ── where the reader stands ──

  List<WsSettingsSection> get _sections =>
      wsSettingsSections(paper: _f.paper, scopeOn: _scopeOn, proctoring: (_proctor != null || _proctorError != null) && !(_s?.closed ?? false));

  Future<void> _goTo(WsSettingsSection s) async {
    setState(() => _at = s);
    final ctx = _keys[s]!.currentContext;
    if (ctx == null) return;
    _jumping = true;
    await Scrollable.ensureVisible(ctx, duration: AppMotion.of(context).base, curve: AppMotion.curve);
    _jumping = false;
  }

  void _follow() {
    if (_jumping || !_scroll.hasClients) return;
    final view = _scroll.position.context.storageContext.findRenderObject() as RenderBox?;
    if (view == null || !view.hasSize) return;
    final top = view.localToGlobal(Offset.zero).dy + AppSpace.xxl;
    var at = _sections.first;
    for (final s in _sections) {
      final box = _keys[s]!.currentContext?.findRenderObject();
      if (box is RenderBox && box.localToGlobal(Offset.zero).dy <= top) at = s;
    }
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 1) at = _sections.last;
    if (at != _at) setState(() => _at = at);
  }

  // ── changes ──

  Map<String, dynamic> get _body => _s == null ? const {} : liveSettingsBody(_s!, _d);
  bool get _proctorChanged => _proctor != null && jsonEncode(_proctor!.toBody()) != _proctorBase;
  bool get _scopeChanged {
    final e = _exam;
    if (e == null || !_scopeOn) return false;
    return _scope != ExamScopeRef.fromSettings(e.settings) || (_role == ExamRole.entry) != e.isEntry || _cert != wsCertificateOf(e);
  }

  bool get _dirty => _body.isNotEmpty || _proctorChanged || _scopeChanged;

  void _set(void Function() f) => setState(() {
        f();
        _error = null;
      });

  void _undo() => setState(() {
        _d = LiveSettingsDraft.from(_s!);
        if (_proctorChanged) {
          final limits = _proctor!.limits;
          _proctor = ProctoringDraft.fromJson(asMap(jsonDecode(_proctorBase)))..limits = limits;
        }
        _resetScope(_exam);
        _error = null;
      });

  Future<void> _save() async {
    final problem = liveSettingsProblem(_s!, _d) ?? (_scopeChanged && !_scope.isValid ? xw('xw_set_scope_pick') : null);
    if (problem != null) return setState(() => _error = problem);
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await _send();
    if (!mounted) return;
    if (err != null) {
      return setState(() {
        _busy = false;
        _error = err;
      });
    }
    await _load();
    if (!mounted) return;
    setState(() => _busy = false);
    showAppNotice(xw('xw_set_saved'));
  }

  Future<String?> _send() async {
    final body = _body;
    if (_scopeChanged) {
      final now = await _authoring.exam(_f.id);
      if (!now.ok) return authoringError(now);
      final fresh = ExamDraft.fromJson(now.map);
      final r = await _authoring.updateExam(_f.id, {
        'settings': wsScopeSettings(now: fresh, loaded: _exam!, scope: _scope, role: _role, cert: _cert),
        'expected_version': fresh.version,
      });
      if (!r.ok) return Guard.fromCode(r.code)?.reason ?? authoringError(r);
      _exam = ExamDraft.fromJson(r.map);
      _version = _exam!.version;
    }
    if (body.isNotEmpty) {
      final r = await _api.save(_f.id, {...body, 'expected_version': _version});
      if (!r.ok) return Guard.fromCode(r.code)?.reason ?? liveSettingsError(r);
      _takeLive(r.map);     // if the next step fails, only that step is sent again
    }
    if (_proctorChanged) {
      final r = await _authoring.setProctoring(_f.id, _proctor!.toBody());
      if (!r.ok) return Guard.fromCode(r.code)?.reason ?? authoringError(r);
      _proctorBase = jsonEncode(_proctor!.toBody());
    }
    return null;
  }

  Future<void> _refreshExam() async {
    final r = await _authoring.exam(_f.id);
    if (!mounted || !r.ok) return;
    final raw = {..._f.exam.raw, ...r.map};
    _version = asInt(r.map['version'], _version);     // the courses, the students and the withdrawal moved it
    setState(() => _f = ExamWsFacts.fromJson(raw, printed: _f.printed, missingAnswers: _f.missingAnswers));
  }

  // ── the editors ──

  Future<void> _pickTime({required bool start}) async {
    final v = await pickEngineDateTime(context, start ? _d.startsAt : _d.endsAt ?? _d.startsAt);
    if (v != null && mounted) _set(() => start ? _d.startsAt = v : _d.endsAt = v);
  }

  Future<void> _pickDuration() async {
    final free = _s!.draft || _d.endsAt != null;
    final v = await askWsNumber(context,
        title: xw('xw_s_duration'),
        value: _d.durationMinutes,
        words: (n) => xwCount(n, 'xw_n_minutes_plain'),
        none: free ? xw('xw_p_no_duration') : null,
        step: 5,
        min: 5,
        max: _policy.maxDurationMinutes > 0 ? _policy.maxDurationMinutes : 1440,
        quick: _durations);
    if (v != null && mounted) _set(() => _d.durationMinutes = v.value);
  }

  Future<void> _pickExtra() async {
    final v = await askWsNumber(context,
        title: xw('xw_set_extra'), line: xw('xw_set_extra_line'), value: _d.extraMinutes, words: _extraWords, step: 5, min: 0, max: 600, quick: _extras);
    if (v != null && mounted) _set(() => _d.extraMinutes = v.value ?? 0);
  }

  static String _extraWords(int n) => n == 0 ? xw('xw_set_none') : '+${xwCount(n, 'xw_n_minutes_plain')}';

  Future<void> _pickAttempts() async {
    final v = await askWsNumber(context,
        title: xw('xw_set_attempts'),
        value: _d.maxAttempts == 0 ? null : _d.maxAttempts,
        words: (n) => xwCount(n, 'xw_n_attempts'),
        none: _policy.allowUnlimitedAttempts ? xw('xw_set_no_limit') : null,
        max: _policy.attemptsCap,
        quick: const [1, 2, 3]);
    if (v != null && mounted) _set(() => _d.maxAttempts = v.value ?? 0);
  }

  Future<void> _code() async {
    if (_s!.hasPasscode || _d.code != CodeChange.keep) {
      final pick = await askWsChoice(context, title: xw('xw_set_code'), value: _d.code == CodeChange.remove ? 'remove' : 'keep', options: [
        (id: 'keep', label: xw(_s!.hasPasscode ? 'xw_set_code_keep' : 'xw_set_code_none'), line: null),
        (id: 'set', label: xw('xw_set_code_new'), line: null),
        if (_s!.hasPasscode) (id: 'remove', label: xw('xw_set_code_remove'), line: xw('xw_set_code_remove_line')),
      ]);
      if (pick == null || !mounted) return;
      if (pick != 'set') {
        return _set(() {
          _d.code = pick == 'remove' ? CodeChange.remove : CodeChange.keep;
          _d.newCode = '';
        });
      }
    }
    final v = await teaPrompt(context,
        title: xw('xw_set_code'), label: xw('xw_set_code_hint'), message: xw('xw_set_code_line'), initial: _d.newCode, confirmLabel: xw('xw_done'), cancelLabel: xw('xw_cancel'));
    if (v == null || !mounted) return;
    _set(() {
      _d.code = v.trim().isEmpty ? CodeChange.keep : CodeChange.set;
      _d.newCode = v.trim();
    });
  }

  String get _codeValue => switch (_d.code) {
        CodeChange.set => _d.newCode,
        CodeChange.remove => xw('xw_set_code_removed'),
        CodeChange.keep => xw(_s!.hasPasscode ? 'xw_set_code_on' : 'xw_set_code_off'),
      };

  Future<void> _pickResults() async {
    final v = await askWsChoice(context,
        title: xw('xw_set_results_when'),
        value: _d.resultsPolicy,
        options: [for (final p in const ['when_published', 'after_submit', 'hidden']) (id: p, label: wsResultsWhen(p), line: null)]);
    if (v != null && mounted) _set(() => _d.resultsPolicy = v);
  }

  Future<void> _pickView() async {
    final v = await askWsChoice(context, title: xw('xw_set_results_view'), value: _d.resultsView, options: [
      for (final p in resultsViews)
        if (p != 'answers_key' || _policy.allowAnswerKey || _d.resultsView == p) (id: p, label: resultsViewLabel(p), line: null),
    ]);
    if (v != null && mounted) _set(() => _d.resultsView = v);
  }

  Future<void> _withdrawResults() async {
    final ok = await appConfirm(context, message: xw('xw_set_withdraw_ask'), confirmLabel: xw('xw_set_withdraw'), danger: true);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final r = await ExamGradingApi().unpublishResults(_f.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      showAppNotice(Guard.fromCode(r.code)?.reason ?? liveSettingsError(r), error: true);
      return;
    }
    showAppNotice(xw('xw_set_withdrawn'));
    await Future.wait([_load(), _refreshExam()]);
  }

  List<SharedCourse> get _courses => [
        for (final id in {?_f.exam.courseId, ..._f.exam.courseIds})
          SharedCourse(
              id: id, title: id == _f.exam.courseId && (widget.ws.course ?? '').isNotEmpty ? widget.ws.course! : examCourseNames[id] ?? xwFill('xw_course_n', {'n': '$id'}), home: id == _f.exam.courseId),
      ];

  Future<void> _more() async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => ExamEditorScreen(examId: _f.id, courseId: _f.exam.courseId, orgId: _f.exam.orgId)));
    if (!mounted) return;
    await Future.wait([_load(), _refreshExam()]);
    if (mounted) setState(() => _resetScope(wsExamView(_f.exam.raw)?.exam));
  }

  // ── the sections ──

  WsSettingsCard _card(WsSettingsSection s) {
    final l = _s!, g = ExamWsGuards(_f, now: widget.ws.now);
    String? lock(String f) => wsFieldLock(l, g, f);
    String when(DateTime? d, String none) => d == null ? xw(none) : AppTime.dateTime(d);
    final rows = switch (s) {
      WsSettingsSection.time => [
          WsFact(
              key: const ValueKey('xw.set.start'),
              label: xw('xw_w_start'),
              value: when(_d.startsAt, _f.draft ? 'xw_time_on_send' : 'xw_time_sent'),
              lockReason: lock('starts_at'),
              onEdit: () => _pickTime(start: true)),
          WsFact(
              key: const ValueKey('xw.set.end'),
              label: xw('xw_w_end'),
              value: when(_d.endsAt, 'xw_w_no_end'),
              lockReason: lock('ends_at'),
              onEdit: () => _pickTime(start: false)),
          WsFact(
              key: const ValueKey('xw.set.duration'),
              label: xw('xw_s_duration'),
              value: _d.durationMinutes == null ? xw('xw_p_no_duration') : xwCount(_d.durationMinutes!, 'xw_n_minutes_plain'),
              lockReason: lock('duration_minutes'),
              onEdit: _pickDuration),
          if (!l.draft && !l.closed && !_f.paper)
            WsFact(key: const ValueKey('xw.set.extra'), label: xw('xw_set_extra'), value: _extraWords(_d.extraMinutes), lockReason: lock('extra_minutes'), onEdit: _pickExtra),
        ],
      WsSettingsSection.entry => [
          WsFact(key: const ValueKey('xw.set.code'), label: xw('xw_set_code'), value: _codeValue, lockReason: lock('passcode'), onEdit: _code),
          WsFact(
              key: const ValueKey('xw.set.attempts'),
              label: xw('xw_set_attempts'),
              value: _d.maxAttempts == 0 ? xw('xw_set_no_limit') : xwCount(_d.maxAttempts, 'xw_n_attempts'),
              lockReason: lock('max_attempts'),
              onEdit: _pickAttempts),
          if (l.hasOnlineSections) ...[
            WsSwitchFact(
                key: const ValueKey('xw.set.shuffle'),
                label: xw('xw_set_shuffle_questions'),
                value: _d.shuffleQuestions,
                lockReason: lock('shuffle_questions'),
                onChanged: (v) => _set(() => _d.shuffleQuestions = v)),
            WsSwitchFact(
                key: const ValueKey('xw.set.shuffle_options'),
                label: xw('xw_set_shuffle_options'),
                value: _d.shuffleOptions,
                lockReason: lock('shuffle_options'),
                onChanged: (v) => _set(() => _d.shuffleOptions = v)),
          ],
        ],
      WsSettingsSection.students => _studentRows(),
      WsSettingsSection.results => [
          WsFact(
              key: const ValueKey('xw.set.results'),
              label: xw('xw_set_results_when'),
              value: wsResultsWhen(_d.resultsPolicy),
              dropdown: true,
              lockReason: lock('results_policy'),
              onEdit: _pickResults),
          WsFact(
              key: const ValueKey('xw.set.view'),
              label: xw('xw_set_results_view'),
              value: resultsViewLabel(_d.resultsView),
              dropdown: true,
              lockReason: lock('results_view'),
              onEdit: _pickView),
          WsSwitchFact(
              key: const ValueKey('xw.set.explain'),
              label: xw('xw_set_explain'),
              value: _d.showExplanations,
              lockReason: lock('show_explanations'),
              onChanged: (v) => _set(() => _d.showExplanations = v)),
          if (l.resultsPublished) _withdrawRow(g.canUnpublish()),
        ],
      WsSettingsSection.proctoring => [
          if (_proctor == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: WsNote(
                  key: const ValueKey('xw.set.proctor.error'),
                  text: '${xw('xw_fix_proctor_error')} ${_proctorError ?? ''}'.trim(),
                  action: xw('xw_p2_retry'),
                  onAction: _loadProctor),
            )
          else ProctorSettingsForm(
              options: _proctor!.options!,
              limits: _proctor!.limits,
              onChanged: (o) => _set(() => _proctor!.options = o)),
        ],
      WsSettingsSection.fields => [
          ExamInfoFieldsEditor(
              key: ValueKey('xw.set.fields.${l.version}'),
              fields: _d.infoFields,
              showTitle: false,
              enabled: lock('info_fields') == null,
              onChanged: (v) => _set(() => _d.infoFields = v)),
        ],
      WsSettingsSection.scope => [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: AppSpace.sm, children: [
              if (_on(kExamScopeFeatureKey))
                AbsorbPointer(
                  absorbing: l.closed,
                  child: ExamScopePicker(
                      scope: _scope,
                      sessions: _sessions,
                      videos: _videos,
                      loadingVideos: _loadingVideos,
                      locked: l.closed || _role == ExamRole.entry,
                      onChanged: (v) {
                        _set(() => _scope = v);
                        unawaited(_loadVideos());
                      }),
                ),
              if (l.draft && _on(kCourseEntryExamFeatureKey))
                EntryExamSwitch(value: _role == ExamRole.entry, onChanged: (v) => _set(() {
                          _role = v ? ExamRole.entry : ExamRole.regular;
                          if (v) _scope = const ExamScopeRef.course();
                        })),
              if (_on(kExamCertificateLinkFeatureKey) && !l.closed)
                ExamCertificatePicker(certificates: _certs, selected: _cert, onChanged: (v) => _set(() => _cert = v)),
            ]),
          ),
        ],
      WsSettingsSection.paper => [
          _LinkRow(key: const ValueKey('xw.set.print'), icon: Icons.print_outlined, label: xw('xw_act_print_paper'), onTap: () => widget.ws.openSheet(WsSheet.print)),
          _LinkRow(icon: Icons.dashboard_customize_outlined, label: xw('xw_set_paper_design'), onTap: () => openExamPaper(context, examId: _f.id, course: widget.ws.course ?? '')),
        ],
    };
    return WsSettingsCard(
      key: _keys[s],
      section: s,
      limits: l.closed && s != WsSettingsSection.results ? const [] : wsLimitLines(s, _policy),
      note: switch (s) {
        WsSettingsSection.proctoring => _proctor == null ? null : xw('xw_set_proctoring_note'),
        WsSettingsSection.fields => lock('info_fields') ?? xw('xw_set_fields_note'),
        _ => null,
      },
      children: rows,
    );
  }

  List<Widget> _studentRows() {
    final e = _f.exam;
    final courses = _courses;
    final edit = !_s!.closed && !_f.archived && examSharedCoursesOn();
    final names = courses.length <= 2 ? courses.map((c) => c.title).join(xw('xw_comma')) : xwCount(courses.length, 'xw_n_courses');
    final n = widget.ws.board?.rows.length ?? e.grading?.expected ?? 0;
    return [
      WsFact(
          key: const ValueKey('xw.set.courses'),
          label: xw('xw_set_courses'),
          value: courses.isEmpty ? xw('xw_set_no_course') : names,
          onEdit: edit && examCoursesMenuOn(e, courses.length) ? () => openExamCoursesDrawer(context, exam: e, candidates: courses, onSaved: _refreshExam) : null),
      WsFact(
          key: const ValueKey('xw.set.students'),
          label: xw('xw_set_who'),
          value: [xw(e.studentsAudience ? 'xw_set_who_chosen' : 'xw_set_who_course'), if (n > 0) xwCount(n, 'xw_n_students')].join(' · '),
          onEdit: edit && e.studentsAudience ? () => openExamStudentsSheet(context, examId: e.id, courses: courses, onSaved: _refreshExam) : null),
    ];
  }

  Widget _withdrawRow(Guard guard) => WsFact(
      key: const ValueKey('xw.set.withdraw'),
      label: xw('xw_set_published'),
      value: xw('xw_set_withdraw'),
      lockReason: guard.allowed ? null : guard.reason,
      onEdit: _busy ? null : _withdrawResults);

  Widget? _banner(BuildContext context) {
    final sky = context.colors.kit.accent(AppAccent.sky);
    final s = _s!;
    if (s.closed || _f.archived) return WsNote(icon: Icons.lock_outline_rounded, tone: sky, text: Guard.fromCode('exam_closed')!.reason);
    if (_f.paused) return WsNote(icon: Icons.pause_circle_outline_rounded, tone: sky, text: xw('xw_set_paused_note'));
    if (_f.running(now: widget.ws.now) && !_f.paper) return WsNote(icon: Icons.info_outline_rounded, tone: sky, text: xw('xw_set_live_note'));
    return null;
  }

  @override
  Widget build(BuildContext context) => AppUnsavedGuard(
        dirty: _dirty && !_busy,
        child: BasePage(
          key: const ValueKey('exam.workspace.settings'),
          child: SafeArea(
            child: LayoutBuilder(builder: (context, box) {
              final wide = box.maxWidth >= kWsSideFrom;
              return Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: AppWidth.content.max),
                  child: Builder(builder: (context) {
                    // the list scrolls under its own gutters, so the cards' shadows are never cut at their sides
                    final gutter = EdgeInsets.symmetric(horizontal: AppSpace.gutter(box.maxWidth));
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      AppSpace.gapSm,
                      Padding(padding: gutter, child: _header(context, wide: wide)),
                      AppSpace.gapMd,
                      Expanded(child: _content(context, wide: wide, gutter: gutter)),
                      if (_s != null && _dirty) Padding(padding: gutter, child: _saveBar(context, wide: wide)),
                    ]);
                  }),
                ),
              );
            }),
          ),
        ),
      );

  Widget _header(BuildContext context, {required bool wide}) {
    void back() => Navigator.of(context).maybePop();
    final title = Text(xw('xw_set_title'), style: wide ? AppType.display(context) : AppType.section(context));
    final pill = ExamStatePill(stage: examStageOf(_f, now: widget.ws.now));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        AppBackButton(onPressed: back),
        AppSpace.gapSm,
        Expanded(child: wide ? Align(alignment: AlignmentDirectional.centerStart, child: AppBreadcrumb(parts: [xw('xw_crumb_exams'), _f.title, xw('xw_settings')])) : title),
        if (!wide) ...[AppSpace.gapXs, pill],
      ]),
      if (wide) ...[
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [title, pill]),
      ],
    ]);
  }

  Widget _content(BuildContext context, {required bool wide, required EdgeInsets gutter}) {
    if (_loadError != null) return Align(alignment: Alignment.topCenter, child: AppErrorState(message: _loadError, onRetry: () => _load(first: true)));
    if (_s == null) return Padding(padding: gutter, child: const AppListSkeleton(items: 5, withAvatar: false));
    final sections = _sections;
    final banner = _banner(context);
    final at = sections.contains(_at) ? _at : sections.first;
    final list = SingleChildScrollView(
      controller: _scroll,
      padding: gutter.copyWith(top: AppSpace.xxs, bottom: AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (banner != null) ...[banner, AppSpace.gapMd],
        for (final s in sections) ...[_card(s), AppSpace.gapMd],
        AppCard(child: _LinkRow(key: const ValueKey('xw.set.more'), icon: Icons.tune_rounded, label: xw('xw_set_more'), line: xw('xw_set_more_line'), onTap: _more)),
      ]),
    );
    if (wide) {
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            width: AppDashSize.avatar * 3.5 + gutter.horizontal,
            child: SingleChildScrollView(
                padding: gutter.copyWith(top: AppSpace.xxs, bottom: AppSpace.xl),
                child: WsSettingsNav(sections: sections, selected: at, onSelected: _goTo))),
        Expanded(child: list),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
          padding: gutter,
          child: AppTabs(items: [for (final s in sections) AppTabItem(wsSectionShort(s))], index: sections.indexOf(at), onChanged: (i) => _goTo(sections[i]))),
      AppSpace.gapSm,
      Expanded(child: list),
    ]);
  }

  Widget _saveBar(BuildContext context, {required bool wide}) {
    final lines = liveApplyLines(_s!, _d, _body);
    final undo = AppButton.secondary(key: const ValueKey('xw.set.undo'), label: xw('xw_set_undo'), onPressed: _busy ? null : _undo);
    final save = AppButton.primary(key: const ValueKey('xw.set.save'), label: xw('xw_set_save'), busy: _busy, expand: !wide, onPressed: _save);
    final words = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      for (final l in lines) Text(l, style: AppType.meta(context)),
      if (_error != null) WsFormError(_error!, key: const ValueKey('xw.set.error')),
    ]);
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: context.colors.divider, width: AppBorder.hairline))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: wide
            ? Row(children: [Expanded(child: words), AppSpace.gapMd, undo, AppSpace.gapXs, save])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                words,
                if (lines.isNotEmpty || _error != null) AppSpace.gapXs,
                Row(children: [undo, AppSpace.gapXs, Expanded(child: save)]),
              ]),
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({super.key, required this.icon, required this.label, this.line, required this.onTap});
  final IconData icon;
  final String label;
  final String? line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: AppRadius.chipAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Row(children: [
            Icon(icon, size: AppIconSize.md, color: context.colors.textMedium),
            AppSpace.gapSm,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(label, style: AppType.row(context)),
                if (line != null) Text(line!, style: AppType.meta(context)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: context.colors.textLight),
          ]),
        ),
      );
}

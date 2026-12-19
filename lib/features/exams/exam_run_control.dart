// Stop and open an exam (D-2800, D-2804 – D-2806; EXAMROUNDS_PLAN.md, F2): ONE control whose label follows the
// exam's state, so the teacher never chooses between look-alike buttons.
//
//   running (published, window open)  «إيقاف الاختبار»  → ExamStopSheet: «إيقاف مؤقت» (kill switch `exam.pause`) and
//                                                          «إنهاء الاختبار» (students still answering finish their time
//                                                          by default, or hand in now), none picked
//   paused (D-2801 – D-2803)           «استئناف الاختبار» → POST …/resume; PausedExamBanner says since when and who waits,
//                                                          with «إنهاء الاختبار» (the stop sheet, finish card only)
//   closed, or published + window over «فتح الاختبار»   → ExamReopenSheet: «هل تعزل الطلاب السابقين؟», two cards, none
//                                                          picked, the server's suggestion only as a «مقترح» badge
//   paper-only exams keep today's close / reopen (one confirm each, no pause): nobody sits them in the app.
//
// `ExamRunControlButton(exam:, onChanged:)` runs the whole flow by itself (the results header and the settings page
// mount it); the Exam Hub draws `ExamRunControlView` (plain values) and runs the same flows through its own actions.
// The sheets take plain values and a submit callback, so the layout harness and the widget tests pump them directly.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, t;
import 'package:flutter_education_app/features/exams/exam_all.dart' show AllExam, AllExamType;
import 'package:flutter_education_app/features/exams/exam_authoring.dart'
    show ExamAction, ExamAuthoringApi, examActionConfirmText, examActionLabel, parseEngineUtc;
import 'package:flutter_education_app/features/exams/exam_authoring_screen.dart' show pickEngineDateTime;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult, engineFailText;
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/hub/tea_sections.dart' show TeaBanner;

// ───────────────────────────── the state ─────────────────────────────

/// What the control needs to know about an exam: plain values, built from the hub's row, an engine exam dict, the
/// settings page or the editor.
class ExamRunInfo {
  const ExamRunInfo({
    required this.id,
    this.title = '',
    this.status = 'draft',
    this.endsAt,
    this.paperOnly = false,
    this.paused = false,
    this.pausedAt,
    this.pauseNote = '',
    this.waiting = 0,
    this.sitting,
    this.canManage = true,
  });

  /// An engine exam dict (`GET /exams/{id}`, the results page's exam call, the live-settings view).
  factory ExamRunInfo.fromJson(Map<String, dynamic> j) {
    final settings = asMap(j['settings']);
    final byState = asMap(asMap(j['attempts'])['by_state']);
    final pause = j['paused'];
    return ExamRunInfo(
      id: asInt(j['id'] ?? j['exam_id']),
      title: '${j['title'] ?? ''}'.trim(),
      status: '${j['status'] ?? 'draft'}',
      endsAt: parseEngineUtc(j['ends_at']),
      paperOnly: examPaperOnly(settings) || j['has_online_sections'] == false,
      paused: pause is Map,
      pausedAt: pause is Map ? parseEngineUtc(pause['at']) : null,
      pauseNote: pause is Map ? '${pause['note'] ?? ''}'.trim() : '',
      waiting: pause is Map ? asInt(pause['waiting']) : 0,
      sitting: byState.isEmpty ? (j['sitting'] == null ? null : asInt(j['sitting'])) : asInt(byState['in_progress']),
      canManage: j['can_manage'] != false,
    );
  }

  /// The Exam Hub's row.
  factory ExamRunInfo.fromAllExam(AllExam e) {
    final byState = asMap(asMap(e.raw['attempts'])['by_state']);
    final pause = asMap(e.raw['paused']);
    return ExamRunInfo(
      id: e.id,
      title: e.displayTitle,
      status: e.status,
      endsAt: e.endsAt,
      paperOnly: e.type != AllExamType.online,
      paused: e.paused != null,
      pausedAt: e.paused?.at,
      pauseNote: e.paused?.note ?? '',
      waiting: asInt(pause['waiting']),
      sitting: byState.isEmpty ? null : asInt(byState['in_progress']),
      canManage: e.canManage,
    );
  }

  final int id;
  final String title;
  final String status;
  final DateTime? endsAt;

  /// Paper or an attached exam file: nobody sits it in the app, so it keeps today's plain close / reopen, no pause.
  final bool paperOnly;

  /// Stopped for a while (`paused: {at, note, waiting}` on the exam dict).
  final bool paused;
  final DateTime? pausedAt;
  final String pauseNote;

  /// Students frozen by the pause.
  final int waiting;

  /// Students answering now (`attempts.by_state.in_progress` / the settings view's `sitting`); null when unknown.
  final int? sitting;
  final bool canManage;
}

/// The pause is offered: kill switch `exam.pause` on.
bool examPauseOn() => !AppConfig.disableList.contains(kExamPauseFeatureKey);

/// `settings.mode == offline` (paper) or an attached exam file.
bool examPaperOnly(Map<String, dynamic> settings) => settings['paper_file'] is Map || '${settings['mode'] ?? ''}' == 'offline';

/// Which face the one control shows.
enum ExamRunState { hidden, running, paused, stopped }

ExamRunState examRunState(ExamRunInfo e, {DateTime? now}) {
  if (!e.canManage) return ExamRunState.hidden;
  if (e.status == 'closed') return ExamRunState.stopped;
  if (e.status != 'published') return ExamRunState.hidden;
  if (e.paused) return ExamRunState.paused;
  // a paper exam is closed by hand whatever its window says (today's rule)
  if (e.paperOnly) return ExamRunState.running;
  final end = e.endsAt;
  if (end != null && !end.isAfter(now ?? DateTime.now().toUtc())) return ExamRunState.stopped;
  return ExamRunState.running;
}

/// The control's label: «إيقاف الاختبار» · «استئناف الاختبار» · «فتح الاختبار» (paper: the editor's words).
String examRunLabel(ExamRunState s, {bool paperOnly = false}) => switch (s) {
      ExamRunState.running => paperOnly ? examActionLabel(ExamAction.close) : t('إيقاف الاختبار', 'Stop the exam'),
      ExamRunState.paused => t('استئناف الاختبار', 'Resume the exam'),
      ExamRunState.stopped => paperOnly ? examActionLabel(ExamAction.reopen) : t('فتح الاختبار', 'Open the exam'),
      ExamRunState.hidden => '',
    };

IconData examRunIcon(ExamRunState s) => switch (s) {
      ExamRunState.running => Icons.stop_circle_outlined,
      ExamRunState.paused => Icons.play_arrow_rounded,
      ExamRunState.stopped => Icons.lock_open_rounded,
      ExamRunState.hidden => Icons.block,
    };

/// The text of a failed stop / open / undo: the rounds' own codes first, then the engine's words.
String examRunErrorText(EngineResult r) => roundCodeText(r.code) ?? engineFailText(r);

/// 409s that mean "the exam changed under you": the sheet closes and the caller reads the exam again.
bool examRunStale(EngineResult r) =>
    r.status == 409 && const {'round_conflict', 'exam_published', 'stale_version', 'version_conflict', 'exam_not_running', 'exam_closed'}.contains(r.code);

String _students(int n) => countText(n, ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students');

// ───────────────────────────── the button ─────────────────────────────

/// The control from plain values: [onPressed] runs whatever the state means.
class ExamRunControlView extends StatelessWidget {
  const ExamRunControlView({
    super.key,
    required this.state,
    required this.onPressed,
    this.paperOnly = false,
    this.busy = false,
    this.size = AppButtonSize.sm,
    this.expand = false,
  });

  final ExamRunState state;
  final bool paperOnly, busy, expand;
  final AppButtonSize size;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    if (state == ExamRunState.hidden) return const SizedBox.shrink();
    final key = ValueKey('exam.run.${state.name}');
    final label = examRunLabel(state, paperOnly: paperOnly);
    final icon = examRunIcon(state);
    final tap = busy ? null : onPressed;
    // stopping is the quiet outline; opening and resuming are the page's forward action
    return state == ExamRunState.running
        ? AppButton.secondary(key: key, label: label, icon: icon, size: size, busy: busy, expand: expand, onPressed: tap)
        : AppButton.primary(key: key, label: label, icon: icon, size: size, busy: busy, expand: expand, onPressed: tap);
  }
}

/// The control that runs its own flow (the results header, «إعدادات الاختبار»). [onChanged] runs after the exam
/// changed (stopped, paused, resumed, opened, a new round, an undo) and after a 409 that says it changed elsewhere.
/// [banner]: a paused exam shows PausedExamBanner (since when, who waits, resume, finish) instead of the lone button.
class ExamRunControlButton extends StatefulWidget {
  const ExamRunControlButton(
      {super.key, required this.exam, this.onChanged, this.api, this.now, this.size = AppButtonSize.sm, this.expand = false, this.banner = false});

  final ExamRunInfo exam;
  final VoidCallback? onChanged;

  /// Tests: a fake.
  final ExamRoundsApi? api;
  final DateTime? now;
  final AppButtonSize size;
  final bool expand, banner;

  @override
  State<ExamRunControlButton> createState() => _ExamRunControlButtonState();
}

/// The plan's name for the same control.
typedef ExamStopOpenButton = ExamRunControlButton;

class _ExamRunControlButtonState extends State<ExamRunControlButton> {
  bool _busy = false;

  void _setBusy(bool v) {
    if (mounted) setState(() => _busy = v);
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.exam;
    final state = examRunState(e, now: widget.now);
    if (widget.banner && state == ExamRunState.paused) {
      return PausedExamBanner(
        at: e.pausedAt,
        waiting: e.waiting,
        note: e.pauseNote,
        busy: _busy,
        now: widget.now,
        onResume: () => runExamResume(context, e, api: widget.api, onChanged: widget.onChanged, onBusy: _setBusy),
        onFinish: () => runExamStop(context, e, api: widget.api, onChanged: widget.onChanged, onBusy: _setBusy),
      );
    }
    return ExamRunControlView(
      state: state,
      paperOnly: e.paperOnly,
      busy: _busy,
      size: widget.size,
      expand: widget.expand,
      onPressed: () => runExamControl(context, e, api: widget.api, now: widget.now, onChanged: widget.onChanged, onBusy: _setBusy),
    );
  }
}

// ───────────────────────────── the flows ─────────────────────────────

/// Runs what the control means for [e] now; true when the exam changed.
Future<bool> runExamControl(BuildContext context, ExamRunInfo e,
    {ExamRoundsApi? api, DateTime? now, VoidCallback? onChanged, ValueChanged<bool>? onBusy}) {
  return switch (examRunState(e, now: now)) {
    ExamRunState.running => runExamStop(context, e, api: api, onChanged: onChanged, onBusy: onBusy),
    ExamRunState.stopped => runExamOpen(context, e, api: api, onChanged: onChanged, onBusy: onBusy),
    ExamRunState.paused => runExamResume(context, e, api: api, onChanged: onChanged, onBusy: onBusy),
    ExamRunState.hidden => Future.value(false),
  };
}

/// «إيقاف الاختبار»: the stop sheet (paper: today's confirm), then `POST …/pause {note?, extend_end}` or
/// `POST …/close {submit_open?}`. While paused only the finish card is offered (closing a paused exam is allowed).
/// [ask] replaces the sheet (the exam workspace asks for the pause and for the end in two sheets of its own).
Future<bool> runExamStop(BuildContext context, ExamRunInfo e,
    {ExamRoundsApi? api, VoidCallback? onChanged, ValueChanged<bool>? onBusy, Future<ExamStopChoice?> Function(BuildContext context)? ask}) async {
  final rounds = api ?? ExamRoundsApi();
  var choice = const ExamStopChoice();
  if (e.paperOnly) {
    final ok = await appConfirm(context, message: examActionConfirmText(ExamAction.close), confirmLabel: examActionLabel(ExamAction.close), danger: true);
    if (!ok) return false;
  } else {
    final picked = ask != null ? await ask(context) : await showAppSheet<ExamStopChoice>(
        context,
        (_) => ExamStopSheet(
              title: e.title,
              sitting: e.paused ? e.waiting : e.sitting,
              canPause: !e.paused && examPauseOn(),
              canExtend: e.endsAt != null && e.endsAt!.isAfter(DateTime.now().toUtc()),
            ));
    if (picked == null) return false;
    choice = picked;
  }
  onBusy?.call(true);
  final r = choice.pause
      ? await rounds.pause(e.id, note: choice.note, extendEnd: choice.extendEnd)
      : await rounds.close(e.id, submitOpen: choice.submitOpen);
  onBusy?.call(false);
  if (!r.ok) {
    showAppNotice(examRunErrorText(r), error: true);
    if (examRunStale(r) || r.code == 'exam_paused' || r.code == 'paper_exam') onChanged?.call();
    return false;
  }
  if (choice.pause) {
    final p = asMap(r.map['pause']);
    final n = asInt(p['paused']);
    final off = p['offline_out'];
    final offline = off == true || (off is num && off > 0);
    final head = n > 0
        ? t('أُوقف الاختبار مؤقتًا، وتوقف وقت ${_students(n)}', 'The exam is paused; the time of ${_students(n)} stands still')
        : t('أُوقف الاختبار مؤقتًا، فلا يبدأه أحد حتى تستأنفه', 'The exam is paused: nobody can start it until you resume');
    showAppNotice(offline
        ? '$head${t('. لا يصل الإيقاف إلى من يؤدّونه دون إنترنت', '. The pause does not reach those sitting it offline')}'
        : head);
  } else {
    final submitted = asInt(asMap(r.map['close'])['submitted']);
    showAppNotice(submitted > 0
        ? t('أُوقف الاختبار، وسُلِّمت إجابات ${_students(submitted)}', 'The exam is stopped; the answers of ${_students(submitted)} were handed in')
        : t('أُوقف الاختبار، فلا يبدأه أحد بعد الآن', 'The exam is stopped: nobody can start it now'));
  }
  onChanged?.call();
  return true;
}

/// «فتح الاختبار»: ONE `GET …/reopen-preview` fills the question «هل تعزل الطلاب السابقين؟», then `POST …/reopen`.
/// A new round's notice offers «تراجع عن العزل» while nobody has started it.
Future<bool> runExamOpen(BuildContext context, ExamRunInfo e,
    {ExamRoundsApi? api, VoidCallback? onChanged, ValueChanged<bool>? onBusy, Future<DateTime?> Function(BuildContext, DateTime?)? pickEnd}) async {
  final rounds = api ?? ExamRoundsApi();
  if (e.paperOnly) return _plainReopen(context, e, onChanged: onChanged, onBusy: onBusy);
  onBusy?.call(true);
  final p = await rounds.reopenPreview(e.id);
  onBusy?.call(false);
  if (!context.mounted) return false;
  if (!p.ok) {
    // an engine without rounds: today's question and reopen
    if (p.unavailable || p.status == 405) return _plainReopen(context, e, onChanged: onChanged, onBusy: onBusy);
    showAppNotice(examRunErrorText(p), error: true);
    if (examRunStale(p)) onChanged?.call();
    return false;
  }
  final preview = ReopenPreview.fromJson(p.map);
  final done = await showAppSheet<ReopenOutcome>(
      context, (_) => ExamReopenSheet(preview: preview, title: e.title, onSubmit: (c) => rounds.reopen(e.id, c), pickEnd: pickEnd));
  if (done == null) return false;
  final r = done.result;
  if (!r.ok) {
    // the sheet closes only on a "changed elsewhere" 409 (a double tap, another device)
    showAppNotice(examRunErrorText(r), error: true);
    onChanged?.call();
    return false;
  }
  final res = ReopenResult.fromJson(r.map);
  onChanged?.call();
  if (res.newRound) {
    final name = roundName(res.round, done.choice.label);
    showAppNotice(
      t('بدأت «$name»، وانتقلت نتائج من سبقهم إلى الأرشيف', '"$name" has started; the earlier results moved to the archive'),
      actionLabel: t('تراجع عن العزل', 'Undo'),
      onAction: () => _undoRound(rounds, e.id, onChanged),
    );
  } else {
    final back = res.resumed + res.reopened;
    showAppNotice(back > 0
        ? t('فُتح الاختبار من جديد، ويكمل ${_students(back)} من حيث توقفوا', 'The exam is open again; ${_students(back)} go on from where they stopped')
        : t('فُتح الاختبار من جديد', 'The exam is open again'));
  }
  return true;
}

Future<void> _undoRound(ExamRoundsApi api, int id, VoidCallback? onChanged) async {
  final r = await api.undoRound(id);
  if (!r.ok) {
    showAppNotice(examRunErrorText(r), error: true);
    return;
  }
  showAppNotice(t('تراجعت عن العزل: عادت النتائج كلها معًا', 'Undone: all the results are together again'));
  onChanged?.call();
}

/// Today's reopen (paper exams, an engine without rounds): one confirm and an empty body (= continue).
Future<bool> _plainReopen(BuildContext context, ExamRunInfo e, {VoidCallback? onChanged, ValueChanged<bool>? onBusy}) async {
  const a = ExamAction.reopen;
  final ok = await appConfirm(context, message: examActionConfirmText(a), confirmLabel: examActionLabel(a));
  if (!ok) return false;
  onBusy?.call(true);
  final r = await ExamAuthoringApi().lifecycle(e.id, a);
  onBusy?.call(false);
  if (!r.ok) {
    showAppNotice(examRunErrorText(r), error: true);
    return false;
  }
  showAppNotice(t('فُتح الاختبار من جديد', 'The exam is open again'));
  onChanged?.call();
  return true;
}

/// «استئناف الاختبار» (`POST …/resume`): everyone frozen goes on with the time they had left.
Future<bool> runExamResume(BuildContext context, ExamRunInfo e, {ExamRoundsApi? api, VoidCallback? onChanged, ValueChanged<bool>? onBusy}) async {
  onBusy?.call(true);
  final r = await (api ?? ExamRoundsApi()).resume(e.id);
  onBusy?.call(false);
  if (!r.ok) {
    showAppNotice(examRunErrorText(r), error: true);
    if (examRunStale(r) || r.code == 'exam_not_paused') onChanged?.call();
    return false;
  }
  final n = ResumeResult.fromJson(r.map).resumed;
  showAppNotice(n > 0
      ? t('استُؤنف الاختبار، ويكمل ${_students(n)} من حيث توقفوا', 'The exam is resumed; ${_students(n)} go on from where they stopped')
      : t('استُؤنف الاختبار', 'The exam is resumed'));
  onChanged?.call();
  return true;
}

// ───────────────────────────── the stop sheet ─────────────────────────────

/// The note of a pause: at most this many characters (the engine collapses spaces).
const kPauseNoteMax = 140;

/// What the stop sheet answers: a pause (with its note and the end's extension) or the finish.
class ExamStopChoice {
  const ExamStopChoice({this.submitOpen = false}) : pause = false, note = '', extendEnd = false;
  const ExamStopChoice.pause({this.note = '', this.extendEnd = true}) : pause = true, submitOpen = false;

  /// «إيقاف مؤقت».
  final bool pause;
  final String note;

  /// «مدّ موعد الانتهاء بمدة الإيقاف».
  final bool extendEnd;

  /// «تُسلَّم إجاباتهم الآن»; false = «يكمل من يؤدّونه الآن وقتهم» (today's close).
  final bool submitOpen;
}

enum _Stop { pause, finish }

/// «إيقاف الاختبار»: «إيقاف مؤقت» ([canPause]) and «إنهاء الاختبار», none picked; without the pause the finish card
/// stands alone and is the answer.
class ExamStopSheet extends StatefulWidget {
  const ExamStopSheet({super.key, this.title = '', this.sitting, this.canPause = false, this.canExtend = false});

  final String title;

  /// Students answering now (or frozen, on a paused exam); 0 hides the finish card's choice, null (unknown) shows it.
  final int? sitting;

  /// The pause card (kill switch `exam.pause` on, not already paused).
  final bool canPause;

  /// The exam has an end ahead: the «مدّ موعد الانتهاء» switch.
  final bool canExtend;

  @override
  State<ExamStopSheet> createState() => _ExamStopSheetState();
}

class _ExamStopSheetState extends State<ExamStopSheet> {
  late _Stop? _pick = widget.canPause ? null : _Stop.finish;
  bool _submit = false, _extend = true;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  ExamStopChoice _choice() => _pick == _Stop.pause
      ? ExamStopChoice.pause(note: _note.text.trim(), extendEnd: widget.canExtend && _extend)
      : ExamStopChoice(submitOpen: _ask && _submit);

  bool get _ask => widget.sitting == null || widget.sitting! > 0;

  Widget _finishOptions(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        ExamRadioLine(
          key: const ValueKey('stop.keep'),
          selected: !_submit,
          title: t('يكمل من يؤدّونه الآن وقتهم', 'Those answering now finish their time'),
          onTap: () => setState(() => _submit = false),
        ),
        ExamRadioLine(
          key: const ValueKey('stop.submit'),
          selected: _submit,
          title: t('تُسلَّم إجاباتهم الآن', 'Hand in their answers now'),
          onTap: () => setState(() => _submit = true),
        ),
      ]);

  Widget _pauseOptions(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppField(
          key: const ValueKey('stop.note'),
          controller: _note,
          label: t('رسالة للطلاب (اختيارية)', 'A note to students (optional)'),
          maxLength: kPauseNoteMax,
          onChanged: (_) => setState(() {}),
        ),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final (k, s) in [('tech', t('عطل فني', 'A technical fault')), ('break', t('استراحة قصيرة', 'A short break'))])
            AppChip(
              key: ValueKey('stop.note.$k'),
              label: s,
              selected: _note.text.trim() == s,
              onTap: () => setState(() => _note.text = s),
            ),
        ]),
        if (widget.canExtend)
          AppSwitchTile(
            key: const ValueKey('stop.extend'),
            title: t('مدّ موعد الانتهاء بمدة الإيقاف', 'Move the end time by the length of the pause'),
            value: _extend,
            onChanged: (v) => setState(() => _extend = v),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = widget.sitting;
    final label = _pick == _Stop.pause ? t('إيقاف مؤقت', 'Pause') : t('إنهاء الاختبار', 'End the exam');
    return AppSheetContent(
      icon: Icons.stop_circle_outlined,
      title: t('إيقاف الاختبار', 'Stop the exam'),
      subtitle: widget.title.isEmpty ? null : widget.title,
      footer: AppButton.primary(
        key: const ValueKey('stop.confirm'),
        label: label,
        icon: _pick == _Stop.pause ? Icons.pause_circle_outline_rounded : Icons.stop_circle_outlined,
        expand: true,
        onPressed: _pick == null ? null : () => Navigator.of(context).pop(_choice()),
      ),
      children: [
        if (n != null && n > 0 && widget.canPause) ...[
          Text(
              countText(n,
                  ar1: 'يؤدّيه الآن طالب واحد',
                  ar2: 'يؤدّيه الآن طالبان',
                  arFew: 'يؤدّيه الآن {n} طلاب',
                  arMany: 'يؤدّيه الآن {n} طالبًا',
                  en1: '1 student is answering now',
                  en: '{n} students are answering now'),
              style: AppType.meta(context).copyWith(color: c.kit.warn.ink)),
          AppSpace.gapSm,
        ],
        if (widget.canPause) ...[
          ExamChoiceCard(
            key: const ValueKey('stop.pause'),
            icon: Icons.pause_circle_outline_rounded,
            title: t('إيقاف مؤقت', 'Pause'),
            body: t('يتوقف وقت من يؤدّونه الآن وتُحفظ إجاباتهم، ولا يبدأه أحد جديد. تستأنفه متى شئت فيكمل كلٌّ من حيث توقف.',
                'The time of those answering now stops and their answers are kept; nobody new can start. Resume it whenever you like and everyone goes on from where they stopped.'),
            selected: _pick == _Stop.pause,
            onTap: () => setState(() => _pick = _Stop.pause),
          ),
          if (_pick == _Stop.pause) ...[AppSpace.gapSm, _pauseOptions(context)],
          AppSpace.gapSm,
          ExamChoiceCard(
            key: const ValueKey('stop.finish'),
            icon: Icons.stop_circle_outlined,
            title: t('إنهاء الاختبار', 'End the exam'),
            body: t('لا يبدأه أحد بعد الآن.', 'Nobody can start it after this.'),
            selected: _pick == _Stop.finish,
            onTap: () => setState(() => _pick = _Stop.finish),
          ),
          if (_pick == _Stop.finish && _ask) ...[AppSpace.gapXs, _finishOptions(context)],
        ] else
          AppCard(
            key: const ValueKey('stop.finish'),
            variant: AppCardVariant.tint,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text(t('إنهاء الاختبار', 'End the exam'), style: AppType.section(context)),
              const SizedBox(height: AppSpace.xxs),
              Text(t('لا يبدأه أحد بعد الآن.', 'Nobody can start it after this.'), style: AppType.body(context)),
              if (n != null && n > 0) ...[
                AppSpace.gapSm,
                Text(
                    countText(n,
                        ar1: 'يؤدّيه الآن طالب واحد',
                        ar2: 'يؤدّيه الآن طالبان',
                        arFew: 'يؤدّيه الآن {n} طلاب',
                        arMany: 'يؤدّيه الآن {n} طالبًا',
                        en1: '1 student is answering now',
                        en: '{n} students are answering now'),
                    style: AppType.meta(context).copyWith(color: c.kit.warn.ink)),
              ],
              if (_ask) ...[AppSpace.gapSm, _finishOptions(context)],
            ]),
          ),
      ],
    );
  }
}

// ───────────────────────────── the paused banner ─────────────────────────────

/// «منذ ١٢ دقيقة» / «منذ ساعتين» / «منذ لحظات».
String pausedSinceText(DateTime? at, {DateTime? now}) {
  if (at == null) return '';
  final d = (now ?? DateTime.now().toUtc()).difference(at);
  if (d.inMinutes < 1) return t('منذ لحظات', 'just now');
  if (d.inMinutes < 60) {
    return countText(d.inMinutes,
        ar1: 'منذ دقيقة', ar2: 'منذ دقيقتين', arFew: 'منذ {n} دقائق', arMany: 'منذ {n} دقيقة', en1: '1 minute ago', en: '{n} minutes ago');
  }
  if (d.inHours < 24) {
    return countText(d.inHours, ar1: 'منذ ساعة', ar2: 'منذ ساعتين', arFew: 'منذ {n} ساعات', arMany: 'منذ {n} ساعة', en1: '1 hour ago', en: '{n} hours ago');
  }
  return t('منذ ${AppTime.dateTime(at)}', 'since ${AppTime.dateTime(at)}');
}

/// «الاختبار متوقف مؤقتًا منذ ١٢ دقيقة · ١٨ طالبًا ينتظرون» + «استئناف الاختبار» + «إنهاء الاختبار».
class PausedExamBanner extends StatelessWidget {
  const PausedExamBanner({super.key, this.at, this.waiting = 0, this.note = '', this.busy = false, this.onResume, this.onFinish, this.now});

  final DateTime? at;
  final int waiting;
  final String note;
  final bool busy;
  final VoidCallback? onResume, onFinish;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final since = pausedSinceText(at, now: now);
    final head = since.isEmpty ? t('الاختبار متوقف مؤقتًا', 'The exam is paused') : t('الاختبار متوقف مؤقتًا $since', 'The exam was paused $since');
    final wait = waiting > 0
        ? countText(waiting,
            ar1: 'طالب واحد ينتظر', ar2: 'طالبان ينتظران', arFew: '{n} طلاب ينتظرون', arMany: '{n} طالبًا ينتظرون', en1: '1 student is waiting', en: '{n} students are waiting')
        : '';
    return AppCard(
      key: const ValueKey('exam.run.banner'),
      variant: AppCardVariant.tint,
      tone: c.kit.warn,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.pause_circle_outline_rounded, color: c.kit.warn.ink, size: AppIconSize.lg),
          AppSpace.gapXs,
          Expanded(
            child: Text(wait.isEmpty ? head : '$head · $wait', style: AppType.body(context).copyWith(color: c.kit.warn.ink, fontWeight: FontWeight.w600)),
          ),
        ]),
        if (note.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text('«$note»', style: AppType.meta(context)),
        ],
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          AppButton.primary(
              key: const ValueKey('exam.run.resume'),
              label: examRunLabel(ExamRunState.paused),
              icon: examRunIcon(ExamRunState.paused),
              size: AppButtonSize.sm,
              busy: busy,
              onPressed: busy ? null : onResume),
          if (onFinish != null)
            AppButton.link(key: const ValueKey('exam.run.finish'), label: t('إنهاء الاختبار', 'End the exam'), onPressed: busy ? null : onFinish),
        ]),
      ]),
    );
  }
}

// ───────────────────────────── the reopen sheet ─────────────────────────────

/// What the reopen sheet closes with: the choice sent and the server's answer (ok, or a "changed elsewhere" 409).
class ReopenOutcome {
  const ReopenOutcome(this.choice, this.result);
  final ReopenChoice choice;
  final EngineResult result;
}

/// «فتح الاختبار مرة أخرى»: the owner's question «هل تعزل الطلاب السابقين؟», two cards and NONE picked; «فتح الاختبار»
/// stays off until one is. [onSubmit] posts the choice; the sheet keeps itself open on an error it can explain and
/// closes on success or a 409 that means the exam changed elsewhere (a double tap included).
class ExamReopenSheet extends StatefulWidget {
  const ExamReopenSheet({super.key, required this.preview, required this.onSubmit, this.title = '', this.pickEnd, this.now});

  final ReopenPreview preview;
  final Future<EngineResult> Function(ReopenChoice choice) onSubmit;
  final String title;

  /// The new end's picker (tests: a fake); default the editor's date + time picker in the platform zone.
  final Future<DateTime?> Function(BuildContext context, DateTime? current)? pickEnd;
  final DateTime? now;

  @override
  State<ExamReopenSheet> createState() => _ExamReopenSheetState();
}

enum _Mode { continued, newRound }

class _ExamReopenSheetState extends State<ExamReopenSheet> {
  late _Mode? _mode = widget.preview.roundsOn ? null : _Mode.continued;
  final _label = TextEditingController();
  bool _retake = false, _submitUnfinished = false, _shuffle = true, _options = false, _busy = false;
  DateTime? _end;
  String? _error;

  ReopenPreview get p => widget.preview;
  DateTime get _now => widget.now ?? DateTime.now().toUtc();

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  bool get _endOk => !p.needsEnd || (_end != null && _end!.isAfter(_now));

  bool get _ready => !_busy && _mode != null && _endOk && (_mode != _Mode.continued || p.canContinue);

  ReopenChoice _choice() => _mode == _Mode.newRound
      ? ReopenChoice.newRound(
          label: _label.text,
          retake: _retake,
          submitUnfinished: p.unfinished > 0 && _submitUnfinished,
          endsAt: p.needsEnd ? _end : null,
          shuffle: p.leakRisk && _shuffle,
        )
      : ReopenChoice.continued(endsAt: p.needsEnd ? _end : null);

  Future<void> _submit() async {
    if (!_ready) return;
    final choice = _choice();
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.onSubmit(choice);
    if (!mounted) return;
    if (r.ok || examRunStale(r)) {
      Navigator.of(context).pop(ReopenOutcome(choice, r));
      return;
    }
    setState(() {
      _busy = false;
      _error = examRunErrorText(r);
    });
  }

  Future<void> _pickEnd() async {
    final v = await (widget.pickEnd ?? pickEngineDateTime)(context, _end);
    if (v != null && mounted) setState(() => _end = v);
  }

  Widget _suggested(BuildContext context) {
    final why = p.suggestReasonText;
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      AppStatusBadge(key: const ValueKey('reopen.suggest'), label: t('مقترح', 'Suggested'), tone: AppTone.brand, icon: Icons.auto_awesome_rounded, dense: true),
      if (why.isNotEmpty) Text(why, style: AppType.meta(context)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final nextName = roundName(p.currentRound + 1);
    final continueReason = p.canContinue ? null : (roundCodeText(p.continueBlock) ?? roundCodeText('key_released'));
    return AppSheetContent(
      icon: Icons.lock_open_rounded,
      title: t('فتح الاختبار مرة أخرى', 'Open the exam again'),
      subtitle: widget.title.isEmpty ? null : widget.title,
      footer: AppButton.primary(
        key: const ValueKey('reopen.submit'),
        label: t('فتح الاختبار', 'Open the exam'),
        icon: Icons.lock_open_rounded,
        expand: true,
        busy: _busy,
        onPressed: _ready ? _submit : null,
      ),
      children: [
        if (p.roundsOn) ...[
          Text(t('هل تعزل الطلاب السابقين؟', 'Set the earlier students apart?'), style: AppType.section(context)),
          const SizedBox(height: AppSpace.xxs),
          Text(p.studentsLine, style: AppType.meta(context)),
          AppSpace.gapMd,
        ],
        ExamChoiceCard(
          key: const ValueKey('reopen.continue'),
          icon: Icons.play_circle_outline_rounded,
          title: p.roundsOn ? t('لا، أكمِل معهم', 'No, carry on with them') : t('إعادة فتح الاختبار', 'Reopen the exam'),
          body: t('يكمل من لم ينهِ من حيث توقف، وتبقى النتائج كلها معًا.', 'Whoever had not finished goes on from where they stopped, and all the results stay together.'),
          selected: _mode == _Mode.continued,
          disabledReason: continueReason,
          badge: p.roundsOn && p.suggest == 'continue' ? _suggested(context) : null,
          onTap: () => setState(() => _mode = _Mode.continued),
        ),
        if (p.roundsOn) ...[
          AppSpace.gapSm,
          ExamChoiceCard(
            key: const ValueKey('reopen.new'),
            icon: Icons.group_add_outlined,
            title: t('نعم، اعزلهم وابدأ دفعة جديدة', 'Yes, set them apart and start a new round'),
            body: t('تبدأ النتائج من جديد، وتنتقل نتائج ${_students(p.students)} إلى الأرشيف. تجدها في «الأرشيف» متى شئت.',
                'The results start afresh and the results of ${_students(p.students)} move to the archive. Find them under "Archive" at any time.'),
            selected: _mode == _Mode.newRound,
            badge: p.suggest == 'new_round' ? _suggested(context) : null,
            onTap: () => setState(() => _mode = _Mode.newRound),
          ),
        ],
        if (_mode == _Mode.newRound) ..._newRoundOptions(context, nextName),
        if (p.needsEnd) ...[
          AppSpace.gapMd,
          Text(t('انتهى موعد الاختبار، فحدّد موعد انتهاء جديد', 'The exam window is over: set a new end time'), style: AppType.label(context)),
          const SizedBox(height: AppSpace.xxs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.secondary(
              key: const ValueKey('reopen.end'),
              label: _end == null ? t('اختر وقت الانتهاء', 'Pick the end time') : AppTime.dateTime(_end!),
              icon: Icons.event_rounded,
              size: AppButtonSize.sm,
              onPressed: _busy ? null : _pickEnd,
            ),
          ),
          if (_end != null && !_endOk) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(roundCodeText('bad_ends_at')!, style: AppType.meta(context).copyWith(color: c.kit.error.ink)),
          ],
        ],
        if (_error != null) ...[
          AppSpace.gapSm,
          TeaBanner(key: const ValueKey('reopen.error'), icon: Icons.error_outline_rounded, text: _error!, color: c.danger),
        ],
      ],
    );
  }

  List<Widget> _newRoundOptions(BuildContext context, String nextName) {
    final c = context.colors;
    final extra = p.unfinished > 0 || p.leakRisk || (p.unpublishedGraded > 0 && !p.published);
    return [
      AppSpace.gapMd,
      AppField(
        key: const ValueKey('reopen.label'),
        controller: _label,
        label: t('اسم الدفعة', 'Round name'),
        hint: nextName,
        maxLength: 80,
        enabled: !_busy,
      ),
      AppSpace.gapSm,
      Text(t('من أدّى الاختبار في دفعة سابقة', 'Students who sat it in an earlier round'), style: AppType.label(context)),
      ExamRadioLine(
        key: const ValueKey('reopen.retake.no'),
        selected: !_retake,
        title: t('لا يعيده', 'Cannot sit it again'),
        onTap: () => setState(() => _retake = false),
      ),
      ExamRadioLine(
        key: const ValueKey('reopen.retake.yes'),
        selected: _retake,
        title: t('يُسمح له بإعادته في هذه الدفعة', 'May sit it again in this round'),
        note: t('لا يشمل الضيوف المدعوّين', 'Not for invited guests'),
        onTap: () => setState(() => _retake = true),
      ),
      if (extra) ...[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.link(
            key: const ValueKey('reopen.options'),
            label: t('خيارات', 'Options'),
            icon: _options ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            onPressed: () => setState(() => _options = !_options),
          ),
        ),
        if (_options) ...[
          if (p.unfinished > 0) ...[
            AppSpace.gapXs,
            Text(
                countText(p.unfinished,
                    ar1: 'لم ينهِ طالب واحد من الدفعة الحالية',
                    ar2: 'لم ينهِ طالبان من الدفعة الحالية',
                    arFew: 'لم ينهِ {n} طلاب من الدفعة الحالية',
                    arMany: 'لم ينهِ {n} طالبًا من الدفعة الحالية',
                    en1: '1 student of this round has not finished',
                    en: '{n} students of this round have not finished'),
                style: AppType.label(context)),
            ExamRadioLine(
              key: const ValueKey('reopen.unfinished.keep'),
              selected: !_submitUnfinished,
              title: t('يكملون وقتهم ضمن دفعتهم', 'They finish their time within their own round'),
              onTap: () => setState(() => _submitUnfinished = false),
            ),
            ExamRadioLine(
              key: const ValueKey('reopen.unfinished.submit'),
              selected: _submitUnfinished,
              title: t('تُسلَّم إجاباتهم الآن', 'Hand in their answers now'),
              onTap: () => setState(() => _submitUnfinished = true),
            ),
          ],
          if (p.leakRisk) ...[
            AppSpace.gapSm,
            AppCard(
              key: const ValueKey('reopen.safety'),
              variant: AppCardVariant.tint,
              tone: c.kit.warn,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Text(t('قد تكون الإجابات وصلت إلى طلاب الدفعة الجديدة', 'The answers may have reached the new round\'s students'),
                    style: AppType.body(context).copyWith(color: c.kit.warn.ink)),
                AppSwitchTile(
                  key: const ValueKey('reopen.shuffle'),
                  title: t('خلط ترتيب الأسئلة والخيارات', 'Shuffle the questions and choices'),
                  value: _shuffle,
                  onChanged: (v) => setState(() => _shuffle = v),
                ),
              ]),
            ),
          ],
          if (p.unpublishedGraded > 0 && !p.published) ...[
            AppSpace.gapSm,
            TeaBanner(
              icon: Icons.info_outline_rounded,
              text: t('نتائج ${roundName(p.currentRound, p.roundLabel)} غير منشورة، ويمكنك نشرها لاحقًا من الأرشيف.',
                  'The results of ${roundName(p.currentRound, p.roundLabel)} are not published; you can publish them later from the archive.'),
            ),
          ],
        ],
      ],
    ];
  }
}

// ───────────────────────────── small parts ─────────────────────────────

/// One big answer to the sheet's question: icon, title, one sentence, the tick; an optional badge line («مقترح»), or
/// the reason it cannot be picked.
class ExamChoiceCard extends StatelessWidget {
  const ExamChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.selected,
    required this.onTap,
    this.badge,
    this.disabledReason,
  });

  final IconData icon;
  final String title, body;
  final bool selected;
  final VoidCallback onTap;
  final Widget? badge;

  /// Not null: greyed, not tappable, the reason under the sentence.
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = AppAreaScope.of(context).tone;
    final off = disabledReason != null;
    final on = selected && !off;
    final radius = BorderRadius.circular(AppRadius.card);
    return Semantics(
      selected: on,
      enabled: !off,
      button: true,
      inMutuallyExclusiveGroup: true,
      child: Opacity(
        opacity: off ? .6 : 1,
        child: Material(
          color: on ? tone.tint : c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: on ? tone.color : c.kit.line, width: on ? AppBorder.focus : AppBorder.strong),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: off ? null : onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.md),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icon, color: on ? tone.ink : c.textLight, size: AppIconSize.lg),
                  AppSpace.gapSm,
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(title, style: AppType.section(context)),
                      const SizedBox(height: AppSpace.xxs),
                      Text(body, style: AppType.meta(context)),
                      if (off) ...[
                        const SizedBox(height: AppSpace.xxs),
                        Text(disabledReason!, style: AppType.meta(context).copyWith(color: c.kit.warn.ink)),
                      ] else if (badge != null) ...[
                        AppSpace.gapXs,
                        badge!,
                      ],
                    ]),
                  ),
                  AppSpace.gapXs,
                  Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                      color: on ? tone.color : c.textLight, size: AppIconSize.lg),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A radio line: one of two answers to a small question inside a card.
class ExamRadioLine extends StatelessWidget {
  const ExamRadioLine({super.key, required this.selected, required this.title, required this.onTap, this.note});

  final bool selected;
  final String title;
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = AppAreaScope.of(context).tone;
    return Semantics(
      selected: selected,
      button: true,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
            child: Row(children: [
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                  color: selected ? tone.color : c.textLight, size: AppIconSize.md),
              AppSpace.gapXs,
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: AppType.body(context)),
                  if (note != null) Text(note!, style: AppType.meta(context)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

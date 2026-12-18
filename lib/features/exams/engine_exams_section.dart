// Exam Engine exams of a course, as the student sees them under the legacy course exams (Phase 5, D-018).
//
// Loads `GET /api/v1/exam/student/exams?course_id=` once; shows nothing when the engine is not deployed yet
// (`EngineResult.unavailable`) or when the course has no engine exams, so the legacy flow is untouched.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';

import 'package:flutter_education_app/design/app_notice.dart' show showAppNotice;

import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMapList, t;
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectKeyOf;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/legacy/student/sc_exam_widgets.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show loadDeferredShown;
import 'package:flutter_education_app/features/exams/exam_result_screen.dart' deferred as exam_result;
import 'package:flutter_education_app/features/exams/exam_pause_parts.dart' show examListPause, examPausedLine;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show examCodeText, examOpensAt, examOpensText, examStartBlockText;
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart' deferred as exam_taking;
import 'package:flutter_education_app/features/exams/offline/offline_exam_screen.dart';
import 'package:flutter_education_app/features/exams/offline/offline_exam_service.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show examSharedCoursesOn, parseSharedInfo;
import 'package:flutter_education_app/features/exams/shared/exam_shared_parts.dart' show SharedExamChip, showSharedCoursesSheet;

/// Plain-values card for one engine exam (under the layout harness).
class EngineExamCard extends StatelessWidget {
  const EngineExamCard({super.key, required this.exam, required this.onOpen, this.offlineSaved = false, this.now});
  final Map<String, dynamic> exam;
  final VoidCallback? onOpen;
  final bool offlineSaved;                 // the encrypted copy for a sitting without internet is on this phone
  final DateTime? now;                     // the clock an older server's `starts_at` is judged by (tests)

  @override
  Widget build(BuildContext context) {
    // sat in class on paper (every section is a paper one): never started here — the server refuses with `paper_exam`
    final paper = exam['paper_only'] == true;
    final open = exam['open_attempt_id'] != null && !paper;
    // not open yet: "Opens Thu 5 Nov, 11:00 AM" instead of a Start the server would refuse (409 exam_not_started)
    final opensAt = paper || open ? null : examOpensAt(exam, now: now);
    final canStart = engineExamStartable(exam, now: now);
    final block = exam['start_block'] is Map ? '${(exam['start_block'] as Map)['code'] ?? ''}' : '';
    final pause = examListPause(exam);
    final used = asInt(exam['attempts_used']), allowed = asInt(exam['attempts_allowed']);
    final results = asMapList(exam['results']);
    final last = results.isEmpty ? null : results.last;
    final duration = asInt(exam['duration_minutes']);
    final status = '${exam['status'] ?? ''}';
    final live = canStart || open;
    final pct = last != null && last['visible'] == true && last['percentage'] is num ? last['percentage'] as num : null;
    final title = '${exam['title'] ?? ''}';

    // one button (start, resume, the result), or one calm line saying why there is none
    final String? action;
    String? foot;
    var tone = ScFootTone.muted;
    if (open) {
      action = t('متابعة المحاولة', 'Resume attempt');
      foot = pause != null ? examPausedLine(pause) : t('لديك محاولة مفتوحة', 'You have an open attempt');
      tone = pause != null ? ScFootTone.warn : ScFootTone.live;
    } else if (canStart) {
      action = used == 0 ? t('ابدأ الاختبار', 'Start exam') : t('محاولة جديدة', 'New attempt');
      final ends = _time(exam['ends_at']);
      if (ends != null) foot = 'sc_exam_closes_on'.tr.replaceAll('{t}', AppTime.dateTime(ends));
    } else if (last != null && last['visible'] == true) {
      action = t('عرض النتيجة', 'View result');
    } else {
      action = last != null ? 'sc_exam_details'.tr : null; // handed in, not published: the page that says so
      foot = last != null
          ? t('النتيجة قيد النشر', 'Result pending')
          : paper
              ? paperExamLine
              : opensAt != null
                  ? examOpensText(opensAt)
                  : block == 'exam_paused'
                      ? examPausedLine(pause)
                      : block == 'sat_before' || block == 'key_seen'
                          ? examCodeText(block)
                          : block == 'no_attempts_left'
                      ? t('لا محاولات متبقية', 'No attempts left')
                      : (status == 'closed' || block == 'exam_ended' ? t('انتهى', 'Closed') : t('غير متاح', 'Unavailable'));
      if (last != null) tone = ScFootTone.warn;
    }
    if (pct != null && !open) {
      foot ??= last!['passed'] == true ? 'sc_exam_passed'.tr : (last['passed'] == false ? 'sc_exam_not_passed'.tr : null);
      if (!canStart) tone = last!['passed'] == true ? ScFootTone.ok : ScFootTone.muted;
    }
    final starts = opensAt == null ? _time(exam['starts_at']) : null;
    // one exam on several of the student's courses (a student item carries only the count)
    final sharing = parseSharedInfo(exam);
    // D-1134: the attempt a student left open is the one thing waiting for them: the warm card and the forward button
    return ScExamCard(
      title: title,
      subtitle: sharing.shared && examSharedCoursesOn()
          ? Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [SharedExamChip(onTap: () => showSharedCoursesSheet(context, sharing))])
          : null,
      subject: courseSubjectKeyOf('${exam['course_title'] ?? exam['course_name'] ?? title}'),
      icon: open
          ? Icons.play_arrow_rounded
          : paper
              ? Icons.edit_note_rounded
              : opensAt != null
                  ? Icons.schedule_rounded
                  : !live && last != null
                      ? (last['passed'] == true ? Icons.emoji_events_outlined : Icons.task_alt_rounded)
                      : !live
                          ? Icons.lock_outline_rounded
                          : Icons.quiz_outlined,
      facts: [
        if (duration > 0)
          countText(duration, ar1: 'دقيقة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes'),
        if (!paper && allowed > 0)
          used == 0
              ? countText(allowed, ar1: 'محاولة واحدة', ar2: 'محاولتان', arFew: '{n} محاولات', arMany: '{n} محاولة', en1: '1 attempt', en: '{n} attempts')
              : t('المحاولات $used من $allowed', '$used of $allowed attempts'),
        if (starts != null) AppTime.dateTime(starts),
        if (pct != null) t('آخر درجة ${appPercent(pct.toDouble(), decimals: pct == pct.roundToDouble() ? 0 : 1)}', 'Last mark ${appPercent(pct.toDouble(), decimals: pct == pct.roundToDouble() ? 0 : 1)}'),
        if (paper && last != null) t('اختبار ورقي', 'Paper exam'),
        if (offlineSaved) t('محفوظ للحل دون اتصال', 'Saved for offline'),
      ],
      foot: foot,
      footTone: tone,
      hot: open,
      actionLabel: action,
      action: open ? ScExamAction.hot : (canStart ? ScExamAction.ghost : ScExamAction.link),
      onAction: onOpen,
      onTap: onOpen,
    );
  }

  /// A naive UTC time of the server.
  static DateTime? _time(Object? v) {
    if (v == null || '$v'.isEmpty) return null;
    final s = '$v';
    return DateTime.tryParse(s.endsWith('Z') || s.contains('+') ? s : '${s}Z');
  }
}

/// Whether the list offers a start (or a new attempt) of [exam] now: the server's `can_start`, never on paper, never
/// before the window opens (an older server without `start_block` said can_start true there).
bool engineExamStartable(Map<String, dynamic> exam, {DateTime? now}) =>
    exam['can_start'] == true && exam['paper_only'] != true && examOpensAt(exam, now: now) == null;

/// The calm line a paper-only exam shows instead of a Start button.
String get paperExamLine => t('اختبار ورقي — يُؤدّى في الفصل', 'Paper exam — sat in class');

class EngineExamsSection extends StatefulWidget {
  const EngineExamsSection({super.key, this.courseId, this.orgId, this.onCount});
  final int? courseId;
  final int? orgId;

  /// How many engine exams the section shows once loaded (0 when hidden): the host drops its own "no exams" line
  /// when there are some (the student's course Exams tab said "No exams for this course yet" under five exams).
  final ValueChanged<int>? onCount;

  @override
  State<EngineExamsSection> createState() => _EngineExamsSectionState();
}

class _EngineExamsSectionState extends State<EngineExamsSection> {
  final _api = ExamEngineApi();
  List<Map<String, dynamic>>? _items;
  bool _hidden = false;
  bool _offline = false;                   // no connection: the exams kept on this phone are shown instead
  final Set<int> _saved = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.courseId == null && widget.orgId == null) return;
    final r = await _api.studentExams(courseId: widget.courseId, orgId: widget.orgId);
    if (!mounted) return;
    setState(() {
      if (!r.ok) {
        _hidden = true;                    // not deployed, not routed, not a student here: the legacy list stands alone
        _offline = r.status == 0 && offlineExamsSupported;
        return;
      }
      _items = asMapList(r.map['items']);
      _hidden = _items!.isEmpty;
    });
    widget.onCount?.call(r.ok ? _items!.length : 0);
    if (r.ok) _warmOffline();
  }

  /// Online: keep the encrypted copy (and its key once the exam opens) of every offline-enabled exam on the phone.
  Future<void> _warmOffline() async {
    final offline = (_items ?? const []).where((e) => e['offline'] == true).toList();
    if (offline.isEmpty || !offlineExamsSupported) return;
    await OfflineExamSync.instance.warmOnce();
    for (final e in offline) {
      final p = await OfflineExamSync.instance.warmExam(e);
      if (p != null && mounted) setState(() => _saved.add(p.examId));
    }
  }

  Future<void> _open(Map<String, dynamic> exam) async {
    final results = asMapList(exam['results']);
    if (exam['offline'] == true) {
      final begun = await offlineSittingFor(asInt(exam['id']));       // begun offline on this phone: continue there
      if (!mounted) return;
      if (begun != null) {
        await openOfflineExam(context, begun);
        if (mounted) await _load();
        return;
      }
    }
    if (exam['paper_only'] != true && (engineExamStartable(exam) || exam['open_attempt_id'] != null)) {
      String? passcode;
      if (exam['has_passcode'] == true && exam['open_attempt_id'] == null) {
        passcode = await _askPasscode();
        if (passcode == null || !mounted) return;
      }
      if (!await loadDeferredShown('exam_taking', exam_taking.loadLibrary) || !mounted) return;
      await exam_taking.openEngineExam(context, exam, passcode: passcode);
      if (mounted) await _load();
      return;
    }
    if (results.isNotEmpty && mounted) {
      if (!await loadDeferredShown('exam_result', exam_result.loadLibrary) || !mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => exam_result.ExamResultScreen(result: results.last, examTitle: '${exam['title'] ?? ''}')));
      return;
    }
    // nothing to open yet: say why (when it opens, no attempt left, ended) — never a silent tap
    showAppNotice(examStartBlockText(exam) ?? t('هذا الاختبار غير متاح الآن', 'This exam is not available now'));
  }

  Future<String?> _askPasscode() => showAppSheet<String>(context, (_) => const ExamPasscodeSheet());

  @override
  Widget build(BuildContext context) {
    const gap = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xs);
    if (_offline) return Padding(padding: gap, child: OfflineExamsList(courseId: widget.courseId, shrinkWrap: true));
    if (_hidden || _items == null) return const SizedBox.shrink();
    return AppAreaScope(
      area: AppArea.exam,
      child: Padding(
        padding: gap,
        child: AppCard(
          title: t('اختبارات الدورة', 'Course exams'),
          // embedded in the host's scroll view (its pull does not reach this section): a refresh button on every platform
          action: AppRefreshAction(onRefresh: _load, always: true, size: AppIconSize.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, e) in _items!.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpace.sm),
              // a paper exam without a result has nothing to open
              EngineExamCard(exam: e, onOpen: e['paper_only'] == true && asMapList(e['results']).isEmpty ? null : () => _open(e),
                  offlineSaved: _saved.contains(asInt(e['id']))),
            ],
          ]),
        ),
      ),
    );
  }
}

/// The code the teacher gave for a protected exam. Pops the code, or null when it is closed.
class ExamPasscodeSheet extends StatefulWidget {
  const ExamPasscodeSheet({super.key});

  @override
  State<ExamPasscodeSheet> createState() => _ExamPasscodeSheetState();
}

class _ExamPasscodeSheetState extends State<ExamPasscodeSheet> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _done() {
    final v = _code.text.trim();
    if (v.isNotEmpty) Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => AppSheetContent(title: t('رمز الدخول', 'Passcode'), children: [
        AppField(
          key: const ValueKey('exam.passcode'),
          controller: _code,
          autofocus: true,
          obscureText: true,
          label: t('أدخل الرمز الذي أعطاه المعلم', 'Enter the code your teacher gave'),
          onSubmitted: (_) => _done(),
        ),
        AppSpace.gapMd,
        ListenableBuilder(
          listenable: _code,
          builder: (_, _) => AppButton.primary(
              key: const ValueKey('exam.passcode.ok'), label: t('متابعة', 'Continue'), expand: true, onPressed: _code.text.trim().isEmpty ? null : _done),
        ),
      ]);
}

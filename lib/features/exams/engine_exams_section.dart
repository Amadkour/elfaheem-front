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
import 'package:flutter_education_app/features/exams/exam_pause_parts.dart' show examListPause, examPausedLine;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show examCodeText, examOpensAt, examOpensText;
import 'package:flutter_education_app/features/exams/offline/offline_exam_screen.dart';
import 'package:flutter_education_app/features/exams/offline/offline_exam_service.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show examSharedCoursesOn, parseSharedInfo;
import 'package:flutter_education_app/features/exams/shared/exam_shared_parts.dart' show SharedExamChip, showSharedCoursesSheet;
import 'package:flutter_education_app/features/exams/student_v2/stu_exam_open.dart';
import 'package:flutter_education_app/features/exams/student_v2/stu_exams_logic.dart';
import 'package:flutter_education_app/features/exams/student_v2/stu_exams_view.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show examWorkspaceOn, xw;

export 'package:flutter_education_app/features/exams/student_v2/stu_exam_open.dart' show ExamPasscodeSheet;
export 'package:flutter_education_app/features/exams/student_v2/stu_exams_logic.dart' show engineExamStartable;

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

  Future<void> _open(Map<String, dynamic> exam, {bool result = false}) async {
    if (await openStudentExamItem(context, exam, result: result) && mounted) await _load();
  }

  Future<void> _check(StuExam e) async {
    if (await checkStudentDevice(context, examId: e.id, brief: e.brief) && mounted) await _load();
  }

  Future<void> _download(StuExam e) async {
    final p = await OfflineExamSync.instance.warmExam(e.raw!);
    if (!mounted) return;
    if (p == null) {
      showAppNotice(xw('xw_p8_download_failed'), error: true);
      return;
    }
    setState(() => _saved.add(p.examId));
  }

  @override
  Widget build(BuildContext context) {
    const gap = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xs);
    if (_offline) return Padding(padding: gap, child: OfflineExamsList(courseId: widget.courseId, shrinkWrap: true));
    if (_hidden || _items == null) return const SizedBox.shrink();
    if (examWorkspaceOn()) {
      // the redesign (S01): the same cards as the student's Exams tab, without the course filter
      return AppAreaScope(
        area: AppArea.exam,
        child: Padding(
          padding: gap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Semantics(header: true, child: Text(t('اختبارات الدورة', 'Course exams'), style: AppType.section(context)))),
              AppRefreshAction(onRefresh: _load, always: true, size: AppIconSize.md),
            ]),
            AppSpace.gapXs,
            StuExamsView(
              exams: mergeStuExams(_items!),
              now: AppTime.now(),
              filter: false,
              saved: _saved,
              onOpen: (e) => _open(e.raw!),
              onResult: (e) => _open(e.raw!, result: true),
              onCheck: _check,
              onDownload: offlineExamsSupported ? _download : null,
            ),
          ]),
        ),
      );
    }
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

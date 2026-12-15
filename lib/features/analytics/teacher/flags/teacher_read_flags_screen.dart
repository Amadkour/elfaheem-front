// features/analytics/teacher/flags/teacher_read_flags_screen.dart
//
// Teacher's read-flag bank for one course. The server only returns questions that
// cross the admin's thresholds (students who failed it × wrong tries per student).
//   GET /api/v1/teacher/courses/{courseId}/read-flags
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/utils/helpers.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/features/exams/legacy/student/exam_tr.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_profile_screen.dart';

import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';

// ── models ────────────────────────────────────────────────────────────────────

class TeacherFlagStudent {
  final int studentId;
  final String name;
  final int wrongCount;
  const TeacherFlagStudent(this.studentId, this.name, this.wrongCount);
}

class TeacherFlagItem {
  final int questionId;
  final int examId;
  final String examName;

  /// The exam's lesson; null when it has none.
  final String? lessonName;
  final String title;
  final List<String> options;
  final String? correctAnswer;
  final double marks;
  final int studentsFailed;
  final int studentsFlagged;
  final int maxWrongTries;
  final double avgWrongTries;
  final int totalWrong;
  final double score;
  final List<TeacherFlagStudent> students;

  /// How many students answered it, and the share of them (0–100) each option got, in the order of [options]. Both are
  /// optional: an older server sends neither.
  final int? studentsTotal;
  final List<double>? shares;

  /// The share of the students who got it wrong.
  double? get wrongRate => (studentsTotal ?? 0) == 0 ? null : studentsFailed * 100 / studentsTotal!;

  const TeacherFlagItem({
    required this.questionId,
    required this.examId,
    required this.examName,
    required this.title,
    required this.options,
    this.correctAnswer,
    required this.marks,
    required this.studentsFailed,
    required this.studentsFlagged,
    required this.maxWrongTries,
    required this.avgWrongTries,
    required this.totalWrong,
    required this.score,
    required this.students,
    this.studentsTotal,
    this.shares,
    this.lessonName,
  });

  factory TeacherFlagItem.fromJson(Map<String, dynamic> j) => TeacherFlagItem(
    questionId: (j['question_id'] as num).toInt(),
    examId: (j['exam_id'] as num?)?.toInt() ?? 0,
    examName: j['exam_name'] as String? ?? '',
    lessonName: (j['lesson_name'] as String?)?.trim().isEmpty ?? true ? null : (j['lesson_name'] as String).trim(),
    title: j['title'] as String? ?? '',
    options: (j['options'] as List? ?? []).map((o) => o.toString()).toList(),
    correctAnswer: j['correct_answer'] as String?,
    marks: (j['marks'] as num?)?.toDouble() ?? 0,
    studentsFailed: (j['students_failed'] as num?)?.toInt() ?? 0,
    studentsFlagged: (j['students_flagged'] as num?)?.toInt() ?? 0,
    maxWrongTries: (j['max_wrong_tries'] as num?)?.toInt() ?? 0,
    avgWrongTries: (j['avg_wrong_tries'] as num?)?.toDouble() ?? 0,
    totalWrong: (j['total_wrong'] as num?)?.toInt() ?? 0,
    score: (j['score'] as num?)?.toDouble() ?? 0,
    studentsTotal: (j['students_total'] as num?)?.toInt(),
    shares: j['option_shares'] is List ? [for (final v in j['option_shares'] as List) (v as num?)?.toDouble() ?? 0] : null,
    students: (j['students'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map((s) => TeacherFlagStudent(
      (s['student_id'] as num).toInt(),
      s['name'] as String? ?? '',
      (s['wrong_count'] as num?)?.toInt() ?? 0,
    ))
        .toList(),
  );
}

class TeacherFlagsApi {
  final ApiClient _api;
  TeacherFlagsApi({ApiClient? api}) : _api = api ?? ApiClient();

  Future<({int minStudents, int minTries, List<TeacherFlagItem> items})>
  fetch(int courseId) async {
    final d = await _api.get('/api/v1/teacher/courses/$courseId/read-flags')
    as Map<String, dynamic>;
    final th = (d['thresholds'] as Map?)?.cast<String, dynamic>() ?? {};
    return (
    minStudents: (th['min_students'] as num?)?.toInt() ?? 1,
    minTries: (th['min_wrong_tries'] as num?)?.toInt() ?? 1,
    items: (d['items'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(TeacherFlagItem.fromJson)
        .toList(),
    );
  }
}

// ── provider ──────────────────────────────────────────────────────────────────

class TeacherReadFlagsProvider extends ChangeNotifier {
  final TeacherFlagsApi _api;
  final int courseId;
  TeacherReadFlagsProvider({required this.courseId, TeacherFlagsApi? api})
      : _api = api ?? TeacherFlagsApi();

  bool loading = false;
  String? error;
  int minStudents = 1;
  int minTries = 1;
  List<TeacherFlagItem> items = [];

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final r = await _api.fetch(courseId);
      minStudents = r.minStudents;
      minTries = r.minTries;
      items = r.items;
    } on ApiException catch (e) {
      error = e.message;
    } catch (e) {
      error = apiErrorText(ApiException.from(e));
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}

// ── screen ────────────────────────────────────────────────────────────────────

class TeacherReadFlagsScreen extends StatelessWidget {
  final int courseId;
  final String courseTitle;
  const TeacherReadFlagsScreen(
      {super.key, required this.courseId, required this.courseTitle});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => TeacherReadFlagsProvider(courseId: courseId)..load(),
    child: _View(courseTitle: courseTitle),
  );
}

class _View extends StatefulWidget {
  final String courseTitle;
  const _View({required this.courseTitle});

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  int? _exam;
  bool _hardFirst = true;

  static bool get _ar => AppConfig.lang == 'ar';

  @override
  Widget build(BuildContext context) {
    final p = context.watch<TeacherReadFlagsProvider>();
    final failed = {for (final i in p.items) for (final s in i.students) s.studentId}.length;
    final wrong = p.items.fold<int>(0, (s, i) => s + i.totalWrong);
    final rates = [for (final i in p.items) ?i.wrongRate];
    final exams = <int, (String, int)>{};
    for (final i in p.items) {
      exams[i.examId] = (i.examName, (exams[i.examId]?.$2 ?? 0) + 1);
    }

    final List<Widget> body;
    if (p.loading) {
      body = [const AppListSkeleton()];
    } else if (p.error != null) {
      body = [AppCard(child: AppErrorState(message: p.error!, onRetry: p.load))];
    } else {
      final items = [for (final i in p.items) if (_exam == null || i.examId == _exam) i]
        ..sort((a, b) => _hardFirst ? b.score.compareTo(a.score) : a.examName.compareTo(b.examName));
      body = [
        if (p.items.isNotEmpty)
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
            child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                  AppChip(label: appDigits('${'todo_all'.tr} ${p.items.length}'), selected: _exam == null, onTap: () => setState(() => _exam = null)),
                  if (exams.length > 1)
                    for (final e in exams.entries)
                      AppChip(
                        label: appDigits('${e.value.$1} ${e.value.$2}'),
                        selected: _exam == e.key,
                        onTap: () => setState(() => _exam = _exam == e.key ? null : e.key),
                      ),
                ]),
              AppButton.ghost(
                label: _hardFirst ? (_ar ? 'الأكثر خطأً أولًا' : 'Hardest first') : (_ar ? 'حسب الاختبار' : 'By exam'),
                icon: Icons.tune_rounded,
                size: AppButtonSize.sm,
                onPressed: () => setState(() => _hardFirst = !_hardFirst),
              ),
            ]),
          ),
        T2Columns(
          startFlex: 2,
          endFlex: 1,
          start: [
            if (p.items.isEmpty) AppCard(child: AppEmpty(icon: Icons.task_alt_rounded, title: 'tflag_empty'.tr)),
            for (final it in items) _FlagCard(item: it),
          ],
          end: [
            AppCard(
              title: _ar ? 'ماذا يعني هذا؟' : 'What does this mean?',
              child: _ThresholdNote(text: appDigits(tx('tflag_thresholds', {'students': p.minStudents, 'tries': p.minTries}))),
            ),
            if (exams.isNotEmpty)
              AppCard(
                title: _ar ? 'حسب الاختبار' : 'By exam',
                child: Column(children: [
                  for (final e in exams.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                      child: Row(children: [
                        Expanded(flex: 3, child: Text(e.$1, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w600))),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(flex: 2, child: AppProgressBar(value: e.$2 * 100 / p.items.length, height: AppSpace.xs, color: context.colors.kit.live.color)),
                        const SizedBox(width: AppSpace.sm),
                        Text(appNumber(e.$2), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
                      ]),
                    ),
                ]),
              ),
          ],
        ),
      ];
    }

    return Directionality(
      textDirection: Helpers.pageDirection,
      child: T2HeroPage(
        title: 't2_flags_title'.tr,
        onRefresh: p.load,
        actions: [AppRefreshAction(onRefresh: p.load)],
        hero: AppHero(
          kicker: widget.courseTitle,
          title: 't2_flags_hero'.tr,
          stats: p.loading || p.error != null
              ? const []
              : [
                  AppHeroStat(value: appNumber(p.items.length), label: _ar ? 'أسئلة تعدّت الحد' : 'Questions over the limit'),
                  if (rates.isNotEmpty)
                    AppHeroStat(value: appPercent((rates.reduce((a, b) => a + b) / rates.length).round()), label: _ar ? 'متوسط الخطأ فيها' : 'Average wrong')
                  else
                    AppHeroStat(value: appNumber(wrong), label: 'flag_total_wrong'.tr),
                  AppHeroStat(value: appNumber(exams.length), label: _ar ? 'اختبارات' : 'Exams'),
                  AppHeroStat(value: appNumber(failed), label: _ar ? 'طلاب تعثّروا فيها' : 'Students who stumbled'),
                ],
        ),
        children: body,
      ),
    );
  }
}

/// When a question counts as hard (the server's thresholds), in one line.
class _ThresholdNote extends StatelessWidget {
  const _ThresholdNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.colors.kit.accent(AppAccent.sky);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: t.tint,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: t.color.withValues(alpha: .35), width: AppBorder.strong),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline_rounded, size: AppIconSize.md, color: t.ink),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: Text(text, style: AppType.label(context).copyWith(color: t.ink))),
      ]),
    );
  }
}

/// One hard question (Tea2Analysis `.ta-q`): the exam and how many got it wrong, the question, each option with its
/// share of the answers, then the students who stumbled (each opens their analytics profile).
class _FlagCard extends StatefulWidget {
  final TeacherFlagItem item;
  const _FlagCard({required this.item});

  @override
  State<_FlagCard> createState() => _FlagCardState();
}

class _FlagCardState extends State<_FlagCard> {
  bool _open = false;

  /// The faces before the count.
  static const int _faces = 4;

  void _profile(TeacherFlagStudent s) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => StudentAnalyticsProfileScreen.forTeacher(
            studentId: s.studentId,
            studentName: s.name,
            courseId: context.read<TeacherReadFlagsProvider>().courseId,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final item = widget.item;
    final ar = AppConfig.lang == 'ar';
    final rate = item.wrongRate;
    final size = AppDashSize.ringSm - AppSpace.sm;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
              AppStatusBadge(label: item.examName, tone: AppTone.brand),
              if (item.lessonName case final String lesson) AppStatusBadge(label: lesson, tone: AppTone.info),
              AppStatusBadge(label: tx('tflag_max_tries', {'n': appNumber(item.maxWrongTries)}), tone: AppTone.neutral),
              AppStatusBadge(label: tx('tflag_avg_tries', {'n': appNumber(item.avgWrongTries, decimals: 1)}), tone: AppTone.neutral),
            ]),
          ),
          const SizedBox(width: AppSpace.sm),
          Column(children: [
            Text(rate != null ? appPercent(rate.round()) : appNumber(item.studentsFailed), style: AppType.headline(context).copyWith(color: kit.error.ink)),
            Text(rate != null ? (ar ? 'أخطؤوا فيه' : 'got it wrong') : (ar ? 'طالب أخطؤوا' : 'students wrong'), style: AppType.meta(context)),
          ]),
        ]),
        const SizedBox(height: AppSpace.xs),
        Text(item.title, textDirection: Helpers.textDirOf(item.title), style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: AppSpace.sm),
        if (item.options.isNotEmpty)
          for (var i = 0; i < item.options.length; i++)
            _FlagOption(
              index: i,
              text: item.options[i],
              correct: item.options[i] == item.correctAnswer,
              share: item.shares != null && i < item.shares!.length ? item.shares![i] : null,
            )
        else if (item.correctAnswer != null)
          Text('${'flag_correct_answer'.tr}: ${item.correctAnswer}',
              textDirection: Helpers.textDirOf(item.correctAnswer!),
              style: AppType.label(context).copyWith(color: kit.ok.ink, fontWeight: FontWeight.w600)),
        if (item.students.isNotEmpty) ...[
          Divider(height: AppSpace.lg, thickness: AppBorder.hairline, color: kit.line),
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, alignment: WrapAlignment.spaceBetween, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (final (i, s) in item.students.take(_faces).indexed)
                Align(widthFactor: i == 0 ? 1 : .75, child: AppAvatar(name: s.name.isEmpty ? '?' : s.name, size: size)),
              const SizedBox(width: AppSpace.xs),
              Flexible(
                child: Text(
                  item.studentsTotal == null
                      ? tx('tflag_students_failed', {'n': appNumber(item.studentsFailed)})
                      : appDigits(ar ? '${item.studentsFailed} من ${item.studentsTotal} أخطؤوا' : '${item.studentsFailed} of ${item.studentsTotal} got it wrong'),
                  style: AppType.meta(context),
                ),
              ),
            ]),
            AppButton.secondary(
              label: _open ? (ar ? 'أخفِ الطلاب' : 'Hide the students') : 't2_flags_show_students'.tr,
              size: AppButtonSize.sm,
              onPressed: () => setState(() => _open = !_open),
            ),
          ]),
          if (_open)
            for (final s in item.students)
              InkWell(
                borderRadius: AppRadius.controlAll,
                onTap: () => _profile(s),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppTouch.min),
                  child: Row(children: [
                    AppAvatar(name: s.name.isEmpty ? '?' : s.name, size: size),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context))),
                    Flexible(child: AppStatusBadge(label: tx('flag_wrong_times', {'n': appNumber(s.wrongCount)}), tone: AppTone.danger, dense: true)),
                    const SizedBox(width: AppSpace.xxs),
                    Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
                  ]),
                ),
              ),
        ],
      ]),
    );
  }
}

/// One option: its letter ("A, right" on the correct one), the text and the bar of those who chose it.
class _FlagOption extends StatelessWidget {
  const _FlagOption({required this.index, required this.text, required this.correct, this.share});
  final int index;
  final String text;
  final bool correct;
  final double? share;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final letters = 't5_opt_letters'.tr.split(',');
    final letter = index < letters.length ? letters[index] : appNumber(index + 1);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Row(children: [
        Flexible(child: AppStatusBadge(label: correct ? '$letter ${'t5_flag_correct'.tr}' : letter, tone: correct ? AppTone.success : AppTone.neutral)),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          flex: 2,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textDirection: Helpers.textDirOf(text),
                style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: c.textDark)),
          ),
        ),
        if (share != null) ...[
          const SizedBox(width: AppSpace.sm),
          Expanded(flex: 3, child: AppProgressBar(value: share!, height: AppSpace.xs, color: (correct ? kit.ok : kit.live).color)),
          const SizedBox(width: AppSpace.sm),
          SizedBox(
            width: AppSpace.xxl,
            child: Text(appPercent(share!.round()), textAlign: TextAlign.end, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
          ),
        ],
      ]),
    );
  }
}

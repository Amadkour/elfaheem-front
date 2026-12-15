// lib/features/quran/quran_record_sheet.dart — the record sheet (Learning Hub Phase 6, D-1347): one entry of
// surah + ayah range + kind + grade, POST /api/v1/quran/progress.
//
//   showQuranRecordSheet   the teacher (a student picked from one of HIS quran courses, or given) or the student
//                          himself (only while `self_log` is on; the caller checks it, the server says 403
//                          `quran_self_log_off` otherwise)
//   QuranRecordForm        plain values (test/ui/quran_layout_test.dart)
//
// Offline-first (D-1351): the entry gets its `client_id` when the form opens; saving puts it in the device's outbox
// as a `quran_progress` op (that id, the device's time as `client_ts`), the sheet closes at once and the sync engine
// sends it; [QuranBus] bumps when the server has it. Without an outbox (the web, `sync.offline` off) it is posted as
// in Phase 6: a network failure puts it in [QuranOutbox], which sends it again with the same id.
// No Quran text: the surah is picked by name and the ayahs by number.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/core/offline/sync/outbox.dart';
import 'package:flutter_education_app/core/offline/sync/sync_engine.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/features/quran/quran_api.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';

/// Bumps when an entry the outbox kept reached the server, so the progress pages reload.
abstract final class QuranBus {
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static bool _wired = false;

  /// Once: an entry the outbox saved bumps [revision].
  static void wireSync([SyncEngine? engine]) {
    if (_wired) return;
    _wired = true;
    (engine ?? SyncEngine.instance).listen(SyncKinds.quranProgress, (r) {
      if (r.accepted) revision.value++;
    });
  }
}

/// The `quran_progress` op's payload of a record body (CONTRACT §7): the body without its id and time, which travel
/// as the op's own `id` and `client_ts`.
Map<String, dynamic> quranOpPayload(Map<String, dynamic> body) =>
    {for (final e in body.entries) if (e.key != 'client_id' && e.key != 'recorded_at') e.key: e.value};

/// Opens the sheet; true when an entry was saved (or kept on the device for later).
///
/// [student] given → the teacher records for that student. [courses] (the teacher's quran programs) → the teacher
/// picks a program and one of its students. [selfLog] → the student records for himself.
Future<bool> showQuranRecordSheet(
  BuildContext context, {
  required QuranMeta meta,
  QuranApi? api,
  QuranStudentRef? student,
  List<QuranCourse> courses = const [],
  bool selfLog = false,
}) async {
  final a = api ?? QuranApi();
  final r = await showAppSheet<bool>(
    context,
    (_) => _scope(selfLog, AppSheetContent(
      title: selfLog ? t('سجّل ما حفظت', 'Log what I memorized') : t('سجل التسميع', 'Record sheet'),
      icon: selfLog ? Icons.edit_note_rounded : Icons.mic_none_rounded,
      tone: selfLog ? AppTone.brand : AppTone.success,
      children: [
        QuranRecordForm(
          meta: meta,
          student: student,
          courses: courses,
          selfLog: selfLog,
          loadStudents: a.courseStudents,
          onSubmit: (body) => _submit(a, body),
        ),
      ],
    )),
  );
  return r ?? false;
}

/// The teacher's sheet wears the teacher's accent; a student's own log keeps the page's.
Widget _scope(bool selfLog, Widget child) => selfLog ? child : T2Scope(child: child);

/// null = saved; `''` = kept on the device for later; any other text = the server's refusal.
Future<String?> _submit(QuranApi api, Map<String, dynamic> body) async {
  QuranBus.wireSync();
  final q = await Outbox.instance.enqueue(
    id: '${body['client_id']}',
    kind: SyncKinds.quranProgress,
    payload: quranOpPayload(body),
    clientTs: DateTime.tryParse('${body['recorded_at'] ?? ''}'),
  );
  if (q != EnqueueResult.postDirectly) {
    showAppNotice(offlineReadsOnline().value
        ? t('تم التسجيل', 'Recorded')
        : t('لا اتصال الآن: حُفظ التسجيل على هذا الجهاز وسيُرسل عند عودة الاتصال.',
            'No connection now: the entry is kept on this device and sent when you are back online.'));
    return null;
  }
  try {
    final r = await api.record(body);
    showAppNotice(r.duplicate ? t('سُجّل هذا من قبل', 'This was already recorded') : t('تم التسجيل', 'Recorded'));
    return null;
  } catch (e) {
    if (quranDefiniteAnswer(e)) return quranErrorText(e);
    await QuranOutbox.add(body);
    showAppNotice(t('لا اتصال الآن: حُفظ التسجيل على هذا الجهاز وسيُرسل عند عودة الاتصال.',
        'No connection now: the entry is kept on this device and sent when you are back online.'));
    return '';
  }
}

class QuranRecordForm extends StatefulWidget {
  const QuranRecordForm({
    super.key,
    required this.meta,
    required this.onSubmit,
    this.student,
    this.courses = const [],
    this.selfLog = false,
    this.loadStudents,
    this.initialSurah,
  });

  final QuranMeta meta;

  /// The body (with its `client_id`) → null saved · `''` kept for later · a refusal's text.
  final Future<String?> Function(Map<String, dynamic> body) onSubmit;
  final QuranStudentRef? student;
  final List<QuranCourse> courses;
  final bool selfLog;
  final Future<List<QuranStudentRef>> Function(int courseId)? loadStudents;
  final int? initialSurah;

  @override
  State<QuranRecordForm> createState() => _QuranRecordFormState();
}

class _QuranRecordFormState extends State<QuranRecordForm> {
  String _clientId = newQuranClientId();
  late int _surah = widget.initialSurah ?? 1;

  /// The juz whose surahs the surah list offers (Stu2Quran sheet=log: Juz, then Surah); none when the meta has no
  /// juz map.
  late int _juz = widget.meta.juzOf(_surah, 1);
  bool get _byJuz => widget.meta.juz.isNotEmpty;
  final _from = TextEditingController(text: '1');
  final _to = TextEditingController();
  final _note = TextEditingController();
  String _kind = 'memorization';
  int? _grade;

  int? _courseId;
  QuranStudentRef? _student;
  List<QuranStudentRef> _students = const [];
  bool _loadingStudents = false;
  bool _studentsFailed = false;

  bool _busy = false;
  String? _error;

  /// Two fields on one line where they fit (Tea2Teach record), else one under the other.
  static Widget _pair(Widget a, Widget b, {double from = 420}) => LayoutBuilder(
        builder: (context, box) => box.maxWidth >= from
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), AppSpace.gapSm, Expanded(child: b)])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [a, AppSpace.gapSm, b]),
      );

  Widget _kindTabs() => AppTabs(
        key: const ValueKey('quran.record.kind'),
        expand: true,
        items: [for (final k in quranKinds) AppTabItem(k == 'memorization' ? t('حفظ جديد', 'New memorization') : quranGoalLabel(k))],
        index: quranKinds.indexOf(_kind).clamp(0, quranKinds.length - 1),
        onChanged: (i) => setState(() => _kind = quranKinds[i]),
      );

  /// The grades as equal tiles, the best first; the chosen one is green.
  Widget _gradeTiles(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(builder: (context, box) {
      final n = box.maxWidth >= 420 ? 5 : 3;
      final w = (box.maxWidth - AppSpace.xs * (n - 1)) / n;
      return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (var g = 5; g >= 1; g--)
          Semantics(
            button: true,
            selected: _grade == g,
            child: SizedBox(
              width: w,
              child: Material(
                key: ValueKey('quran.record.grade.$g'),
                color: _grade == g ? c.kit.ok.color : c.cardBg,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.tile),
                    side: BorderSide(color: _grade == g ? c.kit.ok.color : c.kit.line, width: AppBorder.strong)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => setState(() => _grade = _grade == g ? null : g),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: AppTouch.min),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.xs),
                    child: Text(quranGradeLabel(g),
                        textAlign: TextAlign.center,
                        style: AppType.label(context).copyWith(color: _grade == g ? c.onHero : c.textDark, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ),
      ]);
    });
  }

  @override
  void initState() {
    super.initState();
    _student = widget.student;
    _to.text = '${widget.meta.surah(_surah)?.ayahs ?? 1}';
    if (widget.student == null && !widget.selfLog && widget.courses.length == 1) _pickCourse(widget.courses.first.id);
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _note.dispose();
    super.dispose();
  }

  int get _ayahs => widget.meta.surah(_surah)?.ayahs ?? 1;

  /// The picked juz's surahs (always holding the picked surah), else every surah.
  List<QuranSurah> get _surahChoices {
    final list = _byJuz ? widget.meta.surahsInJuz(_juz) : const <QuranSurah>[];
    if (list.isEmpty || !list.any((s) => s.number == _surah)) return widget.meta.surahs;
    return list;
  }

  Future<void> _pickCourse(int? id) async {
    setState(() {
      _courseId = id;
      _student = null;
      _students = const [];
      _loadingStudents = id != null;
      _studentsFailed = false;
    });
    if (id == null || widget.loadStudents == null) return;
    try {
      final s = await widget.loadStudents!(id);
      if (!mounted || _courseId != id) return;
      setState(() {
        _students = s;
        _loadingStudents = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingStudents = false;
        _studentsFailed = true;
        _error = quranErrorText(e);
      });
    }
  }

  void _pickJuz(int? j) {
    if (j == null) return;
    final list = widget.meta.surahsInJuz(j);
    setState(() => _juz = j);
    if (list.isNotEmpty && !list.any((s) => s.number == _surah)) _pickSurah(list.first.number);
  }

  void _pickSurah(int? n) {
    if (n == null) return;
    setState(() {
      _surah = n;
      _from.text = '1';
      _to.text = '${widget.meta.surah(n)?.ayahs ?? 1}';
    });
  }

  String? _check() {
    final from = int.tryParse(_from.text.trim()), to = int.tryParse(_to.text.trim());
    if (!widget.selfLog && _student == null) return quranCodeText('quran_student_required');
    if (from == null || to == null || from < 1 || to < from || to > _ayahs) {
      return quranCodeText('quran_bad_range', {'ayahs': _ayahs});
    }
    return null;
  }

  Future<void> _save() async {
    final bad = _check();
    if (bad != null) {
      setState(() => _error = bad);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final body = <String, dynamic>{
      'client_id': _clientId,
      if (!widget.selfLog) 'student_id': _student!.id,
      'course_id': ?_courseId,
      'surah': _surah,
      'from_ayah': int.parse(_from.text.trim()),
      'to_ayah': int.parse(_to.text.trim()),
      'kind': _kind,
      'grade': ?_grade,
      if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
      'recorded_at': DateTime.now().toUtc().toIso8601String(),
    };
    final r = await widget.onSubmit(body);
    if (!mounted) return;
    if (r == null || r.isEmpty) {
      _clientId = newQuranClientId(); // the next entry is a new one
      Navigator.of(context).maybePop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final teacherPicks = !widget.selfLog && widget.student == null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      // offline-first (D-1351): the teacher's sheet says it on top, and only while it is true
      if (!widget.selfLog)
        ValueListenableBuilder<bool>(
          valueListenable: offlineReadsOnline(),
          builder: (context, on, _) => on
              ? const SizedBox.shrink()
              : Container(
                  key: const ValueKey('quran.record.offline'),
                  margin: const EdgeInsets.only(bottom: AppSpace.md),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs + AppSpace.hair),
                  decoration: BoxDecoration(color: c.kit.warn.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
                  child: Row(children: [
                    Icon(Icons.warning_amber_rounded, size: AppIconSize.md, color: c.kit.warn.ink),
                    AppSpace.gapXs,
                    Expanded(
                      child: Text(t('لا يوجد اتصال الآن. نحفظه على جهازك ونرفعه فور عودته.', 'No connection now. We keep it on your device and send it when it is back.'),
                          style: AppType.label(context).copyWith(color: c.kit.warn.ink)),
                    ),
                  ]),
                ),
        ),
      if (widget.student != null) ...[
        AppInfoRow(Icons.person_rounded, widget.student!.name),
        const SizedBox(height: AppSpace.sm),
      ],
      if (teacherPicks) ...[
        _pair(
        AppDropdown<int>(
          key: const ValueKey('quran.record.course'),
          decoration: InputDecoration(labelText: t('البرنامج', 'Program')),
          value: _courseId,
          hint: Text(t('اختر البرنامج', 'Choose the program'), overflow: TextOverflow.ellipsis),
          items: [
            for (final p in widget.courses) DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: _pickCourse,
        ),
        AppDropdown<int>(
          key: const ValueKey('quran.record.student'),
          decoration: InputDecoration(labelText: t('الطالب', 'Student')),
          enabled: _students.isNotEmpty,
          value: _student?.id,
          hint: Text(
              _loadingStudents
                  ? t('جارٍ التحميل…', 'Loading…')
                  : _studentsFailed
                      ? t('تعذّر تحميل الطلاب', 'The students could not be loaded')
                      : _courseId != null && _students.isEmpty
                      ? t('لا طلاب في هذا البرنامج', 'No students in this program')
                      : t('اختر الطالب', 'Choose the student'),
              overflow: TextOverflow.ellipsis),
          items: [
            for (final s in _students) DropdownMenuItem(value: s.id, child: Text(s.name, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (id) => setState(() => _student = _students.where((s) => s.id == id).firstOrNull),
        ),
        ),
        if (_studentsFailed)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.ghost(
              key: const ValueKey('quran.record.students.retry'),
              label: t('أعد المحاولة', 'Try again'),
              size: AppButtonSize.sm,
              onPressed: () {
                setState(() => _error = null);
                _pickCourse(_courseId);
              },
            ),
          ),
        const SizedBox(height: AppSpace.sm),
      ],
      // the student's own log starts with the kind (Stu2Quran sheet=log); the teacher's has it after the ayahs
      if (widget.selfLog) ...[
        AppFieldLabel(t('نوع التسجيل', 'What you are logging')),
        _kindTabs(),
        const SizedBox(height: AppSpace.md),
      ],
      if (_byJuz) ...[
        AppDropdown<int>(
          key: const ValueKey('quran.record.juz'),
          decoration: InputDecoration(labelText: t('الجزء', 'Juz')),
          value: _juz,
          items: [
            for (var j = 1; j <= 30; j++) DropdownMenuItem(value: j, child: Text(appDigits('${t('الجزء', 'Juz')} $j'), overflow: TextOverflow.ellipsis)),
          ],
          onChanged: _pickJuz,
        ),
        const SizedBox(height: AppSpace.sm),
      ],
      AppDropdown<int>(
        key: const ValueKey('quran.record.surah'),
        decoration: InputDecoration(labelText: t('السورة', 'Surah')),
        value: _surah,
        items: [
          for (final s in _surahChoices)
            DropdownMenuItem(value: s.number, child: Text(s.name, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: _pickSurah,
      ),
      const SizedBox(height: AppSpace.sm),
      _pair(
      AppNumberField(
        key: ValueKey('quran.record.from.$_surah'),
        controller: _from,
        label: t('من آية', 'From ayah'),
        min: 1,
        max: _ayahs,
      ),
      AppNumberField(
        key: ValueKey('quran.record.to.$_surah'),
        controller: _to,
        label: t('إلى آية', 'To ayah'),
        min: 1,
        max: _ayahs,
      ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: AppSpace.xxs),
        child: Text(appDigits('${t('عدد آيات السورة', 'Ayahs in the surah')}: $_ayahs'),
            style: AppType.meta(context).copyWith(color: c.textMedium)),
      ),
      const SizedBox(height: AppSpace.md),
      if (!widget.selfLog) ...[
        AppFieldLabel(t('النوع', 'Kind')),
        _kindTabs(),
        const SizedBox(height: AppSpace.md),
      ],
      AppFieldLabel(t('التقدير (اختياري)', 'Grade (optional)')),
      if (!widget.selfLog) _gradeTiles(context) else
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (var g = 1; g <= 5; g++)
          AppChoiceChip(
            key: ValueKey('quran.record.grade.$g'),
            label: quranGradeLabel(g),
            selected: _grade == g,
            onTap: () => setState(() => _grade = _grade == g ? null : g),
          ),
      ]),
      const SizedBox(height: AppSpace.md),
      AppField(
        controller: _note,
        label: t('ملاحظة (اختياري)', 'Note (optional)'),
        hint: widget.selfLog ? t('مثلًا: حفظتها مع والدي بعد العشاء', 'e.g. memorized it with my father after the night prayer') : null,
        maxLines: 3,
        maxLength: 500,
      ),
      const SizedBox(height: AppSpace.sm),
      // offline-first (D-1351): the entry waits on the device when there is no connection
      if (widget.selfLog) Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
        decoration: BoxDecoration(color: c.kit.ok.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
        child: Row(children: [
          Icon(Icons.wifi_off_rounded, size: AppIconSize.md, color: c.kit.ok.ink),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(t('لا يوجد اتصال؟ سنرسله فور عودته.', 'No connection? We send it as soon as it is back.'),
                style: AppType.body(context).copyWith(color: c.kit.ok.ink)),
          ),
        ]),
      ),
      if (_error != null) ...[
        const SizedBox(height: AppSpace.sm),
        AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: _error!),
      ],
      const SizedBox(height: AppSpace.md),
      // Save and Cancel side by side (Stu2Quran sheet=log's footer)
      Row(children: [
        Expanded(
          child: AppButton.primary(
            key: const ValueKey('quran.record.save'),
            label: widget.selfLog ? t('احفظ', 'Save') : t('حفظ التسميع', 'Save the recitation'),
            icon: widget.selfLog ? null : Icons.check_rounded,
            busy: _busy,
            expand: true,
          onPressed: _busy ? null : _save,
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        AppButton.secondary(
          key: const ValueKey('quran.record.cancel'),
          label: t('إلغاء', 'Cancel'),
          onPressed: _busy ? null : () => Navigator.of(context).maybePop(false),
        ),
      ]),
    ]);
  }
}

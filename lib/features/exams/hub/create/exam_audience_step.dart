// The "New exam" wizard, multi-course round (D-2463), drawn parts: the «الظهور» step, and the Settings step's "who can
// take it", "purpose", "when it starts" and the invitation option. Plain values only: the wizard owns the calls (the
// student search is a callback), so every widget here is pumped by the layout harness as it is.
library;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/hub/create/exam_audience.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_invite_file.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show SharedCourse;

const _gap = SizedBox(height: AppSpace.sm);

/// A labelled row of choice chips that wraps (never overflows at 320 px).
class _Choices<T> extends StatelessWidget {
  const _Choices({required this.label, required this.values, required this.value, required this.labelOf, required this.onPick, this.hint});
  final String label;
  final List<T> values;
  final T value;
  final String Function(T) labelOf;
  final ValueChanged<T> onPick;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(label, style: AppType.bodyStrong(context)),
      const SizedBox(height: AppSpace.xs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final v in values) AppChip(key: ValueKey('choice.$label.$v'), label: labelOf(v), selected: v == value, onTap: () async => onPick(v)),
      ]),
      if (hint != null) ...[
        const SizedBox(height: AppSpace.xs),
        Text(hint!, style: AppType.meta(context)),
      ],
    ]);
  }
}

/// A checkbox row of one course (the "some courses" list).
class _CourseCheck extends StatelessWidget {
  const _CourseCheck({required this.course, required this.checked, required this.onTap});
  final SharedCourse course;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        checked: checked,
        label: course.title,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.chip),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Row(children: [
              Checkbox(value: checked, onChanged: (_) => onTap()),
              Expanded(child: Text(course.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body(context))),
            ]),
          ),
        ),
      );
}

// ═══════════════════════════════════════ visibility ════════════════════════════════════════════════════════════

/// The «الظهور» step: in every chosen course, in some of them (a checklist), or in none of the course pages.
class CreateVisibilityBody extends StatelessWidget {
  const CreateVisibilityBody({super.key, required this.courses, required this.value, required this.shownIds, required this.onChanged, required this.onShown});
  final List<SharedCourse> courses;
  final ExamVisibility value;
  final Set<int> shownIds;
  final ValueChanged<ExamVisibility> onChanged;
  final ValueChanged<Set<int>> onShown;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final options = [ExamVisibility.all, if (courses.length > 1) ExamVisibility.some, ExamVisibility.none];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(t('يظهر الاختبار دائمًا في قسم «الاختبارات» لكل طالب مؤهل. اختر هل يظهر أيضًا داخل صفحات الدورات.',
          'The exam always shows in the Exams section of every eligible student. Choose whether it also shows inside the course pages.'),
          style: AppType.meta(context)),
      _gap,
      for (final v in options) ...[
        AppTile(
          key: ValueKey('visibility.${v.name}'),
          icon: switch (v) {
            ExamVisibility.all => Icons.visibility_outlined,
            ExamVisibility.some => Icons.checklist_rounded,
            ExamVisibility.none => Icons.visibility_off_outlined,
          },
          title: visibilityLabel(v),
          subtitle: visibilityHint(v),
          trailing: Icon(v == value ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: v == value ? c.primary : c.textLight),
          onTap: () => onChanged(v),
        ),
        const SizedBox(height: AppSpace.xs),
      ],
      if (value == ExamVisibility.some) ...[
        _gap,
        for (final course in courses)
          _CourseCheck(
            course: course,
            checked: shownIds.contains(course.id),
            onTap: () => onShown(shownIds.contains(course.id) ? ({...shownIds}..remove(course.id)) : {...shownIds, course.id}),
          ),
        if (shownIds.isEmpty) Text(t('اختر دورة وحدة على الأقل', 'Pick at least one course'), style: AppType.meta(context).copyWith(color: c.danger)),
      ],
    ]);
  }
}

// ═══════════════════════════════════════ who can take it ═══════════════════════════════════════════════════════

/// "Who can take it": every student of the chosen courses, one course, a group of a course, or specific students (a
/// search by name, email, phone or @username over the chosen courses' rosters, and, with [guestsOn], emails of people
/// without an account).
class AudiencePicker extends StatefulWidget {
  const AudiencePicker({
    super.key,
    required this.audience,
    required this.courses,
    required this.onChanged,
    required this.search,
    this.groups,
    this.guestsOn = false,
    this.studentsOnly = false,
    this.pickFile,
  });

  final ExamAudience audience;
  final List<SharedCourse> courses;

  /// Something changed in [audience] (it is edited in place).
  final VoidCallback onChanged;

  /// The chosen courses' students matching a query.
  final Future<List<AudienceStudent>> Function(String q) search;

  /// The groups of [ExamAudience.courseId]: (number, label); null = loading.
  final List<(int, String)>? groups;
  final bool guestsOn;

  /// The hub's «إضافة طلاب»: only the people part (no "who can take it" choice).
  final bool studentsOnly;

  /// The bytes of the file the teacher picked for «استيراد من ملف» (null = nothing picked); tests pass their own.
  final Future<Uint8List?> Function()? pickFile;

  @override
  State<AudiencePicker> createState() => _AudiencePickerState();
}

class _AudiencePickerState extends State<AudiencePicker> {
  final _email = TextEditingController();
  List<AudienceStudent> _found = const [];
  bool _searching = false;
  String _q = '';
  String? _emailError;
  bool _importing = false;

  /// A long imported list shows its first addresses and a count: hundreds of chips are not a list anyone reads.
  static const _shownEmails = 12;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _find(String q) async {
    _q = q.trim();
    if (_q.isEmpty) return setState(() => _found = const []);
    setState(() => _searching = true);
    final asked = _q;
    final got = await widget.search(asked);
    if (!mounted || asked != _q) return;
    setState(() {
      _found = got;
      _searching = false;
    });
  }

  static Future<Uint8List?> _pickFromDevice() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: kInviteFileExtensions);
    return f == null ? null : await f.readAsBytes();
  }

  /// «استيراد من ملف»: read the file, show what it holds, add the valid addresses once the teacher agrees.
  Future<void> _import() async {
    setState(() {
      _importing = true;
      _emailError = null;
    });
    InviteFile? file;
    String? error;
    try {
      final bytes = await (widget.pickFile ?? _pickFromDevice)();
      if (bytes != null) file = readInviteFile(bytes, existing: widget.audience.emails);
    } on InviteFileError catch (e) {
      error = inviteFileErrorText(e.code);
    } catch (_) {
      error = inviteFileErrorText('not_a_sheet');
    }
    if (!mounted) return;
    setState(() {
      _importing = false;
      _emailError = error;
    });
    if (file == null) return;
    final ok = await showAppDialog<bool>(
      context,
      title: t('عناوين الملف', 'The addresses of the file'),
      icon: Icons.upload_file_rounded,
      body: InviteFilePreview(file: file),
      actions: [
        Builder(builder: (ctx) => AppButton.ghost(label: t('إلغاء', 'Cancel'), onPressed: () async => Navigator.pop(ctx, false))),
        if (file.valid.isNotEmpty)
          Builder(
            builder: (ctx) => AppButton.primary(key: const ValueKey('audience.import.add'), label: t('أضف العناوين', 'Add the addresses'), onPressed: () async => Navigator.pop(ctx, true)),
          ),
      ],
    );
    if (ok != true || !mounted) return;
    final a = widget.audience;
    a.emails.addAll(file.valid.where((e) => !a.emails.contains(e)));
    setState(() {});
    widget.onChanged();
  }

  void _addEmail() {
    final v = _email.text.trim().toLowerCase();
    if (!looksLikeEmail(v)) return setState(() => _emailError = t('اكتب بريد إلكتروني صحيح', 'Type a valid email'));
    final a = widget.audience;
    if (!a.emails.contains(v)) a.emails.add(v);
    _email.clear();
    setState(() => _emailError = null);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final a = w.audience;
    final c = context.colors;
    final kinds = [AudienceKind.all, if (w.courses.length > 1) AudienceKind.course, AudienceKind.group, AudienceKind.students];
    void pick(AudienceKind k) {
      a.kind = k;
      if ((k == AudienceKind.course || k == AudienceKind.group) && a.courseId == null && w.courses.isNotEmpty) a.courseId = w.courses.first.id;
      w.onChanged();
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!w.studentsOnly) _Choices<AudienceKind>(label: t('من يؤدي الاختبار؟', 'Who can take it?'), values: kinds, value: a.kind, labelOf: audienceLabel, onPick: pick),
      if ((a.kind == AudienceKind.course || a.kind == AudienceKind.group) && w.courses.length > 1) ...[
        _gap,
        AppDropdown<int>(
          key: const ValueKey('audience.course'),
          value: w.courses.any((x) => x.id == a.courseId) ? a.courseId : null,
          decoration: InputDecoration(labelText: t('الدورة', 'Course'), prefixIcon: const Icon(Icons.menu_book_outlined)),
          items: [for (final x in w.courses) DropdownMenuItem(value: x.id, child: Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis))],
          onChanged: (v) {
            a.courseId = v;
            a.groupNo = null;
            a.groupLabel = null;
            w.onChanged();
          },
        ),
      ],
      if (a.kind == AudienceKind.group) ...[
        _gap,
        if (w.groups == null)
          const AppListSkeleton(items: 1, padding: EdgeInsets.zero)
        else if (w.groups!.isEmpty)
          Text(t('ما فيه مجموعات في هذه الدورة للحين. أنشئها من صفحة الدورة.', 'This course has no groups yet. Create them from the course page.'), style: AppType.meta(context))
        else
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final (no, label) in w.groups!)
              AppChip(
                key: ValueKey('audience.group.$no'),
                label: label,
                selected: a.groupNo == no,
                onTap: () async {
                  a.groupNo = no;
                  a.groupLabel = label;
                  w.onChanged();
                },
              ),
          ]),
      ],
      if (a.kind == AudienceKind.students) ...[
        if (!w.studentsOnly) _gap,
        AppSearchField(key: const ValueKey('audience.search'), hint: t('ابحث بالاسم أو البريد أو الهاتف أو @اسم المستخدم', 'Search by name, email, phone or @username'), dense: true, onChanged: _find),
        if (_searching) const Padding(padding: EdgeInsets.only(top: AppSpace.xs), child: LinearProgressIndicator(minHeight: 2)),
        for (final s in _found.where((s) => !a.students.contains(s)).take(8))
          InkWell(
            key: ValueKey('audience.found.${s.id}'),
            onTap: () {
              a.students.add(s);
              w.onChanged();
              setState(() {});
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Row(children: [
                Icon(Icons.person_add_alt_1_outlined, size: AppIconSize.sm, color: c.primary),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body(context)),
                    if (s.hint != null && s.hint!.isNotEmpty) Text(s.hint!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  ]),
                ),
              ]),
            ),
          ),
        if (_q.isNotEmpty && !_searching && _found.isEmpty)
          Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: Text(t('ما فيه طالب بهذا الوصف في الدورات المختارة', 'No student of the chosen courses matches'), style: AppType.meta(context))),
        if (w.guestsOn) ...[
          _gap,
          AppField(
            key: const ValueKey('audience.email'),
            controller: _email,
            label: t('ادعُ شخص ما عنده حساب', 'Invite someone without an account'),
            hint: 'name@example.com',
            keyboard: TextInputType.emailAddress,
            ltr: true,
            errorText: _emailError,
            onSubmitted: (_) => _addEmail(),
            suffix: IconButton(tooltip: t('إضافة', 'Add'), icon: const Icon(Icons.add_rounded), onPressed: _addEmail),
          ),
          const SizedBox(height: AppSpace.xs),
          AppButton.secondary(
            key: const ValueKey('audience.import'),
            label: t('استيراد من ملف', 'Import from a file'),
            icon: Icons.upload_file_rounded,
            expand: true,
            busy: _importing,
            onPressed: _importing ? null : _import,
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(t('ملف Excel أو CSV فيه عمود واحد من عناوين البريد، وصف العنوان اختياري.', 'An Excel or CSV file with one column of e-mail addresses; a header row is optional.'), style: AppType.meta(context)),
        ],
        if (a.students.isNotEmpty || a.emails.isNotEmpty) ...[
          _gap,
          Text(audienceStudentsCount(a.students.length + a.emails.length), style: AppType.meta(context).copyWith(color: c.primary)),
          const SizedBox(height: AppSpace.xs),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final s in a.students) _Person(label: s.name, onRemove: () => _remove(() => a.students.remove(s))),
            for (final e in a.emails.take(_shownEmails)) _Person(label: e, guest: true, onRemove: () => _remove(() => a.emails.remove(e))),
          ]),
          if (a.emails.length > _shownEmails) ...[
            const SizedBox(height: AppSpace.xs),
            Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(moreAddressesText(a.emails.length - _shownEmails), key: const ValueKey('audience.more'), style: AppType.meta(context)),
              AppButton.ghost(label: t('إزالة كل العناوين', 'Remove every address'), size: AppButtonSize.sm, onPressed: () async => _remove(a.emails.clear)),
            ]),
          ],
        ],
        const SizedBox(height: AppSpace.xs),
        Text(t('تصل كلَّ واحد منهم دعوة بالبريد وإشعار في التطبيق عند النشر، ويمكنك إضافة غيرهم لاحقًا.',
            'Each of them gets an email invitation and an in-app notification on publish; you can add more later.'),
            style: AppType.meta(context)),
      ],
    ]);
  }

  void _remove(void Function() fn) {
    fn();
    widget.onChanged();
    setState(() {});
  }
}

/// What a picked file holds, before it is added: the counts, then the first cells that are not an address.
class InviteFilePreview extends StatelessWidget {
  const InviteFilePreview({super.key, required this.file});
  final InviteFile file;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lines = inviteFileSummary(file);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(lines.first, style: AppType.body(context).copyWith(color: file.valid.isEmpty ? c.danger : c.textDark)),
      for (final l in lines.skip(1)) Padding(padding: const EdgeInsets.only(top: AppSpace.xxs), child: Text(l, style: AppType.meta(context))),
      if (file.invalid.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        for (final bad in file.invalid.take(5))
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(bad, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.danger)),
          ),
      ],
      const SizedBox(height: AppSpace.sm),
      Text(
          t('اللي له حساب ينضاف به، واللي ما له حساب توصله دعوة يؤدي فيها الاختبار من غير تسجيل.',
              'Someone with an account is added by it; someone without one gets an invitation and takes the exam without signing up.'),
          style: AppType.meta(context)),
    ]);
  }
}

/// One picked person: the name (or the guest's email) and a remove button.
class _Person extends StatelessWidget {
  const _Person({required this.label, required this.onRemove, this.guest = false});
  final String label;
  final VoidCallback onRemove;
  final bool guest;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 260),
      child: Container(
        padding: const EdgeInsetsDirectional.only(start: AppSpace.sm, end: AppSpace.xxs),
        decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(AppRadius.chip)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(guest ? Icons.mail_outline_rounded : Icons.person_outline_rounded, size: AppIconSize.sm, color: c.primary),
          const SizedBox(width: AppSpace.xxs),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textDark))),
          IconButton(tooltip: t('إزالة', 'Remove'), visualDensity: VisualDensity.compact, icon: Icon(Icons.close_rounded, size: AppIconSize.sm, color: c.textMedium), onPressed: onRemove),
        ]),
      ),
    );
  }
}

// ═══════════════════════════════════════ purpose ═══════════════════════════════════════════════════════════════

/// «الغرض»: none, the course's entry exam (the course stays locked until a pass), or its final exam (which asks «هل
/// يُمنح الطالب شهادة؟» and then shows [certificatePicker]).
class PurposePicker extends StatelessWidget {
  const PurposePicker({
    super.key,
    required this.value,
    required this.onChanged,
    required this.shared,
    this.entryOn = true,
    this.entryReason,
    this.certOn = true,
    this.giveCertificate = false,
    this.onGiveCertificate,
    this.certificatePicker,
  });

  final ExamPurpose value;
  final ValueChanged<ExamPurpose> onChanged;
  final bool shared;

  /// `course.entry_exam` is on; [entryReason] (a paper exam) disables the choice and says why.
  final bool entryOn;
  final String? entryReason;

  /// `exam.certificate_link` is on.
  final bool certOn;
  final bool giveCertificate;
  final ValueChanged<bool>? onGiveCertificate;
  final Widget? certificatePicker;

  @override
  Widget build(BuildContext context) {
    final values = [ExamPurpose.none, if (entryOn && entryReason == null) ExamPurpose.entry, ExamPurpose.finalExam];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Choices<ExamPurpose>(
        label: t('الغرض', 'Purpose'),
        values: values,
        value: values.contains(value) ? value : ExamPurpose.none,
        labelOf: purposeLabel,
        onPick: onChanged,
        hint: purposeHint(value, shared: shared),
      ),
      if (entryOn && entryReason != null) ...[
        const SizedBox(height: AppSpace.xs),
        Text(entryReason!, key: const ValueKey('purpose.entry_reason'), style: AppType.meta(context)),
      ],
      if (value == ExamPurpose.finalExam && certOn) ...[
        _gap,
        _Choices<bool>(
          label: t('هل يُمنح الطالب شهادة؟', 'Does the student get a certificate?'),
          values: const [true, false],
          value: giveCertificate,
          labelOf: (v) => v ? t('نعم', 'Yes') : t('لا', 'No'),
          onPick: (v) => onGiveCertificate?.call(v),
        ),
        if (giveCertificate && certificatePicker != null) ...[_gap, certificatePicker!],
      ],
    ]);
  }
}

// ═══════════════════════════════════════ when it starts ════════════════════════════════════════════════════════

/// «متى يبدأ؟»: now, or at a set time (the start and end fields are the settings panel's own, below this).
class StartWhenPicker extends StatelessWidget {
  const StartWhenPicker({super.key, required this.scheduled, required this.onChanged});
  final bool scheduled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => _Choices<bool>(
        label: t('متى يبدأ؟', 'When does it start?'),
        values: const [false, true],
        value: scheduled,
        labelOf: (v) => v ? t('موعد محدد', 'At a set time') : t('الآن', 'Now'),
        onPick: onChanged,
        hint: scheduled
            ? t('حدّد البداية والنهاية في «يُفتح» و«يُغلق» أدناه', 'Set the start and the end in "Opens" and "Closes" below')
            : t('يُفتح أول ما تنشره', 'It opens as soon as it is published'),
      );
}

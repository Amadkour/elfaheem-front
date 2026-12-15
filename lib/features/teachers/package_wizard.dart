// lib/features/teachers/package_wizard.dart — an approved teacher's packages (CONTRACT.md §2 + Corrections v2 C3;
// D-1625 .. D-1628).
//
//   PackageWizardPage    five steps with sensible defaults: Basics (subject: only the teacher's VERIFIED specialties,
//                        title, description, goal, level, delivery + the area / address / agreed with the
//                        student, and "show my phone") → Cover (picked, cropped 16:9, shown;
//                        sent after the save: POST /packages/{id}/cover needs the id) → Outline (the length in weeks
//                        and the parts with their points: add, reorder, remove, the server's limits) → Schedule
//                        (sessions, minutes, start date, the recurrence slot) → Price & seats (price, currency,
//                        discount, max students, overbooking none / allow (+ a limit, blank = none) / waiting list);
//                        the live summary beside the form on wide windows, under it on phones. Save = POST /packages
//                        (a draft) or PUT /packages/{id} (the whole object). V5 T4 review (plan decisions 11 – 13):
//                        the primary action is "Save and send for review" (POST /packages/{id}/submit) until the
//                        super admin approves; an approved package's save waits as changes (the live copy stays,
//                        said in a banner); the review switched off (`packages.review`) = "Save and publish" as
//                        before (POST /packages/{id}/status {published}). Once anyone joined, the sessions, schedule
//                        and start date are read only (the server's `package_locked`).
//   PackageWizardForm    the plain-values form (test/ui/teachers_layout_test.dart)
//   PackageOutlineEditor the outline's parts and points (plain values: edits the list in place)
//   MyPackagesSection    the teacher's list: Edit, Send for review, Duplicate, Publish / Pause / Resume, Close, Roster
//
// The recurrence slot: [RecurrenceSlotBuilder], by default the shared RecurrencePicker (D-1570). A test can pass
// [packageRecurrencePlaceholder], which edits nothing.
library;

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_image_cropper.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/hubs/packages_hub.dart' show packagesPhoneOff;
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_picker.dart' show RecurrencePicker;
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show RecurrenceRule;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';

/// The package's repeat rule after the start date changes to [day] (D-1642): the series follows the rule's
/// `start_date`, so the two must agree. No rule (or an unreadable one) → [schedule] unchanged.
Map<String, dynamic>? packageScheduleStartingOn(Map<String, dynamic>? schedule, DateTime day) =>
    RecurrenceRule.fromJson(schedule)?.startingOn(day).toJson() ?? schedule;

/// The package's repeat rule kept in step with its numbers (D-1647): it ends after [sessionsCount] dates (the
/// server sets `count` the same way, contract C6), and each date lasts [sessionMinutes] from its start time, so a
/// changed length moves the end. An any-time rule keeps no clock. No rule (or an unreadable one) → unchanged.
Map<String, dynamic>? packageScheduleSynced(Map<String, dynamic>? schedule, {required int sessionsCount, required int sessionMinutes}) {
  final r = RecurrenceRule.fromJson(schedule);
  if (r == null) return schedule;
  final start = r.startTime;
  final timed = !r.allDay && start != null && sessionMinutes > 0;
  return r
      .copyWith(
        count: sessionsCount > 0 ? sessionsCount : null,
        clearCount: sessionsCount <= 0,
        clearEnd: true,
        endTime: timed ? (start + sessionMinutes) % 1440 : null,
      )
      .toJson();
}

/// How far a locked field fades (the disabled buttons' look, as the Repeat section's).
const double kPackageLockedOpacity = 0.45;

/// The schedule step's recurrence editor: (context, the rule or null, set it).
typedef RecurrenceSlotBuilder = Widget Function(
    BuildContext context, Map<String, dynamic>? rule, ValueChanged<Map<String, dynamic>?> onChanged);

/// The default slot: says what happens and edits nothing.
Widget packageRecurrencePlaceholder(BuildContext context, Map<String, dynamic>? rule, ValueChanged<Map<String, dynamic>?> onChanged) {
  final c = context.colors;
  return AppCard(
    key: const ValueKey('package.recurrence.placeholder'),
    child: Row(children: [
      Icon(Icons.event_repeat_rounded, color: c.textMedium, size: AppIconSize.lg),
      const SizedBox(width: AppSpace.sm),
      Expanded(
        child: Text(
          rule == null
              ? t('التكرار الأسبوعي يُضبط قريباً من هنا. حتى ذلك الحين تتفق على المواعيد مع طلابك.',
                  'A weekly repeat is set here soon. Until then you agree the times with your students.')
              : t('للباقة جدول محفوظ.', 'The package has a saved schedule.'),
          style: AppType.body(context).copyWith(color: c.textMedium),
        ),
      ),
    ]),
  );
}

String packageStepTitle(PackageStep s) => switch (s) {
      PackageStep.basics => t('الأساسيات', 'Basics'),
      PackageStep.cover => t('الغلاف', 'Cover'),
      PackageStep.outline => t('المحتوى', 'Outline'),
      PackageStep.schedule => t('الجدول', 'Schedule'),
      PackageStep.price => t('السعر والمقاعد', 'Price & seats'),
    };

/// What the wizard's primary button does for a package (null = a new one).
enum PackageSaveAction {
  /// the review is off: save, then publish (as before V5)
  publish,

  /// save only (already published with the review off, or waiting for review)
  save,

  /// save, then send for review (a draft or a rejected package)
  submit,

  /// an approved package: the save waits for approval as changes
  saveForApproval,
}

PackageSaveAction packageSaveAction(TeacherPackage? p, {required bool reviewOn}) {
  if (!reviewOn) return p?.status == 'published' ? PackageSaveAction.save : PackageSaveAction.publish;
  if (p == null) return PackageSaveAction.submit;
  return switch (packageReviewState(p)) {
    PackageReviewState.pending => PackageSaveAction.save,
    PackageReviewState.approved => PackageSaveAction.saveForApproval,
    _ => PackageSaveAction.submit,
  };
}

String packageSaveActionLabel(PackageSaveAction a, {bool resubmit = false}) => switch (a) {
      PackageSaveAction.publish => t('احفظ وانشر', 'Save and publish'),
      PackageSaveAction.save => t('احفظ', 'Save'),
      PackageSaveAction.submit => resubmit ? t('احفظ وأعد الإرسال للمراجعة', 'Save and resubmit for review') : t('احفظ وأرسل للمراجعة', 'Save and send for review'),
      PackageSaveAction.saveForApproval => t('احفظ التعديلات للموافقة', 'Save the changes for approval'),
    };

/// The specialties a teacher may make packages in: the verified ones (V5), else (a card approved before V5, whose
/// `verified_specialties` is null) every subject on the card, as the server reads it (require_specialty).
List<String> teacherPackageSubjects(TeacherProfile p) => p.verified.isNotEmpty ? [for (final b in p.verified) b.key] : p.subjects;

/// The subjects the picker offers: the teacher's verified specialties, plus the package's own subject when it is
/// already one outside them (so an older package still shows what it is).
List<String> packageSubjectChoices(List<String> verified, String? current) => [
      ...verified,
      if (current != null && current.isNotEmpty && !verified.contains(current)) current,
    ];

class PackageWizardPage extends StatefulWidget {
  const PackageWizardPage({super.key, this.api, this.initial, this.subjects = const [], this.recurrenceSlot, this.initialStep = PackageStep.basics});

  final TeachersApi? api;

  /// null = a new package.
  final TeacherPackage? initial;

  /// The teacher's VERIFIED specialties (the first is the default; only these may be picked, the server answers 403
  /// `specialty_not_verified` otherwise).
  final List<String> subjects;
  final RecurrenceSlotBuilder? recurrenceSlot;
  final PackageStep initialStep;

  @override
  State<PackageWizardPage> createState() => _PackageWizardPageState();
}

class _PackageWizardPageState extends State<PackageWizardPage> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  late final PackageDraft _d = widget.initial == null ? PackageDraft.defaults(subjects: widget.subjects) : PackageDraft.of(widget.initial!);
  bool _busy = false;
  String? _error;

  /// The package as the server last answered (a failed cover or submit after a save edits this one, not a new copy).
  late TeacherPackage? _saved = widget.initial;

  bool get _locked => (widget.initial?.seatsTaken ?? 0) > 0;

  Future<void> _save({required bool publish}) async {
    final errs = packageDraftErrors(_d, locked: _locked);
    if (errs.isNotEmpty) {
      setState(() => _error = errs.values.first);
      return;
    }
    final reviewOn = !packagesReviewOff();
    final action = packageSaveAction(_saved, reviewOn: reviewOn);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = _saved?.id;
      var p = id == null ? await _api.createPackage(_d) : await _api.updatePackage(id, _d);
      _saved = p;
      if (_d.coverBytes != null) {
        p = await _api.uploadPackageCover(p.id, _d.coverBytes!, _d.coverName ?? 'cover.png');
        _saved = p;
        _d.coverBytes = null;
        _d.coverName = null;
        _d.coverUrl = p.pendingCoverUrl ?? p.coverUrl;
      }
      var done = t('حُفظت الباقة', 'The package is saved');
      if (publish) {
        switch (action) {
          case PackageSaveAction.publish:
            if (p.status != 'published') p = await _api.setPackageStatus(p.id, 'published');
            done = t('نُشرت الباقة', 'The package is published');
          case PackageSaveAction.submit:
            p = await _api.submitPackage(p.id);
            done = t('أُرسلت الباقة للمراجعة. نرسل لك إشعاراً عند اعتمادها.', 'The package was sent for review. We will let you know once it is approved.');
          case PackageSaveAction.saveForApproval:
            if (p.hasPendingChanges) done = t('حُفظت تعديلاتك وتنتظر الموافقة', 'Your changes are saved and wait for approval');
          case PackageSaveAction.save:
            break;
        }
        _saved = p;
      }
      if (!mounted) return;
      showAppNotice(done);
      Navigator.of(context).pop(p);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = teachersErrorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return T2Scope(
      child: BasePage(
      appBar: AppHeader(title: widget.initial == null ? t('باقة جديدة', 'New package') : t('تعديل الباقة', 'Edit the package')),
      child: SafeArea(
        child: PackageWizardForm(
          draft: _d,
          package: _saved,
          subjects: widget.subjects,
          reviewOn: !packagesReviewOff(),
          locked: _locked,
          busy: _busy,
          error: _error,
          recurrenceSlot: widget.recurrenceSlot,
          initialStep: widget.initialStep,
          areas: TeacherAreas.platform,
          onSave: _save,
        ),
      ),
      ),
    );
  }
}

/// The wizard over a [PackageDraft] it edits in place.
class PackageWizardForm extends StatefulWidget {
  const PackageWizardForm({
    super.key,
    required this.draft,
    required this.onSave,
    this.locked = false,
    this.busy = false,
    this.error,
    this.recurrenceSlot,
    this.package,
    this.subjects = kTeacherSubjects,
    this.reviewOn = true,
    this.initialStep = PackageStep.basics,
    this.today,
    this.onPickCover,
    this.areas,
  });

  /// Where the area picker reads from (the page gives the platform country's); null = no area field.
  final Future<TeacherAreas> Function()? areas;

  final PackageDraft draft;

  /// [publish] = the primary action ([packageSaveAction]: send for review, or publish with the review off).
  final void Function({required bool publish}) onSave;
  final bool locked, busy;

  /// The saved package (null = a new one): its review state picks the primary action and draws the banners.
  final TeacherPackage? package;

  /// The verified specialties the subject picker offers.
  final List<String> subjects;
  final bool reviewOn;

  /// Picks and crops a cover (default: the file picker, then the 16:9 cropper); null = cancelled.
  final Future<({Uint8List bytes, String name})?> Function(BuildContext context)? onPickCover;
  final String? error;
  final RecurrenceSlotBuilder? recurrenceSlot;
  final PackageStep initialStep;
  final DateTime? today;

  @override
  State<PackageWizardForm> createState() => _PackageWizardFormState();
}

/// The default cover pick: an image file, its kind checked, then cropped 16:9 (no transparency: covers are photos).
Future<({Uint8List bytes, String name})?> pickPackageCover(BuildContext context) async {
  final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: kPackageCoverExtensions);
  if (f == null || !context.mounted) return null;
  final raw = await f.readAsBytes();
  if (!context.mounted) return null;
  final kind = packageCoverPickError(f.name, raw.isEmpty ? 0 : 1);
  if (kind != null) {
    showAppNotice(kind, error: true);
    return null;
  }
  final out = await cropImageWithName(context, raw, f.name, shape: CropShape.wide, allowBackground: false, allowTransparent: false);
  if (out == null) return null;
  final err = packageCoverPickError(out.name, out.bytes.length);
  if (err != null) {
    showAppNotice(err, error: true);
    return null;
  }
  return out;
}

class _PackageWizardFormState extends State<PackageWizardForm> {
  PackageDraft get _d => widget.draft;
  late PackageStep _step = widget.initialStep;
  Map<String, String> _errs = const {};
  late final _title = TextEditingController(text: _d.title);
  late final _desc = TextEditingController(text: _d.description);
  late final _goal = TextEditingController(text: _d.goal);
  late final _location = TextEditingController(text: _d.location);

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _goal.dispose();
    _location.dispose();
    super.dispose();
  }

  void _set(VoidCallback f) => setState(() {
        f();
        if (_errs.isNotEmpty) _errs = packageStepErrors(_step, _d, today: widget.today, locked: widget.locked);
      });

  void _goTo(int i) {
    if (i > _step.index) {
      for (var s = 0; s < i; s++) {
        final e = packageStepErrors(PackageStep.values[s], _d, today: widget.today, locked: widget.locked);
        if (e.isNotEmpty) {
          setState(() {
            _step = PackageStep.values[s];
            _errs = e;
          });
          return;
        }
      }
    }
    setState(() {
      _errs = const {};
      _step = PackageStep.values[i];
    });
  }

  void _save(bool publish) {
    final all = packageDraftErrors(_d, today: widget.today, locked: widget.locked);
    if (all.isNotEmpty) {
      for (final s in PackageStep.values) {
        final e = packageStepErrors(s, _d, today: widget.today, locked: widget.locked);
        if (e.isNotEmpty) {
          setState(() {
            _step = s;
            _errs = e;
          });
          return;
        }
      }
    }
    widget.onSave(publish: publish);
  }

  Future<void> _pickDate() async {
    final now = widget.today ?? DateTime.now();
    final first = DateTime(now.year, now.month, now.day);
    final init = _d.startDate == null || _d.startDate!.isBefore(first) ? first : _d.startDate!;
    final picked = await showDatePicker(context: context, initialDate: init, firstDate: first, lastDate: DateTime(now.year + 2, 12, 31));
    if (picked != null && mounted) {
      _set(() {
        _d.startDate = picked;
        _d.schedule = packageScheduleStartingOn(_d.schedule, picked);
      });
    }
  }

  Widget _gap() => const SizedBox(height: AppSpace.md);

  Widget _basics(BuildContext context) {
    final c = context.colors;
    final choices = packageSubjectChoices(widget.subjects, _d.subject);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (choices.isEmpty) ...[
          AppBanner(
            key: const ValueKey('package.subject.none'),
            icon: Icons.verified_outlined,
            color: c.warning,
            text: t('لا تخصص معتمد في ملفك بعد. تُنشأ الباقات في التخصصات التي اعتمدتها المنصة.',
                'Your profile has no verified specialty yet. Packages are made in the specialties the platform verified.'),
          ),
          _gap(),
        ],
        TeaGrid(min: 220, gap: AppSpace.md, children: [
        AppDropdown<String>(
          key: const ValueKey('package.subject'),
          decoration: InputDecoration(
            labelText: t('المادة (من تخصصاتك المعتمدة)', 'Subject (your verified specialties)'),
            errorText: _errs['subject'],
          ),
          value: choices.contains(_d.subject) ? _d.subject : null,
          items: [for (final s in choices) DropdownMenuItem(value: s, child: Text(teacherSubjectLabel(s), overflow: TextOverflow.ellipsis))],
          onChanged: (v) => _set(() => _d.subject = v),
        ),
        AppDropdown<String>(
          key: const ValueKey('package.level'),
          decoration: InputDecoration(labelText: t('المستوى', 'Level')),
          value: kPackageLevels.contains(_d.level) ? _d.level : null,
          items: [for (final l in kPackageLevels) DropdownMenuItem(value: l, child: Text(packageLevelLabel(l), overflow: TextOverflow.ellipsis))],
          onChanged: (v) => _set(() => _d.level = v ?? _d.level),
        ),
        ]),
        _gap(),
        AppField(
          key: const ValueKey('package.title'),
          controller: _title,
          label: t('العنوان', 'Title'),
          hint: t('مثال: حفظ جزء عمّ في 8 أسابيع', 'e.g. Memorise Juz Amma in 8 weeks'),
          required: true,
          maxLength: 200,
          errorText: _errs['title'],
          onChanged: (v) => _set(() => _d.title = v),
        ),
        const SizedBox(height: AppSpace.sm),
        AppField(
          key: const ValueKey('package.description'),
          controller: _desc,
          label: t('الوصف', 'Description'),
          hint: t('ماذا يحدث في الجلسات ولمن تناسب', 'What happens in the sessions and who it suits'),
          maxLines: 4,
          maxLength: 4000,
          errorText: _errs['description'],
          onChanged: (v) => _set(() => _d.description = v),
        ),
        const SizedBox(height: AppSpace.sm),
        AppField(
          key: const ValueKey('package.goal'),
          controller: _goal,
          label: t('الهدف', 'Goal'),
          hint: t('ما سيصل إليه الطالب في النهاية', 'Where the student gets to by the end'),
          maxLength: 300,
          onChanged: (v) => _set(() => _d.goal = v),
        ),
        const SizedBox(height: AppSpace.sm),
        TeaLabeled(
          t('طريقة التدريس', 'How you teach it'),
          AppTabs(
            key: const ValueKey('package.delivery'),
            expand: true,
            items: [for (final d in kPackageDeliveries) AppTabItem(packageDeliveryLabel(d))],
            index: kPackageDeliveries.indexOf(_d.delivery),
            onChanged: (i) => _set(() => _d.delivery = kPackageDeliveries[i]),
          ),
        ),
        if (_d.needsLocation) ...[
          _gap(),
          AppFieldLabel('u6_wz_place'.tr, required: true),
          Text('u6_wz_place_sub'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
          const SizedBox(height: AppSpace.sm),
          TeaGrid(min: 220, gap: AppSpace.md, children: [
            if (widget.areas != null)
              TeacherAreaField(
                key: const ValueKey('package.area'),
                areas: widget.areas!,
                label: 'u6_area_wz'.tr,
                value: _d.area,
                onChanged: (a) => _set(() => _d.area = a),
              ),
            AppField(
              key: const ValueKey('package.location'),
              controller: _location,
              label: 'u6_wz_address'.tr,
              hint: t('المسجد أو المركز والحي', 'The mosque or centre and the area'),
              icon: Icons.place_rounded,
              maxLength: 300,
              onChanged: (v) => _set(() => _d.location = v),
            ),
          ]),
          const SizedBox(height: AppSpace.xs),
          AppSwitchTile(
            key: const ValueKey('package.arrange'),
            icon: Icons.handshake_outlined,
            title: 'u6_wz_arrange'.tr,
            subtitle: 'u6_wz_arrange_sub'.tr,
            value: _d.arrangeWithStudent,
            onChanged: (v) => _set(() => _d.arrangeWithStudent = v),
          ),
          if (_errs['location'] != null) Text(_errs['location']!, key: const ValueKey('package.place.error'), style: AppType.meta(context).copyWith(color: c.danger)),
        ],
        if (!packagesPhoneOff()) ...[
          const SizedBox(height: AppSpace.xs),
          AppSwitchTile(
            key: const ValueKey('package.phone'),
            icon: Icons.phone_outlined,
            title: 'u6_wz_phone'.tr,
            // who sees it, by the server's own rule (POST /packages/{id}/contact)
            subtitle: (_d.needsLocation ? 'u6_wz_phone_open' : 'u6_wz_phone_seat').tr,
            value: _d.showPhone,
            onChanged: (v) => _set(() => _d.showPhone = v),
          ),
        ],
      ]);
  }

  bool _picking = false;

  Future<void> _pickCover() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final out = await (widget.onPickCover ?? pickPackageCover)(context);
      if (out != null && mounted) {
        _set(() {
          _d.coverBytes = out.bytes;
          _d.coverName = out.name;
        });
      }
    } catch (e) {
      showAppNotice(teachersErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Widget _cover(BuildContext context) {
    final c = context.colors;
    final waiting = _d.coverBytes == null && widget.package?.pendingCoverUrl != null;
    final has = _d.coverBytes != null || (_d.coverUrl ?? '').isNotEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Semantics(
        image: true,
        label: has ? t('غلاف الباقة', 'The package cover') : t('لا غلاف بعد', 'No cover yet'),
        child: PackageCoverImage(key: const ValueKey('package.cover.preview'), url: _d.coverUrl, bytes: _d.coverBytes, subject: _d.subject),
      ),
      const SizedBox(height: AppSpace.xs),
      Text(
        _d.coverBytes != null
            ? t('صورة جديدة: تُرفع عند الحفظ.', 'A new image: it is uploaded when you save.')
            : waiting
                ? t('هذا الغلاف بانتظار موافقة الإدارة؛ يرى الطلاب الغلاف المعتمد حتى ذلك الحين.',
                    'This cover waits for approval; students see the approved cover until then.')
                : t('صورة عريضة (16:9) بصيغة JPG أو PNG أو WEBP، حتى 5 ميجابايت. تظهر في بطاقة الباقة.',
                    'A wide image (16:9), JPG, PNG or WEBP, up to 5 MB. It shows on the package card.'),
        style: AppType.meta(context).copyWith(color: waiting ? c.warning : c.textMedium),
      ),
      if (_errs['cover'] != null) ...[
        const SizedBox(height: AppSpace.xxs),
        Text(_errs['cover']!, style: AppType.meta(context).copyWith(color: c.danger)),
      ],
      const SizedBox(height: AppSpace.sm),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppButton.secondary(
          key: const ValueKey('package.cover.pick'),
          label: has ? t('غيّر الصورة', 'Change the image') : t('اختر صورة', 'Choose an image'),
          icon: Icons.add_photo_alternate_outlined,
          busy: _picking,
          onPressed: _picking || widget.busy ? null : _pickCover,
        ),
        if (_d.coverBytes != null)
          AppButton.ghost(
            key: const ValueKey('package.cover.undo'),
            label: t('تراجع عن الصورة الجديدة', 'Undo the new image'),
            icon: DirIcons.undo,
            onPressed: () => _set(() {
              _d.coverBytes = null;
              _d.coverName = null;
            }),
          ),
      ]),
    ]);
  }

  Widget _outline(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppNumberField(
        key: const ValueKey('package.weeks'),
        initialValue: _d.durationWeeks,
        label: t('المدة بالأسابيع (اختياري)', 'Length in weeks (optional)'),
        min: kPackageMinWeeks,
        max: kPackageMaxWeeks,
        helper: _errs['duration_weeks'],
        onChanged: (v) => _set(() => _d.durationWeeks = v?.toInt()),
      ),
      _gap(),
      AppFieldLabel(t('محتوى الباقة', 'What the package covers')),
      Text(
        t('قسّم الباقة إلى أجزاء، ولكل جزء نقاطه. يراها الطالب قبل أن ينضم.',
            'Split the package into parts, each with its points. Students see it before they join.'),
        style: AppType.meta(context).copyWith(color: c.textMedium),
      ),
      const SizedBox(height: AppSpace.sm),
      PackageOutlineEditor(key: const ValueKey('package.outline'), outline: _d.outline, onChanged: () => _set(() {})),
      if (_errs['outline'] != null) ...[
        const SizedBox(height: AppSpace.xxs),
        Text(_errs['outline']!, style: AppType.meta(context).copyWith(color: c.danger)),
      ],
    ]);
  }

  /// The shared Repeat section (D-1570). Its first date is the package's start date, and picking a first date in
  /// it moves the start date with it, so the two never disagree. The rule ends after `sessions_count` dates (the
  /// server's contract C6), so "Ends" reads "After 8 sessions", and a new rule's window is one session long
  /// (D-1647). Locked (someone joined): drawn disabled.
  Widget _pickerSlot(BuildContext context, Map<String, dynamic>? rule, ValueChanged<Map<String, dynamic>?> onChanged) {
    final s = _d.startDate ?? DateTime.now();
    final start = DateTime(s.year, s.month, s.day, 17);
    return RecurrencePicker(
      rule: RecurrenceRule.fromJson(rule),
      start: start,
      end: start.add(Duration(minutes: _d.sessionMinutes > 0 ? _d.sessionMinutes : 60)),
      fixedCount: _d.sessionsCount > 0 ? _d.sessionsCount : null,
      enabled: !widget.locked,
      label: t('التكرار', 'Repeat'),
      onChanged: (r) {
        if (r != null) _d.startDate = r.startDate;
        onChanged(r?.toJson());
      },
    );
  }

  /// The numbers changed: the rule follows them, unless it is locked (any schedule change is refused then).
  void _syncSchedule() {
    if (!widget.locked) {
      _d.schedule = packageScheduleSynced(_d.schedule, sessionsCount: _d.sessionsCount, sessionMinutes: _d.sessionMinutes);
    }
  }

  Widget _schedule(BuildContext context) {
    final c = context.colors;
    final slot = widget.recurrenceSlot ?? _pickerSlot;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (widget.locked) ...[
        AppBanner(
          icon: Icons.lock_outline_rounded,
          color: c.warning,
          text: t('انضم طلاب لهذه الباقة: عدد الجلسات والجدول وتاريخ البدء لا تتغير.',
              'Students have joined: the sessions, the schedule and the start date no longer change.'),
        ),
        _gap(),
      ],
      // locked: the numbers fade like the Repeat section below, matching the banner (QA S5)
      Opacity(
        opacity: widget.locked ? kPackageLockedOpacity : 1,
        child: TeaGrid(min: 200, gap: AppSpace.md, children: [
          AppNumberField(
            key: const ValueKey('package.sessions'),
            initialValue: _d.sessionsCount,
            label: t('عدد الجلسات', 'Number of sessions'),
            min: 1,
            max: 200,
            required: true,
            enabled: !widget.locked,
            helper: _errs['sessions_count'],
            onChanged: (v) => _set(() {
              _d.sessionsCount = (v ?? 0).toInt();
              _syncSchedule();
            }),
          ),
          AppNumberField(
            key: const ValueKey('package.minutes'),
            initialValue: _d.sessionMinutes,
            label: t('مدة الجلسة بالدقائق', 'Minutes per session'),
            min: 15,
            max: 240,
            step: 15,
            required: true,
            enabled: !widget.locked,
            helper: _errs['session_minutes'],
            onChanged: (v) => _set(() {
              _d.sessionMinutes = (v ?? 0).toInt();
              _syncSchedule();
            }),
          ),
        ]),
      ),
      _gap(),
      TeaPick(
        key: const ValueKey('package.start'),
        label: t('تبدأ', 'Starts'),
        value: _d.startDate == null ? '' : packageDayLabel(_d.startDate!),
        hint: t('اختر التاريخ', 'Choose the date'),
        icon: Icons.calendar_today_outlined,
        onTap: widget.locked ? null : _pickDate,
      ),
      if (_errs['start_date'] != null) ...[
        const SizedBox(height: AppSpace.xxs),
        Text(_errs['start_date']!, style: AppType.meta(context).copyWith(color: c.danger)),
      ],
      _gap(),
      // the slot labels itself ("Repeat"): no second label here
      IgnorePointer(
        ignoring: widget.locked,
        child: slot(context, _d.schedule, (r) => _set(() => _d.schedule = r)),
      ),
      if (!widget.locked) ...[
        _gap(),
        TeaNote(
            icon: Icons.lock_outline_rounded,
            text: t('حين ينضم أول طالب يُقفل الجدول ولا يمكنك تغييره.', 'Once the first student joins, the schedule is locked and cannot change.')),
      ],
    ]);
  }

  Widget _price(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      TeaGrid(min: 170, columns: 3, gap: AppSpace.md, children: [
      AppNumberField(
        key: const ValueKey('package.price'),
        initialValue: _d.price,
        label: t('السعر (0 = مجانية)', 'Price (0 = free)'),
        min: 0,
        max: 1000000,
        decimals: 2,
        helper: _errs['price'],
        onChanged: (v) => _set(() => _d.price = (v ?? 0).toDouble()),
      ),
      AppDropdown<String>(
        key: const ValueKey('package.currency'),
        decoration: InputDecoration(labelText: t('العملة', 'Currency')),
        value: kPackageCurrencies.contains(_d.currency) ? _d.currency : kPackageCurrencies.first,
        items: [for (final cur in kPackageCurrencies) DropdownMenuItem(value: cur, child: Text(cur, overflow: TextOverflow.ellipsis))],
        onChanged: (v) => _set(() => _d.currency = v ?? 'EGP'),
      ),
      AppNumberField(
        key: const ValueKey('package.discount'),
        initialValue: _d.discountPercent,
        label: t('الخصم ٪ (اختياري)', 'Discount % (optional)'),
        min: 0,
        max: 90,
        step: 5,
        helper: _errs['discount_percent'],
        onChanged: (v) => _set(() => _d.discountPercent = (v ?? 0).toInt()),
      ),
      AppNumberField(
        key: const ValueKey('package.seats'),
        initialValue: _d.maxStudents,
        label: t('أقصى عدد للطلاب', 'Most students'),
        min: 1,
        max: 500,
        required: true,
        helper: _errs['max_students'],
        onChanged: (v) => _set(() => _d.maxStudents = (v ?? 0).toInt()),
      ),
      ]),
      _gap(),
      AppFieldLabel(t('عند اكتمال المقاعد', 'When the seats are full')),
      TeaGrid(min: 170, columns: 3, children: [
        for (final o in kPackageOverbook)
          TeaOption(
              key: ValueKey('package.overbook.$o'), title: packageOverbookLabel(o), hint: packageOverbookHelp(o), selected: _d.overbook == o, onTap: () => _set(() => _d.overbook = o)),
      ]),
      if (_d.overbook == 'allow') ...[
        const SizedBox(height: AppSpace.xs),
        AppNumberField(
          key: const ValueKey('package.overbook_limit'),
          initialValue: _d.overbookLimit,
          label: t('مقاعد إضافية (فارغ = بلا حد)', 'Extra seats (blank = no limit)'),
          min: 1,
          max: 500,
          helper: _errs['overbook_limit'],
          onChanged: (v) => _set(() => _d.overbookLimit = v?.toInt()),
        ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final action = packageSaveAction(widget.package, reviewOn: widget.reviewOn);
    final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (widget.package case final p?)
        if (packageReviewState(p) != PackageReviewState.draft && widget.reviewOn) ...[
          PackageReviewPanel(package: p),
          const SizedBox(height: AppSpace.sm),
        ],
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          switch (_step) {
            PackageStep.basics => _basics(context),
            PackageStep.cover => _cover(context),
            PackageStep.outline => _outline(context),
            PackageStep.schedule => _schedule(context),
            PackageStep.price => _price(context),
          },
          if (widget.error != null || _errs.isNotEmpty) ...[
            AppSpace.gapSm,
            AppBanner(
              key: const ValueKey('package.error'),
              icon: Icons.error_outline_rounded,
              color: c.danger,
              text: widget.error ?? _errs.values.first,
            ),
          ],
          TeaFoot(
            back: TeaFoot.backButton(
                key: const ValueKey('package.back'), label: t('رجوع', 'Back'), onTap: widget.busy ? null : (_step.index > 0 ? () => _goTo(_step.index - 1) : () => Navigator.of(context).maybePop())),
            quiet: action == PackageSaveAction.publish || action == PackageSaveAction.submit
                ? AppButton.secondary(key: const ValueKey('package.save_draft'), label: t('احفظ كمسودة', 'Save as draft'), onPressed: widget.busy ? null : () => _save(false))
                : null,
            next: _step == PackageStep.price
                ? AppButton.primary(
                    key: const ValueKey('package.publish'),
                    label: packageSaveActionLabel(action, resubmit: widget.package?.reviewStatus == 'rejected'),
                    trailingIcon: Icons.chevron_right_rounded,
                    busy: widget.busy,
                    onPressed: widget.busy ? null : () => _save(true),
                  )
                : AppButton.primary(
                    key: const ValueKey('package.next'),
                    label: t('التالي', 'Next'),
                    trailingIcon: Icons.chevron_right_rounded,
                    onPressed: () => _goTo(_step.index + 1),
                  ),
          ),
        ]),
      ),
    ]);
    final steps = TeaStepsBar(
      key: const ValueKey('package.steps'),
      labels: [for (final s in PackageStep.values) packageStepTitle(s)],
      index: _step.index,
      onTap: _goTo,
    );
    final hero = TeaHero(
      kicker: widget.package == null ? t('باقة جديدة', 'New package') : t('تعديل الباقة', 'Edit the package'),
      title: switch (_step) {
        PackageStep.basics => t('ما الباقة؟', 'What is the package?'),
        PackageStep.cover => t('غلاف يعرّف بالباقة', 'A cover for the package'),
        PackageStep.outline => t('ماذا سيتعلم الطالب؟', 'What will the student learn?'),
        PackageStep.schedule => t('متى الحصص؟', 'When are the classes?'),
        PackageStep.price => t('السعر والمقاعد', 'Price and seats'),
      },
      subtitle: t('الباقة مجموعة حصص بعدد وسعر ثابت، يحجزها الطالب من ملفك.',
          'A package is a set number of classes at a fixed price that students book from your profile.'),
    );
    return T2HeroScroll(hero: hero, children: [steps, TeaSplit(main: [form], aside: [_DarkSummary(draft: _d)])]);
  }
}

/// The package as it stands, on the dark side card (Tea2Teach package).
class _DarkSummary extends StatelessWidget {
  const _DarkSummary({required this.draft});
  final PackageDraft draft;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = draft;
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: AppIconSize.sm, color: c.onHero),
            AppSpace.gapXs,
            Expanded(child: Text(text, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w400))),
          ]),
        );
    final total = d.finalPrice;
    final discounted = d.discountPercent > 0 && d.price > 0;
    return AppCard(
      key: const ValueKey('package.summary'),
      variant: AppCardVariant.dark,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppSpace.hair, vertical: AppSpace.hair),
          decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.chip)),
          child: Text(t('ملخص الباقة', 'Package summary'), style: AppType.meta(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
        ),
        AppSpace.gapSm,
        UserText(block: false, d.title.trim().isEmpty ? t('بلا عنوان بعد', 'No title yet') : d.title.trim(),
            maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.onHero)),
        line(Icons.schedule_rounded, t('${sessionsText(d.sessionsCount)}، ${minutesText(d.sessionMinutes)} لكل حصة', '${sessionsText(d.sessionsCount)}, ${minutesText(d.sessionMinutes)} each')),
        line(Icons.calendar_today_outlined,
            packageScheduleText(d.schedule, d.sessionsCount) ?? t('بلا جدول: تتفق على المواعيد مع طلابك', 'No schedule: you agree the times with your students')),
        if (packageFirstDay(d.schedule, d.startDate) case final first?) line(Icons.event_outlined, packageStartsText(first)),
        line(Icons.groups_outlined, '${studentsText(d.maxStudents)}، ${packageOverbookLabel(d.overbook)}'),
        if (d.durationWeeks != null || d.outline.isNotEmpty)
          line(Icons.view_agenda_outlined, [
            if (d.durationWeeks case final w?) weeksText(w),
            if (d.outline.isNotEmpty) outlinePartsText(d.outline.length),
          ].join(t('، ', ', '))),
        AppSpace.gapMd,
        Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.end, children: [
          Text(packagePriceLabel(total, d.currency), style: AppType.figure(context).copyWith(color: c.onHero)),
          if (discounted) Text(t('بعد الخصم', 'after the discount'), style: AppType.label(context).copyWith(color: c.onHeroMuted)),
        ]),
        if (d.maxStudents > 0 && total > 0)
          Text('${t('عند الاكتمال', 'When full')}: ${packagePriceLabel(packageFinalPrice(total * d.maxStudents, 0), d.currency)}',
              style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
      ]),
    );
  }
}

// ── the outline editor ───────────────────────────────────────────────────────

class _PartControllers {
  _PartControllers(PackageOutlinePart p)
      : title = TextEditingController(text: p.title),
        points = [for (final x in p.points) TextEditingController(text: x)];

  final TextEditingController title;
  final List<TextEditingController> points;

  void dispose() {
    title.dispose();
    for (final x in points) {
      x.dispose();
    }
  }
}

/// The outline's parts, each a title and its points: add, move up / down, remove (the server's limits: 40 parts of
/// 30 points). Edits [outline] in place and calls [onChanged] after each change.
class PackageOutlineEditor extends StatefulWidget {
  const PackageOutlineEditor({super.key, required this.outline, required this.onChanged});

  final List<PackageOutlinePart> outline;
  final VoidCallback onChanged;

  @override
  State<PackageOutlineEditor> createState() => _PackageOutlineEditorState();
}

class _PackageOutlineEditorState extends State<PackageOutlineEditor> {
  List<PackageOutlinePart> get _o => widget.outline;
  late final List<_PartControllers> _ctl = [for (final p in widget.outline) _PartControllers(p)];

  @override
  void dispose() {
    for (final c in _ctl) {
      c.dispose();
    }
    super.dispose();
  }

  /// A removed field's controller is let go after the frame that drops its field.
  void _later(void Function() dispose) => WidgetsBinding.instance.addPostFrameCallback((_) => dispose());

  void _change(VoidCallback f) {
    setState(f);
    widget.onChanged();
  }

  void _addPart() => _change(() {
        final p = PackageOutlinePart(points: ['']);
        _o.add(p);
        _ctl.add(_PartControllers(p));
      });

  void _removePart(int i) => _change(() {
        _o.removeAt(i);
        final c = _ctl.removeAt(i);
        _later(c.dispose);
      });

  void _move(int i, int to) => _change(() {
        _o.insert(to, _o.removeAt(i));
        _ctl.insert(to, _ctl.removeAt(i));
      });

  void _addPoint(int i) => _change(() {
        _o[i].points.add('');
        _ctl[i].points.add(TextEditingController());
      });

  void _removePoint(int i, int j) => _change(() {
        _o[i].points.removeAt(j);
        final c = _ctl[i].points.removeAt(j);
        _later(c.dispose);
      });

  Widget _part(BuildContext context, int i) {
    final c = context.colors;
    final part = _o[i], ctl = _ctl[i];
    return AppCard(
      key: ObjectKey(ctl),
      variant: AppCardVariant.flat,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Text('${t('الجزء', 'Part')} ${i + 1}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600)),
          ),
          AppIconButton(
            key: ValueKey('package.outline.up.$i'),
            icon: Icons.arrow_upward_rounded,
            tooltip: t('حرّك الجزء لأعلى', 'Move the part up'),
            onPressed: i == 0 ? null : () => _move(i, i - 1),
          ),
          AppIconButton(
            key: ValueKey('package.outline.down.$i'),
            icon: Icons.arrow_downward_rounded,
            tooltip: t('حرّك الجزء لأسفل', 'Move the part down'),
            onPressed: i == _o.length - 1 ? null : () => _move(i, i + 1),
          ),
          AppIconButton(
            key: ValueKey('package.outline.remove.$i'),
            icon: Icons.delete_outline_rounded,
            tooltip: t('احذف الجزء', 'Remove the part'),
            onPressed: () => _removePart(i),
          ),
        ]),
        const SizedBox(height: AppSpace.xs),
        AppField(
          key: ValueKey('package.outline.title.$i'),
          controller: ctl.title,
          label: t('عنوان الجزء', 'Part title'),
          hint: t('مثال: أحكام النون الساكنة', 'e.g. The rules of noon sakinah'),
          maxLength: kPackageOutlineTitleMax,
          onChanged: (v) {
            part.title = v;
            widget.onChanged();
          },
        ),
        for (var j = 0; j < part.points.length; j++)
          Padding(
            key: ObjectKey(ctl.points[j]),
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: AppField(
                  key: ValueKey('package.outline.point.$i.$j'),
                  controller: ctl.points[j],
                  label: '${t('نقطة', 'Point')} ${j + 1}',
                  maxLength: kPackageOutlinePointMax,
                  onChanged: (v) {
                    part.points[j] = v;
                    widget.onChanged();
                  },
                ),
              ),
              const SizedBox(width: AppSpace.xxs),
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.lg),
                child: AppIconButton(
                  key: ValueKey('package.outline.point_remove.$i.$j'),
                  icon: Icons.close_rounded,
                  tooltip: t('احذف النقطة', 'Remove the point'),
                  onPressed: () => _removePoint(i, j),
                ),
              ),
            ]),
          ),
        const SizedBox(height: AppSpace.xs),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.ghost(
            key: ValueKey('package.outline.add_point.$i'),
            label: part.points.length >= kPackageOutlineMaxPoints
                ? t('بلغ الجزء $kPackageOutlineMaxPoints نقطة', 'The part has $kPackageOutlineMaxPoints points')
                : t('أضف نقطة', 'Add a point'),
            icon: Icons.add_rounded,
            size: AppButtonSize.sm,
            onPressed: part.points.length >= kPackageOutlineMaxPoints ? null : () => _addPoint(i),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final full = _o.length >= kPackageOutlineMaxParts;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < _o.length; i++) ...[
        _part(context, i),
        const SizedBox(height: AppSpace.sm),
      ],
      Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        AppButton.secondary(
          key: const ValueKey('package.outline.add_part'),
          label: t('أضف جزءاً', 'Add a part'),
          icon: Icons.playlist_add_rounded,
          onPressed: full ? null : _addPart,
        ),
        Text(
          t('${_o.length} من $kPackageOutlineMaxParts جزءاً', '${_o.length} of $kPackageOutlineMaxParts parts'),
          style: AppType.meta(context).copyWith(color: c.textMedium),
        ),
      ]),
    ]);
  }
}

// ── My packages ──────────────────────────────────────────────────────────────

class MyPackagesSection extends StatefulWidget {
  const MyPackagesSection({
    super.key,
    required this.packages,
    this.api,
    this.subjects = const [],
    this.recurrenceSlot,
    this.onChanged,
    this.newButton = true,
    this.heading,
  });

  /// The section's title, drawn with the filter chips beside it.
  final String? heading;

  final List<TeacherPackage> packages;
  final TeachersApi? api;
  final List<String> subjects;
  final RecurrenceSlotBuilder? recurrenceSlot;
  final Future<void> Function()? onChanged;

  /// False: the page draws "New package" itself (the teacher hub's hero, Tea2Teach); the empty state keeps its own.
  final bool newButton;

  @override
  State<MyPackagesSection> createState() => _MyPackagesSectionState();
}

/// Opens the package wizard on [package] (null = a new one); the saved package, or null when nothing was saved.
Future<TeacherPackage?> openPackageWizard(
  BuildContext context, {
  TeachersApi? api,
  TeacherPackage? package,
  List<String> subjects = const [],
  RecurrenceSlotBuilder? recurrenceSlot,
  PackageStep initialStep = PackageStep.basics,
}) =>
    Navigator.of(context).push<TeacherPackage>(MaterialPageRoute(
      settings: RouteSettings(name: package == null ? '/teacher/packages/new' : '/teacher/packages/${package.id}'),
      builder: (_) => PackageWizardPage(
          api: api, initial: package, subjects: subjects, recurrenceSlot: recurrenceSlot, initialStep: initialStep),
    ));

class _MyPackagesSectionState extends State<MyPackagesSection> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  int? _busy;

  /// null = every package.
  String? _filter;

  /// The packages whose students are open in their card (the first one with people waiting starts open).
  late final Set<int> _shown = {if (widget.packages.where((p) => p.waitlistCount > 0).firstOrNull case final p?) p.id};

  Future<void> _open([TeacherPackage? p]) async {
    final r = await openPackageWizard(context, api: _api, package: p, subjects: widget.subjects, recurrenceSlot: widget.recurrenceSlot);
    if (r != null) await widget.onChanged?.call();
  }

  Future<void> _run(TeacherPackage p, Future<void> Function() fn, String done) async {
    setState(() => _busy = p.id);
    try {
      await fn();
      showAppNotice(done);
      await widget.onChanged?.call();
    } catch (e) {
      showAppNotice(teachersErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _close(TeacherPackage p) async {
    final ok = await appConfirm(context,
        message: t('إغلاق "${p.title}"؟ لا ينضم إليها أحد بعد ذلك، ويبقى المشتركون.',
            'Close "${p.title}"? Nobody can join after this; the students in it stay.'),
        danger: true,
        confirmLabel: t('أغلق', 'Close'));
    if (ok != true || !mounted) return;
    await _run(p, () => _api.setPackageStatus(p.id, 'closed'), t('أُغلقت الباقة', 'The package is closed'));
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.packages;
    final title = widget.heading == null ? null : Text(widget.heading!, style: AppType.section(context));
    if (l.isEmpty) {
      final empty = AppEmpty(
        icon: Icons.inventory_2_outlined,
        title: t('لا باقات بعد', 'No packages yet'),
        message: t('أنشئ باقتك الأولى: عدد جلسات بسعر ومقاعد.', 'Create your first package: a number of sessions with a price and seats.'),
        actionLabel: t('باقة جديدة', 'New package'),
        onAction: () => _open(),
      );
      return title == null ? empty : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [title, empty]);
    }
    final counts = <String, int>{};
    for (final p in l) {
      counts[p.status] = (counts[p.status] ?? 0) + 1;
    }
    final shown = _filter == null || !counts.containsKey(_filter) ? l : [for (final p in l) if (p.status == _filter) p];
    final chips = counts.length < 2
        ? null
        : Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppChip(key: const ValueKey('package.filter.all'), label: t('الكل ${appNumber(l.length)}', 'All ${l.length}'), selected: _filter == null, onTap: () => setState(() => _filter = null)),
            for (final s in const ['published', 'paused', 'draft', 'closed'])
              if (counts[s] case final n?)
                AppChip(key: ValueKey('package.filter.$s'), label: '${packageStatusLabel(s)} ${appNumber(n)}', selected: _filter == s, onTap: () => setState(() => _filter = s)),
          ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.newButton) ...[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.primary(key: const ValueKey('package.new'), label: t('باقة جديدة', 'New package'), icon: Icons.add_rounded, onPressed: () => _open()),
        ),
        const SizedBox(height: AppSpace.sm),
      ],
      if (title != null || chips != null) ...[
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [?title, ?chips]),
        AppSpace.gapSm,
      ],
      TeaGrid(min: 290, gap: AppSpace.sm + AppSpace.hair, level: _shown.isEmpty, children: [
        for (final p in shown)
          MyPackageCard(
            package: p,
            busy: _busy == p.id,
            onEdit: () => _open(p),
            onDuplicate: () => _run(p, () => _api.duplicatePackage(p.id), t('أُنشئت نسخة مسودة', 'A draft copy was made')),
            onSubmit: () => _run(p, () => _api.submitPackage(p.id), t('أُرسلت الباقة للمراجعة', 'The package was sent for review')),
            reviewOn: !packagesReviewOff(),
            onStatus: (s) => _run(p, () => _api.setPackageStatus(p.id, s), packageStatusLabel(s)),
            onClose: () => _close(p),
            onRoster: () => setState(() => _shown.contains(p.id) ? _shown.remove(p.id) : _shown.add(p.id)),
            roster: _shown.contains(p.id) ? PackageRosterList(key: ValueKey('mypackage.students.${p.id}'), load: () => _api.roster(p.id)) : null,
          ),
      ]),
    ]);
  }
}

/// One of my packages with its actions (plain values).
class MyPackageCard extends StatelessWidget {
  const MyPackageCard({
    super.key,
    required this.package,
    this.busy = false,
    this.onEdit,
    this.onDuplicate,
    this.onStatus,
    this.onClose,
    this.onRoster,
    this.onSubmit,
    this.reviewOn = true,
    this.roster,
  });

  /// The students, open inside the card.
  final Widget? roster;

  final TeacherPackage package;
  final bool busy;
  final VoidCallback? onEdit, onDuplicate, onClose, onRoster;

  /// V5: send a draft for the super admin's review.
  final VoidCallback? onSubmit;

  /// The package review is on (`packages.review`): an unreviewed draft is sent for review, not published.
  final bool reviewOn;
  final ValueChanged<String>? onStatus;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = package;
    final closed = p.status == 'closed';
    final review = packageReviewState(p);
    // with the review on, a package that is not approved is sent for review (the server publishes it on approval)
    final needsReview = reviewOn && !p.approved && !closed;
    final (String? next, String? nextLabel, IconData nextIcon) = switch (p.status) {
      _ when needsReview => (null, null, Icons.block_rounded),
      'draft' => ('published', t('انشر', 'Publish'), Icons.public_rounded),
      'published' => ('paused', t('إيقاف', 'Pause'), Icons.schedule_rounded),
      'paused' => ('published', t('استئناف', 'Resume'), Icons.repeat_rounded),
      _ => (null, null, Icons.block_rounded),
    };
    final status = TeaTag(packageStatusLabel(p.status), tone: switch (p.status) { 'published' => c.kit.ok, 'paused' => c.kit.accent(AppAccent.sun), 'closed' => c.kit.error, _ => null });
    return Container(
      key: ValueKey('mypackage.${p.id}'),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        // the reference's head: a gradient glyph, the title and what it is, the status at the end
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TeaGlyph(icon: _packageIcon(p), tone: _packageTone(context, p.id)),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              UserText(block: false, p.title.isEmpty ? t('بلا عنوان', 'Untitled') : p.title,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              Text([teacherSubjectLabel(p.subject), sessionsText(p.sessionsCount), packageDeliveryLabel(p.delivery)].join(t('، ', ', ')),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              if (teaTight(context)) status,
            ]),
          ),
          if (!teaTight(context)) ...[AppSpace.gapXs, status],
        ]),
        // a published package is an approved one: its status says so
        if (reviewOn && !(p.status == 'published' && review == PackageReviewState.approved && !p.hasPendingChanges)) ...[
          const SizedBox(height: AppSpace.xs),
          Align(alignment: AlignmentDirectional.centerStart, child: PackageReviewChip(package: p)),
        ],
        if (packageScheduleText(p.schedule, p.sessionsCount) case final sched?) ...[
          const SizedBox(height: AppSpace.xxs),
          AppInfoRow(Icons.event_repeat_rounded, sched),
        ],
        const SizedBox(height: AppSpace.sm),
        // the price at the start, the seats and their bar at the end
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: PackagePriceText(price: p.price, finalPrice: p.finalPrice, currency: p.currency, discountPercent: p.discountPercent),
          ),
          const SizedBox(width: AppSpace.md),
          Flexible(child: _SeatsBar(taken: p.seatsTaken, max: p.maxStudents)),
        ]),
        if (p.waitlistCount > 0 && roster == null) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(waitingText(p.waitlistCount), style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
        if (reviewOn && review != PackageReviewState.draft && !(review == PackageReviewState.approved && !p.hasPendingChanges && (p.reviewReason ?? '').isEmpty)) ...[
          const SizedBox(height: AppSpace.sm),
          PackageReviewPanel(package: p, onEditResubmit: closed || busy ? null : onEdit, showLive: false),
        ],
        if (roster != null) ...[
          AppSpace.gapSm,
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
            decoration: BoxDecoration(color: Color.lerp(c.cardBg, c.kit.well, .5), borderRadius: BorderRadius.circular(AppRadius.nav)),
            child: roster,
          ),
        ],
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (needsReview && (review == PackageReviewState.draft))
            AppButton.primary(
                key: ValueKey('mypackage.submit.${p.id}'),
                label: t('أرسل للمراجعة', 'Send for review'),
                icon: Icons.send_rounded,
                size: AppButtonSize.sm,
                busy: busy,
                onPressed: busy ? null : onSubmit),
          // a rejected package is edited through the review panel's "Edit and resubmit"; with the review switched
          // off that panel is hidden, so Edit stays here
          if (!closed && (review != PackageReviewState.rejected || !reviewOn))
            AppButton.secondary(key: ValueKey('mypackage.edit.${p.id}'), label: t('تعديل', 'Edit'), icon: Icons.edit_outlined, size: AppButtonSize.sm, onPressed: busy ? null : onEdit),
          if (next != null)
            AppButton.secondary(
                key: ValueKey('mypackage.status.${p.id}'), label: nextLabel!, icon: nextIcon, size: AppButtonSize.sm, busy: busy, onPressed: busy ? null : () => onStatus?.call(next)),
          AppButton.secondary(
              key: ValueKey('mypackage.roster.${p.id}'), label: t('الطلاب', 'Roster'), icon: Icons.groups_rounded, size: AppButtonSize.sm, onPressed: onRoster),
          AppButton.secondary(
              key: ValueKey('mypackage.duplicate.${p.id}'), label: t('نسخ', 'Duplicate'), icon: Icons.copy_rounded, size: AppButtonSize.sm, onPressed: busy ? null : onDuplicate),
          if (!closed)
            AppButton.secondary(
                key: ValueKey('mypackage.close.${p.id}'), label: t('إغلاق', 'Close'), icon: Icons.close_rounded, size: AppButtonSize.sm, onPressed: busy ? null : onClose),
        ]),
      ]),
    );
  }
}

IconData _packageIcon(TeacherPackage p) => p.maxStudents == 1
    ? Icons.person_outline_rounded
    : switch (p.delivery) {
        'in_person' => Icons.bar_chart_rounded,
        'both' => Icons.bolt_outlined,
        _ => Icons.track_changes_rounded,
      };

/// One tone per package (the reference's coloured glyph boxes), steady for a package.
KitTone _packageTone(BuildContext context, int id) {
  final k = context.colors.kit;
  return [k.primaryTone, k.ok, k.warmTone, AppAreaScope.of(context).tone][id % 4];
}

/// "Seats 7/10" over a short bar (no bar when the package has no limit).
class _SeatsBar extends StatelessWidget {
  const _SeatsBar({required this.taken, required this.max});

  final int taken, max;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Semantics(
      label: seatsTakenText(taken, max),
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppDashSize.courseTile * .6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text(t('المقاعد', 'Seats'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
            Text(max > 0 ? '${appNumber(taken)}/${appNumber(max)}' : appNumber(taken), style: AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: AppSpace.xxs),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: max > 0 ? (taken / max).clamp(0.0, 1.0) : 0,
              minHeight: AppSpace.xs,
              color: set.a,
              backgroundColor: c.kit.track,
            ),
          ),
        ]),
      ),
    );
  }
}

String packageEnrollmentStatusLabel(String s) => switch (s) {
      'active' => t('مشترك', 'Active'),
      'waitlisted' => t('في الانتظار', 'Waiting'),
      'pending_payment' => t('بانتظار الدفع', 'Waiting for payment'),
      'offered' => t('عُرض عليه مقعد', 'Offered a seat'),
      'expired' => t('انتهت المهلة', 'Expired'),
      'cancelled' => t('انسحب', 'Left'),
      'refund_due' => 'u6_roster_refund'.tr,
      _ => s,
    };

class PackageRosterList extends StatefulWidget {
  const PackageRosterList({super.key, required this.load});

  final Future<List<PackageRosterRow>> Function() load;

  @override
  State<PackageRosterList> createState() => _PackageRosterListState();
}

class _PackageRosterListState extends State<PackageRosterList> {
  late final Future<List<PackageRosterRow>> _f = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<PackageRosterRow>>(
        future: _f,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) return const AppListSkeleton(items: 3, padding: EdgeInsets.zero);
          if (s.hasError) return AppErrorState(message: teachersErrorText(s.error!));
          final l = s.data ?? const [];
          if (l.isEmpty) {
            return AppEmpty(icon: Icons.groups_rounded, title: t('لم ينضم أحد بعد', 'Nobody has joined yet'));
          }
          final c = context.colors;
          return Column(mainAxisSize: MainAxisSize.min, children: [
            for (final (i, r) in l.indexed)
              Container(
                key: ValueKey('roster.${r.studentId}'),
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                decoration: i == l.length - 1 ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
                child: Row(children: [
                  AppAvatar(name: r.name.isEmpty ? '?' : r.name, url: r.avatarUrl, size: AppIconSize.xl),
                  AppSpace.gapSm,
                  Expanded(child: UserText(block: false, r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600))),
                  AppSpace.gapXs,
                  TeaTag(
                    r.status == 'waitlisted' && r.position != null ? '${packageEnrollmentStatusLabel(r.status)} ${appNumber(r.position!)}' : packageEnrollmentStatusLabel(r.status),
                    tone: switch (r.status) {
                      'active' => c.kit.ok,
                      'pending_payment' => c.kit.accent(AppAccent.sun),
                      'offered' => AppAreaScope.of(context).tone,
                      _ => null,
                    },
                  ),
                ]),
              ),
          ]);
        },
      );
}

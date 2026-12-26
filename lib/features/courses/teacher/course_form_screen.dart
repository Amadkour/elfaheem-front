import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart' show apiErrorDetail, apiErrorText;
import 'package:flutter_education_app/features/courses/teacher/wizard/package_flow.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show openPackageForm;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show TeachersApi, packagesOff;
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show TeacherPackage, packagePriceLabel;
import 'package:flutter_education_app/design/app_errors.dart' show appSharedFix, showAppError;
import 'package:flutter_education_app/design/app_image_cropper.dart' show CropShape, showAppImageCropper;
import 'package:flutter_education_app/design/app_kit.dart' show AppButton, AppHeader, AppHero, AppStatusBadge, AppTone, appConfirm, showAppSheet;
import 'package:flutter_education_app/design/app_side_sheet.dart' show showAppSideSheet;
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/design/app_tokens.dart' show AppWidth;
import 'package:flutter_education_app/features/courses/course_setup_views.dart' show courseAreaRequiredText, courseSubjectTargetRequiredText;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart' show RoadmapApi, kRoadmapPathKey, roadmapOff;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_editor.dart' show showRoadmapEditor;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_tab.dart' show roadmapAllowedHere;
import 'package:flutter_education_app/features/courses/teacher/course_form_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/teacher_courses_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/course_form_draft.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/step_panels.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_frame.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_steps.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/weekly_slot_sheet.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart' show HelpInfoButton;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX, CourseStatus;
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/utils/widget/editable_image.dart' show ImageSheetChoice, ImageSourceSheet;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/features/courses/seats/seat_plan_section.dart';


// ─────────────────────────────────────────────────────────────────────────────
// Public entry point  — wraps the inner screen in a scoped provider
// ─────────────────────────────────────────────────────────────────────────────

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

class CourseFormScreen extends StatelessWidget {
  /// null → CREATE mode,  non-null → EDIT mode
  final TeacherCourse? course;

  /// The program type a NEW course starts with (`'quran'` from the Quran teacher hub, D-1343).
  final String programKind;

  const CourseFormScreen({super.key, this.course, this.programKind = 'course'});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => CourseFormProvider(api: ApiClient()),
    child: _CourseFormInner(course: course, programKind: programKind),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Inner stateful widget  (has access to the scoped provider)
// ─────────────────────────────────────────────────────────────────────────────

class _CourseFormInner extends StatefulWidget {
  final TeacherCourse? course;
  final String programKind;

  const _CourseFormInner({required this.course, this.programKind = 'course'});

  @override
  State<_CourseFormInner> createState() => _CourseFormInnerState();
}

class _CourseFormInnerState extends State<_CourseFormInner>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  late final CourseFormDraft _draft;
  CourseWizardStep _step = CourseWizardStep.basics;

  late final AnimationController _fadeCtrl;
  late final Animation<double> _fadeAnim;

  bool get _isEdit => widget.course != null;

  // ── the courses -> packages flow (PLAN §2): a personal course sold by package ─────────────────────────────────────
  bool _pk = false;
  /// D-3100: the packages flow is not available for this course at all, so the weekly-times card stays.
  bool _classic = false;

  /// The course as saved on the server (the packages flow saves a draft after "how I teach"); null = not yet.
  late TeacherCourse? _saved = widget.course;
  List<TeacherPackage> _packages = const [];
  bool _pkLoading = false, _leaving = false, _pkBusy = false;
  final _pkApi = TeachersApi();

  /// What was kept has been said (or the course was published): nothing more to say when the page closes.
  bool _saidKept = false;

  /// The notice of a kept draft, and the list shows it: a "Published" filter would hide it (QA29 D33).
  void _sayDraftKept(TeacherCoursesProvider list) {
    _saidKept = true;
    if (list.activeFilter == TeacherCourseStatus.published) list.setFilter(TeacherCourseStatus.all);
    showAppNotice(_t('حفظنا مسودتك. تلقاها في دوراتك تحت «مسودات».', 'We saved your draft. Find it in My courses under Drafts.'));
  }

  /// The course's Path editor, from the form (edit mode, personal course).
  Future<void> _openPathEditor() async {
    final id = widget.course!.id;
    final p = context.read<CourseFormProvider>();
    try {
      final r = await const RoadmapApi().roadmap(id);
      if (!mounted) return;
      final saved = await showRoadmapEditor(context, courseId: id, roadmap: r);
      if (saved != null) p.applyRoadmap(saved.course.level, saved.course.tags);
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  TeacherCoursesProvider? _list;

  @override
  void initState() {
    super.initState();
    _list = context.read<TeacherCoursesProvider>();
    _draft = CourseFormDraft(widget.course)..addListener(_rebuild);

    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final p = context.read<CourseFormProvider>();
      // a new personal course, or one already sold by package: the flow with the packages step
      final pk = !packagesOff() && (_isEdit ? widget.course!.sellsByPackage : roadmapAllowedHere(context));
      // D-3100: no packages flow at all for this course (packages off, an organization account or course): its weekly
      // times have nowhere else to live, so the card stays
      _classic = !pk && (packagesOff() || !roadmapAllowedHere(context) || (_isEdit && widget.course!.org != null));
      if (pk && mounted) {
        CourseWizardStep.packagesFlow = true;
        p.soldByPackage = true;
        setState(() => _pk = true);
      }
      if (_isEdit) {
        // a personal course of a personal account: next courses are edited in its Path tab (D-120)
        p.nextCoursesInPath = widget.course!.org == null && roadmapAllowedHere(context) && !roadmapOff(kRoadmapPathKey);
        await p.initUpdate(context, widget.course!, classicFlow: _classic);
      } else {
        await p.initCreate(context, programKind: widget.programKind, classicFlow: _classic);
      }
      // the Quran program is a kind on the first step only when the Quran hub opened the form, or the course is one
      _draft.quranOffered = widget.programKind == 'quran' || p.programKind == 'quran';
      _draft.address.text = p.address;
      _draft.address.addListener(() => p.setAddress(_draft.address.text));
      // D-3100: the course no longer asks for weekly times (they belong to its packages), so nothing opens them here
      _fadeCtrl.forward();
      if (pk && _isEdit) unawaited(_loadPackages());
    });
  }

  /// This course's packages (the teacher's own list carries them for every course).
  Future<void> _loadPackages() async {
    final id = _saved?.id;
    if (id == null) return;
    setState(() => _pkLoading = true);
    try {
      final all = await _pkApi.coursesPackages();
      if (!mounted) return;
      final mine = all.where((c) => c.course.id == id).firstOrNull;
      setState(() {
        _pkLoading = false;
        if (mine != null) _packages = mine.packages;
      });
    } catch (_) {
      if (mounted) setState(() => _pkLoading = false);
    }
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    if (_pk) CourseWizardStep.packagesFlow = false;
    // closed without the page's own Back (a tap on the open tab goes to its first page and asks nobody): the draft the
    // packages step made stays on the server, so say it here (D33)
    final list = _list;
    if (_pk && !_isEdit && !_saidKept && _saved != null && !_saved!.isPublished && list != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _sayDraftKept(list));
    }
    _draft.removeListener(_rebuild);
    _draft.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Submit ────────────────────────────────────────────────────────────────

  /// [publish] only matters in CREATE mode: true = publish immediately,
  /// false = save as draft. Ignored in EDIT mode (status is changed via the
  /// dedicated status toggle instead).
  Future<void> _submit({
    bool publish = true,
    required TeacherCoursesProvider listProvider,
    required CourseFormProvider formProvider,
  }) async {
    // one rule per step (title, discount, area, code); the form shows the first step that stops the save
    final issue = wizardFirstIssue(_draft, formProvider);
    if (issue != null) {
      if (issue == CourseWizardStep.audience) formProvider.markAudienceMissing();
      if (issue == CourseWizardStep.basics) formProvider.markAreaMissing();
      if (issue == CourseWizardStep.basics && formProvider.seatsInPersonMissing) formProvider.markSeatsMissing();
      _openMoreIssue(issue);
      final text = wizardStepIssue(issue, _draft, formProvider)!;
      setState(() => _step = issue);
      WidgetsBinding.instance.addPostFrameCallback((_) => _formKey.currentState?.validate());
      _showSnack(text, context.colors.danger);
      return;
    }
    final type =
        (formProvider.selectedTeachingType?['text'] as String?) ?? 'recorded';

    TeacherCourse? result;
    final d = _draft;
    final discountPercentage = double.tryParse(d.discountPercent.text);
    final discountDays = int.tryParse(d.discountDays.text);

    if (_isEdit) {
      result = await formProvider.submitUpdate(
        widget.course!,
        titleAr: d.titleAr.text,
        titleEn: d.titleEn.text,
        descriptionAr: d.descAr.text,
        descriptionEn: d.descEn.text,
        type: type,
        isPrivate: d.isPrivate,
        accessCode: d.accessCode.text,
        fees: double.tryParse(d.price.text),
        priceMonthly: double.tryParse(d.priceMonthly.text),
        priceSixMonths: double.tryParse(d.priceSixMonths.text),
        totalHours: double.tryParse(d.hours.text),
        discountPercentage: discountPercentage,
        discountDays: discountDays,
        clearDiscount:
        discountPercentage == null &&
            (d.removeDiscount || (widget.course!.discountPercentage ?? 0) > 0),
        logoFile: d.logoFile,
        showPriceHome: d.showPriceHome,
      );
    } else {
      result = await formProvider.submitCreate(
        titleAr: d.titleAr.text,
        titleEn: d.titleEn.text,
        descriptionAr: d.descAr.text,
        descriptionEn: d.descEn.text,
        type: type,
        isPrivate: d.isPrivate,
        accessCode: d.accessCode.text,
        fees: double.tryParse(d.price.text) ?? 0,
        priceMonthly: double.tryParse(d.priceMonthly.text),
        priceSixMonths: double.tryParse(d.priceSixMonths.text),
        totalHours: double.tryParse(d.hours.text),
        discountPercentage: discountPercentage,
        discountDays: discountDays,
        logoFile: d.logoFile,
        certificateTemplateTitle: d.certTemplateFile != null
            ? d.certTitle.text.trim()
            : null,
        certificateTemplateFile: d.certTemplateFile,
        publish: publish,
        showPriceHome: d.showPriceHome,
      );
    }

    if (!mounted) return;

    if (result != null) {
      // The reel is uploaded/removed directly against the now-known course
      // id — a failure here never rolls back the course save itself (the
      // teacher can always retry from Edit), it only changes which message
      // is shown.
      final reelOk = await d.reelCtrl.commit(result.id);
      if (!mounted) return;

      if (_isEdit) {
        listProvider.onCourseUpdated(result);
      } else {
        listProvider.onCourseCreated(result);
      }
      if (reelOk) {
        _showSnack(
          _isEdit
              ? 'course_updated_success'.tr
              : (publish
              ? 'course_created_success'.tr
              : 'course_draft_saved_success'.tr),
          context.colors.success,
        );
      } else {
        _showSnack(
          d.reelCtrl.error ?? 'course_reel_upload_failed'.tr,
          context.colors.danger,
        );
      }
      Navigator.pop(context, result);
    } else if (formProvider.lastApiError != null && appSharedFix(formProvider.lastApiError!) != null) {
      // e.g. 403 personal_off (UX v3 phase 3): one tap turns the personal account on, then saves again
      showAppError(context, formProvider.lastApiError!,
          text: formProvider.errorMessage,
          onRetry: () => _submit(publish: publish, listProvider: listProvider, formProvider: formProvider));
    } else if (formProvider.lastApiError?.code == 'course_area_required') {
      formProvider.markAreaMissing();
      setState(() => _step = CourseWizardStep.basics);
      _showSnack(courseAreaRequiredText(), context.colors.danger);
    } else if (formProvider.lastApiError?.code == 'capacity_in_person_required') {
      formProvider.markSeatsMissing();
      setState(() => _step = CourseWizardStep.pricing);
      _showSnack(seatInPersonRequiredText(), context.colors.danger);
    } else if (formProvider.lastApiError?.code == 'subject_target_required') {
      formProvider.markAudienceMissing();
      setState(() => _step = CourseWizardStep.audience);
      _showSnack(courseSubjectTargetRequiredText(), context.colors.danger);
    } else {
      _showSnack(
        formProvider.errorMessage ?? 'error_please_retry'.tr,
        context.colors.danger,
      );
    }
  }

  // ── Remove the cover (D-880) ────────────────────────────────────────────────

  /// After EditableImage's confirm: drops an unsaved pick and, when editing a course with a stored cover, deletes it
  /// at once; the course list takes the answer, the form and every card show the default cover.
  Future<void> _removeCover() async {
    final stored = (_draft.coverUrl ?? '').isNotEmpty;
    _draft.logoFile = null;
    _draft.logoBytes = null;
    _draft.touch();
    if (!stored || widget.course == null) return;
    final list = context.read<TeacherCoursesProvider>();
    try {
      final updated = await context.read<CourseFormProvider>().removeImage(widget.course!.id);
      list.onCourseUpdated(updated);
      if (mounted) {
        _draft.coverRemoved = true;
        _draft.touch();
      }
      showAppNotice('cover_removed'.tr);
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  // ── Edit-mode status toggle (publish / unpublish) ──────────────────────────

  Future<void> _toggleStatus({
    required TeacherCoursesProvider listProvider,
  }) async {
    if (_draft.statusLoading || widget.course == null) return;
    final target = !_draft.isPublished;
    _draft.statusLoading = true;
    _draft.touch();

    final ok = await (target
        ? listProvider.publishCourse(widget.course!.id)
        : listProvider.unpublishCourse(widget.course!.id));

    if (!mounted) return;
    _draft.statusLoading = false;
    _draft.touch();

    if (ok) {
      _draft.isPublished = target;
      _draft.touch();
      _showSnack(
        target
            ? 'course_published_success'.tr
            : 'course_unpublished_success'.tr,
        context.colors.success,
      );
    } else {
      _showSnack('error_please_retry'.tr, context.colors.danger);
    }
  }

  // ── Edit-mode content status toggle (in_progress / completed) ─────────────

  Future<void> _changeProgressStatus(
      CourseStatus status,
      TeacherCoursesProvider provider,
      ) async {
    if (_draft.progressStatusLoading ||
        widget.course == null ||
        status == _draft.progressStatus) {
      return;
    }
    _draft.progressStatusLoading = true;
    _draft.touch();

    final formProvider = context.read<CourseFormProvider>();
    final result = await formProvider.updateStatus(widget.course!.id, status);

    if (!mounted) return;
    _draft.progressStatusLoading = false;
    _draft.touch();

    if (result != null) {
      _draft.progressStatus = status;
      _draft.touch();
      provider.onCourseUpdated(result);
      _showSnack('course_status_updated_success'.tr, context.colors.success);
    } else {
      _showSnack(
        formProvider.errorMessage ?? 'error_please_retry'.tr,
        context.colors.danger,
      );
    }
  }
  // ── Weekly slots: added before the course is saved, staged until Save ─────

  /// [editIndex]: the slot being changed (a saved one is removed and added again with the new values).
  Future<void> _openSlotSheet({int? editIndex}) async {
    final formProvider = context.read<CourseFormProvider>();
    final all = wizardSlots(formProvider);
    final initial = editIndex == null ? null : all[editIndex];
    final saved = editIndex != null && editIndex < formProvider.form.schedules.length;
    // a saved slot that owns a recurring meeting moves it from today on (the series' own rule): say so first
    if (saved && formProvider.autoMeetings && formProvider.deliveryMode != 'in_person') {
      final ok = await appConfirm(context, message: 'r2_wz_slot_from_today'.tr, confirmLabel: 'r2_wz_slot_from_today_ok'.tr);
      if (!ok || !mounted) return;
    }
    await showAppSheet<void>(
      context,
      (_) => T2Scope(
        child: LocalAddScheduleSheet(
          existing: [for (var i = 0; i < all.length; i++) if (i != editIndex) all[i]],
          initial: initial,
          onAdd: (day, start, end) {
            if (saved) return formProvider.editFormSchedule(editIndex, PendingSchedule(day: day, startTime: start, endTime: end));
            if (editIndex != null) _deleteSlot(editIndex);
            formProvider.addPendingSchedule(PendingSchedule(day: day, startTime: start, endTime: end));
          },
        ),
      ),
    );
  }

  void _deleteSlot(int i) {
    final p = context.read<CourseFormProvider>();
    final existingCount = p.form.schedules.length;
    if (i < existingCount) {
      p.removeFormSchedule(i);
    } else {
      p.removePendingSchedule(i - existingCount);
    }
  }

  /// [color] picks the notice's tone: the danger colour is an error notice, anything else a plain one.
  void _showSnack(String msg, Color color) {
    showAppNotice(msg, error: color == context.colors.danger);
  }


  // ── Moving between steps ───────────────────────────────────────────────────

  /// The review's rule is its folded cards': open the one that stops the save, so its field shows the reason.
  void _openMoreIssue(CourseWizardStep s) {
    if (s != CourseWizardStep.review) return;
    for (final m in WizardMore.values) {
      if (wizardMoreIssue(m, _draft) != null) _draft.openMore.add(m);
    }
  }

  /// The step's fields and rule: shows the field errors on the visible step.
  bool _stepOk(CourseWizardStep s) {
    final p = context.read<CourseFormProvider>();
    final fieldsOk = s != _step || (_formKey.currentState?.validate() ?? true);
    final issue = wizardStepIssue(s, _draft, p);
    if (issue != null) {
      if (s == (_pk ? CourseWizardStep.basics : CourseWizardStep.audience)) p.markAudienceMissing();
      if (s == (_pk ? CourseWizardStep.audience : CourseWizardStep.basics)) p.markAreaMissing();
      if (!_pk && s == CourseWizardStep.basics && p.seatsInPersonMissing) p.markSeatsMissing();
      _openMoreIssue(s);
      if (s != _step || fieldsOk) _showSnack(issue, context.colors.danger);
    }
    return fieldsOk && issue == null;
  }

  void _setStep(CourseWizardStep s) {
    // the packages need the course on the server: leaving "how I teach" forward saves it first
    if (_pk && s.index >= CourseWizardStep.pricing.index && _step.index < CourseWizardStep.pricing.index) {
      unawaited(_saveThenEnter(s));
      return;
    }
    setState(() => _step = s);
  }

  Future<void> _saveThenEnter(CourseWizardStep s) async {
    if (_pkBusy) return;
    final saved = await _persistPk();
    if (saved == null || !mounted) return;
    setState(() => _step = s);
    if (_packages.isEmpty || _saved?.id != saved.id) unawaited(_loadPackages());
  }

  /// Creates the course as a server draft (sold by package), or updates it; the one place that saves in the flow.
  /// A removed mode that open packages use asks first (409 `modes_in_use`), then saves with `close_packages`.
  /// Null = not saved (the notice says why).
  Future<TeacherCourse?> _persistPk({bool closePackages = false, bool quiet = false}) async {
    final list = context.read<TeacherCoursesProvider>();
    final fp = context.read<CourseFormProvider>();
    final d = _draft;
    final type = fp.teachingType;
    setState(() => _pkBusy = true);
    TeacherCourse? r;
    try {
      if (_saved == null) {
        r = await fp.submitCreate(
          titleAr: d.titleAr.text,
          titleEn: d.titleEn.text,
          descriptionAr: d.descAr.text,
          descriptionEn: d.descEn.text,
          type: type,
          isPrivate: d.isPrivate,
          accessCode: d.accessCode.text,
          fees: 0,
          totalHours: double.tryParse(d.hours.text),
          logoFile: d.logoFile,
          showPriceHome: d.showPriceHome,
          sellsByPackage: true,
        );
        if (r != null) {
          list.onCourseCreated(r);
          _saved = r;
          d.adopt(r);
          await fp.initUpdate(context, r, classicFlow: _classic);
        }
      } else {
        r = await fp.submitUpdate(
          _saved!,
          titleAr: d.titleAr.text,
          titleEn: d.titleEn.text,
          descriptionAr: d.descAr.text,
          descriptionEn: d.descEn.text,
          type: type,
          isPrivate: d.isPrivate,
          accessCode: d.accessCode.text,
          totalHours: double.tryParse(d.hours.text),
          logoFile: d.logoFile,
          showPriceHome: d.showPriceHome,
          closePackages: closePackages,
        );
        if (r != null) {
          list.onCourseUpdated(r);
          _saved = r;
          d.adopt(r);
        }
      }
      if (r == null && !closePackages && fp.lastApiError?.code == 'modes_in_use' && !quiet) {
        final n = int.tryParse('${apiErrorDetail(fp.lastApiError!)['packages'] ?? ''}');
        if (!mounted) return null;
        final ok = await appConfirm(
          context,
          message: n == null
              ? _t('بعض الباقات المفتوحة تستخدم طريقة تدريس شلتها. نقفلها ونحفظ التعديل؟', 'Some open packages use a way of teaching you removed. Close them and save the change?')
              : countText(n,
                  ar1: 'فيه باقة مفتوحة تستخدم طريقة تدريس شلتها. نقفلها ونحفظ التعديل؟',
                  ar2: 'فيه باقتين مفتوحة تستخدم طريقة تدريس شلتها. نقفلها ونحفظ التعديل؟',
                  arFew: '{n} باقات مفتوحة تستخدم طريقة تدريس شلتها. نقفلها ونحفظ التعديل؟',
                  arMany: '{n} باقة مفتوحة تستخدم طريقة تدريس شلتها. نقفلها ونحفظ التعديل؟',
                  en1: '1 open package uses a way of teaching you removed. Close it and save the change?',
                  en: '{n} open packages use a way of teaching you removed. Close them and save the change?'),
          confirmLabel: _t('اقفلها واحفظ', 'Close them and save'),
        );
        if (!ok || !mounted) return null;
        return await _persistPk(closePackages: true);
      }
      if (r == null && !quiet && mounted) {
        final e = fp.lastApiError;
        _showSnack(e == null ? (fp.errorMessage ?? 'error_please_retry'.tr) : apiErrorText(e), context.colors.danger);
      }
      return r;
    } finally {
      if (mounted) setState(() => _pkBusy = false);
    }
  }

  /// The course as the package form needs it (what the draft holds now: the modes follow "how I teach").
  CourseWithPackages _courseForPackages() {
    final fp = context.read<CourseFormProvider>();
    final c = _saved!;
    return CourseWithPackages(
      course: CourseBrief(
        id: c.id,
        nameAr: _draft.titleAr.text.trim(),
        nameEn: _draft.titleEn.text.trim(),
        subjectAr: '${fp.selectedSpecialization?['text'] ?? ''}',
        subjectEn: '${fp.selectedSpecialization?['text'] ?? ''}',
        modes: fp.packageModes,
        places: fp.packagePlaces,
        state: c.isPublished ? 'open' : 'draft',
        isPublished: c.isPublished,
        sellsByPackage: true,
        currency: fp.selectedCurrency.code,
      ),
      packages: _packages,
    );
  }

  /// The preview's price of a course sold by package: its cheapest package ("from 200 SAR" when there are several).
  String? _pkPriceText() {
    if (_packages.isEmpty) return null;
    final cheapest = _packages.reduce((a, b) => a.finalPrice <= b.finalPrice ? a : b);
    final label = packagePriceLabel(cheapest.finalPrice, cheapest.currency);
    return _packages.length == 1 ? label : '${'w28_wz_from'.tr} $label';
  }

  Future<void> _addPackage() async {
    if (_saved == null) return;
    final p = await openPackageForm(context, course: _courseForPackages());
    if (p == null || !mounted) return;
    setState(() => _packages = [..._packages.where((x) => x.id != p.id), p]..sort((a, b) => a.id.compareTo(b.id)));
  }

  Future<void> _editPackage(TeacherPackage pkg) async {
    final p = await openPackageForm(context, course: _courseForPackages(), package: pkg);
    if (p == null || !mounted) return;
    setState(() => _packages = [for (final x in _packages) x.id == p.id ? p : x]);
  }

  /// "Publish the course": save everything, then publish. The server's reason for a refusal is shown in words
  /// (`package_required` also takes the teacher to the packages step).
  Future<void> _publishPk() async {
    if (_pkBusy) return;
    final list = context.read<TeacherCoursesProvider>();
    final saved = await _persistPk();
    if (saved == null || !mounted) return;
    final reelOk = await _draft.reelCtrl.commit(saved.id);
    if (!mounted) return;
    if (!reelOk) _showSnack(_draft.reelCtrl.error ?? 'course_reel_upload_failed'.tr, context.colors.danger);
    if (!saved.isPublished) {
      setState(() => _pkBusy = true);
      final ok = await list.publishCourse(saved.id);
      if (!mounted) return;
      setState(() => _pkBusy = false);
      _saidKept = ok;
      if (!ok) {
        final e = list.lastApiError;
        _showSnack(e == null ? 'error_please_retry'.tr : apiErrorText(e), context.colors.danger);
        if (e?.code == 'package_required') setState(() => _step = CourseWizardStep.pricing);
        return;
      }
      _showSnack(list.isUnderReview(saved.id) ? _t('الدورة قيد المراجعة وتُنشر بعد الموافقة عليها', 'The course is in review and is published once approved') : 'course_published_success'.tr, context.colors.success);
    } else {
      _showSnack('course_updated_success'.tr, context.colors.success);
    }
    if (mounted) Navigator.of(context).pop(_saved);
  }

  /// "Save as a draft": the course stays on the server as a draft; the teacher leaves.
  Future<void> _saveDraftPk() async {
    if (_pkBusy) return;
    final saved = await _persistPk();
    if (saved == null || !mounted) return;
    await _draft.reelCtrl.commit(saved.id);
    if (!mounted) return;
    _sayDraftKept(context.read<TeacherCoursesProvider>());
    Navigator.of(context).pop(_saved);
  }

  /// Leaving midway: a draft is kept on the server once the name and the subject exist; a published course is left
  /// as it is. The notice says what was kept.
  Future<void> _leave() async {
    if (_leaving || _pkBusy) return;
    _leaving = true;
    try {
      final fp = context.read<CourseFormProvider>();
      // worth keeping: a draft already on the server, or a first step that is complete (a title, and the stage of a
      // study subject), so what the teacher wrote is never dropped without a word
      final worth = _saved != null ? !_saved!.isPublished : wizardStepIssue(CourseWizardStep.basics, _draft, fp) == null;
      TeacherCourse? kept;
      if (worth) kept = await _persistPk(quiet: true);
      if (!mounted) return;
      if (kept != null) _sayDraftKept(context.read<TeacherCoursesProvider>());
      Navigator.of(context).pop(_saved);
    } finally {
      _leaving = false;
    }
  }

  /// A tap on a step or an "Edit" of the review: any step when editing a course; when creating, backwards freely and
  /// forwards through the steps in between (each must pass).
  void _goTo(CourseWizardStep target) {
    if (target == _step) return;
    if (_isEdit || target.index < _step.index) return _setStep(target);
    for (var i = _step.index; i < target.index; i++) {
      final s = CourseWizardStep.values[i];
      if (!_stepOk(s)) return _setStep(s);
    }
    _setStep(target);
  }

  void _next() {
    if (_step.index + 1 >= CourseWizardStep.values.length) return;
    if (_stepOk(_step)) _setStep(CourseWizardStep.values[_step.index + 1]);
  }

  void _back() {
    if (_step.index > 0) _setStep(CourseWizardStep.values[_step.index - 1]);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final TeacherCoursesProvider listProvider = context.read<TeacherCoursesProvider>();
    final provider = context.watch<CourseFormProvider>();
    final canSave = (_draft.hasChanges(provider) || provider.listsChanged) && _draft.hasBasics;
    final last = _step == CourseWizardStep.review;
    final busy = provider.isLoading;
    final ready = canSave && !busy;

    void save({bool publish = true}) => _submit(publish: publish, listProvider: listProvider, formProvider: provider);

    final actions = WizardActions(
      removeCover: _removeCover,
      openPath: _openPathEditor,
      goTo: _goTo,
      toggleStatus: () => _toggleStatus(listProvider: listProvider),
      changeProgress: (s) => _changeProgressStatus(s, listProvider),
      addSlot: () => _openSlotSheet(),
      editSlot: (i) => _openSlotSheet(editIndex: i),
      deleteSlot: _deleteSlot,
      changeCover: _pickCover,
      confirmRemoveCover: _confirmRemoveCover,
    );

    final phone = wizardIsPhone(context);
    final title = wizardTitle(_draft);
    final students = widget.course?.studentsCount ?? 0;

    final hero = AppHero(
      aboveTitle: WzCrumb(
        here: _isEdit ? (title.isEmpty ? 'edit_course_title'.tr : title) : 't1_wz_new'.tr,
        onCourses: () => Navigator.maybePop(context),
      ),
      title: _isEdit ? 't1_wz_hero_edit'.tr : 't1_wz_hero_new'.tr,
      subtitle: _isEdit ? 't1_wz_hero_sub_edit2'.tr : 'th_wz_hero_sub'.tr,
      trailing: _isEdit
          ? AppStatusBadge(
              key: const ValueKey('wizard.status_tag'),
              label: appDigits('${_draft.isPublished ? 't1_wz_tag_published'.tr : 't1_wz_tag_draft'.tr}، '
                  '${countText(students, ar1: 'طالب واحد', ar2: 'طالبان', arFew: '$students طلاب', arMany: '$students طالبًا', ar0: 'بدون طلاب', en1: '1 student', en: '$students students', en0: 'no students')}'
                  .replaceAll('، ', AppConfig.lang == 'ar' ? '، ' : ', ')),
              tone: _draft.isPublished ? AppTone.success : AppTone.warning,
            )
          : null,
      // a wide page has no bar of its own: the help sits at the end of the title
      headAction: phone
          ? null
          : const HelpInfoButton(pageId: 'teacher.course_editor', onHero: true),
      bottom: WzHeroSteps(step: _step, onTap: _goTo, allDone: _isEdit),
    );

    // the one primary button: Next, then Publish (or keep as a draft) / Save edits on the last step
    final nextLabel = phone ? 't1_wz_next'.tr : wizardNextLine(_step);
    final publish = _draft.publishNew;
    final Widget primary;
    if (!last) {
      primary = AppButton.primary(key: const ValueKey('wizard.next'), label: nextLabel, expand: phone, onPressed: _next);
    } else if (_isEdit) {
      primary = AppButton.primary(
        key: const ValueKey('wizard.save_edits'),
        label: 'btn_save_edits'.tr,
        expand: phone,
        busy: busy,
        onPressed: ready ? () => save() : null,
      );
    } else {
      primary = AppButton.primary(
        key: const ValueKey('wizard.publish'),
        label: !canSave
            ? 'enter_course_title_first'.tr
            : !publish
                ? 't1_wz_save_draft'.tr
                : (phone ? 't1_wz_publish_short'.tr : 't1_wz_publish_all'.tr),
        expand: phone,
        busy: busy,
        onPressed: ready ? () => save(publish: publish) : null,
      );
    }

    // at the start: a draft while creating, the edits while editing (any step saves)
    final Widget? secondary = _isEdit
        ? (last
            ? null
            : AppButton.secondary(
                key: const ValueKey('wizard.save_edits'),
                label: phone ? 'save'.tr : 'btn_save_edits'.tr,
                icon: Icons.description_outlined,
                busy: busy,
                onPressed: ready ? () => save() : null,
              ))
        : AppButton.secondary(
            key: const ValueKey('wizard.save_draft'),
            label: phone ? 't1_wz_draft_short'.tr : 't1_wz_save_draft'.tr,
            icon: Icons.description_outlined,
            onPressed: ready ? () => save(publish: false) : null,
          );

    final pkBusy = busy || _pkBusy;
    final published = _saved?.isPublished ?? false;
    // a course with no package cannot be published: the last button adds one instead of failing on "Publish"
    final needsPackage = _saved != null && !published && _packages.isEmpty && !_pkLoading;
    final Widget pkPrimary = _step == CourseWizardStep.review && needsPackage
        ? AppButton.primary(key: const ValueKey('wizard.add_package'), label: _t('أضف باقة', 'Add a package'), icon: Icons.add_rounded, expand: phone, busy: pkBusy, onPressed: pkBusy ? null : _addPackage)
        : _step == CourseWizardStep.review
        ? AppButton.primary(
            key: const ValueKey('wizard.publish'),
            label: published ? 'btn_save_edits'.tr : (phone ? _t('نشر الدورة', 'Publish') : _t('نشر الدورة الآن', 'Publish the course now')),
            expand: phone,
            busy: pkBusy,
            onPressed: pkBusy || !_draft.hasBasics ? null : _publishPk,
          )
        : (_step == CourseWizardStep.pricing && _packages.isEmpty && !_pkLoading)
            ? AppButton.primary(key: const ValueKey('wizard.next'), label: _t('أضف الباقة الأولى', 'Add the first package'), expand: phone, busy: pkBusy, onPressed: _saved == null ? null : _addPackage)
            : AppButton.primary(key: const ValueKey('wizard.next'), label: nextLabel, expand: phone, busy: pkBusy, onPressed: pkBusy ? null : _next);
    final Widget? pkSecondary = published
        ? null
        : AppButton.secondary(
            key: const ValueKey('wizard.save_draft'),
            label: phone ? 't1_wz_draft_short'.tr : 't1_wz_save_draft'.tr,
            icon: Icons.description_outlined,
            onPressed: pkBusy || !_draft.hasBasics ? null : _saveDraftPk,
          );

    final (price, oldPrice, discount) = wizardPreviewPrice(_draft, provider);
    final grade = provider.targets.isEmpty ? '' : provider.targets.first.label;
    final teacherName = Provider.of<MyAuthProvider?>(context)?.currentUser?.name ?? '';
    final teacher = [teacherName, grade].where((e) => e.trim().isNotEmpty).join(AppConfig.lang == 'ar' ? '، ' : ', ');
    final side = <Widget>[
      WzPreviewCard(
        subjectKey: wizardSubjectKey(_draft, provider),
        title: title,
        live: provider.selectedTeachingType?['text'] == 'live', // as the real card draws it (course_row.dart)
        isPrivate: _draft.isPrivate,
        bytes: _draft.logoBytes,
        url: _draft.coverUrl,
        teacher: teacher,
        price: _pk ? _pkPriceText() : price,
        oldPrice: _pk ? null : oldPrice,
        discount: _pk ? null : discount,
        // sold by package: the price is the packages', and the tag says how the course is taught
        tag: _pk ? wizardHowTag(provider) : null,
        noPrice: _pk ? 'w28_wz_price_package'.tr : null,
      ),
      WzReadyCard(items: wizardReadyItems(_draft, provider, packages: _pk ? _packages.length : null)),
    ];

    return T2Scope(
      child: PopScope(
        // on a phone the footer has no Back: the system back walks the steps first
        canPop: !_pk && (!phone || _step.index == 0),
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_pk && !(phone && _step.index > 0)) {
            unawaited(_leave());
          } else {
            _back();
          }
        },
        child: BasePage(
          key: const ValueKey('course_form'),
          enableFooterWidget: false,
          // a wide page leaves through the trail over its title
          appBar: phone
              ? AppHeader(
                  title: _isEdit ? 'edit_course_title'.tr : 't1_wz_new'.tr,
                  actions: const [HelpInfoButton(pageId: 'teacher.course_editor')],
                )
              : null,
          child: FadeTransition(
            opacity: _fadeAnim,
            child: Column(children: [
              Expanded(
                child: Form(
                  key: _formKey,
                  child: T2HeroScroll(
                    // a new step opens at its top
                    key: ValueKey(_step),
                    hero: hero,
                    width: AppWidth.wide,
                    children: [
                      T2Columns(
                        startFlex: 2,
                        endFlex: 1,
                        start: [
                          WizardStepBody(
                            step: _step,
                            draft: _draft,
                            actions: actions,
                            flow: _pk
                                ? PackagesFlow(packages: _packages, loading: _pkLoading, onAdd: _saved == null ? null : _addPackage, onEdit: _editPackage)
                                : null,
                          ),
                        ],
                        end: side,
                      ),
                    ],
                  ),
                ),
              ),
              WzFoot(
                save: _pk ? pkSecondary : secondary,
                back: _step.index > 0
                    ? AppButton.secondary(key: const ValueKey('wizard.back'), label: 't1_wz_back'.tr, icon: Icons.arrow_back_rounded, onPressed: _back)
                    : null,
                hint: _isEdit ? null : (last && publish ? 't1_wz_or_draft'.tr : null),
                primary: _pk ? pkPrimary : primary,
              ),
            ]),
          ),
        ),
      ),
    );
  }

  // ── The cover (Tea1Wizard: "Change the cover" / "Remove" on the cover band) ──

  /// Gallery or camera, then the app's cropper (wide), then the form keeps the picture until Save.
  Future<void> _pickCover() async {
    final choice = await showAppSideSheet<ImageSheetChoice>(context, builder: (_) => const ImageSourceSheet());
    if (choice == null || choice == ImageSheetChoice.remove || !mounted) return;
    final xFile = await ImagePicker().pickImage(
      source: choice == ImageSheetChoice.camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 2400,
      maxHeight: 2400,
      imageQuality: 92,
    );
    if (xFile == null || !mounted) return;
    final cropped = await showAppImageCropper(context, await xFile.readAsBytes(), shape: CropShape.wide);
    if (cropped == null || !mounted) return;
    final file = XFile.fromData(cropped, name: 'photo.png', mimeType: 'image/png');
    _draft.logoBytes = await file.readAsBytes();
    _draft.logoFile = file;
    _draft.touch();
  }

  Future<void> _confirmRemoveCover() async {
    final ok = await appConfirm(context, message: 'cover_remove_confirm'.tr, danger: true, confirmLabel: 't1_wz_cover_remove'.tr);
    if (ok && mounted) await _removeCover();
  }
}

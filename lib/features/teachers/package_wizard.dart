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
//
// D-2950 .. D-2954 (the offer): after the name and "how it is taught" the form asks one-to-one or group (offer/offer_type_fields),
// where (offer/offer_place_fields: the centre with its address prefilled from the profile, the student's home for
// one-to-one, or by agreement), and the times (a group's fixed schedule = the recurrence slot; one-to-one = the
// teacher's listed times or by agreement, plus the weekly number: offer/offer_times_editor), then the price, the seats and
// «أوافق على كل طالب قبل الدفع». fx1228: the essentials are the name, the sessions and their minutes, the price in the
// package's currency and the seats; the optional weeks and the currency moved under «خيارات أكثر»; Save with a
// problem scrolls to the first marked block ([packageFirstErrorBlock]) and opens the folded options when it is
// inside; on a phone the type and place options stack with the glyph beside the words; the week is read Sunday
// first in Arabic ([packageWeekOrder]). Plan W32: the courses are one horizontal strip (offer/package_course_strip) and
// the form is a box whose top names the course; the way of teaching and «جماعي» are chosen by themselves; the name
// fills itself (offer_labels' packageAutoTitle) until the teacher types his own; a package at the centre names one of
// his centres (offer/package_center_pick), whose hours and other classes are said on the times at once. A course package is never pre-reviewed (D-2930): its one button is «احفظ وافتح
// الحجز», and the review wording and panels stay only for an old package with no course.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_image_cropper.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/hubs/packages_hub.dart' show packagesPhoneOff;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX;
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/map_picker/app_map_picker.dart' show showAppMapPicker;
import 'package:flutter_education_app/design/app_depth.dart' show AppExpandCard;
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_picker.dart' show RecurrencePicker;
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show RecurrenceRule, recurrenceTimeWire;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredCourseForm;
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/courses/packages_desk/package_bookings_page.dart' show openPackageBookingsLink;
import 'package:flutter_education_app/features/courses/seats/seat_contact_card.dart' show SeatContactCard;
import 'package:flutter_education_app/features/courses/seats/seat_inbox.dart' show SeatReasonBody, seatDeclineReasons;
import 'package:flutter_education_app/features/profile/student_open.dart' show StudentTap;
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatsApi, seatRequestsOff;
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/features/teachers/centers/center_form_sheet.dart' show showCenterForm;
import 'package:flutter_education_app/features/teachers/centers/centers_api.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart';
import 'package:flutter_education_app/features/teachers/offer/package_center_pick.dart';
import 'package:flutter_education_app/features/teachers/offer/package_course_strip.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_place_fields.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_times_editor.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_type_fields.dart';
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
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
              ? t('قريب تضبط التكرار الأسبوعي من هنا. ولين ذاك الوقت اتفق على المواعيد مع طلابك.',
                  'A weekly repeat is set here soon. Until then you agree the times with your students.')
              : t('الباقة لها جدول محفوظ.', 'The package has a saved schedule.'),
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
      PackageSaveAction.submit => resubmit ? t('احفظ وأرسلها للمراجعة من جديد', 'Save and resubmit for review') : t('احفظ وأرسل للمراجعة', 'Save and send for review'),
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

/// A package's mode chosen on [c]: the place follows (the only one the course offers, else asked), and the seats take
/// the mode's default (none for recorded). PLAN decision 8.
void applyPackageMode(PackageDraft d, CourseBrief c, String? mode) {
  d.mode = mode;
  final places = mode == null ? const <String>[] : c.placesFor(mode);
  d.place = mode == 'in_person'
      ? (places.contains(d.place) || d.place == 'agreed' ? d.place : (places.length == 1 ? places.first : null))
      : null;
  d.arrangeWithStudent = d.place == 'agreed';
  // D-2933: a taught package is one-to-one or a group (a home visit is one-to-one); recorded has no type
  if (mode != null && mode != 'recorded') d.groupType ??= d.place == 'home' ? 'individual' : 'group';
  d.seats = PackageSeatRule.usesSeats(mode) ? (d.seats ?? PackageSeatRule.defaultSeats(mode, d.place, groupType: d.kind)) : null;
}

/// The way of teaching a new package starts on: the first the course offers of live → in person → recorded, so «جماعي»
/// shows at once (plan W32, A3).
String? preferredPackageMode(CourseBrief c) => const ['live', 'in_person', 'recorded'].where(allowedPackageModes(c).contains).firstOrNull;

/// The course wizard's currency switch: off = every price is in riyals.
const String kCourseCurrencyFeatureKey = 'course_form.currency';

/// The currencies the form offers: the riyal, the dollar while the course wizard's currency switch is on, and a saved
/// package's own ([current]) when it is another one. One choice = the form draws no picker.
List<String> packageCurrencyChoices([String? current]) => [
      'SAR',
      if (!AppConfig.disableList.contains(kCourseCurrencyFeatureKey)) 'USD',
      if (current != null && current != 'SAR' && current != 'USD' && kPackageCurrencies.contains(current)) current,
      if (current == 'USD' && AppConfig.disableList.contains(kCourseCurrencyFeatureKey)) 'USD',
    ];

/// The fields of the package form in the order they are drawn, each with its block: course · title · mode · type ·
/// place · numbers · times · price · seats; anything else is inside «خيارات أكثر» (more).
const List<(String, String)> kPackageErrorOrder = [
  ('course', 'course'),
  ('title', 'title'),
  ('mode', 'mode'),
  ('group_type', 'type'),
  ('place', 'place'),
  ('location', 'place'),
  ('area', 'place'),
  ('center', 'place'),
  ('sessions_count', 'numbers'),
  ('session_minutes', 'numbers'),
  ('time_mode', 'times'),
  ('weekly_sessions', 'times'),
  ('time_slots', 'times'),
  ('schedule', 'times'),
  ('price', 'price'),
  ('max_students', 'seats'),
  ('approval', 'seats'),
];

/// The block of the first problem in [errs], in the form's order (null = no problem).
String? packageFirstErrorBlock(Map<String, String> errs) {
  if (errs.isEmpty) return null;
  for (final (field, block) in kPackageErrorOrder) {
    if (errs.containsKey(field)) return block;
  }
  return 'more';
}

/// The fields inside «خيارات أكثر» that have their own mark to scroll to, in the order they are drawn.
const List<String> kPackageMoreFields = ['description', 'cover', 'outline', 'duration_weeks', 'start_date', 'discount_percent'];

/// The first problem inside «خيارات أكثر» that has its own mark (null = none: the options' header is shown).
String? packageFirstMoreField(Map<String, String> errs) => kPackageMoreFields.where(errs.containsKey).firstOrNull;

/// The form's block of a server field (422 `bad_value {field}`, 400 `package_locked {fields}`).
String packageErrorBlock(String field) => switch (field) {
      'arrange_with_student' => 'place',
      'area_id' => 'area',
      'center_id' => 'center',
      'max_students' => 'max_students',
      _ => field,
    };

/// Opens the package form: [course] = the course the new package is made in (null = the form asks which, and sends a
/// teacher with no course to course creation); [package] = an existing one to edit (its course is its own). Returns the
/// saved package, or null when nothing was saved.
Future<TeacherPackage?> openPackageForm(
  BuildContext context, {
  CourseWithPackages? course,
  TeacherPackage? package,
  TeachersApi? api,
  RecurrenceSlotBuilder? recurrenceSlot,
  List<PackageClash> clashes = const [],
}) =>
    Navigator.of(context).push<TeacherPackage>(MaterialPageRoute(
      settings: RouteSettings(name: package == null ? '/teacher/packages/new' : '/teacher/packages/${package.id}'),
      builder: (_) => PackageWizardPage(api: api, initial: package, course: course, recurrenceSlot: recurrenceSlot, clashes: clashes),
    ));

/// The centre refused a time (plan W32): outside its hours, or every room is in use.
bool _isCenterTime(Object e) => const {'center_closed', 'center_busy'}.contains(teachersErrorCode(e));

/// Opening a package was refused for its times: the teacher already teaches then (409 `time_taken`, D-3111), or the
/// centre is closed or in use.
bool isPackageClash(Object e) => teachersErrorCode(e) == 'time_taken' || _isCenterTime(e);

/// The times a refusal ([isPackageClash]) named.
List<PackageClash> packageClashesOf(Object e) =>
    e is ApiException ? PackageClash.listFrom(e.detail, note: _isCenterTime(e) ? teachersErrorText(e) : null) : const [];

String _refusalText(Object e) {
  final l = _isCenterTime(e) ? packageClashesOf(e) : const <PackageClash>[];
  return l.isEmpty ? teachersErrorText(e) : l.map(packageClashText).join('\n');
}

/// The refusal stays on screen until it is answered (D-3160): which time clashes with which package, and «change the
/// times», which opens the form on the clashing days; once saved, the package is opened as the teacher asked. Returns
/// the package as last saved, or null when nothing changed.
Future<TeacherPackage?> resolvePackageClash(BuildContext context, {required TeachersApi api, required int packageId, required Object error}) async {
  TeacherPackage? last;
  var refusal = error;
  while (context.mounted) {
    final go = await appConfirm(context,
        message: 'w32_clash_open'.tr.replaceAll('{clash}', _refusalText(refusal)), confirmLabel: 'w32_clash_edit'.tr, cancelLabel: 'ds_back'.tr);
    if (!go || !context.mounted) return last;
    try {
      final full = await api.package(packageId);
      if (!context.mounted) return last;
      final clashes = packageClashesOf(refusal);
      final saved = await openPackageForm(context, api: api, package: full, clashes: clashes);
      if (saved == null) return last;
      last = saved;
      if (saved.isOpenNow) return saved;
      last = await api.quickPackage(packageId, open: true);
      showAppNotice('pkd_package_opened'.tr);
      return last;
    } catch (e) {
      if (!isPackageClash(e)) {
        showAppNotice(teachersErrorText(e), error: true);
        return last;
      }
      refusal = e;
    }
  }
  return last;
}

/// The package form's page: the form over a [PackageDraft], with the teacher's courses for its first question.
/// [course] = the course it belongs to (fixed); null = ask (or, when editing, find it from [initial]).
class PackageWizardPage extends StatefulWidget {
  const PackageWizardPage({super.key, this.api, this.initial, this.course, this.recurrenceSlot, this.seatsApi, this.centersApi, this.clashes = const []});

  /// The times a refused opening named ([resolvePackageClash]): marked on their days as soon as the form shows.
  final List<PackageClash> clashes;

  final TeachersApi? api;

  /// The teacher's seat policy (the default approval of a new package).
  final SeatsApi? seatsApi;

  /// The teacher's centres (tests).
  final CentersApi? centersApi;

  /// null = a new package.
  final TeacherPackage? initial;

  /// The course a new package is made in (null = the form asks first).
  final CourseWithPackages? course;
  final RecurrenceSlotBuilder? recurrenceSlot;

  @override
  State<PackageWizardPage> createState() => _PackageWizardPageState();
}

class _PackageWizardPageState extends State<PackageWizardPage> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  late final PackageDraft _d = widget.initial == null ? PackageDraft() : PackageDraft.of(widget.initial!);
  bool _busy = false;
  bool _loading = false;
  String? _error;
  late Map<String, String> _serverErrs = widget.clashes.isEmpty
      ? const {}
      : {_d.kind == 'group' ? 'schedule' : 'time_slots': widget.clashes.map(packageClashText).join('\n')};

  /// The days of the last save (or of the refused opening) that clash with another package of mine (409 `time_taken`).
  late List<PackageClash> _clashes = widget.clashes;
  CourseBrief? _course;
  List<CourseBrief> _courses = const [];
  Map<int, (int, int)> _counts = const {};

  /// The package as the server last answered (a failed cover after a save edits this one, not a new copy).
  late TeacherPackage? _saved = widget.initial;

  /// The draft as the form filled it by itself: anything else is the teacher's change, whether by touch, keyboard or a
  /// screen reader.
  String? _untouched;
  bool _filling = false;
  bool get _clean => _filling || _untouched == null || _untouched == _snapshot();

  /// A change the page makes by itself (the course, the centre, the policy arrived): an unchanged form stays unchanged.
  void _fill(VoidCallback f) {
    final clean = _clean;
    setState(f);
    if (clean) _markClean();
  }

  /// Once the form has drawn what it was given (it fills its own defaults then).
  void _markClean() {
    if (_filling) return;
    _filling = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _filling = false;
      if (mounted) _untouched = _snapshot();
    });
  }

  String _snapshot() => jsonEncode([_d.toLinkedJson(), _d.coverBytes?.length]);

  Future<void> _leave(bool didPop, Object? _) async {
    if (didPop || _busy) return;
    if (!_clean && !await appConfirmDiscard(context)) return;
    if (mounted) Navigator.of(context).pop();
  }

  bool get _editing => widget.initial != null;
  int get _booked => widget.initial?.seatsTaken ?? 0;

  /// D-2941: the server locks the shape on any live booking (a waiting request included): its `offer.locked`, else
  /// (an older server) a taken seat.
  bool get _locked => widget.initial?.offerLocked ?? false;

  /// My centre address (GET /me/teacher/center-address: the exact address only, never the city), the default of a
  /// new centre package; null until the answer arrives.
  String? _defaultCenter;

  /// The typed address may be saved as mine (the server's `can_save`: my card has no centre address); false until
  /// the answer arrives. Shown whenever it is true, also when the prefill came from my last package (D-2935).
  bool _canSaveCenter = false;

  /// Where [_defaultCenter] came from: card (my profile) | package (my last centre package) | profile (an older
  /// server: the profile) | null.
  String? _centerSource;

  Future<void> _loadDefaultCenter() async {
    try {
      final a = await _api.centerAddress();
      if (mounted) {
        _fill(() {
          _defaultCenter = a.address.isEmpty ? null : a.address;
          _centerSource = a.address.isEmpty ? null : a.source;
          _canSaveCenter = a.canSave;
        });
      }
    } catch (_) {}
  }

  // ── my centres (plan W32, B) ──

  late final CentersApi _centersApi = widget.centersApi ?? CentersApi();

  /// The form asks for a centre: the switch is on and the server knows the centres.
  bool _centersOn = !teachCentersOff();
  bool _centersLoading = true;
  String? _centersError;
  List<TeachCenter> _centers = const [];
  final Map<int, CenterAvailability> _availability = {};
  final Set<int> _asked = {};

  Future<void> _loadCenters() async {
    try {
      final l = await _centersApi.mine();
      if (!mounted) return;
      _fill(() {
        _centers = l;
        _centersLoading = false;
        _centersError = null;
        _d.centersKnown = true;
        _d.center = l.where((c) => c.id == _d.centerId).firstOrNull;
      });
    } catch (e) {
      if (!mounted) return;
      final status = e is ApiException ? e.statusCode : null;
      _fill(() {
        _centersLoading = false;
        // switched off, or an older server: the typed address, as before the centres
        _centersOn = !const {403, 404, 405}.contains(status);
        _centersError = _centersOn ? teachersErrorText(e) : null;
      });
    }
  }

  /// The chosen centre's hours and the times other teachers fill, read once ([again] after its hours changed).
  Future<void> _needCenter(int id, {bool again = false}) async {
    if (!_asked.add(id) && !again) return;
    try {
      final a = await _centersApi.availability(id, packageId: _saved?.id);
      if (mounted) setState(() => _availability[id] = a);
    } catch (_) {
      _asked.remove(id); // the centre's own hours still warn; the server checks on opening
    }
  }

  Future<TeachCenter?> _centerForm([TeachCenter? edit]) async {
    final saved = await showCenterForm(context, center: edit, api: _centersApi);
    if (saved == null || !mounted) return null;
    setState(() {
      final i = _centers.indexWhere((c) => c.id == saved.id);
      _centers = i < 0 ? [..._centers, saved] : ([..._centers]..[i] = saved);
      if (_d.centerId == saved.id) _d.center = saved;
      _availability.remove(saved.id);
    });
    unawaited(_needCenter(saved.id, again: true));
    return saved;
  }

  /// The policy answered (a failed or pending read leaves the new package's approval to the server's default).
  bool _policyLoaded = false;

  /// D-2938: a new package's approval starts on the modes the teacher set in his policy (an unset mode = the form's
  /// default: approve at home / by agreement, auto otherwise). Read also while the requests are switched off, so a
  /// package saved then keeps his policy for when they are on again.
  Future<void> _loadPolicy() async {
    try {
      final p = await (widget.seatsApi ?? SeatsApi()).explicitPolicy();
      if (mounted) {
        _fill(() {
          _d.approvalPolicy = p;
          _policyLoaded = true;
        });
      }
    } catch (_) {}
  }

  /// A new package whose approval the teacher never saw or moved leaves `approval` out, so the server applies his
  /// policy: the requests are switched off (the switch is hidden), or his policy could not be read. Agreed times
  /// always send approve.
  bool get _serverApproval =>
      !_editing && !_d.approvalTouched && !_d.approvalForced && _d.kind != null && (seatRequestsOff() || !_policyLoaded);

  @override
  void initState() {
    super.initState();
    _markClean();
    // the profile's centre: a new centre package starts on it, and a profile without one offers to save it
    _loadDefaultCenter();
    if (!_editing) _loadPolicy();
    if (_centersOn) _loadCenters();
    _course = widget.course?.course;
    if (_course != null) {
      if (!_editing) _applyCourse(_course!);
    } else {
      _loadCourses();
    }
  }

  Future<void> _loadCourses() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await _api.coursesPackages();
      if (!mounted) return;
      _fill(() {
        _loading = false;
        _courses = [for (final c in all) c.course];
        _counts = {for (final c in all) c.course.id: (c.packagesTotal, c.packagesOpen)};
        if (_editing) {
          _course = _courses.where((c) => c.id == widget.initial!.courseId).firstOrNull;
        } else if (_courses.length == 1) {
          _course = _courses.first;
          _applyCourse(_course!);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = teachersErrorText(e);
      });
    }
  }

  /// The way of teaching and the type the last course gave: another course gives its own, unless the teacher chose.
  String? _givenMode, _givenType;

  /// A new package takes the course's currency, its first way of teaching ([preferredPackageMode]) and «جماعي».
  void _applyCourse(CourseBrief c) {
    _d.courseId = c.id;
    _d.currency = kPackageCurrencies.contains(c.currency) ? c.currency : _d.currency;
    final chosen = _d.mode != null && _d.mode != _givenMode && allowedPackageModes(c).contains(_d.mode);
    // one-to-one stays only when the teacher chose it: a course taught at the student's home gave it by itself
    if (_d.groupType == (_givenType ?? 'group')) _d.groupType = null;
    applyPackageMode(_d, c, chosen ? _d.mode : preferredPackageMode(c));
    // a group never meets at the student's home: a course offering nothing else is one-to-one
    if (_d.place == 'home' && _d.groupType == 'group') _d.groupType = 'individual';
    if (!chosen) _givenMode = _d.mode;
    _givenType = _d.groupType;
  }

  Future<void> _newCourse() async {
    await Navigator.of(context).push<Object?>(MaterialPageRoute(builder: (_) => deferredCourseForm()));
    if (mounted) await _loadCourses();
  }

  Future<void> _save() async {
    final errs = packageFormErrors(_d, locked: _locked, booked: _booked);
    if (errs.isNotEmpty) {
      setState(() {
        _serverErrs = errs;
        _error = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _serverErrs = const {};
      _clashes = const [];
    });
    try {
      final id = _saved?.id;
      var p = id == null ? await _api.createPackage(_d, serverApproval: _serverApproval) : await _api.updatePackage(id, _d);
      _saved = p;
      if (_d.coverBytes != null) {
        p = await _api.uploadPackageCover(p.id, _d.coverBytes!, _d.coverName ?? 'cover.png');
        _saved = p;
        _d.coverBytes = null;
        _d.coverName = null;
        _d.coverUrl = p.pendingCoverUrl ?? p.coverUrl;
      }
      var done = (_editing ? 'tof_saved' : 'tof_created').tr;
      if (p.isLinked) {
        // D-2930: a course package is published at once, never reviewed first
        if (!_editing && p.isOpenNow) done = 'pko_saved_open'.tr;
      } else if (p.state == 'rejected' && !packagesReviewOff()) {
        p = await _api.submitPackage(p.id);
        _saved = p;
        done = t('انرسلت الباقة للمراجعة من جديد', 'The package was sent for review again');
      } else if (p.state == 'in_review') {
        done = t('الباقة تحت المراجعة، وتنفتح للطلاب أول ما تتم الموافقة عليها', 'The package is in review; it opens for students once approved');
      } else if (p.hasPendingChanges) {
        done = t('انحفظت تعديلاتك وتنتظر الموافقة', 'Your changes are saved and wait for approval');
      }
      if (!mounted) return;
      showAppNotice(done);
      Navigator.of(context).pop(p);
    } catch (e) {
      if (!mounted) return;
      final code = teachersErrorCode(e);
      // the student's home while home visits are switched off (403 feature_disabled): say so plainly
      final homeOff = code == 'feature_disabled' && _d.mode == 'in_person' && _d.place == 'home';
      final text = homeOff ? 'pko_r2_home_off'.tr : (code == 'feature_disabled' ? 'pko_r2_feature_off'.tr : teachersErrorText(e));
      final detail = e is ApiException ? e.detail : const {};
      final field = e is ApiException ? e.field : null;
      final lockedFields = [if (detail['fields'] case final List l) for (final f in l) if (f is String) f else if (f is Map && f['field'] != null) '${f['field']}'];
      setState(() {
        _busy = false;
        _clashes = isPackageClash(e) ? packageClashesOf(e) : const [];
        _serverErrs = switch (code) {
          // D-3111: I already teach then: said on the clashing day's own row
          'time_taken' || 'center_closed' || 'center_busy' => {_d.kind == 'group' ? 'schedule' : 'time_slots': text},
          'seats_below_booked' || 'seats_required' || 'seats_not_used' => {'max_students': text},
          // the centre itself: the link waits for the admins, or it is gone
          'center_pending' || 'center_not_found' => {'center': text},
          'mode_not_offered' => {'mode': text},
          'course_required' || 'course_not_found' => {'course': text},
          // D-2954: the offer's problems land on their block
          'bad_value' when field != null => {packageErrorBlock(field): text},
          'package_locked' => {for (final f in lockedFields) packageErrorBlock(f): 'pko_locked_field'.tr},
          'slot_in_use' => {'time_slots': 'pko_slot_in_use'.tr},
          // D-3102: a group opened without its weekly schedule
          'schedule_required' => {'schedule': 'w27t_err_schedule'.tr},
          'feature_disabled' when homeOff => {'place': text},
          _ => const {},
        };
        // a booked time the teacher removed comes back, locked
        if (code == 'slot_in_use') {
          for (final t in PackageTime.listFrom(detail['slots'])) {
            _d.timeSlots.removeWhere(t.same);
            _d.timeSlots.add(t.copyWith(taken: true));
          }
          final sorted = sortPackageTimes(_d.timeSlots);
          _d.timeSlots
            ..clear()
            ..addAll(sorted);
        }
        _error = _serverErrs.isEmpty || code == 'package_locked' || homeOff ? text : null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final noCourses = !_loading && _course == null && _courses.isEmpty && !_editing && _error == null;
    final oldPackage = _editing && widget.initial!.courseId == null;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _leave,
      child: T2Scope(
      child: BasePage(
        appBar: AppHeader(title: _editing ? t('تعديل الباقة', 'Edit the package') : t('باقة جديدة', 'New package')),
        child: SafeArea(
          child: oldPackage
              ? Center(
                  child: AppEmpty(
                    key: const ValueKey('package.old'),
                    icon: Icons.inventory_2_outlined,
                    title: t('باقة قديمة', 'An older package'),
                    message: t('هذي الباقة مو مرتبطة بدورة، فما تتعدّل من هنا. أنشئ باقة جديدة داخل وحدة من دوراتك.',
                        'This package is not linked to a course, so it is not edited here. Create a new package inside one of your courses.'),
                  ),
                )
              : noCourses
              ? Center(
                  child: AppEmpty(
                    key: const ValueKey('package.nocourse'),
                    icon: Icons.menu_book_outlined,
                    title: t('أنشئ دورة أول', 'Create a course first'),
                    message: t('الباقة تتبع دورة. أنشئ دورتك وبعدين أضف لها باقاتها.', 'A package belongs to a course. Create your course, then add its packages.'),
                    actionLabel: t('إنشاء دورة', 'Create a course'),
                    onAction: _newCourse,
                  ),
                )
              : PackageWizardForm(
                  draft: _d,
                  package: _saved,
                  course: _course,
                  courses: _courses,
                  coursesLoading: _loading,
                  packageCounts: _counts,
                  centers: !_centersOn
                      ? null
                      : PackageCenters(
                          items: _centers,
                          loading: _centersLoading,
                          error: _centersError,
                          availability: _availability,
                          onNeed: _needCenter,
                          onCreate: _centerForm,
                          onEdit: _centerForm,
                          onRetry: () {
                            setState(() {
                              _centersLoading = true;
                              _centersError = null;
                            });
                            _loadCenters();
                          },
                        ),
                  onPickCourse: (c) => setState(() {
                    _course = c;
                    _serverErrs = const {};
                    _applyCourse(c);
                  }),
                  onNewCourse: _newCourse,
                  reviewOn: !packagesReviewOff(),
                  locked: _locked,
                  booked: _booked,
                  busy: _busy,
                  error: _error,
                  errors: _serverErrs,
                  clashes: _clashes,
                  recurrenceSlot: widget.recurrenceSlot,
                  areas: TeacherAreas.platform,
                  defaultCenter: _defaultCenter,
                  defaultCenterSource: _centerSource,
                  canSaveCenter: _canSaveCenter,
                  lockedFields: _saved?.offer.lockedFields ?? const [],
                  onSave: _save,
                ),
        ),
      ),
      ),
    );
  }
}

/// The one package form over a [PackageDraft] it edits in place: course, name, how it is taught (type, place), the
/// number of lessons and their length, the times, price, seats; everything else under one folded "More options".
class PackageWizardForm extends StatefulWidget {
  const PackageWizardForm({
    super.key,
    required this.draft,
    required this.onSave,
    this.course,
    this.courses = const [],
    this.coursesLoading = false,
    this.packageCounts = const {},
    this.centers,
    this.onPickCourse,
    this.onNewCourse,
    this.locked = false,
    this.booked = 0,
    this.busy = false,
    this.error,
    this.errors = const {},
    this.recurrenceSlot,
    this.package,
    this.reviewOn = true,
    this.today,
    this.onPickCover,
    this.areas,
    this.moreOpen = false,
    this.defaultCenter,
    this.defaultCenterSource,
    this.canSaveCenter = false,
    this.pickTime,
    this.lockedFields = const [],
    this.clashes = const [],
  });

  /// My centres (plan W32); null = switched off: the typed address alone.
  final PackageCenters? centers;

  /// Course id → (its packages, the open ones), on the strip's cards.
  final Map<int, (int, int)> packageCounts;

  /// The times the server refused because the teacher or the centre is busy then, each said on its own day.
  final List<PackageClash> clashes;

  /// The teacher's centre address (GET /me/teacher/center-address): a new package held at the centre starts on it.
  /// Null or empty = none.
  final String? defaultCenter;

  /// Where [defaultCenter] came from (the server's `source`): card | package | profile (an older server) | null.
  final String? defaultCenterSource;

  /// The server said the typed address may be saved as his centre address (`can_save`, D-2935): only then is the
  /// switch shown.
  final bool canSaveCenter;

  /// The fields the server locks (its `offer.locked` list); empty = the shape fields while [locked].
  final List<String> lockedFields;

  /// Picks a listed time (tests); null = the platform time picker.
  final PackageTimePicker? pickTime;

  /// Where the area picker reads from (the page gives the platform country's); null = no area field.
  final Future<TeacherAreas> Function()? areas;

  final PackageDraft draft;
  final VoidCallback onSave;

  /// The course of the package (null = not chosen yet), the teacher's courses to choose from, and what a choice does.
  final CourseBrief? course;
  final List<CourseBrief> courses;
  final bool coursesLoading;
  final ValueChanged<CourseBrief>? onPickCourse;
  final VoidCallback? onNewCourse;

  /// [locked] = students joined: the sessions, schedule and start date no longer change; [booked] = the seats taken.
  final bool locked, busy;
  final int booked;

  /// The saved package (null = a new one): its review state is explained above the form.
  final TeacherPackage? package;
  final bool reviewOn;

  /// Picks and crops a cover (default: the file picker, then the 16:9 cropper); null = cancelled.
  final Future<({Uint8List bytes, String name})?> Function(BuildContext context)? onPickCover;

  /// A banner for a failure that belongs to no field, and the problems by field (the server's, set by the page).
  final String? error;
  final Map<String, String> errors;
  final RecurrenceSlotBuilder? recurrenceSlot;
  final DateTime? today;

  /// The folded "More options" starts open (tests, and a form that failed inside it).
  final bool moreOpen;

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

/// The fields students joining lock (D-2941, the server's SHAPE_FIELDS) when the server sends no list of its own.
const Set<String> kPackageShapeFields = {
  'sessions_count', 'session_minutes', 'schedule', 'start_date', 'mode', 'place', 'group_type', 'time_mode', 'weekly_sessions',
};

class _PackageWizardFormState extends State<PackageWizardForm> {
  PackageDraft get _d => widget.draft;

  /// [field] no longer changes: the server's list when it sent one, else the shape fields while locked. The weeks,
  /// price, seats, title, address text, approval and extra times are never in the default set.
  bool _isLocked(String field) =>
      widget.lockedFields.isNotEmpty ? widget.lockedFields.contains(field) : widget.locked && kPackageShapeFields.contains(field);

  Widget _dim(bool locked, Widget child) => locked ? Opacity(opacity: kPackageLockedOpacity, child: child) : child;
  Map<String, String> _errs = const {};
  late final _title = TextEditingController(text: _d.title);
  late final _desc = TextEditingController(text: _d.description);
  late final _goal = TextEditingController(text: _d.goal);
  late final _location = TextEditingController(text: _d.location);

  /// The clashes still in the form: one whose day or time the teacher changed since is gone.
  List<PackageClash> get _liveClashes {
    if (widget.clashes.isEmpty) return const [];
    final rule = _d.kind == 'group' ? RecurrenceRule.fromJson(_d.schedule) : null;
    return [
      for (final x in widget.clashes)
        if ((x.note == null || _refusedHere) &&
            (_d.kind == 'group'
                ? rule != null && rule.startOn(x.time.day) == x.time.minutes && (rule.meetingDays.isEmpty || rule.meetingDays.contains(x.time.day))
                : _d.timeSlots.any(x.time.same)))
          x,
    ];
  }

  /// The centre the server's last answer spoke of: its refusals leave with it.
  int? _refusedCenter;
  bool get _refusedHere => _atCenter && _d.centerId == _refusedCenter;

  final GlobalKey _clashKey = GlobalKey(debugLabel: 'package.clash');

  Map<String, String> get _all => {
        ..._errs,
        for (final MapEntry(:key, :value) in widget.errors.entries)
          if ((widget.clashes.isEmpty || (key != 'schedule' && key != 'time_slots') || _liveClashes.isNotEmpty) && (key != 'center' || _refusedHere)) key: value,
      };

  @override
  void dispose() {
    _errTimer?.cancel();
    _title.dispose();
    _desc.dispose();
    _goal.dispose();
    _location.dispose();
    super.dispose();
  }

  /// The default centre was put in the location once (a cleared field stays clear).
  bool _adopted = false;

  /// A new package held at the centre takes the teacher's default centre location while its own is empty.
  void _adoptDefaultCenter() {
    final v = widget.defaultCenter?.trim() ?? '';
    if (_adopted || widget.package != null || v.isEmpty || !_atCenter || _d.centerId != null || _location.text.trim().isNotEmpty) return;
    // the address of one of my centres is chosen by its name, not typed again
    if (widget.centers?.items.any((x) => x.address?.trim() == v) ?? false) return;
    _adopted = true;
    _location.text = v;
    _d.location = v;
  }

  // ── the name fills itself (A4, A5) ──

  /// The last name the form gave. The name follows the choices while it is this one or empty.
  String? _autoTitle;
  bool get _titleFollows => widget.package == null && widget.course != null && (_d.title.trim().isEmpty || _d.title == _autoTitle);

  void _syncTitle() {
    final course = widget.course;
    if (widget.package != null || course == null) return;
    final next = packageAutoTitle(courseName: course.name, subject: course.subject, mode: _d.mode, groupType: _d.kind, place: _d.place);
    if (_titleFollows && _d.title != next) {
      _d.title = next;
      _title.text = next;
    }
    _autoTitle = next;
  }

  // ── the seats (A6) ──

  /// The number the teacher typed for each type; the other type keeps its own default.
  final Map<String, int> _typedSeats = {};

  void _followSeats() => _d.seats = !PackageSeatRule.usesSeats(_d.mode)
      ? null
      : _typedSeats[_d.kind] ?? PackageSeatRule.defaultSeats(_d.mode, _d.place, groupType: _d.kind);

  // ── the centre (B10, B15) ──

  /// The teacher chose a centre or «another address» here: the main centre is not put back.
  bool _centerTouched = false;

  /// «Open now» as it was before a centre still waiting for approval closed it.
  bool? _openBefore;

  void _adoptCenter() {
    final own = widget.package, typed = _d.location.trim();
    final untyped = typed.isEmpty || typed == widget.defaultCenter?.trim();
    if (!_centerTouched && _d.centerId == null && _atCenter && (own == null || own.place != 'center') && untyped) {
      if (widget.centers?.preferred case final x?) _useCenter(x);
    }
    if (_atCenter && widget.centers != null && _d.centerId != null) {
      final id = _d.centerId!;
      if (_needed != id) {
        _needed = id;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.centers?.onNeed?.call(id);
        });
      }
    }
  }

  /// The centre whose availability was asked for last.
  int? _needed;

  void _useCenter(TeachCenter? x) {
    if (x == null && _d.centerId != null) {
      // «another address» starts empty (or on my own typed one), never on the centre's
      final was = _d.center?.address ?? widget.package?.offer.placeAddress;
      if (_location.text.trim() == (was ?? '').trim()) {
        _location.clear();
        _d.location = '';
      }
    }
    _d
      ..centerId = x?.id
      ..center = x;
    // a package cannot open at a centre still waiting for approval: it is saved closed until then
    if (widget.package == null) {
      if (x?.pending ?? false) {
        _openBefore ??= _d.open;
        _d.open = false;
      } else if (_openBefore != null) {
        _d.open = _openBefore!;
        _openBefore = null;
      }
    }
  }

  Future<void> _newCenter() async {
    final x = await widget.centers?.onCreate?.call();
    if (x == null || !mounted) return;
    _set(() {
      _centerTouched = true;
      _useCenter(x);
    });
  }

  Future<void> _editCenter(TeachCenter center) async {
    final x = await widget.centers?.onEdit?.call(center);
    if (x != null && mounted) _set(() => _useCenter(x));
  }

  /// Why the centre cannot take a class of the package then (null = it can, or no centre is chosen). A time the server
  /// already refused is said once.
  String? _centerProblem(int day, String start) {
    if (!_atCenter || _d.sessionMinutes <= 0) return null;
    if (_liveClashes.any((x) => x.time.day == day && x.time.start == start)) return null;
    return centerTimeProblem(widget.centers?.availabilityOf(_d.centerId), day, start, _d.sessionMinutes);
  }

  Map<int, String> _centerDayProblems() {
    final r = _d.kind == 'group' ? RecurrenceRule.fromJson(_d.schedule) : null;
    if (r == null || r.allDay) return const {};
    return {
      for (final d in r.meetingDays)
        if (r.startOn(d) case final at?)
          if (_centerProblem(d, recurrenceTimeWire(at)) case final p?) d: p,
    };
  }

  @override
  void initState() {
    super.initState();
    _refusedCenter = _d.centerId;
    // a number that is not the default was typed before (a saved package, a draft handed in)
    if ((_d.kind, _d.seats) case (final k?, final n?) when n != PackageSeatRule.defaultSeats(_d.mode, _d.place, groupType: k)) _typedSeats[k] = n;
    _adoptCenter();
    _adoptDefaultCenter();
    _proposeWeekly();
    _syncTitle();
    if (widget.course != null) _showOpeningClash();
  }

  /// The form was opened on a clash ([resolvePackageClash]): it starts at the clashing days, once the course is known
  /// (the times are drawn then).
  void _showOpeningClash() {
    if (widget.clashes.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showFirstError(widget.errors);
    });
  }

  @override
  void didUpdateWidget(covariant PackageWizardForm old) {
    super.didUpdateWidget(old);
    if (!identical(old.clashes, widget.clashes) || !identical(old.errors, widget.errors)) _refusedCenter = _d.centerId;
    if (old.course?.id != widget.course?.id && widget.package == null) {
      // the course gave its way of teaching and its type: the seats and the group's days follow
      _followSeats();
      if (_d.kind != 'group') {
        _groupSchedule = _d.schedule ?? _groupSchedule;
        _d.schedule = null;
      } else {
        _d.schedule ??= packageScheduleSynced(_groupSchedule, sessionsCount: _d.sessionsCount, sessionMinutes: _d.sessionMinutes);
      }
      if (old.course != null) _errs = const {};
    }
    _adoptCenter();
    if (old.defaultCenter != widget.defaultCenter) _adoptDefaultCenter();
    _proposeWeekly(); // the page set the course's mode
    _syncTitle();
    // the server refused a field: show it
    if (widget.errors.isNotEmpty && !identical(old.errors, widget.errors)) {
      _showFirstError(widget.errors);
    } else if (old.course == null && widget.course != null) {
      _showOpeningClash();
    }
  }

  /// The group's schedule while the form is on «انفرادي» (a one-to-one package sends none).
  Map<String, dynamic>? _groupSchedule;

  /// The teacher moved to «جماعي» here: a saved package gets the weekly proposal too, never «لا يتكرر».
  bool _typeSwitched = false;

  /// The weekly schedule was proposed once: «لا يتكرر» picked after that stays as the teacher left it.
  bool _weeklyProposed = false;

  /// A new group starts on a weekly schedule (its start date's weekday at 5 PM, [_pickerSlot]'s defaults) instead of
  /// «لا يتكرر», which no open group may be saved with (D-3102). Never while another slot draws the times: the teacher
  /// must see what he saves.
  void _proposeWeekly() {
    if (_weeklyProposed || (widget.package != null && !_typeSwitched) || widget.recurrenceSlot != null || _d.kind != 'group') return;
    _weeklyProposed = true;
    if (_d.schedule != null) return;
    final now = widget.today ?? DateTime.now();
    var start = _pickerStart(_d.startDate ?? now);
    // today's 5 PM has passed: the first class is tomorrow, never one already gone
    if (_d.startDate == null && !start.isAfter(now)) start = DateTime(start.year, start.month, start.day + 1, start.hour);
    final rule = RecurrenceRule.from(start, end: start.add(Duration(minutes: _d.sessionMinutes > 0 ? _d.sessionMinutes : 60)));
    _d.startDate = rule.startDate;
    _d.schedule = packageScheduleSynced(rule.toJson(), sessionsCount: _d.sessionsCount, sessionMinutes: _d.sessionMinutes);
  }

  DateTime _pickerStart(DateTime day) => DateTime(day.year, day.month, day.day, 17);

  bool get _atCenter => _d.mode == 'in_person' && _d.place == 'center';

  void _set(VoidCallback f, {bool naming = false}) => setState(() {
        f();
        _adoptCenter();
        _adoptDefaultCenter();
        _proposeWeekly();
        if (!naming) _syncTitle(); // a name being typed (or cleared) is left alone
        if (_errs.isNotEmpty) _errs = packageFormErrors(_d, today: widget.today, locked: widget.locked, booked: widget.booked);
      });

  void _press() {
    final e = packageFormErrors(_d, today: widget.today, locked: widget.locked, booked: widget.booked);
    if (e.isNotEmpty) {
      setState(() => _errs = e);
      _showFirstError(e);
      return;
    }
    widget.onSave();
  }

  /// The form's blocks a problem scrolls to (a long form on a phone: the marked field is often above the button).
  final Map<String, GlobalKey> _anchors = {
    for (final k in const ['course', 'mode', 'type', 'place', 'times', 'title', 'numbers', 'price', 'seats', 'more', ...kPackageMoreFields])
      k: GlobalKey(debugLabel: 'package.anchor.$k'),
  };

  /// The top of the form's box: a picked course brings it into view, the strip still above it.
  final GlobalKey _bandKey = GlobalKey(debugLabel: 'package.band');

  void _pickCourse(CourseBrief course) {
    widget.onPickCourse?.call(course);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _bandKey.currentContext;
      if (!mounted || ctx == null || !ctx.mounted) return;
      Scrollable.ensureVisible(ctx, alignment: .4, duration: AppMotion.of(context).slow, curve: AppMotion.curve);
    });
  }

  /// A problem inside the folded options opened them.
  bool _moreForced = false;

  /// Waits for the folded options to open before the scroll to a field inside them.
  Timer? _errTimer;

  void _scrollTo(String anchor) {
    final ctx = _anchors[anchor]?.currentContext;
    if (!mounted || ctx == null || !ctx.mounted) return;
    Scrollable.ensureVisible(ctx, alignment: 0.08, duration: AppMotion.of(context).base, curve: AppMotion.curve);
  }

  /// Brings the first problem (in the form's order) into view, opening «خيارات أكثر» when it is inside: its header
  /// first, then (once open) the marked field itself.
  void _showFirstError(Map<String, String> errs) {
    final block = packageFirstErrorBlock(errs);
    if (block == null) return;
    _errTimer?.cancel();
    final inside = block == 'more' ? packageFirstMoreField(errs) : null;
    final opening = block == 'more' && !(widget.moreOpen || _moreForced);
    if (opening) setState(() => _moreForced = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (block == 'times' && _clashKey.currentContext != null) {
        Scrollable.ensureVisible(_clashKey.currentContext!, alignment: 0.3, duration: AppMotion.of(context).base, curve: AppMotion.curve);
        return;
      }
      if (inside == null || opening) _scrollTo(block);
      if (inside == null) return;
      if (!opening) {
        _scrollTo(inside);
        return;
      }
      final m = AppMotion.of(context);
      _errTimer = Timer(m.slow + m.fast, () => _scrollTo(inside));
    });
  }

  Widget _anchor(String k, Widget child) => KeyedSubtree(key: _anchors[k], child: child);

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

  Widget _err(BuildContext context, String key) => _all[key] == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: AppSpace.xxs),
          child: Text(_all[key]!, key: ValueKey('package.error.$key'), style: AppType.meta(context).copyWith(color: context.colors.danger)),
        );

  // ── 1 · the course ─────────────────────────────────────────────────────────

  /// The strip is drawn while there is a course to choose: never when the package (or the page) fixed it.
  bool get _choosing => widget.coursesLoading || (widget.package == null && widget.courses.isNotEmpty);

  EdgeInsets get _inner => MediaQuery.sizeOf(context).width < 700 ? AppSpace.card : AppSpace.cardWide;

  Widget _courseStrip(BuildContext context) => AppCard(
        padding: const EdgeInsets.only(top: AppSpace.sm),
        child: PackageCourseStrip(
          inset: _inner.left,
          courses: widget.courses,
          selectedId: widget.course?.id,
          packageCounts: widget.packageCounts,
          loading: widget.coursesLoading,
          onPick: _pickCourse,
          onNewCourse: widget.onNewCourse,
          error: _all['course'],
        ),
      );

  /// The top of the form's box: which course the package is in.
  Widget _band(BuildContext context, CourseBrief course) {
    final c = context.colors;
    final tone = subjectColors(context, course.subjectAr.isNotEmpty ? course.subjectAr : course.subjectEn).tone;
    final name = course.name.isEmpty ? course.subject : course.name;
    final sub = [if (course.name.isNotEmpty) course.subject, course.grade].where((x) => x.isNotEmpty).join(' · ');
    return Container(
      key: _bandKey,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: Color.lerp(c.cardBg, tone.tint, .6),
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width))),
        border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline)),
      ),
      child: Row(key: const ValueKey('package.course.band'), children: [
        AppIconBox(icon: Icons.menu_book_rounded, tone: tone),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('pkn_in_course'.tr.replaceAll('{course}', name), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
            if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
      ]),
    );
  }

  // ── 2 · how it is taught ───────────────────────────────────────────────────

  Widget _modeQuestion(BuildContext context) {
    final course = widget.course;
    if (course == null) return const SizedBox.shrink();
    final c = context.colors;
    final modes = allowedPackageModes(course);
    final fixedMode = _isLocked('mode') && widget.package != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (modes.length == 1 || fixedMode)
        TeaLabeled(
          t('طريقة التدريس', 'How it is taught'),
          Text(packageModeLabel(_d.mode ?? modes.first), key: const ValueKey('package.mode.fixed'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
        )
      else
        TeaLabeled(
          t('كيف تدرّس هالباقة؟', 'How is this package taught?'),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            TeaGrid(min: 150, columns: 3, children: [
              for (final m in modes)
                TeaOption(key: ValueKey('package.mode.$m'), title: packageModeLabel(m), selected: _d.mode == m, onTap: () => _set(() => _setMode(course, m))),
            ]),
            _err(context, 'mode'),
          ]),
          required: true,
        ),
      if (widget.locked && _d.mode != 'recorded') ...[
        const SizedBox(height: AppSpace.xs),
        Text('pko_locked_note'.tr, key: const ValueKey('package.offer.locked'), style: AppType.meta(context).copyWith(color: c.textMedium)),
      ],
    ]);
  }

  // ── 2b · one-to-one or a group, 2c · where, 2d · the times (D-2950 .. D-2953) ──

  void _setMode(CourseBrief course, String m) {
    applyPackageMode(_d, course, m);
    _followSeats();
  }

  /// Switches between one-to-one and a group: a group never meets at the student's home, a one-to-one package
  /// keeps no group schedule, and the seats are the type's own ([_followSeats]).
  void _setType(CourseBrief course, String k) {
    _d.groupType = k;
    if (k == 'group' && _d.place == 'home') _d.place = course.placesFor('in_person').contains('center') ? 'center' : 'agreed';
    if (k == 'individual') {
      _groupSchedule = _d.schedule ?? _groupSchedule;
      _d.schedule = null;
    } else {
      // back to the group: its days and times as the teacher left them, else a weekly proposal ([_proposeWeekly])
      _d.schedule ??= packageScheduleSynced(_groupSchedule, sessionsCount: _d.sessionsCount, sessionMinutes: _d.sessionMinutes);
      _weeklyProposed = _d.schedule != null;
      _typeSwitched = true;
    }
    _d.arrangeWithStudent = _d.place == 'agreed';
    _followSeats();
  }

  void _setPlace(String p) {
    _d.place = p;
    _d.arrangeWithStudent = p == 'agreed';
    _followSeats(); // the untouched seats follow the place (home = 1 student)
  }

  Widget _offerQuestions(BuildContext context, CourseBrief course) {
    final kind = _d.kind;
    if (kind == null) return const SizedBox.shrink();
    final placeLocked = _isLocked('place');
    // home visits switched off (kill switch courses.home_visits): no «بيت الطالب», unless a locked package is there
    final choices = packagePlaceChoices(kind, course.placesFor('in_person'));
    if (placeLocked && _d.place == 'home' && !choices.contains('home')) choices.insert(choices.length - 1, 'home');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _gap(),
      _anchor('type', PackageTypeQuestion(value: kind, locked: _isLocked('group_type'), error: _all['group_type'], onChanged: (k) => _set(() => _setType(course, k)))),
      if (_d.mode == 'in_person') ...[
        _gap(),
        _anchor(
          'place',
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            PackagePlaceQuestion(
              choices: choices,
              value: _d.place,
              locked: placeLocked,
              error: _all['place'],
              onChanged: (p) => _set(() => _setPlace(p)),
            ),
            if (_atCenter) ...[_gap(), _centerBlock(context)],
            if (_d.place == 'home' && widget.areas != null) ...[_gap(), _areaField()],
          ]),
        ),
      ],
    ]);
  }

  Widget _areaField() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        TeacherAreaField(
          key: const ValueKey('package.area'),
          areas: widget.areas!,
          label: 'u6_area_wz'.tr,
          value: _d.area,
          onChanged: (a) => _set(() => _d.area = a),
        ),
        _err(context, 'area'),
      ]);

  /// Which of my centres, its data on a card; «عنوان آخر» = the typed address. The address alone while the centres are
  /// switched off.
  Widget _centerBlock(BuildContext context) {
    final centers = widget.centers;
    if (centers == null) return _centerFields(context);
    final id = _d.centerId, own = widget.package;
    final chosen = id == null
        ? null
        : centers.byId(id) ??
            _d.center ??
            // a centre no longer in my list: what the package itself knows of it
            TeachCenter(id: id, name: own?.centerName ?? 'pko_place_center'.tr, address: own?.offer.placeAddress);
    return PackageCenterPick(
      centers: centers,
      value: chosen,
      locked: _isLocked('place') || _isLocked('teach_center_id'),
      error: _all['center'],
      onPick: (x) => _set(() {
        _centerTouched = true;
        _useCenter(x);
      }),
      onCreate: centers.onCreate == null ? null : _newCenter,
      onEdit: centers.onEdit == null ? null : _editCenter,
      other: _centerFields(context),
    );
  }

  /// The centre's address (prefilled from the profile, editable, the map) and its area.
  Widget _centerFields(BuildContext context) {
    final profile = widget.defaultCenter?.trim() ?? '';
    return PackageCenterAddress(
      controller: _location,
      onChanged: (v) => _set(() => _typeAddress(v)),
      area: widget.areas == null ? null : _areaField(),
      // «من ملفك» / «من آخر باقة لك» only while the prefilled address is unchanged (D-2935)
      source: profile.isNotEmpty && _location.text.trim() == profile ? (widget.defaultCenterSource ?? 'card') : null,
      canSave: widget.canSaveCenter,
      save: _d.saveCenterAddress,
      onSave: (v) => _set(() => _d.saveCenterAddress = v),
      onMap: _openMap,
      error: _all['location'],
    );
  }

  void _typeAddress(String v) {
    _d.location = v;
    _centerTouched = true;
    // the centres are switched off and the saved centre's address was changed: it is a typed address now
    if (_d.centerId != null) {
      _d
        ..centerId = null
        ..center = null
        ..centersKnown = true;
    }
  }

  Future<void> _openMap() async {
    final r = await showAppMapPicker(context, typed: _location.text);
    if (r == null || !mounted) return;
    _set(() {
      _location.text = r.address;
      _typeAddress(r.address);
    });
  }

  /// A group published before D-3102 with no schedule may get its schedule set once, students or not. "No schedule"
  /// is the server's: none stored at all (a stored rule the picker cannot read, e.g. no start date, counts as set).
  bool get _scheduleFirstSet => widget.package != null && (widget.package!.schedule?.isEmpty ?? true);

  /// A group's fixed weekly schedule (the recurrence slot): the teacher sets it, the students see it and pick nothing
  /// (D-3102, D-3107). One-to-one: who sets the times (fixed | slots | agreed), the times and the weekly number.
  Widget _timesQuestion(BuildContext context) {
    final c = context.colors;
    if (_d.kind == 'group') {
      final slot = widget.recurrenceSlot ?? _pickerSlot;
      final schedLocked = _isLocked('schedule') && !_scheduleFirstSet;
      // a clash is said on its day's row; a rule with no such rows (every day, another slot) says them all below
      final clashes = _liveClashes;
      final onRows = clashes.isNotEmpty && widget.recurrenceSlot == null && (RecurrenceRule.fromJson(_d.schedule)?.meetingDays.isNotEmpty ?? false);
      return TeaLabeled(
        'pko_times_group'.tr,
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('w27t_group_sub'.tr, key: const ValueKey('package.times.group_sub'), style: AppType.meta(context).copyWith(color: c.textMedium)),
          const SizedBox(height: AppSpace.xs),
          Opacity(
            opacity: schedLocked ? kPackageLockedOpacity : 1,
            child: IgnorePointer(ignoring: schedLocked, child: slot(context, _d.schedule, (r) => _set(() => _d.schedule = r))),
          ),
          if (!schedLocked) ...[
            const SizedBox(height: AppSpace.xs),
            Text('w31_group_other_times'.tr, key: const ValueKey('package.times.group_other'), style: AppType.meta(context).copyWith(color: c.textMedium)),
          ],
          if (_isLocked('schedule') && _scheduleFirstSet) ...[
            const SizedBox(height: AppSpace.xs),
            Text('w27t_first_set_note'.tr, key: const ValueKey('package.times.first_set'), style: AppType.meta(context).copyWith(color: c.textMedium)),
          ],
          if (schedLocked) ...[
            const SizedBox(height: AppSpace.xs),
            Text(t('انضم طلاب لهالباقة: الجدول وتاريخ البداية ما يتغيرون.', 'Students have joined: the schedule and the start date no longer change.'),
                style: AppType.meta(context).copyWith(color: c.textMedium)),
          ],
          if (clashes.isNotEmpty && !onRows)
            Padding(
              key: _clashKey,
              padding: const EdgeInsets.only(top: AppSpace.xxs),
              child: Text(clashes.map(packageClashText).join('\n'), key: const ValueKey('package.error.schedule'), style: AppType.meta(context).copyWith(color: c.danger)),
            )
          else if (!onRows)
            _err(context, 'schedule'),
        ]),
        // an open group needs its weekly times (D-3102); a closed draft may wait
        required: _d.open && !schedLocked,
      );
    }
    final mode = _d.effectiveTimeMode ?? 'slots';
    final weekly = _d.effectiveWeekly ?? PackageDraft.kPackageDefaultWeekly;
    final fixed = mode == 'fixed';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      PackageTimeModeQuestion(
        key: const ValueKey('package.times'),
        mode: mode,
        weekly: weekly,
        locked: _isLocked('time_mode') || _isLocked('weekly_sessions'),
        error: _all['time_mode'],
        weeklyError: _all['weekly_sessions'],
        onMode: (m) => _set(() => _d.timeMode = m),
        onWeekly: (n) => _set(() => _d.weeklySessions = n),
      ),
      if (mode == 'slots' || fixed) ...[
        const SizedBox(height: AppSpace.sm),
        PackageSlotsEditor(
          key: ValueKey(fixed ? 'package.slots.fixed' : 'package.slots'),
          slots: _d.timeSlots,
          weekly: weekly,
          fixed: fixed,
          // the clashing times are said under their own days
          error: _liveClashes.isEmpty ? _all['time_slots'] : null,
          clashes: _liveClashes,
          problems: [
            for (final x in _d.timeSlots)
              if (_centerProblem(x.day, x.start) case final p?) (x, p),
          ],
          errorKey: _clashKey,
          pickTime: widget.pickTime,
          confirmRemove: (t) => appConfirm(context, message: 'pko_slot_requested_confirm'.tr.replaceAll('{t}', packageTimeText(t)), danger: true, confirmLabel: 'pko_remove_time'.tr),
          onChanged: (l) => _set(() => _d.timeSlots
            ..clear()
            ..addAll(l)),
        ),
      ],
    ]);
  }

  /// «أوافق على كل طالب قبل الدفع» (D-2938): locked on when the student proposes the times; hidden for a recorded
  /// package and when the requests are switched off (kill switch `courses.seat_requests`) and nothing forces it.
  Widget _approvalSwitch(BuildContext context) {
    final forced = _d.approvalForced;
    if (!_d.approvalShown) return const SizedBox.shrink();
    final on = _d.effectiveApproval == 'approve';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppSwitchTile(
        key: const ValueKey('package.approval'),
        icon: Icons.how_to_reg_rounded,
        title: 'pko_approval'.tr,
        subtitle: forced ? 'pko_approval_forced'.tr : (on ? 'pko_approval_on' : 'pko_approval_off').tr,
        value: on,
        onChanged: forced ? null : (v) => _set(() => _d.setApproval(v)),
      ),
      _err(context, 'approval'),
    ]);
  }

  // ── the name, the numbers, the price and the seats ──────────────────────────────────────────────────

  Widget _titleField(BuildContext context) => _anchor(
        'title',
        AppField(
          key: const ValueKey('package.title'),
          controller: _title,
          label: t('اسم الباقة', 'Package name'),
          helper: _titleFollows ? 'pkn_title_auto'.tr : null,
          hint: appDigits('tof_title_hint'.tr),
          required: true,
          maxLength: 200,
          errorText: _all['title'],
          onChanged: (v) => _set(() => _d.title = v, naming: true),
        ),
      );

  /// The number of lessons and how long each is: before the times, because the end line counts them.
  Widget _numbers(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      // only the really locked numbers fade (D-2941); the optional weeks are under «خيارات أكثر»
      _anchor('numbers', TeaGrid(min: 150, columns: 2, gap: AppSpace.md, children: [
        _dim(
          _isLocked('sessions_count'),
          AppNumberField(
            key: const ValueKey('package.sessions'),
            initialValue: _d.sessionsCount,
            label: 'tof_sessions'.tr,
            min: 1,
            max: 200,
            required: true,
            enabled: !_isLocked('sessions_count'),
            helper: _all['sessions_count'],
            onChanged: (v) => _set(() {
              _d.sessionsCount = (v ?? 0).toInt();
              _syncSchedule();
            }),
          ),
        ),
        _dim(
          _isLocked('session_minutes'),
          AppNumberField(
            key: const ValueKey('package.minutes'),
            initialValue: _d.sessionMinutes,
            label: 'tof_minutes'.tr,
            min: 15,
            max: 240,
            step: 15,
            required: true,
            enabled: !_isLocked('session_minutes'),
            helper: _all['session_minutes'],
            onChanged: (v) => _set(() {
              _d.sessionMinutes = (v ?? 0).toInt();
              _syncSchedule();
            }),
          ),
        ),
      ])),
      if (_isLocked('sessions_count') || _isLocked('session_minutes')) ...[
        const SizedBox(height: AppSpace.xs),
        Text('tof_locked_numbers'.tr, key: const ValueKey('package.locked.note'), style: AppType.meta(context).copyWith(color: context.colors.textMedium)),
      ],
      ]);

  Widget _essentials(BuildContext context) {
    final seatsUsed = PackageSeatRule.usesSeats(_d.mode);
    final cur = AppCurrencyX.fromCode(_d.currency);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      // the price in the package's currency (the course's; another one is under «خيارات أكثر»)
      _anchor(
        'price',
        AppNumberField(
          key: const ValueKey('package.price'),
          initialValue: _d.price,
          label: 'tof_price'.tr.replaceAll('{cur}', AppConfig.lang == 'ar' ? cur.symbol : cur.code),
          min: 0,
          max: 1000000,
          step: 10,
          decimals: 2,
          helper: _all['price'] ?? 'tof_price_help'.tr,
          onChanged: (v) => _set(() => _d.price = (v ?? 0).toDouble()),
        ),
      ),
      if (_d.mode != null) ...[
        _gap(),
        SizedBox(key: _anchors['seats']),
        // D-3101: imposed times hold one student; another student at other times is another package
        if (_d.isIndividualFixed)
          Row(key: const ValueKey('package.seats.fixed'), children: [
            ExcludeSemantics(child: Icon(Icons.person_outline_rounded, size: AppIconSize.md, color: context.colors.textMedium)),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text('w27t_fixed_one'.tr, style: AppType.label(context).copyWith(color: context.colors.textDark))),
          ])
        else if (seatsUsed)
          AppNumberField(
            key: ValueKey('package.seats.${_d.mode}.${_d.place}.${_d.kind}'),
            initialValue: _d.seats,
            label: _d.isIndividual ? 'pko_seats_individual'.tr : t('عدد المقاعد', 'Seats'),
            min: widget.booked > 1 ? widget.booked : 1,
            max: 500,
            required: true,
            helper: _all['max_students'] ??
                (widget.booked > 0
                    ? t('المحجوز ${widget.booked}: ما ينزل العدد عنه', '${widget.booked} booked: the number cannot go below it')
                    : _d.mode == 'in_person' && _d.place == 'home'
                        ? t('زيارة منزلية: غالباً طالب وحد', 'A home visit: usually one student')
                        : _d.isIndividual
                            ? 'pko_seats_individual_help'.tr
                            : null),
            onChanged: (v) => _set(() {
              _d.seats = v?.toInt();
              if (v != null) _d.maxStudents = v.toInt();
              if ((_d.kind, _d.seats) case (final k?, final n?)) _typedSeats[k] = n;
            }),
          )
        else
          Text(t('الباقة المسجّلة ما لها مقاعد: ينضم لها اللي يبي.', 'A recorded package has no seats: anyone can join.'),
              key: const ValueKey('package.noseats'), style: AppType.meta(context).copyWith(color: context.colors.textMedium)),
      ],
      _gap(),
      _approvalSwitch(context),
    ]);
  }

  /// The numbers changed: the rule follows them, unless it is locked (any schedule change is refused then).
  void _syncSchedule() {
    if (!widget.locked) {
      _d.schedule = packageScheduleSynced(_d.schedule, sessionsCount: _d.sessionsCount, sessionMinutes: _d.sessionMinutes);
    }
  }

  // ── more options ───────────────────────────────────────────────────────────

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
        label: has ? t('غلاف الباقة', 'The package cover') : t('ما فيه غلاف للحين', 'No cover yet'),
        child: PackageCoverImage(key: const ValueKey('package.cover.preview'), url: _d.coverUrl, bytes: _d.coverBytes, subject: _d.subject),
      ),
      const SizedBox(height: AppSpace.xs),
      Text(
        _d.coverBytes != null
            ? t('صورة جديدة: تنرفع وقت الحفظ.', 'A new image: it is uploaded when you save.')
            : waiting
                ? t('هالغلاف ينتظر موافقة الإدارة، والطلاب يشوفون الغلاف المعتمد لين توافق.',
                    'This cover waits for approval; students see the approved cover until then.')
                : t('صورة عريضة (16:9) بصيغة JPG أو PNG أو WEBP، حتى 5 ميجابايت.', 'A wide image (16:9), JPG, PNG or WEBP, up to 5 MB.'),
        style: AppType.meta(context).copyWith(color: waiting ? c.warning : c.textMedium),
      ),
      _err(context, 'cover'),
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
            label: t('ارجع عن الصورة الجديدة', 'Undo the new image'),
            icon: DirIcons.undo,
            onPressed: () => _set(() {
              _d.coverBytes = null;
              _d.coverName = null;
            }),
          ),
      ]),
    ]);
  }

  /// The shared Repeat section (D-1570). Its first date is the package's start date, and picking a first date in
  /// it moves the start date with it, so the two never disagree. Locked (someone joined): drawn disabled.
  Widget _pickerSlot(BuildContext context, Map<String, dynamic>? rule, ValueChanged<Map<String, dynamic>?> onChanged) {
    final start = _pickerStart(_d.startDate ?? DateTime.now());
    return RecurrencePicker(
      rule: RecurrenceRule.fromJson(rule),
      start: start,
      end: start.add(Duration(minutes: _d.sessionMinutes > 0 ? _d.sessionMinutes : 60)),
      fixedCount: _d.sessionsCount > 0 ? _d.sessionsCount : null,
      enabled: !_isLocked('schedule') || _scheduleFirstSet,
      label: t('التكرار', 'Repeat'),
      // each weekday its own time, the end of the course and the hint (fx1229)
      perDayTimes: true,
      hint: 'w29d_hint'.tr,
      dayErrors: {..._centerDayProblems(), for (final x in _liveClashes) x.time.day: packageClashText(x)},
      errorKey: _clashKey,
      onChanged: (r) {
        if (r != null) _d.startDate = r.startDate;
        onChanged(r?.toJson());
      },
    );
  }

  Widget _more(BuildContext context) {
    final c = context.colors;
    Widget label(String s) => Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: Text(s, style: AppType.section(context)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      SizedBox(key: _anchors['description']),
      AppField(
        key: const ValueKey('package.description'),
        controller: _desc,
        label: t('الوصف', 'Description'),
        hint: t('وش يصير في الحصص ولمن تناسب', 'What happens in the sessions and who it suits'),
        maxLines: 4,
        maxLength: 4000,
        errorText: _all['description'],
        onChanged: (v) => _set(() => _d.description = v),
      ),
      const SizedBox(height: AppSpace.sm),
      AppField(
        key: const ValueKey('package.goal'),
        controller: _goal,
        label: t('الهدف', 'Goal'),
        hint: t('وش يوصل له الطالب في النهاية', 'Where the student gets to by the end'),
        maxLength: 300,
        onChanged: (v) => _set(() => _d.goal = v),
      ),
      const SizedBox(height: AppSpace.sm),
      AppDropdown<String>(
        key: const ValueKey('package.level'),
        decoration: InputDecoration(labelText: t('المستوى', 'Level')),
        value: kPackageLevels.contains(_d.level) ? _d.level : null,
        items: [for (final l in kPackageLevels) DropdownMenuItem(value: l, child: Text(packageLevelLabel(l), overflow: TextOverflow.ellipsis))],
        onChanged: (v) => _set(() => _d.level = v ?? _d.level),
      ),
      _gap(),
      label(t('الغلاف', 'Cover')),
      SizedBox(key: _anchors['cover']),
      _cover(context),
      _gap(),
      label(t('محتوى الباقة', 'What the package covers')),
      Text(t('قسّم الباقة إلى أجزاء، ولكل جزء نقاطه. يشوفها الطالب قبل ما ينضم.', 'Split the package into parts, each with its points. Students see it before they join.'),
          style: AppType.meta(context).copyWith(color: c.textMedium)),
      const SizedBox(height: AppSpace.sm),
      SizedBox(key: _anchors['outline']),
      PackageOutlineEditor(key: const ValueKey('package.outline'), outline: _d.outline, onChanged: () => _set(() {})),
      _err(context, 'outline'),
      _gap(),
      label('tof_more_length'.tr),
      SizedBox(key: _anchors['duration_weeks']),
      AppNumberField(
        key: const ValueKey('package.weeks'),
        initialValue: _d.durationWeeks,
        label: 'tof_weeks'.tr,
        min: kPackageMinWeeks,
        max: kPackageMaxWeeks,
        helper: _all['duration_weeks'],
        onChanged: (v) => _set(() => _d.durationWeeks = v?.toInt()),
      ),
      SizedBox(key: _anchors['start_date'], height: AppSpace.sm),
      TeaPick(
        key: const ValueKey('package.start'),
        label: t('تبدأ', 'Starts'),
        // the first class's day (the group's schedule may start after the date picked)
        value: switch (packageFirstDay(_d.kind == 'group' ? _d.schedule : null, _d.startDate)) { final d? => packageDayLabel(d), _ => '' },
        hint: t('اختر التاريخ (اختياري)', 'Choose the date (optional)'),
        icon: Icons.calendar_today_outlined,
        onTap: _isLocked('start_date') ? null : _pickDate,
        onClear: _isLocked('start_date') || _d.startDate == null ? null : () => _set(() => _d.startDate = null),
      ),
      _err(context, 'start_date'),
      if (widget.package == null) ...[
        _gap(),
        // D-2930: a course package opens at once (no review first); off = saved closed
        AppSwitchTile(
          key: const ValueKey('package.open'),
          icon: Icons.lock_open_rounded,
          title: t('افتح الباقة للحجز الحين', 'Open it for booking now'),
          subtitle: 'pko_open_sub'.tr,
          value: _d.open,
          onChanged: (v) => _set(() => _d.open = v),
        ),
      ],
      _gap(),
      label('tof_more_price'.tr),
      SizedBox(key: _anchors['discount_percent']),
      AppNumberField(
        key: const ValueKey('package.discount'),
        initialValue: _d.discountPercent,
        label: t('الخصم ٪ (اختياري)', 'Discount % (optional)'),
        min: 0,
        max: 90,
        step: 5,
        helper: _all['discount_percent'],
        onChanged: (v) => _set(() => _d.discountPercent = (v ?? 0).toInt()),
      ),
      // the course's currency unless the teacher picks another; locked once the server says so (paid students)
      if (packageCurrencyChoices(_d.currency).length > 1) ...[
        const SizedBox(height: AppSpace.sm),
        _dim(
        _isLocked('currency'),
        AppDropdown<String>(
          key: const ValueKey('package.currency'),
          decoration: InputDecoration(labelText: t('العملة', 'Currency'), helperText: _isLocked('currency') ? 'pko_r2_currency_locked'.tr : null),
          value: kPackageCurrencies.contains(_d.currency) ? _d.currency : 'SAR',
          items: [
            for (final cur in packageCurrencyChoices(_d.currency))
              DropdownMenuItem(value: cur, child: Text('${AppCurrencyX.fromCode(cur).label} ($cur)', overflow: TextOverflow.ellipsis)),
          ],
          onChanged: _isLocked('currency') ? null : (v) => _set(() => _d.currency = v ?? _d.currency),
        ),
        ),
      ],
      // D-2937: a one-to-one package has no waiting list (its seats and times say when it is full)
      if (_d.mode != 'recorded' && !_d.isIndividual) ...[
        const SizedBox(height: AppSpace.sm),
        TeaLabeled(
          'tof_full_q'.tr,
          TeaGrid(min: 170, columns: 2, children: [
            for (final (o, k) in const [('none', 'tof_full_none'), ('waitlist', 'tof_full_wait')])
              TeaOption(key: ValueKey('package.overbook.$o'), title: k.tr, hint: '${k}_sub'.tr, selected: _d.overbook == o, onTap: () => _set(() => _d.overbook = o)),
          ]),
        ),
      ],
      if (!packagesPhoneOff()) ...[
        const SizedBox(height: AppSpace.xs),
        AppSwitchTile(
          key: const ValueKey('package.phone'),
          icon: Icons.phone_outlined,
          title: 'u6_wz_phone'.tr,
          subtitle: (_d.mode == 'in_person' ? 'u6_wz_phone_open' : 'u6_wz_phone_seat').tr,
          value: _d.showPhone,
          onChanged: (v) => _set(() => _d.showPhone = v),
        ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final saveLabel = widget.package != null
        ? t('حفظ الباقة', 'Save the package')
        : _d.open
            ? 'pko_save_open'.tr
            : t('إنشاء الباقة', 'Create the package');
    final hero = TeaHero(
      kicker: widget.package == null ? t('باقة جديدة', 'New package') : t('تعديل الباقة', 'Edit the package'),
      title: widget.package == null || widget.package!.title.isEmpty ? t('باقة لدورتك', 'A package for your course') : widget.package!.title,
      subtitle: 'tof_hero_sub'.tr,
    );
    final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      // only an old package with no course is reviewed (D-2930)
      if (widget.package case final p?)
        if (!p.isLinked && packageReviewState(p) != PackageReviewState.draft && widget.reviewOn) ...[
          PackageReviewPanel(package: p),
          const SizedBox(height: AppSpace.sm),
        ],
      if (_choosing) ...[
        _anchor('course', _courseStrip(context)),
        if (widget.course == null && widget.error != null) const SizedBox(height: AppSpace.md),
      ],
      if (_choosing && widget.course != null) const SizedBox(height: AppSpace.md),
      if (widget.course != null || !_choosing || widget.error != null) AppCard(
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.course case final course?) _band(context, course),
          Padding(padding: _inner, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.course != null) ...[
            _titleField(context),
            _gap(),
            _anchor('mode', _modeQuestion(context)),
            _offerQuestions(context, widget.course!),
            _gap(),
            _numbers(context),
            if (_d.kind != null) ...[_gap(), _anchor('times', _timesQuestion(context))],
            _gap(),
            _essentials(context),
            _gap(),
            SizedBox(key: _anchors['more']),
            AppExpandCard(
              key: const ValueKey('package.more'),
              card: false,
              expanded: widget.moreOpen || _moreForced,
              header: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                child: Row(children: [
                  Icon(Icons.tune_rounded, size: AppIconSize.md, color: c.textMedium),
                  const SizedBox(width: AppSpace.xs),
                  Expanded(child: Text('tof_more'.tr, style: AppType.section(context))),
                ]),
              ),
              child: Padding(padding: const EdgeInsets.only(top: AppSpace.sm), child: _more(context)),
            ),
          ],
          if (widget.error != null) ...[
            AppSpace.gapSm,
            AppBanner(key: const ValueKey('package.error'), icon: Icons.error_outline_rounded, color: c.danger, text: widget.error!),
          ],
          TeaFoot(
            back: TeaFoot.backButton(key: const ValueKey('package.back'), label: t('رجوع', 'Back'), onTap: widget.busy ? null : () => Navigator.of(context).maybePop()),
            next: AppButton.primary(
              key: const ValueKey('package.save'),
              label: saveLabel,
              busy: widget.busy,
              onPressed: widget.busy || widget.course == null ? null : _press,
            ),
          ),
          ])),
        ]),
      ),
    ]);
    // a form's width on every window: the labels stay beside their values
    return T2HeroScroll(hero: hero, width: AppWidth.form, children: [form]);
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
            child: Text('${t('الجزء', 'Part')} ${appNumber(i + 1)}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600)),
          ),
          AppIconButton(
            key: ValueKey('package.outline.up.$i'),
            icon: Icons.arrow_upward_rounded,
            tooltip: t('حرّك الجزء لفوق', 'Move the part up'),
            onPressed: i == 0 ? null : () => _move(i, i - 1),
          ),
          AppIconButton(
            key: ValueKey('package.outline.down.$i'),
            icon: Icons.arrow_downward_rounded,
            tooltip: t('حرّك الجزء لتحت', 'Move the part down'),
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
                  label: '${t('نقطة', 'Point')} ${appNumber(j + 1)}',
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
                ? t('وصل الجزء $kPackageOutlineMaxPoints نقطة', 'The part has $kPackageOutlineMaxPoints points')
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
          label: t('أضف جزء', 'Add a part'),
          icon: Icons.playlist_add_rounded,
          onPressed: full ? null : _addPart,
        ),
        Text(
          t('${appNumber(_o.length)} من ${appNumber(kPackageOutlineMaxParts)} جزء', '${_o.length} of $kPackageOutlineMaxParts parts'),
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

/// Opens the package form on [package] (null = a new one, which asks for its course first). Kept for the callers that
/// still use the old name: [openPackageForm] is the entry. The saved package, or null when nothing was saved.
Future<TeacherPackage?> openPackageWizard(
  BuildContext context, {
  TeachersApi? api,
  TeacherPackage? package,
  List<String> subjects = const [],
  RecurrenceSlotBuilder? recurrenceSlot,
  PackageStep? initialStep,
}) =>
    openPackageForm(context, api: api, package: package, recurrenceSlot: recurrenceSlot);

class _MyPackagesSectionState extends State<MyPackagesSection> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  int? _busy;

  /// null = every package.
  String? _filter;

  /// The older packages (no course) whose students are open in their card (the first one with people waiting
  /// starts open). A course package's students are its course's bookings page (D-2943).
  late final Set<int> _shown = {if (widget.packages.where((p) => !p.isLinked && p.waitlistCount > 0).firstOrNull case final p?) p.id};

  Future<void> _roster(TeacherPackage p) async {
    if (!p.isLinked) {
      setState(() => _shown.contains(p.id) ? _shown.remove(p.id) : _shown.add(p.id));
      return;
    }
    await openPackageBookingsLink(Navigator.of(context), courseId: p.courseId, packageId: p.id, packageTitle: p.title);
    await widget.onChanged?.call();
  }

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
        message: t('تقفل "${p.title}"؟ ما أحد ينضم لها بعدها، والمشتركين يبقون.',
            'Close "${p.title}"? Nobody can join after this; the students in it stay.'),
        danger: true,
        confirmLabel: t('أغلق', 'Close'));
    if (ok != true || !mounted) return;
    await _run(p, () => _api.setPackageStatus(p.id, 'closed'), t('انقفلت الباقة', 'The package is closed'));
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.packages;
    final title = widget.heading == null ? null : Text(widget.heading!, style: AppType.section(context));
    if (l.isEmpty) {
      final empty = AppEmpty(
        icon: Icons.inventory_2_outlined,
        title: t('ما فيه باقات للحين', 'No packages yet'),
        message: t('أنشئ باقتك الأولى: عدد حصص بسعر ومقاعد.', 'Create your first package: a number of sessions with a price and seats.'),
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
            onDuplicate: () => _run(p, () => _api.duplicatePackage(p.id), t('سوّينا لك نسخة مسودة', 'A draft copy was made')),
            onSubmit: () => _run(p, () => _api.submitPackage(p.id), t('انرسلت الباقة للمراجعة', 'The package was sent for review')),
            reviewOn: !packagesReviewOff(),
            onStatus: (s) => _run(p, () => _api.setPackageStatus(p.id, s), packageStatusLabel(s)),
            onClose: () => _close(p),
            onRoster: () => _roster(p),
            roster: !p.isLinked && _shown.contains(p.id)
                ? PackageRosterList(
                    key: ValueKey('mypackage.students.${p.id}'),
                    load: () => _api.roster(p.id),
                    onDecide: (r, accept, reason) => _api.decideRequest(p.id, r.enrollmentId, accept: accept, reason: reason))
                : null,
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
    // a course package is never reviewed first (D-2930): the review is an old unlinked package's only
    final reviewed = reviewOn && !p.isLinked;
    final needsReview = reviewed && !p.approved && !closed;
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
              UserText(block: false, p.title.isEmpty ? t('بدون عنوان', 'Untitled') : p.title,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              Text(
                  [
                    teacherSubjectLabel(p.subject),
                    sessionsText(p.sessionsCount),
                    if (!p.isLinked) packageDeliveryLabel(p.delivery),
                    if (p.isLinked && p.mode != null) packageModeLabel(p.mode!),
                    if (p.isLinked) ...packageOfferChips(p.offer),
                  ].join(t('، ', ', ')),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              if (teaTight(context)) status,
            ]),
          ),
          if (!teaTight(context)) ...[AppSpace.gapXs, status],
        ]),
        // a published package is an approved one: its status says so
        if (reviewed && !(p.status == 'published' && review == PackageReviewState.approved && !p.hasPendingChanges)) ...[
          const SizedBox(height: AppSpace.xs),
          Align(alignment: AlignmentDirectional.centerStart, child: PackageReviewChip(package: p)),
        ],
        if (p.offer.isIndividual && p.offer.timeMode == 'fixed' && p.offer.timeSlots.isNotEmpty ? packageTimesLine(p.offer) : packageScheduleText(p.schedule, p.sessionsCount) case final sched?) ...[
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
        if (reviewed && review != PackageReviewState.draft && !(review == PackageReviewState.approved && !p.hasPendingChanges && (p.reviewReason ?? '').isEmpty)) ...[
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
          if (!closed && (review != PackageReviewState.rejected || !reviewed))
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

IconData _packageIcon(TeacherPackage p) => p.offer.isIndividual || p.maxStudents == 1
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
      'pending_payment' => t('ينتظر الدفع', 'Waiting for payment'),
      'offered' => t('انعرض عليه مقعد', 'Offered a seat'),
      'expired' => t('انتهت المهلة', 'Expired'),
      'cancelled' => t('انسحب', 'Left'),
      'refund_due' => 'u6_roster_refund'.tr,
      'requested' => 'pkr_status_requested'.tr,
      'approved' => 'pkr_status_approved'.tr,
      'declined' => 'pkr_status_declined'.tr,
      _ => s,
    };

class PackageRosterList extends StatefulWidget {
  const PackageRosterList({super.key, required this.load, this.onDecide});

  final Future<List<PackageRosterRow>> Function() load;

  /// D-2920: accept (true) / decline a booking request (a row in `requested`) with the decline's optional [reason]
  /// (≤ 300, shown to the student and the parent, D-2940); null = no buttons. The list reloads after, also after a
  /// refusal (the request may have been answered meanwhile: 409 request_closed).
  final Future<void> Function(PackageRosterRow row, bool accept, String? reason)? onDecide;

  @override
  State<PackageRosterList> createState() => _PackageRosterListState();
}

class _PackageRosterListState extends State<PackageRosterList> {
  late Future<List<PackageRosterRow>> _f = widget.load();

  /// The students whose home visit address is open.
  final Set<int> _open = {};

  /// The request being decided (its buttons wait).
  int? _deciding;

  Future<void> _decide(PackageRosterRow r, bool accept) async {
    final go = widget.onDecide;
    if (go == null || _deciding != null) return;
    String? reason;
    if (!accept) {
      // the same reason sheet as the course desk: the student and the parent read why
      reason = await showAppSheet<String>(
          context, (_) => SeatReasonBody(title: 'pkd_decline_title'.tr, confirmLabel: 'pkr_decline'.tr, studentName: r.name, quickReasons: seatDeclineReasons()));
      if (reason == null) return; // closed without an answer
    }
    if (!mounted) return;
    setState(() => _deciding = r.enrollmentId);
    try {
      await go(r, accept, reason == null || reason.trim().isEmpty ? null : reason.trim());
      showAppNotice((accept ? 'pkr_accepted_done' : 'pkr_declined_done').tr);
    } catch (e) {
      showAppNotice(teachersErrorText(e), error: true);
    } finally {
      // the server's list either way: a refused answer usually means the request changed meanwhile
      if (mounted) {
        setState(() {
          _deciding = null;
          _f = widget.load();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<PackageRosterRow>>(
        future: _f,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) return const AppListSkeleton(items: 3, padding: EdgeInsets.zero);
          if (s.hasError) return AppErrorState(message: teachersErrorText(s.error!));
          final l = s.data ?? const [];
          if (l.isEmpty) {
            return AppEmpty(icon: Icons.groups_rounded, title: 'tq_roster_empty'.tr);
          }
          final c = context.colors;
          return Column(mainAxisSize: MainAxisSize.min, children: [
            for (final (i, r) in l.indexed)
              Container(
                key: ValueKey('roster.${r.studentId}'),
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                decoration: i == l.length - 1 ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  // the avatar and the name open the student's profile and statistics, to read before deciding
                  StudentTap(
                      id: r.studentId,
                      name: r.name,
                      imageUrl: r.avatarUrl,
                      child: AppAvatar(name: r.name.isEmpty ? '?' : r.name, url: r.avatarUrl, size: AppIconSize.xl)),
                  AppSpace.gapSm,
                  Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    StudentTap(
                      id: r.studentId,
                      name: r.name,
                      imageUrl: r.avatarUrl,
                      child: UserText(block: false, r.name.isEmpty ? 'seat_inbox_student'.tr : r.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                    ),
                    // who booked, and why a request was declined: the same facts as the course's bookings page
                    if (r.byParent)
                      Text((r.parentName ?? '').isEmpty ? 'pkd_by_parent_anon'.tr : 'pkd_by_parent'.tr.replaceAll('{name}', r.parentName!),
                          key: ValueKey('roster.${r.studentId}.parent'), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textDark)),
                    if (r.status == 'declined' && (r.declineReason ?? '').isNotEmpty)
                      Text('${'pkd_reason'.tr}: ${r.declineReason}',
                          key: ValueKey('roster.${r.studentId}.reason'), maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textDark)),
                    // the weekly times the student chose or proposed (what the teacher accepts)
                    if ((r.times ?? const []).isNotEmpty)
                      Text('${'pkb_sum_times'.tr}: ${packageTimesListText(r.times!)}',
                          key: ValueKey('roster.${r.studentId}.times'), style: AppType.meta(context).copyWith(color: c.textDark)),
                    // a home package: the visit address, or a line saying the student has not entered it yet
                    if (r.place == 'home' && r.contact == null)
                      Text('ip_no_address_yet'.tr, key: ValueKey('roster.${r.studentId}.no_address'), style: AppType.meta(context).copyWith(color: c.textMedium)),
                  ])),
                  if (r.contact != null)
                    IconButton(
                      key: ValueKey('roster.${r.studentId}.address'),
                      tooltip: 'r2_seat_contact_card_title'.tr,
                      constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
                      onPressed: () => setState(() => _open.contains(r.studentId) ? _open.remove(r.studentId) : _open.add(r.studentId)),
                      icon: Icon(_open.contains(r.studentId) ? Icons.expand_less_rounded : Icons.home_outlined, size: AppIconSize.md, color: c.primary),
                    ),
                  AppSpace.gapXs,
                  Flexible(
                    child: TeaTag(
                    r.status == 'waitlisted' && r.position != null ? '${packageEnrollmentStatusLabel(r.status)} ${appNumber(r.position!)}' : packageEnrollmentStatusLabel(r.status),
                    tone: switch (r.status) {
                      'active' => c.kit.ok,
                      'pending_payment' => c.kit.accent(AppAccent.sun),
                      'offered' => AppAreaScope.of(context).tone,
                      'requested' => c.kit.accent(AppAccent.sun),
                      'approved' => c.kit.ok,
                      _ => null,
                    },
                  ),
                  ),
                ]),
                // a booking request (D-2920): the student's details are open at once, then Accept / Decline
                if (r.contact != null && (_open.contains(r.studentId) || r.status == 'requested'))
                  Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: SeatContactCard(contact: r.contact!)),
                if (r.status == 'requested' && widget.onDecide != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.sm),
                    child: AppButtonRow(
                      primary: AppButton.primary(
                        key: ValueKey('roster.${r.studentId}.accept'),
                        label: 'pkr_accept'.tr,
                        icon: Icons.check_rounded,
                        busy: _deciding == r.enrollmentId,
                        onPressed: _deciding != null ? null : () => _decide(r, true),
                      ),
                      secondary: [
                        AppButton.ghost(
                          key: ValueKey('roster.${r.studentId}.decline'),
                          label: 'pkr_decline'.tr,
                          onPressed: _deciding != null ? null : () => _decide(r, false),
                        ),
                      ],
                    ),
                  ),
                ]),
              ),
          ]);
        },
      );
}

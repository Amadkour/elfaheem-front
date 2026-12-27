// lib/features/teachers/course_packages/course_packages_models.dart — courses with their packages (PLAN §1 contract):
// GET /me/courses-packages, GET /courses/{id}/packages, PUT /courses/{id}/booking, PATCH /packages/{id}/quick.
// Every parser reads defensively: an older server leaves the new fields out.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show RecurrenceRule;
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';

const List<String> kPackageModes = ['live', 'recorded', 'in_person'];
const List<String> kPackagePlaces = ['center', 'home'];

String _s(Object? v) => v == null ? '' : '$v';
int? _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
List<String> _list(Object? v) => [if (v is List) for (final e in v) if ('$e'.isNotEmpty) '$e'];
String _lang(String ar, String en) {
  final a = AppConfig.lang == 'ar';
  final first = a ? ar : en;
  return first.isNotEmpty ? first : (a ? en : ar);
}

String packageModeLabel(String m) => switch (m) {
      'live' => AppConfig.lang == 'ar' ? 'مباشر' : 'Live',
      'recorded' => AppConfig.lang == 'ar' ? 'مسجّل' : 'Recorded',
      'in_person' => AppConfig.lang == 'ar' ? 'حضوري' : 'In person',
      _ => m,
    };

/// The place in the teacher's voice ("I go to the student"); [forStudent] words it for the person who books it
/// ("At the student's home" / "At the centre").
String packagePlaceLabel(String p, {bool forStudent = false}) {
  if (forStudent) return p == 'home' ? 'ip_at_home'.tr : 'ip_at_center'.tr;
  return switch (p) {
    'home' => AppConfig.lang == 'ar' ? 'أروح للطالب' : 'I go to the student',
    _ => AppConfig.lang == 'ar' ? 'الطالب يجيني' : 'The student comes to me',
  };
}

/// The course as the packages screens need it (the course card, the form's first question).
class CourseBrief {
  const CourseBrief({
    required this.id,
    this.nameAr = '',
    this.nameEn = '',
    this.subjectAr = '',
    this.subjectEn = '',
    this.gradeAr = '',
    this.gradeEn = '',
    this.imageUrl,
    this.modes = const [],
    this.places = const [],
    this.state = 'draft',
    this.isPublished = false,
    this.bookingClosed = false,
    this.sellsByPackage = false,
    this.currency = 'SAR',
  });

  factory CourseBrief.fromJson(Object? raw) {
    final j = raw is Map ? raw : const {};
    final closed = j['booking_closed'] == true;
    final published = j['is_published'] == true;
    final state = _s(j['state']);
    return CourseBrief(
      id: _i(j['id']) ?? 0,
      nameAr: _s(j['name_ar']),
      nameEn: _s(j['name_en']),
      subjectAr: _s(j['subject_ar']),
      subjectEn: _s(j['subject_en']),
      gradeAr: _s(j['grade_ar']),
      gradeEn: _s(j['grade_en']),
      imageUrl: j['image_url'] == null || _s(j['image_url']).isEmpty ? null : _s(j['image_url']),
      modes: [for (final m in _list(j['modes'])) if (kPackageModes.contains(m)) m],
      places: [for (final p in _list(j['places'])) if (kPackagePlaces.contains(p)) p],
      state: state.isNotEmpty ? state : (closed ? 'closed' : (published ? 'open' : 'draft')),
      isPublished: published,
      bookingClosed: closed,
      sellsByPackage: j['sells_by_package'] == true,
      // F09: a course that does not say its currency is priced in riyals (Alfaheem)
      currency: _s(j['currency']).isEmpty ? 'SAR' : _s(j['currency']).toUpperCase(),
    );
  }

  final int id;
  final String nameAr, nameEn, subjectAr, subjectEn, gradeAr, gradeEn;
  final String? imageUrl;

  /// What the course offers: live | recorded | in_person (the package's mode is one of these).
  final List<String> modes;

  /// For in_person: center | home. Empty = the center only.
  final List<String> places;

  /// draft | in_review | open | closed
  final String state;
  final bool isPublished, bookingClosed, sellsByPackage;
  final String currency;

  String get name => _lang(nameAr, nameEn);
  String get subject => _lang(subjectAr, subjectEn);
  String get grade => _lang(gradeAr, gradeEn);
  bool get isClosed => bookingClosed || state == 'closed';

  /// This course with its booking opened or closed (the server's [state] when it sent one).
  CourseBrief withBooking(bool closed, {String state = ''}) => CourseBrief(
        id: id,
        nameAr: nameAr,
        nameEn: nameEn,
        subjectAr: subjectAr,
        subjectEn: subjectEn,
        gradeAr: gradeAr,
        gradeEn: gradeEn,
        imageUrl: imageUrl,
        modes: modes,
        places: places,
        state: state.isNotEmpty ? state : (closed ? 'closed' : (isPublished ? 'open' : 'draft')),
        isPublished: isPublished,
        bookingClosed: closed,
        sellsByPackage: sellsByPackage,
        currency: currency,
      );

  /// The places a package of [mode] may use (in person only).
  List<String> placesFor(String mode) => mode == 'in_person' ? (places.isEmpty ? const ['center'] : places) : const [];
}

class CourseWithPackages {
  const CourseWithPackages({required this.course, this.packages = const [], int? packagesTotal, int? packagesOpen})
      : _total = packagesTotal,
        _open = packagesOpen;

  factory CourseWithPackages.fromJson(Object? raw) {
    final j = raw is Map ? raw : const {};
    final pk = j['packages'];
    return CourseWithPackages(
      course: CourseBrief.fromJson(j['course']),
      packages: [if (pk is List) for (final e in pk) TeacherPackage.fromJson(e)],
      packagesTotal: _i(j['packages_total']),
      packagesOpen: _i(j['packages_open']),
    );
  }

  final CourseBrief course;
  final List<TeacherPackage> packages;
  final int? _total, _open;

  int get packagesTotal => _total ?? packages.length;
  int get packagesOpen => _open ?? packages.where((p) => p.isOpenNow).length;

  CourseWithPackages copyWith({CourseBrief? course, List<TeacherPackage>? packages}) =>
      CourseWithPackages(course: course ?? this.course, packages: packages ?? this.packages);

  /// The same list with [p] in place of the package of its id (or added).
  CourseWithPackages withPackage(TeacherPackage p) {
    final i = packages.indexWhere((x) => x.id == p.id);
    return copyWith(packages: i < 0 ? [...packages, p] : [...packages]..[i] = p);
  }

  CourseWithPackages withoutPackage(int id) => copyWith(packages: [for (final p in packages) if (p.id != id) p]);
}

List<CourseWithPackages> coursesPackagesFromJson(Object? raw) {
  final items = raw is Map ? raw['items'] : raw;
  return [if (items is List) for (final e in items) CourseWithPackages.fromJson(e)];
}

/// GET /courses/{id}/packages.
class CoursePackagesList {
  const CoursePackagesList({this.items = const [], this.courseClosed = false, this.sellsByPackage = false, this.bookingState = 'open'});

  factory CoursePackagesList.fromJson(Object? raw) {
    final j = raw is Map ? raw : const {};
    final items = j['items'];
    return CoursePackagesList(
      items: [if (items is List) for (final e in items) TeacherPackage.fromJson(e)],
      courseClosed: j['course_closed'] == true,
      sellsByPackage: j['sells_by_package'] == true,
      bookingState: _s(j['booking_state']).isEmpty ? 'open' : _s(j['booking_state']),
    );
  }

  final List<TeacherPackage> items;
  final bool courseClosed, sellsByPackage;

  /// open | closed | unavailable
  final String bookingState;
}

/// PUT /courses/{id}/booking.
class CourseBookingResult {
  const CourseBookingResult({required this.id, required this.bookingClosed, this.state = ''});

  factory CourseBookingResult.fromJson(Object? raw) {
    final j = raw is Map ? raw : const {};
    return CourseBookingResult(id: _i(j['id']) ?? 0, bookingClosed: j['booking_closed'] == true, state: _s(j['state']));
  }

  final int id;
  final bool bookingClosed;
  final String state;
}

/// The seat rules (PLAN decision 8) in one place.
class PackageSeatRule {
  const PackageSeatRule._();

  /// Recorded packages have no seats.
  static bool usesSeats(String? mode) => mode != 'recorded';

  /// The fewest seats the form accepts for [mode] (null = not used).
  static int? minSeats(String? mode) => usesSeats(mode) ? 1 : null;

  /// The seats a new package starts with: in person at home = 1, recorded = none, else the usual 10. An individual
  /// package (D-2937) counts the students the teacher takes, each one-to-one: 1 until he raises it (plan W32, A6).
  static int? defaultSeats(String? mode, String? place, {String? groupType}) {
    if (!usesSeats(mode)) return null;
    if (mode == 'in_person' && place == 'home') return 1;
    return groupType == 'individual' ? 1 : 10;
  }

  /// The seats value to send: null for recorded (the server stores no seats).
  static int? toSend(String? mode, int seats) => usesSeats(mode) ? seats : null;

  /// The seats after a −/+ press, never below [booked] and never below 1.
  static int step(int seats, int delta, {int booked = 0}) {
    final lo = booked < 1 ? 1 : booked;
    final v = seats + delta;
    return v < lo ? lo : (v > 500 ? 500 : v);
  }

  /// A seat count the teacher typed, as a problem text (null = fine). [booked] is the lower bound when editing.
  static String? error(String? mode, int? seats, {int booked = 0}) {
    if (!usesSeats(mode)) return null;
    String t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;
    if (seats == null || seats < 1) return t('عدد المقاعد 1 على الأقل', 'Seats: at least 1');
    if (seats > 500) return t('عدد المقاعد 500 على الأكثر', 'Seats: 500 at most');
    if (seats < booked) {
      return countText(booked,
          ar1: 'فيه مقعد واحد محجوز، ما تنزل عنه', ar2: 'فيه مقعدين محجوزة، ما تنزل عنها', arFew: 'فيه {n} مقاعد محجوزة، ما تنزل عنها', arMany: 'فيه {n} مقعد محجوز، ما تنزل عنها',
          en1: '1 is booked, do not go below that', en: '{n} are booked, do not go below that');
    }
    return null;
  }
}

/// The modes a course offers that a package may still choose (all of them; one = picked for the teacher).
List<String> allowedPackageModes(CourseBrief? c) => c == null ? const [] : [for (final m in kPackageModes) if (c.modes.contains(m)) m];

/// The package form's problems, field → text (empty = it may be saved). Shown on the field when Save is pressed.
/// [locked]: someone is enrolled (the sessions, schedule and start date no longer change); [booked]: the seats taken.
Map<String, String> packageFormErrors(PackageDraft d, {DateTime? today, bool locked = false, int booked = 0}) {
  String t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;
  final e = <String, String>{};
  if (d.courseId == null) e['course'] = t('اختر الدورة', 'Choose the course');
  if (d.mode == null || !kPackageModes.contains(d.mode)) e['mode'] = t('اختر طريقة التدريس', 'Choose how it is taught');
  // D-2934: center | home (one-to-one only) | agreed; the centre has its address (D-2935)
  if (d.mode == 'in_person' && (d.place == null || !kPackageOfferPlaces.contains(d.place))) {
    e['place'] = 'pko_place_required'.tr;
  } else if (d.mode == 'in_person' && d.place == 'home' && d.kind == 'group') {
    e['place'] = 'pko_home_individual'.tr;
  }
  if (d.mode == 'in_person' && d.place == 'center' && d.centerId == null && d.location.trim().isEmpty) e['location'] = 'pko_address_required'.tr;
  // D-3101: the teacher imposes the times of a one-to-one package: 1..7 of them, the weekly number is their count
  if (d.isIndividualFixed) {
    if (d.timeSlots.isEmpty) e['time_slots'] = 'w27t_err_fixed_none'.tr;
    if (d.timeSlots.length > kPackageMaxWeekly) e['time_slots'] = 'w27t_err_fixed_max'.tr;
  } else if (d.isIndividual) {
    // D-2936: one-to-one times — 1..7 a week, and at least that many listed times when the student picks from them
    final w = d.effectiveWeekly ?? 0;
    if (w < 1 || w > kPackageMaxWeekly) e['weekly_sessions'] = 'pko_weekly_range'.tr;
    if (d.effectiveTimeMode == 'slots') {
      if (d.timeSlots.length < w) e['time_slots'] = 'pko_slots_few'.tr.replaceAll('{m}', appNumber(w));
      if (d.timeSlots.length > kPackageMaxSlots) e['time_slots'] = 'pko_slots_max'.tr;
    }
  }
  // the server's own check (422 bad_value time_slots), said before Save: a whole class between two listed times
  if (d.isIndividual && d.effectiveTimeMode != 'agreed' && !e.containsKey('time_slots') && packageTimesOverlap(d.timeSlots, d.sessionMinutes)) {
    e['time_slots'] = 'pko_slots_overlap'.tr;
  }
  // D-3102: a group opened to students needs its weekly schedule (a closed draft may wait). A package students
  // already joined is left alone: its schedule is set once from the form when it has none, never required.
  if (d.kind == 'group' && d.open && !locked && RecurrenceRule.fromJson(d.schedule) == null) {
    e['schedule'] = 'w27t_err_schedule'.tr;
  }
  final title = d.title.trim();
  if (title.length < 3) e['title'] = t('اكتب اسم من 3 أحرف على الأقل', 'Write a name of at least 3 characters');
  if (title.length > 200) e['title'] = t('الاسم أطول من 200 حرف', 'The name is longer than 200 characters');
  if (d.description.trim().length > 4000) e['description'] = t('الوصف أطول من 4000 حرف', 'The description is longer than 4000 characters');
  if (d.sessionsCount < 1 || d.sessionsCount > 200) e['sessions_count'] = t('عدد الحصص من 1 إلى 200', 'Sessions run from 1 to 200');
  if (d.sessionMinutes < 15 || d.sessionMinutes > 240) e['session_minutes'] = t('مدة الحصة من 15 إلى 240 دقيقة', 'A session lasts 15 to 240 minutes');
  final w = d.durationWeeks;
  if (w != null && (w < kPackageMinWeeks || w > kPackageMaxWeeks)) e['duration_weeks'] = t('المدة من أسبوع إلى 104 أسابيع', 'The length is 1 to 104 weeks');
  if (d.price < 0) e['price'] = t('السعر ما يقل عن صفر', 'The price cannot be below zero');
  if (d.price > 1000000) e['price'] = t('السعر كبير مرة', 'The price is too high');
  // an individual package with imposed times holds one student (D-3101): no seats asked
  if (!d.isIndividualFixed) {
    if (PackageSeatRule.error(d.mode, d.seats, booked: booked) case final s?) e['max_students'] = s;
  }
  if (d.discountPercent < 0 || d.discountPercent > 90) e['discount_percent'] = t('الخصم من 0 إلى 90٪', 'The discount runs from 0 to 90 %');
  if (d.overbook != 'none' && d.overbook != 'waitlist') e['overbook'] = t('اختر وش يصير عند الاكتمال', 'Choose what happens when full');
  if (!locked && d.startDate != null) {
    final n = today ?? DateTime.now();
    if (d.startDate!.isBefore(DateTime(n.year, n.month, n.day))) e['start_date'] = t('تاريخ البداية فات، اختر تاريخ جاي', 'The start date is in the past');
  }
  if (packageOutlineError(d.outline) case final o?) e['outline'] = o;
  if (d.coverBytes != null && d.coverBytes!.length > kPackageCoverMaxBytes) e['cover'] = t('حجم الصورة أكبر من 5 ميجابايت', 'The image is larger than 5 MB');
  return e;
}

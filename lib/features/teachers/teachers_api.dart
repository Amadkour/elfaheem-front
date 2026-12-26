// lib/features/teachers/teachers_api.dart — the Learning Hub v2 teacher and package calls (CONTRACT.md §1, §2;
// D-1620 .. D-1639). Every path is a literal `/api/v1/…` so test/contract/ checks it against the server's routes.
//
//   GET|PUT /api/v1/me/teacher-profile                    my profile (404 `no_profile` → TeacherProfile.empty)
//   POST    /api/v1/me/teacher-profile/documents          multipart `file` + `doc_type` | `required_document_type_id`
//                                                          + `specialty_key` (V5: per specialty, its accept / max_mb)
//   GET     /api/v1/teachers/specialties?lang=            the catalogue with each specialty's required documents (V5)
//   DELETE  /api/v1/me/teacher-profile/documents/{id}     while not approved
//   POST    /api/v1/me/teacher-profile/submit             → pending (400 `profile_incomplete`)
//   POST    /api/v1/auth/me/image                         the profile photo (the account picture, cropped first)
//   GET     /api/v1/teachers?…  /teachers/{id}  /me/teachers
//   GET     /api/v1/admin/teachers?status&subject&page    the review queue
//   GET     /api/v1/admin/teachers/{uid}/documents/{id}/url   a 60 s signed link
//   POST    /api/v1/admin/teachers/{uid}/approve {specialties} | /reject {reason}
//   GET     /api/v1/admin/teachers/{uid}/history          the card's review events (V5)
//   GET|POST /api/v1/admin/teachers/specialties · PUT …/specialties/{key}   super admin (V5)
//   GET     /api/v1/packages?…  /packages/{id}  /me/packages
//   POST    /api/v1/packages · PUT /packages/{id} · POST /packages/{id}/duplicate · /status {status}
//   POST    /api/v1/packages/{id}/enroll | /leave · GET /packages/{id}/enrollments
//   POST    /api/v1/packages/{id}/submit · POST /packages/{id}/cover (multipart `file`) · GET /me/teacher/dashboard  (V5 T4)
//   GET     /api/v1/admin/packages/refunds-due · POST …/refunds-due/{payment_id}/done   (D-1640)
//
// Kill switches: `teacher_onboarding` (the teacher's flow and the admin queue), `teacher_discovery` (the student's
// list), `packages` (the package wizard and Join), `packages.review` (V5: off = no review, a package is published as
// before).
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact;
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart' show packageClashText;
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';

const String kTeacherOnboardingFeature = 'teacher_onboarding';
const String kTeacherDiscoveryFeature = 'teacher_discovery';
const String kPackagesFeature = 'packages';
const String kPackagesReviewFeature = 'packages.review';

bool teacherOnboardingOff() => AppConfig.disableList.contains(kTeacherOnboardingFeature);
bool teacherDiscoveryOff() => AppConfig.disableList.contains(kTeacherDiscoveryFeature);
bool packagesOff() => AppConfig.disableList.contains(kPackagesFeature);

/// The super admin's package review is switched off: "Save and publish" as before V5.
bool packagesReviewOff() => AppConfig.disableList.contains(kPackagesReviewFeature);

/// What to show for a failed teacher / package call (every code is in apiErrorText).
String teachersErrorText(Object e) {
  if (e is TimeoutException) return ApiMessages.timeout;
  // a seat held again and again without paying (B8): the page shows it with the time left (PackageView.holdUntil)
  if (teachersErrorCode(e) == 'seat_hold_limit') return 'u6_limit_body'.tr;
  // my own package clashes with another of mine (D-3111): which day, which time, which package
  if (teachersErrorCode(e) == 'time_taken' && (e as ApiException).detail['clashes'] is List) {
    final l = PackageClash.listFrom(e.detail);
    if (l.isNotEmpty) return l.map(packageClashText).join('\n');
  }
  return apiErrorText(ApiException.from(e));
}

/// The error code of a failed call, or null.
String? teachersErrorCode(Object e) => e is ApiException ? e.code : null;

class TeachersApi {
  TeachersApi({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  // ── my teacher profile ─────────────────────────────────────────────────────

  /// My profile; [TeacherProfile.empty] when I have none yet.
  Future<TeacherProfile> myProfile() async {
    try {
      return TeacherProfile.fromJson(await _api.get('/api/v1/me/teacher-profile'));
    } on ApiException catch (e) {
      if (e.code == 'no_profile' || e.statusCode == 404) return TeacherProfile.empty;
      rethrow;
    }
  }

  /// The centre address a new centre package starts on (D-2935): GET /me/teacher/center-address
  /// {address, source, can_save}. An older server has no such route: the profile's exact address is read instead
  /// (never its city), and saving is offered only to a teacher who has a card without an address.
  Future<TeacherCenterAddress> centerAddress() async {
    try {
      return TeacherCenterAddress.fromJson(await _api.get('/api/v1/me/teacher/center-address'));
    } on ApiException catch (e) {
      if (e.statusCode != 404 && e.statusCode != 405) rethrow;
    }
    final me = await myProfile();
    final addr = me.inpersonAddress.trim();
    return TeacherCenterAddress(address: addr, source: addr.isEmpty ? null : 'profile', canSave: me.exists && addr.isEmpty);
  }

  Future<TeacherProfile> saveProfile(TeacherProfileDraft d) async =>
      TeacherProfile.fromJson(await _api.put('/api/v1/me/teacher-profile', body: d.toJson()));

  /// [typeId] = the required document this file fulfils (its accept list and size apply), [specialtyKey] = the
  /// specialty it is for (null for a type asked of every specialty). Without [typeId] it is a free [docType] file.
  Future<TeacherDoc> uploadDocument({
    String docType = 'other',
    required String fileName,
    required Uint8List bytes,
    int? typeId,
    String? specialtyKey,
  }) async {
    final r = await _api.postMultipart('/api/v1/me/teacher-profile/documents',
        fields: {
          'doc_type': docType,
          if (typeId != null) 'required_document_type_id': '$typeId',
          'specialty_key': ?specialtyKey,
        },
        fileField: 'file',
        fileName: fileName,
        fileBytes: bytes);
    final m = r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
    return TeacherDoc.fromJson({
      'file_name': fileName,
      'doc_type': docType,
      'size': bytes.length,
      'required_document_type_id': typeId,
      'specialty_key': specialtyKey,
      ...m,
    });
  }

  /// The specialty catalogue with the documents each asks for (public).
  Future<List<TeacherSpecialty>> specialties() async =>
      teacherSpecialtiesFromJson(await _api.get('/api/v1/teachers/specialties', queryParams: {'lang': AppConfig.lang == 'en' ? 'en' : 'ar'}));

  Future<void> deleteDocument(int id) => _api.delete('/api/v1/me/teacher-profile/documents/$id');

  Future<TeacherProfile> submit() async => TeacherProfile.fromJson(await _api.post('/api/v1/me/teacher-profile/submit'));

  /// The account picture (the profile shows it): returns its new URL, or null.
  Future<String?> uploadPhoto(Uint8List bytes, String fileName) async {
    final r = await _api.postForm('/api/v1/auth/me/image', fields: const {}, fileField: 'file', fileName: fileName, fileBytes: bytes);
    final url = r is Map ? '${r['image_url'] ?? ''}' : '';
    return url.isEmpty ? null : url;
  }

  // ── discovery ──────────────────────────────────────────────────────────────

  Future<TeacherListPage> teachers(TeacherFilters f, {int page = 1, int size = 20}) async =>
      TeacherListPage.fromJson(await _api.get('/api/v1/teachers', queryParams: f.toQuery(page: page, size: size)));

  Future<TeacherProfile> teacher(int userId) async => TeacherProfile.fromJson(await _api.get('/api/v1/teachers/$userId'));

  /// PUT / DELETE /teachers/{id}/favorite (students only).
  Future<bool> setFavorite(int userId, bool on) async {
    final path = '/api/v1/teachers/$userId/favorite';
    final r = on ? await _api.put(path) : await _api.delete(path);
    return r is Map ? r['is_favorite'] == true : on;
  }

  Future<List<MyTeacher>> myTeachers() async => myTeachersFromJson(await _api.get('/api/v1/me/teachers'));

  // ── admin queue ────────────────────────────────────────────────────────────

  Future<TeacherListPage> reviewQueue({String? status, String? subject, int page = 1}) async =>
      TeacherListPage.fromJson(await _api.get('/api/v1/admin/teachers', queryParams: {
        'status': ?status,
        'subject': ?subject,
        'page': page,
      }));

  Future<String> documentUrl(int userId, int docId) async {
    final r = await _api.get('/api/v1/admin/teachers/$userId/documents/$docId/url');
    return r is Map ? '${r['url'] ?? ''}' : '';
  }

  /// [specialties] = the ones to verify (each gets its badge), from the subjects the teacher applied with.
  Future<void> approve(int userId, {List<String>? specialties}) =>
      _api.post('/api/v1/admin/teachers/$userId/approve', body: specialties == null ? null : {'specialties': specialties});

  Future<List<TeacherCardEvent>> history(int userId) async => teacherHistoryFromJson(await _api.get('/api/v1/admin/teachers/$userId/history'));

  // ── specialties (super admin) ──────────────────────────────────────────────

  Future<List<TeacherSpecialty>> adminSpecialties() async => teacherSpecialtiesFromJson(await _api.get('/api/v1/admin/teachers/specialties'));

  Future<TeacherSpecialty> createSpecialty(TeacherSpecialty s) async =>
      TeacherSpecialty.fromJson(Map<String, dynamic>.from(await _api.post('/api/v1/admin/teachers/specialties', body: s.toAdminJson()) as Map));

  /// The key never changes (cards and packages hold it).
  Future<TeacherSpecialty> updateSpecialty(TeacherSpecialty s) async => TeacherSpecialty.fromJson(
      Map<String, dynamic>.from(await _api.put('/api/v1/admin/teachers/specialties/${s.key}', body: s.toAdminJson()) as Map));

  Future<void> reject(int userId, String reason) => _api.post('/api/v1/admin/teachers/$userId/reject', body: {'reason': reason.trim()});

  // ── packages ───────────────────────────────────────────────────────────────

  Future<List<TeacherPackage>> packages({String? subject, int? teacherId, String? delivery, int page = 1}) async =>
      packagesFromJson(await _api.get('/api/v1/packages', queryParams: {
        'subject': ?subject,
        'teacher_id': ?teacherId,
        'delivery': ?delivery,
        'page': page,
      }));

  /// One package; [studentId] = a parent reading it for a linked child (D-2942; 403 `child_not_linked`).
  Future<TeacherPackage> package(int id, {int? studentId}) async =>
      TeacherPackage.fromJson(await _api.get('/api/v1/packages/$id', queryParams: studentId == null ? null : {'student_id': studentId}));

  Future<List<TeacherPackage>> myPackages() async => packagesFromJson(await _api.get('/api/v1/me/packages'));

  /// [serverApproval]: leave `approval` out of a course package's body, so the server applies the teacher's policy
  /// (the form never showed or moved the switch: the requests are switched off, or the policy could not be read).
  Future<TeacherPackage> createPackage(PackageDraft d, {bool serverApproval = false}) async {
    final body = d.courseId == null ? d.toJson() : d.toLinkedJson();
    if (serverApproval && d.courseId != null && !d.approvalForced) body.remove('approval');
    return TeacherPackage.fromJson(await _api.post('/api/v1/packages', body: body));
  }

  Future<TeacherPackage> updatePackage(int id, PackageDraft d) async =>
      TeacherPackage.fromJson(await _api.put('/api/v1/packages/$id', body: d.courseId == null ? d.toJson() : d.toLinkedJson(create: false)));

  /// One quick change that applies at once: any of [price], [maxStudents], [open] (PATCH /packages/{id}/quick).
  /// 409 `seats_below_booked`, 422 `seats_not_used`, 409 `course_closed`.
  Future<TeacherPackage> quickPackage(int id, {double? price, int? maxStudents, bool? open}) async => TeacherPackage.fromJson(
      await _api.patch('/api/v1/packages/$id/quick', body: {'price': ?price, 'max_students': ?maxStudents, 'open': ?open}));

  /// 204; 409 `package_has_subscribers`.
  Future<void> deletePackage(int id) => _api.delete('/api/v1/packages/$id');

  /// The teacher's own personal courses with their packages (GET /me/courses-packages).
  Future<List<CourseWithPackages>> coursesPackages() async => coursesPackagesFromJson(await _api.get('/api/v1/me/courses-packages'));

  /// Close or reopen a whole course for booking (PUT /courses/{id}/booking).
  Future<CourseBookingResult> setCourseBooking(int courseId, {required bool open}) async =>
      CourseBookingResult.fromJson(await _api.put('/api/v1/courses/$courseId/booking', body: {'open': open}));

  /// A course's packages for its page (GET /courses/{id}/packages).
  /// [studentId] = a parent acting for a linked child (each package's `my_enrollment` is the child's).
  Future<CoursePackagesList> coursePackages(int courseId, {int? studentId}) async =>
      CoursePackagesList.fromJson(await _api.get('/api/v1/courses/$courseId/packages', queryParams: studentId == null ? null : {'student_id': studentId}));

  Future<TeacherPackage> duplicatePackage(int id) async => TeacherPackage.fromJson(await _api.post('/api/v1/packages/$id/duplicate'));

  Future<TeacherPackage> setPackageStatus(int id, String status) async =>
      TeacherPackage.fromJson(await _api.post('/api/v1/packages/$id/status', body: {'status': status}));

  /// [couponCode] (Games v3, CONTRACT §7): one coupon off the package price; a waiting-list seat keeps it for later.
  /// [contact] (a home visit package): the student's address, stored with the seat (422 `contact_required` /
  /// `contact_invalid`, 422 `outside_area`).
  /// [times] (D-2936): the weekly times the student picked (slots) or proposes (agreed) on an individual package
  /// (422 `times_required` / `times_invalid`, 409 `time_taken {taken}`); [studentId] = a parent booking for a linked
  /// child (D-2942).
  Future<PackageEnrollResult> enroll(int id, {String? couponCode, SeatContact? contact, List<PackageTime>? times, int? studentId}) async {
    final body = {
      'coupon_code': ?couponCode,
      if (contact != null) 'contact': contact.toJson(),
      if (times != null) 'times': [for (final t in times) t.toJson()],
      'student_id': ?studentId,
    };
    return PackageEnrollResult.fromJson(await _api.post('/api/v1/packages/$id/enroll', body: body.isEmpty ? null : body));
  }

  /// The student edits their address while the seat is open (409 `contact_not_needed` on a centre package).
  Future<void> updateEnrollmentContact(int id, SeatContact contact) => _api.put('/api/v1/packages/$id/enrollment/contact', body: contact.toJson());

  Future<void> leave(int id, {int? studentId}) => _api.post('/api/v1/packages/$id/leave', body: studentId == null ? null : {'student_id': studentId});

  /// D-2920: the teacher accepts or declines a booking request (a roster row in `requested`).
  /// [times]: on accept, the times the teacher confirms when they differ from the student's (D-2936).
  Future<void> decideRequest(int packageId, int enrollmentId, {required bool accept, String? reason, List<PackageTime>? times}) =>
      _api.post('/api/v1/packages/$packageId/enrollments/$enrollmentId/decide', body: {
        'action': accept ? 'accept' : 'decline',
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
        if (accept && times != null) 'times': [for (final t in times) t.toJson()],
      });

  /// Send for the super admin's review → review_status pending (403 teacher_not_approved / specialty_not_verified,
  /// 409 already_pending / already_approved / package_closed).
  Future<TeacherPackage> submitPackage(int id) async => TeacherPackage.fromJson(await _api.post('/api/v1/packages/$id/submit'));

  /// The cover (JPG / PNG / WEBP ≤ 5 MB; 400 `bad_file`). On an approved package it waits for approval.
  Future<TeacherPackage> uploadPackageCover(int id, Uint8List bytes, String fileName) async => TeacherPackage.fromJson(
      await _api.postMultipart('/api/v1/packages/$id/cover', fields: const {}, fileField: 'file', fileName: fileName, fileBytes: bytes));

  /// My packages with their review state, students and earnings (403 `teacher_only`).
  Future<TeacherDashboard> teacherDashboard() async => TeacherDashboard.fromJson(await _api.get('/api/v1/me/teacher/dashboard'));

  Future<List<PackageRosterRow>> roster(int id) async => packageRosterFromJson(await _api.get('/api/v1/packages/$id/enrollments'));

  // ── refunds due (admin; D-1640) ────────────────────────────────────────────

  Future<List<PackageRefundDue>> refundsDue() async => packageRefundsFromJson(await _api.get('/api/v1/admin/packages/refunds-due'));

  /// Refunded at the provider (audited). 409 `not_due` when another admin already did it.
  Future<void> refundDone(int paymentId) => _api.post('/api/v1/admin/packages/refunds-due/$paymentId/done');
}

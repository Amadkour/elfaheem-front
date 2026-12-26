// lib/features/hubs/packages_hub.dart — what the hubs added to teacher packages: the area, "arrange with the student",
// the shared phone, the honest seat count, contact before booking and the admin's refund rows. Server: B3,
// ../back/docs/hubs/api_packages.md. The package itself stays TeacherPackage / TeachersApi (features/teachers):
// `package.hub` is the [PackageHubInfo] of its answer.
//
//   GET  /api/v1/packages?area_id=…               PackagesHubApi.find
//   POST /api/v1/packages/{id}/contact            PackageContact: the chat, and the phone when it is shared
//   GET  /api/v1/packages/{id}/enrollments        rosterSummary (the rows: TeachersApi.roster)
//   POST /api/v1/admin/packages/{id}/hold-policy  `strict` | `honour`
//   GET  /api/v1/admin/packages/refunds-due       refunds (TeachersApi.refundDone marks one returned)
//
// The phone number is only in a contact answer: it is never kept. Kill switch `packages.phone`.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show TeacherPackage;

import 'hubs_json.dart';

const String kPackagesPhoneFeature = 'packages.phone';
bool packagesPhoneOff() => AppConfig.disableList.contains(kPackagesPhoneFeature);

/// A `geo_areas` row.
class PackageArea {
  const PackageArea({required this.id, required this.name, this.level = 1, this.parentId, this.country = ''});

  static PackageArea? from(Object? v) {
    if (v is! Map) return null;
    final m = hubMap(v);
    return PackageArea(id: hubInt(m['id']), name: HubText.fields(m, 'name'), level: hubInt(m['level'], 1), parentId: hubIntN(m['parent_id']), country: hubStr(m['country']));
  }

  final int id, level;
  final HubText name;
  final int? parentId;
  final String country;
}

/// The hubs' keys of a package answer.
class PackageHubInfo {
  const PackageHubInfo({
    this.full,
    this.seatsLeft,
    this.area,
    this.areaId,
    this.arrangeWithStudent = false,
    this.showPhone = false,
    this.holdPolicy,
    this.retryPayment = false,
  });

  factory PackageHubInfo.fromJson(Object? v) {
    final m = hubMap(v);
    return PackageHubInfo(
      full: m['full'] is bool ? m['full'] as bool : null,
      seatsLeft: hubIntN(m['seats_left']),
      area: PackageArea.from(m['area']),
      areaId: hubIntN(m['area_id']),
      arrangeWithStudent: m['arrange_with_student'] == true,
      showPhone: m['show_phone'] == true,
      holdPolicy: hubStrN(m['hold_policy']),
      retryPayment: m['retry_payment'] == true,
    );
  }

  /// No seat left (null: an older server; use TeacherPackage.isFull).
  final bool? full;

  /// A learner gets it only when 5 or fewer remain; null = many, or no limit. Say nothing then.
  final int? seatsLeft;
  final PackageArea? area;
  final int? areaId;

  /// The place is agreed with the student.
  final bool arrangeWithStudent;

  /// The teacher shares a phone on this package: ask [PackagesHubApi.contact] for it.
  final bool showPhone;

  /// `strict` | `honour`; null for a learner.
  final String? holdPolicy;

  /// The card was declined and the seat given up: enrol again.
  final bool retryPayment;
}

/// The keys a create / update body may carry; leave a key out to keep its value. [clearArea] sends `area_id: null`.
Map<String, dynamic> packageHubBody({int? areaId, bool clearArea = false, bool? arrangeWithStudent, bool? showPhone}) => {
      if (areaId != null || clearArea) 'area_id': areaId,
      'arrange_with_student': ?arrangeWithStudent,
      'show_phone': ?showPhone,
    };

/// `GET /teachers` cards: the cheapest PAID package ("from …"), whether a free one is open beside it, and how many
/// packages of the asked subject.
typedef TeacherFromPrice = ({double? price, String currency, int? subjectPackages, bool freeTrial});

TeacherFromPrice teacherFromPrice(Object? card) {
  final m = hubMap(card);
  return (price: hubDblN(m['from_price']), currency: hubStr(m['from_currency']), subjectPackages: hubIntN(m['subject_packages_count']), freeTrial: m['free_trial'] == true);
}

/// `POST /packages/{id}/contact`.
class PackageContact {
  const PackageContact({required this.teacherId, this.conversationId, this.chat = 'unavailable', this.phone, this.phoneShared = false, this.enrolled = false, this.arrangeWithStudent = false});

  factory PackageContact.fromJson(Object? v) {
    final m = hubMap(v);
    return PackageContact(
      teacherId: hubInt(m['teacher_id']),
      conversationId: hubIntN(m['conversation_id']),
      chat: hubStrN(m['chat']) ?? 'unavailable',
      phone: hubStrN(m['phone']),
      phoneShared: m['phone_shared'] == true,
      enrolled: m['enrolled'] == true,
      arrangeWithStudent: m['arrange_with_student'] == true,
    );
  }

  final int teacherId;
  final int? conversationId;

  /// `open` | `chat_off` | `blocked` | `request_sent` | `unavailable`.
  final String chat;
  final String? phone;
  final bool phoneShared, enrolled, arrangeWithStudent;

  bool get canChat => chat == 'open' && conversationId != null;
}

/// The numbers beside a roster's rows.
typedef PackageRosterSummary = ({int total, int seatsTaken, int maxStudents, int? capacity, int? seatsLeft, int refundDue});

/// Money that gave no seat (`GET /admin/packages/refunds-due`).
class PackageRefundRow {
  const PackageRefundRow({
    required this.paymentId,
    this.amount = 0,
    this.currency = '',
    this.provider = '',
    this.gatewayId = '',
    this.reason = '',
    this.paidAt,
    this.enrollmentId,
    this.enrollmentStatus = '',
    this.packageId = 0,
    this.packageTitle = '',
    this.teacherId = 0,
    this.teacherName = '',
    this.bookingKind,
    this.holdPolicy = 'strict',
    this.seatFree = false,
    this.studentId = 0,
    this.studentName = '',
  });

  factory PackageRefundRow.fromJson(Map<String, dynamic> m) {
    final p = hubMap(m['package']), s = hubMap(m['student']);
    return PackageRefundRow(
      paymentId: hubInt(m['payment_id']),
      amount: hubDbl(m['amount']),
      currency: hubStr(m['currency']),
      provider: hubStr(m['provider']),
      gatewayId: hubStr(m['gateway_id']),
      reason: hubStr(m['reason']),
      paidAt: hubUtc(m['paid_at']),
      enrollmentId: hubIntN(m['enrollment_id']),
      enrollmentStatus: hubStr(m['enrollment_status']),
      packageId: hubInt(p['id']),
      packageTitle: hubStr(p['title']),
      teacherId: hubInt(p['teacher_id']),
      teacherName: hubStr(p['teacher_name']),
      bookingKind: hubStrN(p['booking_kind']),
      holdPolicy: hubStrN(p['hold_policy']) ?? 'strict',
      seatFree: p['seat_free'] == true,
      studentId: hubInt(s['user_id']),
      studentName: hubStr(s['name']),
    );
  }

  final int paymentId, packageId, teacherId, studentId;
  final double amount;

  /// `left` | `closed` | `duplicate` | `lapsed` | `full` | `unseated`.
  final String reason;
  final String currency, provider, gatewayId, enrollmentStatus, packageTitle, teacherName, holdPolicy, studentName;
  final DateTime? paidAt;
  final int? enrollmentId;
  final String? bookingKind;

  /// The student can simply enrol again.
  final bool seatFree;
}

class PackagesHubApi {
  PackagesHubApi({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  /// [areaId] matches the area and everything inside it. [delivery] `online` | `offline` | `both`.
  Future<HubPage<TeacherPackage>> find({String? subject, int? teacherId, String? delivery, int? areaId, int page = 1}) async =>
      HubPage.of(
          await _api.get('/api/v1/packages',
              queryParams: {'subject': ?subject, 'teacher_id': ?teacherId, 'delivery': ?delivery, 'area_id': ?areaId, 'page': page}),
          TeacherPackage.fromJson);

  /// Students only. 403 `enrol_first` (an online package before booking), `quran_gender_rule`, `students_only`.
  Future<PackageContact> contact(int packageId) async => PackageContact.fromJson(await _api.post('/api/v1/packages/$packageId/contact'));

  Future<PackageRosterSummary> rosterSummary(int packageId) async {
    final m = hubMap(await _api.get('/api/v1/packages/$packageId/enrollments'));
    return (
      total: hubInt(m['total']),
      seatsTaken: hubInt(m['seats_taken']),
      maxStudents: hubInt(m['max_students']),
      capacity: hubIntN(m['capacity']),
      seatsLeft: hubIntN(m['seats_left']),
      refundDue: hubInt(m['refund_due']),
    );
  }

  Future<TeacherPackage> setHoldPolicy(int packageId, String policy) async =>
      TeacherPackage.fromJson(await _api.post('/api/v1/admin/packages/$packageId/hold-policy', body: {'hold_policy': policy}));

  Future<List<PackageRefundRow>> refunds() async =>
      [for (final r in hubMaps(hubMap(await _api.get('/api/v1/admin/packages/refunds-due'))['items'])) PackageRefundRow.fromJson(r)];
}

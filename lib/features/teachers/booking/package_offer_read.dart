// lib/features/teachers/booking/package_offer_read.dart — the student's read of a package's OFFER (D-2930 family):
// who it is for (individual / group), where (centre / the student's home / by agreement), how the times are set
// (fixed / the teacher's slots / proposed by the student), the weekly sessions and whether the teacher approves first,
// plus what the student's own booking carries (chosen times, the decline reason). Parsed from the SAME JSON the
// package routes return (`offer`, `my_enrollment`), next to the TeacherPackage that reads the rest.
//
// INTEGRATION NOTE: the shared model `lib/features/teachers/offer/package_offer.dart` (PackageOffer, PackageTime) is
// owned by the package form's work package and was not in this branch yet, so this file reads the same JSON under
// Bk names and fetches through ApiClient itself. The integration step may swap it for the shared model.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/features/booking/booking_parts.dart' show bkWeekdayName;
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact;
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teachersErrorCode, teachersErrorText;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';

Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
String? _str(Object? v) {
  final s = v == null ? '' : '$v'.trim();
  return s.isEmpty ? null : s;
}

int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

/// One weekly time: `day` 0 = Monday … 6 = Sunday (RecurrenceRule.weekdays), `start` "HH:MM" wall time in the
/// platform timezone.
class BkTime {
  const BkTime(this.day, this.start);

  static BkTime? fromJson(Object? raw) {
    final j = _map(raw);
    final d = _int(j['day']);
    final s = _str(j['start']);
    if (d == null || d < 0 || d > 6 || s == null || !RegExp(r'^\d{1,2}:\d{2}$').hasMatch(s)) return null;
    return BkTime(d, s.padLeft(5, '0'));
  }

  final int day;
  final String start;

  Map<String, dynamic> toJson() => {'day': day, 'start': start};

  /// «الأحد ٥:٠٠ م».
  String get label => '${bkWeekdayName(day)} ${appDigits(AppTime.clock(start))}';

  /// Minutes into the week (for sorting).
  int get order {
    final p = start.split(':');
    return day * 1440 + (int.tryParse(p.first) ?? 0) * 60 + (int.tryParse(p.last) ?? 0);
  }

  @override
  bool operator ==(Object other) => other is BkTime && other.day == day && other.start == start;

  @override
  int get hashCode => Object.hash(day, start);

  @override
  String toString() => '$day@$start';
}

List<BkTime> bkTimesFromJson(Object? raw) => [if (raw is List) for (final e in raw) ?BkTime.fromJson(e)];

/// A time the teacher offers; [taken] = held by another student's live booking.
class BkSlot {
  const BkSlot(this.time, {this.taken = false});
  final BkTime time;
  final bool taken;
}

/// The package's `offer` block.
class BkOffer {
  const BkOffer({
    this.groupType,
    this.place,
    this.placeAddress,
    this.placeAddressHidden = false,
    this.area,
    this.timeMode,
    this.weeklySessions,
    this.slots = const [],
    this.slotsFree,
    this.approval,
    this.tz,
  });

  static BkOffer? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final j = _map(raw);
    final area = j['area'];
    String? areaName;
    if (area is Map) {
      final a = _map(area);
      areaName = AppConfig.lang == 'ar' ? (_str(a['name_ar']) ?? _str(a['name_en'])) : (_str(a['name_en']) ?? _str(a['name_ar']));
    } else {
      areaName = _str(area);
    }
    return BkOffer(
      groupType: _str(j['group_type']),
      place: _str(j['place']),
      placeAddress: _str(j['place_address']),
      placeAddressHidden: j['place_address_hidden'] == true,
      area: areaName,
      timeMode: _str(j['time_mode']),
      weeklySessions: _int(j['weekly_sessions']),
      slots: [
        if (j['time_slots'] is List)
          for (final s in j['time_slots'] as List)
            if (BkTime.fromJson(s) case final t?) BkSlot(t, taken: s is Map && s['taken'] == true),
      ],
      slotsFree: _int(j['slots_free']),
      approval: _str(j['approval']),
      tz: _str(j['tz']),
    );
  }

  /// individual | group (null = recorded).
  final String? groupType;

  /// center | home | agreed (in person only).
  final String? place;

  /// The exact centre address: only once my booking is accepted or paid (else null and [placeAddressHidden]).
  final String? placeAddress;
  final bool placeAddressHidden;
  final String? area;

  /// fixed | slots | agreed.
  final String? timeMode;
  final int? weeklySessions;
  final List<BkSlot> slots;
  final int? slotsFree;

  /// auto | approve.
  final String? approval;
  final String? tz;

  bool get individual => groupType == 'individual';
  bool get group => groupType == 'group';
  bool get picksSlots => individual && timeMode == 'slots';
  bool get proposesTimes => individual && timeMode == 'agreed';

  /// Booking asks the student for times (D-2936).
  bool get studentPicksTimes => picksSlots || proposesTimes;

  /// How many times the student picks (at least one).
  int get timesNeeded => (weeklySessions ?? 1).clamp(1, 7);

  /// The teacher approves each booking first (by-agreement times always do, D-2936).
  bool get approves => proposesTimes || approval == 'approve';

  List<BkTime> get freeTimes => [for (final s in slots) if (!s.taken) s.time];
}

/// What `my_enrollment` adds to the existing PackageEnrollment.
class BkMine {
  const BkMine({required this.status, this.times = const [], this.declineReason, this.byParent = false});

  static BkMine? fromJson(Object? raw) {
    final j = _map(raw);
    final s = _str(j['status']);
    if (s == null) return null;
    return BkMine(status: s, times: bkTimesFromJson(j['times']), declineReason: _str(j['decline_reason']), byParent: j['by_parent'] == true);
  }

  final String status;
  final List<BkTime> times;
  final String? declineReason;
  final bool byParent;
}

/// A package as the student's booking screens read it: the existing model plus the offer and my booking's extras.
class BkPackage {
  const BkPackage(this.package, {this.offer, this.mine});

  factory BkPackage.fromJson(Object? raw) {
    final j = _map(raw);
    return BkPackage(TeacherPackage.fromJson(j), offer: BkOffer.fromJson(j['offer']), mine: BkMine.fromJson(j['my_enrollment']));
  }

  final TeacherPackage package;
  final BkOffer? offer;
  final BkMine? mine;

  int get id => package.id;

  /// The booking goes to the teacher first: the server's word, else the offer's.
  bool get approves => package.needsApproval || (offer?.approves ?? false);
}

/// GET /courses/{id}/packages, with the offers by package id.
class BkCoursePackages {
  const BkCoursePackages(this.list, this.byId);

  factory BkCoursePackages.fromJson(Object? raw) {
    final j = _map(raw);
    final items = j['items'];
    return BkCoursePackages(CoursePackagesList.fromJson(raw), {
      if (items is List)
        for (final e in items)
          if (e is Map) _int(e['id']) ?? 0: BkPackage.fromJson(e),
    });
  }

  final CoursePackagesList list;
  final Map<int, BkPackage> byId;

  BkPackage of(TeacherPackage p) => byId[p.id] ?? BkPackage(p);

  /// The lowest price of a package open for booking now (null = none open).
  TeacherPackage? get cheapestOpen {
    if (list.courseClosed || list.bookingState == 'closed') return null;
    TeacherPackage? best;
    for (final p in list.items) {
      if (p.state != 'open') continue;
      if (best == null || p.finalPrice < best.finalPrice) best = p;
    }
    return best;
  }
}

/// The student's calls (the same routes TeachersApi uses, read with the offer).
class BkPackagesApi {
  BkPackagesApi({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  Future<BkCoursePackages> coursePackages(int courseId) async => BkCoursePackages.fromJson(await _api.get('/api/v1/courses/$courseId/packages'));

  Future<BkPackage> package(int id) async => BkPackage.fromJson(await _api.get('/api/v1/packages/$id'));

  /// POST /packages/{id}/enroll with the chosen [times] (an individual package), [contact] and [couponCode].
  Future<PackageEnrollResult> enroll(int id, {String? couponCode, SeatContact? contact, List<BkTime>? times}) async {
    final body = {
      'coupon_code': ?couponCode,
      if (contact != null) 'contact': contact.toJson(),
      if (times != null && times.isNotEmpty) 'times': [for (final t in times) t.toJson()],
    };
    return PackageEnrollResult.fromJson(await _api.post('/api/v1/packages/$id/enroll', body: body.isEmpty ? null : body));
  }

  Future<void> leave(int id) => _api.post('/api/v1/packages/$id/leave');
}

/// 409 `time_taken`: the times another student took meanwhile (empty when the server did not say).
List<BkTime> bkTakenTimes(Object e) {
  if (e is! ApiException) return const [];
  final b = _map(e.body);
  final d = _map(b['detail']);
  return bkTimesFromJson(d['taken'] ?? b['taken']);
}

/// The booking errors in the student's words (D-2930 codes first, then the package texts).
String bkBookingErrorText(Object e) => switch (teachersErrorCode(e)) {
      'time_taken' => 'pkb_err_time_taken'.tr,
      'times_required' => 'pkb_err_times_required'.tr,
      'times_invalid' => 'pkb_err_times_invalid'.tr,
      'package_full' => 'pkb_err_full'.tr,
      'request_closed' => 'pkb_err_request_closed'.tr,
      'package_locked' => 'pkb_err_request_closed'.tr,
      _ => teachersErrorText(e),
    };

// lib/features/parent/pay/pa_packages_api.dart — a parent and a teacher's package, for a linked child (D-2965).
//
//   GET  /api/v1/parent/children/{child}/packages            the child's bookings (PaChildBookings; 403
//                                                             child_not_linked = the calm "no longer linked" state)
//   GET  /api/v1/courses/{course}/packages?student_id=       a course's packages as the child would book them
//   POST /api/v1/packages/{id}/enroll {student_id, …}        ask / hold the seat / pay (the seat is the child's)
//   POST /api/v1/packages/{id}/leave  {student_id}           cancel a request or a booking
//   PUT  /api/v1/packages/{id}/enrollment/contact {…, student_id}  edit who the teacher calls (and the home address)
//
// The reads are defensive: the package's new `offer` block (D-2930) wins, the older top-level fields fill in.
// Fix round 2 (D-2965): the amount is the booking's `price_due` (the checkout's own price, the same the child sees),
// else the package's final price; `times_changed` (the teacher confirmed other times); `payable` / `pay_blocked`
// (a seat that cannot be paid now, e.g. the group filled: Pay drawn off with the reason); Pay posts `intent: 'pay'`;
// an agreed place has no address at all.
// `day` 0..6 is Monday-based (RecurrenceRule.weekdays) and `start` "HH:MM" is the platform's wall time.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/course_access.dart' show parseUtc;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceWeekOrder;
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teachersErrorText;
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show PackageEnrollResult;

Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const {};
String _s(Object? v) => v == null ? '' : '$v'.trim();
String? _sn(Object? v) => _s(v).isEmpty ? null : _s(v);
int? _i(Object? v) => v is num ? v.toInt() : int.tryParse(_s(v));
double _d(Object? v) => v is num ? v.toDouble() : double.tryParse(_s(v)) ?? 0;
bool _ar() => AppConfig.lang == 'ar';

/// One weekly time: a weekday (0 = Monday) and a start "HH:MM".
class PaTime {
  const PaTime(this.day, this.start, {this.taken = false});

  static PaTime? fromJson(Object? raw) {
    final j = _map(raw);
    final day = _i(j['day']);
    final start = _s(j['start']);
    if (day == null || day < 0 || day > 6 || !RegExp(r'^\d{1,2}:\d{2}').hasMatch(start)) return null;
    return PaTime(day, start.substring(0, start.indexOf(':') + 3).padLeft(5, '0'), taken: j['taken'] == true);
  }

  static List<PaTime> listOf(Object? raw) => [if (raw is List) for (final e in raw) ?PaTime.fromJson(e)];

  final int day;
  final String start;

  /// A teacher's slot another student already holds.
  final bool taken;

  Map<String, dynamic> toJson() => {'day': day, 'start': start};

  /// "Sunday 4:00 PM" in the app language (the weekday never shifts: it is wall time).
  String get label => '${AppTime.wall(DateTime(2024, 1, 1 + day), pattern: 'EEEE')} ${AppTime.clock(start)}';

  @override
  bool operator ==(Object other) => other is PaTime && other.day == day && other.start == start;

  @override
  int get hashCode => Object.hash(day, start);
}

/// "Sunday 4:00 PM, Tuesday 5:00 PM", as the week is read: the same order and separator as the student's side.
String paTimesLabel(List<PaTime> times) {
  final order = recurrenceWeekOrder();
  final l = [...times]..sort((a, b) => a.day != b.day ? order.indexOf(a.day) - order.indexOf(b.day) : a.start.compareTo(b.start));
  return l.map((t) => t.label).join(AppConfig.lang == 'ar' ? '، ' : ', ');
}

/// How a package is taught and where, as the parent reads it (the chips of a card).
class PaPackageShape {
  const PaPackageShape({
    this.mode = '',
    this.groupType,
    this.place,
    this.timeMode,
    this.weeklySessions,
    this.sessionsCount = 0,
    this.sessionMinutes = 0,
  });

  /// live | recorded | in_person.
  final String mode;

  /// individual | group | null (recorded).
  final String? groupType;

  /// center | home | agreed | null (not in person).
  final String? place;

  /// fixed | slots | agreed | null.
  final String? timeMode;
  final int? weeklySessions;
  final int sessionsCount, sessionMinutes;

  bool get individual => groupType == 'individual';

  /// The child picks (slots) or proposes (agreed) the weekly times.
  bool get needsTimes => individual && (timeMode == 'slots' || timeMode == 'agreed') && (weeklySessions ?? 0) > 0;

  /// The chips: individual / group · the place (or online / recorded) · the times.
  List<String> chips() => [
        if (groupType == 'individual') 'pkp_individual'.tr else if (groupType == 'group') 'pkp_group'.tr,
        switch (mode) {
          'recorded' => 'pkp_mode_recorded'.tr,
          'live' => 'pkp_mode_live'.tr,
          _ => switch (place) {
              'center' => 'pkp_place_center'.tr,
              'home' => 'pkp_place_home'.tr,
              'agreed' => 'pkp_place_agreed'.tr,
              _ => 'pkp_mode_in_person'.tr,
            },
        },
        // the weekly count is an individual's choice; a group's schedule line already says its days
        if (weeklySessions case final int w when w > 0 && individual)
          countText(w,
              ar1: 'حصة بالأسبوع', ar2: 'حصتين بالأسبوع', arFew: '{n} حصص بالأسبوع', arMany: '{n} حصة بالأسبوع', en1: '1 session a week', en: '{n} sessions a week')
        else if (timeMode == 'fixed')
          'pkp_times_fixed'.tr,
      ];
}

PaPackageShape _shape(Map<String, dynamic> j) {
  final o = _map(j['offer']);
  Object? pick(String k) => o[k] ?? j[k];
  return PaPackageShape(
    mode: _s(j['mode']),
    groupType: _sn(pick('group_type')),
    place: _sn(pick('place')) ?? (j['arrange_with_student'] == true ? 'agreed' : null),
    timeMode: _sn(pick('time_mode')),
    weeklySessions: _i(pick('weekly_sessions')),
    sessionsCount: _i(j['sessions_count']) ?? 0,
    sessionMinutes: _i(j['session_minutes']) ?? 0,
  );
}

/// The package of a child's booking.
class PaBookedPackage {
  const PaBookedPackage({
    required this.id,
    this.title = '',
    this.shape = const PaPackageShape(),
    this.price = 0,
    this.finalPrice = 0,
    this.currency = '',
    this.placeAddress,
    this.schedule,
  });

  factory PaBookedPackage.fromJson(Object? raw) {
    final j = _map(raw);
    final price = _d(j['price']);
    return PaBookedPackage(
      id: _i(j['id']) ?? 0,
      title: _s(j['title']),
      shape: _shape(j),
      price: price,
      finalPrice: j['final_price'] == null ? price : _d(j['final_price']),
      currency: _s(j['currency']),
      placeAddress: _shape(j).place == 'agreed' ? null : _sn(j['place_address'] ?? _map(j['offer'])['place_address']),
      schedule: switch (j['schedule'] ?? _map(j['offer'])['schedule']) {
        final Map m when m.isNotEmpty => Map<String, dynamic>.from(m),
        _ => null,
      },
    );
  }

  final int id;
  final String title;
  final PaPackageShape shape;
  final double price, finalPrice;
  final String currency;

  /// The exact address: sent only once the teacher accepted the child (D-2935).
  final String? placeAddress;

  /// A group's weekly schedule (the recurrence rule), null until the teacher sets it (D-3102).
  final Map<String, dynamic>? schedule;
}

/// One booking of a child with a teacher's package.
class PaChildBooking {
  const PaChildBooking({
    required this.enrollmentId,
    required this.status,
    required this.package,
    this.createdAt,
    this.approvedAt,
    this.paidAt,
    this.holdUntil,
    this.times = const [],
    this.declineReason,
    this.byParent = false,
    this.courseId,
    this.courseNameAr = '',
    this.courseNameEn = '',
    this.teacherId,
    this.teacherName = '',
    this.teacherAvatar,
    this.canPay = false,
    this.canCancel = false,
    this.nextSession,
    this.contact,
    this.contactEditable = false,
    this.bookedByMe,
    this.bookedByName,
    this.payBy,
    this.approvalUntil,
    this.position,
    this.priceDue,
    this.timesChanged = false,
    this.payable,
    this.payBlocked,
  });

  factory PaChildBooking.fromJson(Object? raw) {
    final j = _map(raw);
    final course = _map(j['course']);
    final teacher = _map(j['teacher']);
    final next = j['next_session'];
    return PaChildBooking(
      enrollmentId: _i(j['enrollment_id'] ?? j['id']) ?? 0,
      status: _s(j['status']),
      package: PaBookedPackage.fromJson(j['package']),
      createdAt: parseUtc(_sn(j['created_at'])),
      approvedAt: parseUtc(_sn(j['approved_at'])),
      paidAt: parseUtc(_sn(j['paid_at'])),
      holdUntil: parseUtc(_sn(j['hold_until'])),
      times: PaTime.listOf(j['times']),
      declineReason: _sn(j['decline_reason']),
      byParent: j['by_parent'] == true,
      courseId: _i(course['id']),
      courseNameAr: _s(course['name_ar']),
      courseNameEn: _s(course['name_en']),
      teacherId: _i(teacher['user_id'] ?? teacher['id']),
      teacherName: _s(teacher['name']),
      teacherAvatar: _sn(teacher['avatar_url']),
      canPay: j['can_pay'] == true,
      canCancel: j['can_cancel'] == true,
      nextSession: parseUtc(_sn(next is Map ? next['starts_at'] ?? next['start'] : next)),
      contact: paContactOf(j['contact']),
      contactEditable: j['contact_editable'] == true || (j['contact_editable'] == null && _s(_map(j['package'])['place']) == 'home'),
      bookedByMe: j['booked_by_me'] is bool ? j['booked_by_me'] as bool : null,
      bookedByName: _sn(j['booked_by_name']),
      payBy: parseUtc(_sn(j['pay_by'])),
      approvalUntil: parseUtc(_sn(j['approval_until'])),
      position: _i(j['position'] ?? j['waitlist_position']),
      priceDue: j['price_due'] is num || _s(j['price_due']).isNotEmpty ? _d(j['price_due']) : null,
      timesChanged: j['times_changed'] == true,
      payable: j['payable'] is bool ? j['payable'] as bool : null,
      payBlocked: _sn(j['pay_blocked']),
    );
  }

  final int enrollmentId;

  /// requested | approved | declined | pending_payment | offered | active | waitlisted | cancelled | expired | refund_due.
  final String status;
  final PaBookedPackage package;
  final DateTime? createdAt, approvedAt, paidAt, holdUntil, nextSession;
  final List<PaTime> times;
  final String? declineReason;
  final bool byParent, canPay, canCancel;
  final int? courseId, teacherId;
  final String courseNameAr, courseNameEn, teacherName;
  final String? teacherAvatar;

  /// Who the teacher calls (name, phone; the address, landmark and notes at home), or null when none was kept.
  final SeatContact? contact;

  /// The parent may edit [contact] (the server says so, else: a package at the child's home, where it is stored).
  final bool contactEditable;

  /// The server's word on who booked it: true = this parent, false = someone else ([bookedByName]); null = not sent,
  /// and then nothing is said (a second parent must never read "you booked it" for the first one's booking).
  final bool? bookedByMe;
  final String? bookedByName;

  /// When an accepted or held booking must be paid: the server's `pay_by`, else the seat's hold (paying), else
  /// 72 hours after the acceptance (D-2939).
  final DateTime? payBy;

  /// While the seat is held for the payment (30 minutes): until when the teacher's yes stays valid after the hold
  /// (D-3142); null = nothing outlives the hold (a package that books directly).
  final DateTime? approvalUntil;

  /// The child's place in the waiting list (waitlisted only).
  final int? position;

  /// What the checkout charges (the server's `price_due`: an open checkout keeps the price it was opened at, D-2972).
  final double? priceDue;

  /// The teacher confirmed other times than the ones asked for.
  final bool timesChanged;

  /// The server's word that the seat can be paid now (null = not sent) and, when not, why (`full`, …).
  final bool? payable;
  final String? payBlocked;

  /// The amount the parent pays: [priceDue], else the package's final price.
  double get amount => priceDue ?? package.finalPrice;

  /// A payable status whose payment the server refuses now (the group filled, …): Pay is drawn off with the reason.
  bool get payStopped => const {'approved', 'pending_payment', 'offered'}.contains(status) && (payable == false || payBlocked != null);

  /// Still open: the contact can be edited and the booking cancelled.
  bool get isOpen => const {'requested', 'approved', 'pending_payment', 'offered', 'active', 'waitlisted'}.contains(status);

  /// The deadline to pay, when there is one to show.
  DateTime? get payDeadline {
    if (!const {'approved', 'pending_payment', 'offered'}.contains(status)) return null;
    if (payBy != null) return payBy;
    if (status != 'approved') return holdUntil;
    return approvedAt?.add(const Duration(hours: 72));
  }

  /// The ONE line about time under a booking that waits for its payment: the acceptance's end, or the running hold's
  /// (and then that the teacher's yes outlives it, when it does). Null without a deadline.
  String? get payDeadlineText {
    final at = payDeadline;
    if (at == null) return null;
    if (status == 'approved') return 'pkp_pay_by_accept'.tr.replaceAll('{when}', AppTime.dateTime(at));
    final yes = approvalUntil;
    if (status == 'pending_payment' && yes != null) {
      return 'pkp_held_until_accept'.tr.replaceAll('{when}', AppTime.time(at)).replaceAll('{until}', AppTime.dateTime(yes));
    }
    return 'pkp_pay_before'.tr.replaceAll('{when}', AppTime.dateTime(at));
  }

  /// "You booked it" / "Booked by …" / null (the server did not say).
  String? get bookedByLabel {
    if (bookedByMe == true) return 'pkp_by_you'.tr;
    final name = bookedByName;
    if (bookedByMe == false && name != null) return 'pkp_by_name'.tr.replaceAll('{name}', name);
    return null;
  }

  String get courseName {
    final first = _ar() ? courseNameAr : courseNameEn;
    return first.isNotEmpty ? first : (courseNameAr.isNotEmpty ? courseNameAr : courseNameEn);
  }

  /// Where the list puts it: what waits for the parent first, then the teacher's answer, then the rest.
  int get order => switch (status) {
        'approved' || 'pending_payment' || 'offered' => 0,
        'requested' || 'waitlisted' => 1,
        'active' || 'refund_due' => 2,
        'declined' => 3,
        _ => 4,
      };
}

/// The child's bookings, or [unlinked] (403 child_not_linked).
class PaChildBookings {
  const PaChildBookings({this.items = const [], this.total = 0, this.unlinked = false});

  factory PaChildBookings.fromJson(Object? raw) {
    final j = _map(raw);
    final items = [if (j['items'] is List) for (final e in j['items'] as List) PaChildBooking.fromJson(e)]
      ..sort((a, b) => a.order.compareTo(b.order));
    return PaChildBookings(items: items, total: _i(j['total']) ?? items.length);
  }

  final List<PaChildBooking> items;
  final int total;
  final bool unlinked;

  int count(Set<String> statuses) => items.where((b) => statuses.contains(b.status)).length;
}

/// A course's package as the parent books it for the child.
class PaOfferPackage {
  const PaOfferPackage({
    required this.id,
    this.title = '',
    this.description = '',
    this.shape = const PaPackageShape(),
    this.price = 0,
    this.finalPrice = 0,
    this.currency = '',
    this.slots = const [],
    this.schedule,
    this.approval,
    this.needsApproval = false,
    this.needsContact = false,
    this.seatsLeft,
    this.full = false,
    this.isOpen = true,
    this.areaName,
    this.placeAddress,
    this.teacherName = '',
    this.teacherAvatar,
    this.myStatus,
    this.myTimes = const [],
    this.myDeclineReason,
    this.myContact,
    this.myPriceDue,
    this.myTimesChanged = false,
    this.myPayable,
    this.myPayBlocked,
  });

  factory PaOfferPackage.fromJson(Object? raw) {
    final j = _map(raw);
    final o = _map(j['offer']);
    final mine = _map(j['my_enrollment']);
    final area = _map(o['area'] ?? j['area']);
    final teacher = _map(j['teacher']);
    final price = _d(j['price']);
    final state = _s(j['state']);
    return PaOfferPackage(
      id: _i(j['id']) ?? 0,
      title: _s(j['title']),
      description: _s(j['description']),
      shape: _shape(j),
      price: price,
      finalPrice: j['final_price'] == null ? price : _d(j['final_price']),
      currency: _s(j['currency']),
      slots: PaTime.listOf(o['time_slots'] ?? j['time_slots']),
      schedule: j['schedule'] is Map ? Map<String, dynamic>.from(j['schedule'] as Map) : null,
      approval: _sn(o['approval']),
      needsApproval: j['needs_approval'] == true,
      // offer.contact: what a booking asks (home | basic, D-2973): by agreement asks the name and the phone too
      needsContact: j['needs_contact'] == true || o['contact'] != null,
      seatsLeft: _i(j['seats_left']),
      full: j['full'] == true || state == 'full',
      isOpen: j['is_open'] != false && !const {'closed', 'paused', 'draft', 'ended'}.contains(state),
      areaName: _shape(j).place == 'agreed' ? null : _sn(_ar() ? area['name_ar'] ?? area['name'] : area['name_en'] ?? area['name']),
      placeAddress: o['place_address_hidden'] == true || _shape(j).place == 'agreed' ? null : _sn(o['place_address']),
      teacherName: _s(teacher['name']),
      teacherAvatar: _sn(teacher['avatar_url']),
      myStatus: mine.isEmpty ? null : _sn(mine['status']),
      myTimes: PaTime.listOf(mine['times']),
      myDeclineReason: _sn(mine['decline_reason']),
      myContact: paContactOf(mine['contact']),
      myPriceDue: mine['price_due'] is num || _s(mine['price_due']).isNotEmpty ? _d(mine['price_due']) : null,
      myTimesChanged: mine['times_changed'] == true,
      myPayable: mine['payable'] is bool ? mine['payable'] as bool : null,
      myPayBlocked: _sn(mine['pay_blocked'] ?? o['pay_blocked']),
    );
  }

  final int id;
  final String title, description, currency, teacherName;
  final PaPackageShape shape;
  final double price, finalPrice;

  /// The teacher's weekly times (slots mode), each with `taken`.
  final List<PaTime> slots;

  /// A group's weekly schedule (the recurrence rule), null when the teacher has not set it yet (D-3102).
  final Map<String, dynamic>? schedule;

  /// auto | approve | null (the server did not say).
  final String? approval;
  final bool needsApproval, needsContact, full, isOpen;
  final int? seatsLeft;
  final String? areaName, placeAddress, teacherAvatar;
  final String? myStatus;
  final List<PaTime> myTimes;
  final String? myDeclineReason;

  /// The contact the child's last request carried (prefills the form after a decline).
  final SeatContact? myContact;

  /// The child's open checkout amount (`my_enrollment.price_due`), the teacher's other times, payable now and why not.
  final double? myPriceDue;
  final bool myTimesChanged;
  final bool? myPayable;
  final String? myPayBlocked;

  /// What paying costs now: the child's open amount for an accepted or held seat, else the package's price.
  double get amount => myPriceDue != null && const {'approved', 'pending_payment', 'offered'}.contains(myStatus) ? myPriceDue! : finalPrice;

  /// The child's accepted / held seat cannot be paid now (the group filled, …).
  bool get payStopped => const {'approved', 'pending_payment', 'offered'}.contains(myStatus) && (myPayable == false || myPayBlocked != null);

  bool get isFree => finalPrice <= 0;

  /// The teacher says yes before any payment (by-agreement times always ask, D-2936).
  bool get asksApproval => needsApproval || approval == 'approve' || shape.timeMode == 'agreed';

  /// The booking asks who to call (and the address at home).
  bool get asksDetails => asksApproval || needsContact || shape.place == 'home';

  int get freeSlots => slots.where((s) => !s.taken).length;
}

/// The ONE thing a parent can do with a course's package for this child now.
enum PaOfferAction { book, request, pay, waiting, booked, none }

PaOfferAction paOfferAction(PaOfferPackage p) {
  switch (p.myStatus) {
    case 'requested':
    case 'waitlisted':
      return PaOfferAction.waiting;
    case 'approved':
    case 'pending_payment':
    case 'offered':
      return PaOfferAction.pay;
    case 'active':
    case 'refund_due':
      return PaOfferAction.booked;
  }
  if (!p.isOpen || p.full) return PaOfferAction.none;
  if (p.shape.timeMode == 'slots' && p.shape.needsTimes && p.freeSlots < (p.shape.weeklySessions ?? 1)) return PaOfferAction.none;
  return p.asksApproval ? PaOfferAction.request : PaOfferAction.book;
}

/// A course sold by package, in the "book with a teacher" list.
class PaPackageCourse {
  const PaPackageCourse({required this.id, required this.name, this.teacherName = '', this.teacherAvatar, this.fromPrice, this.currency = ''});

  final int id;
  final String name, teacherName, currency;
  final String? teacherAvatar;
  final double? fromPrice;

  /// The courses sold by package out of GET /courses (the others are booked another way).
  static List<PaPackageCourse> listOf(Object? raw) {
    final items = raw is Map ? raw['items'] : raw;
    return [
      if (items is List)
        for (final e in items)
          if (e is Map && e['sells_by_package'] == true && _i(e['id']) != null)
            PaPackageCourse(
              id: _i(e['id'])!,
              name: [_ar() ? e['name_ar'] : e['name_en'], e['name_ar'], e['name_en'], e['name'], e['title']].map(_s).firstWhere((x) => x.isNotEmpty, orElse: () => ''),
              teacherName: _s(_map(e['teacher'])['name']),
              teacherAvatar: _sn(_map(e['teacher'])['image_url'] ?? _map(e['teacher'])['avatar_url']),
              fromPrice: e['final_price'] is num ? (e['final_price'] as num).toDouble() : null,
              currency: _s(e['currency']),
            ),
    ];
  }
}

/// A kept contact, or null when the server sent none (or an empty one).
SeatContact? paContactOf(Object? raw) {
  if (raw is! Map || raw.isEmpty) return null;
  final c = SeatContact.fromJson(raw);
  return c.name.isEmpty && c.phone.isEmpty && c.address.isEmpty ? null : c;
}

/// The words of a failed package call for a parent.
String paPackagesErrorText(Object e) {
  final code = e is ApiException ? e.code : null;
  final key = switch (code) {
    'child_not_linked' => 'pkp_err_not_linked',
    'times_required' => 'pkp_err_times_required',
    'times_invalid' => 'pkp_err_times_invalid',
    'time_taken' => 'pkp_err_time_taken',
    'package_full' => 'pkp_err_full',
    'contact_required' => 'pkp_err_contact',
    'request_closed' => 'pkp_err_request_closed',
    'package_closed' || 'booking_closed' => 'pkp_err_closed',
    'contact_not_needed' => 'pkp_err_contact_not_needed',
    _ => null,
  };
  return key == null ? teachersErrorText(e) : key.tr;
}

/// Why a seat cannot be paid now, in words (the group filled, or a plain "not now").
String paPayBlockedText(String? reason) => switch (reason) {
      'full' || 'package_full' || 'group_full' => 'pkp_pay_blocked_full'.tr,
      _ => 'pkp_pay_blocked'.tr,
    };

class PaPackagesApi {
  PaPackagesApi([ApiClient? api]) : _api = api ?? ApiClient();

  final ApiClient _api;

  Future<PaChildBookings> childPackages(int childId) async {
    try {
      return PaChildBookings.fromJson(await _api.get('/api/v1/parent/children/$childId/packages'));
    } on ApiException catch (e) {
      if (e.code == 'child_not_linked' || e.statusCode == 403) return const PaChildBookings(unlinked: true);
      rethrow;
    }
  }

  /// Returns null when the child is no longer linked.
  Future<List<PaOfferPackage>?> coursePackages(int courseId, int childId) async {
    try {
      final r = await _api.get('/api/v1/courses/$courseId/packages', queryParams: {'student_id': childId});
      final items = r is Map ? r['items'] : r;
      return [if (items is List) for (final e in items) PaOfferPackage.fromJson(e)];
    } on ApiException catch (e) {
      if (e.code == 'child_not_linked') return null;
      rethrow;
    }
  }

  /// The courses sold by package for the child's grade and subject.
  Future<List<PaPackageCourse>> packageCourses({int? gradeId, int? subjectId}) async =>
      PaPackageCourse.listOf(await _api.get('/api/v1/courses', queryParams: {'grade_id': ?gradeId, 'subject_id': ?subjectId, 'limit': 30}));

  /// [pay]: paying an accepted or held seat (`intent: 'pay'`), never a new request.
  Future<PackageEnrollResult> enroll(int packageId, int childId, {List<PaTime>? times, SeatContact? contact, String? couponCode, bool pay = false}) async =>
      PackageEnrollResult.fromJson(await _api.post('/api/v1/packages/$packageId/enroll', body: {
        'student_id': childId,
        if (pay) 'intent': 'pay',
        if (times != null && times.isNotEmpty) 'times': [for (final t in times) t.toJson()],
        if (contact != null) 'contact': contact.toJson(),
        if (couponCode != null && couponCode.isNotEmpty) 'coupon_code': couponCode,
      }));

  /// Edits who the teacher calls for the child's booking (the home address too); returns the kept contact.
  Future<SeatContact?> updateContact(int packageId, int childId, SeatContact contact) async {
    final r = await _api.put('/api/v1/packages/$packageId/enrollment/contact', body: {...contact.toJson(), 'student_id': childId});
    return paContactOf(_map(r)['contact']);
  }

  Future<void> leave(int packageId, int childId) => _api.post('/api/v1/packages/$packageId/leave', body: {'student_id': childId});
}

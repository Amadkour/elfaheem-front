// lib/features/courses/packages_desk/packages_desk_models.dart — what the teacher's course page reads about the
// course's packages (D-2960): the desk (totals + one row per package, GET /courses/{id}/packages/desk) and the
// bookings list (GET /courses/{id}/packages/bookings). Plain values, defensive reads: a missing field is a zero,
// never a crash. The labels of a package's offer (type, place, times) are kept here as small functions.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceWeekOrder;
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart' show packageTimesLine;
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart' show PackageOffer, PackageTime;
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact;
import 'package:flutter_education_app/features/sessions/teacher/students/course_students_logic.dart' show parseServerUtc;

/// The teacher's attention tab of waiting package requests (the server's TABS key; the Courses entry's badge).
const kTeacherPackageRequestsTab = 'teacher.package_requests';

Map<String, dynamic> _map(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};
List<Map<String, dynamic>> _maps(Object? v) => [if (v is List) for (final e in v) if (e is Map) e.cast<String, dynamic>()];
int _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
int? _intOrNull(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
double _dbl(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
String _str(Object? v) => v == null ? '' : '$v'.trim();
String? _strOrNull(Object? v) => _str(v).isEmpty ? null : _str(v);
String _lang(String ar, String en) {
  final a = AppConfig.lang == 'ar';
  final first = a ? ar : en;
  return first.isNotEmpty ? first : (a ? en : ar);
}

// ── times ─────────────────────────────────────────────────────────────────────

/// One weekly time: [day] 0 = Monday … 6 = Sunday (RecurrenceRule.weekdays), [start] "HH:MM" wall time in the
/// platform timezone.
class PkdTime {
  const PkdTime(this.day, this.start);

  factory PkdTime.fromJson(Map<String, dynamic> j) => PkdTime(_int(j['day']).clamp(0, 6), _str(j['start']));

  final int day;
  final String start;

  Map<String, dynamic> toJson() => {'day': day, 'start': start};

  /// «الأحد ٤:٠٠ م» / "Sunday 4:00 PM".
  String get label => '${pkdWeekday(day)} ${AppTime.clock(start)}';

  @override
  bool operator ==(Object other) => other is PkdTime && other.day == day && other.start == start;

  @override
  int get hashCode => Object.hash(day, start);
}

List<PkdTime> pkdTimes(Object? v) => pkdSortTimes([for (final m in _maps(v)) PkdTime.fromJson(m)]);

/// [l] by day as the week is read ([recurrenceWeekOrder]), then start (a new list).
List<PkdTime> pkdSortTimes(Iterable<PkdTime> l) {
  final order = recurrenceWeekOrder();
  return [...l]..sort((a, b) => a.day != b.day ? order.indexOf(a.day) - order.indexOf(b.day) : a.start.compareTo(b.start));
}

/// The weekday name of [day] (0 = Monday): 1 Jan 2024 was a Monday.
String pkdWeekday(int day) => AppTime.wall(DateTime(2024, 1, 1 + day.clamp(0, 6)), pattern: 'EEEE');

// ── labels ────────────────────────────────────────────────────────────────────

String pkdGroupTypeLabel(String? g) => switch (g) {
      'individual' => 'pkd_type_individual'.tr,
      'group' => 'pkd_type_group'.tr,
      _ => '',
    };

String pkdPlaceLabel(String? p) => switch (p) {
      'center' => 'pkd_place_center'.tr,
      'home' => 'pkd_place_home'.tr,
      'agreed' => 'pkd_place_agreed'.tr,
      _ => '',
    };

String pkdTimeModeLabel(String? m) => switch (m) {
      'fixed' => 'pkd_time_fixed'.tr,
      'slots' => 'pkd_time_slots'.tr,
      'agreed' => 'pkd_time_agreed'.tr,
      _ => '',
    };

String pkdStateLabel(String s) => switch (s) {
      'open' => 'pkd_state_open'.tr,
      'full' => 'pkd_state_full'.tr,
      'paused_admin' => 'pkd_state_paused_admin'.tr,
      'in_review' => 'pkd_state_in_review'.tr,
      'rejected' => 'pkd_state_rejected'.tr,
      _ => 'pkd_state_closed'.tr,
    };

/// The card's queue line: «٣ في قائمة الانتظار».
String pkdWaitlistedText(int n) => countText(n,
    ar1: 'طالب واحد في قائمة الانتظار', arFew: '{n} في قائمة الانتظار', en1: '1 on the waiting list', en: '{n} on the waiting list');

/// «طالب واحد يدفع الحين»: at the checkout without an acceptance (the strip's line and the card's).
String pkdPayingText(int n) => countText(n,
    ar1: 'طالب واحد يدفع الحين', ar2: 'طالبين يدفعون الحين', arFew: '{n} طلاب يدفعون الحين', arMany: '{n} طالب يدفعون الحين',
    en1: '1 paying now', en: '{n} paying now');

/// «مقبول واحد ما دفع للحين»: accepted by the teacher, not paid yet (the card's line).
String pkdAcceptedUnpaidText(int n) => countText(n,
    ar1: 'مقبول واحد ما دفع للحين', ar2: 'مقبولين ما دفعوا للحين', arFew: '{n} مقبولين ما دفعوا للحين', arMany: '{n} مقبول ما دفعوا للحين',
    en1: '1 accepted, not paid yet', en: '{n} accepted, not paid yet');

/// «مقبول واحد ما يقدر يدفع الحين: الباقة مكتملة»: an acceptance with no seat left to pay for (`approved_blocked`,
/// the server counts only the ones the package's fullness stops).
String pkdBlockedText(int n) => countText(n,
    ar1: 'مقبول واحد ما يقدر يدفع الحين: الباقة مكتملة',
    ar2: 'مقبولين ما يقدرون يدفعون الحين: الباقة مكتملة',
    arFew: '{n} مقبولين ما يقدرون يدفعون الحين: الباقة مكتملة',
    arMany: '{n} مقبول ما يقدرون يدفعون الحين: الباقة مكتملة',
    en1: '1 accepted cannot pay now: the package is full',
    en: '{n} accepted cannot pay now: the package is full');

String pkdRequestsText(int n) => countText(n,
    ar0: 'ما فيه طلبات', en0: 'No requests',
    ar1: 'طلب واحد', ar2: 'طلبين', arFew: '{n} طلبات', arMany: '{n} طلب', en1: '1 request', en: '{n} requests');

String pkdPaidText(int n) => countText(n,
    ar0: 'ما دفع أحد', en0: 'nobody paid',
    ar1: 'دفع طالب واحد', ar2: 'دفعوا طالبين', arFew: 'دفعوا {n} طلاب', arMany: 'دفعوا {n} طالب', en1: '1 paid', en: '{n} paid');

/// «٤ طلاب» / «٥ مقاعد محجوزة»: the line under the desk's numbers.
String pkdStudentsText(int n) => countText(n,
    ar1: 'طالب واحد', ar2: 'طالبين', arFew: '{n} طلاب', arMany: '{n} طالب', en1: '1 student', en: '{n} students');

String pkdSeatsTakenText(int n) => countText(n,
    ar1: 'مقعد واحد محجوز', ar2: 'مقعدين محجوزة', arFew: '{n} مقاعد محجوزة', arMany: '{n} مقعد محجوز', en1: '1 seat taken', en: '{n} seats taken');

String pkdNewRequestsText(int n) => countText(n,
    ar1: 'طلب جديد', ar2: 'طلبين جديدة', arFew: '{n} طلبات جديدة', arMany: '{n} طلب جديد', en1: '1 new request', en: '{n} new requests');

String pkdWeeklyText(int n) => countText(n,
    ar1: 'حصة في الأسبوع', ar2: 'حصتين في الأسبوع', arFew: '{n} حصص في الأسبوع', arMany: '{n} حصة في الأسبوع',
    en1: '1 class a week', en: '{n} classes a week');

String pkdSlotsFreeText(int n) => countText(n,
    ar0: 'ما فيه مواعيد فاضية', en0: 'No free times',
    ar1: 'موعد واحد فاضي', ar2: 'موعدين فاضية', arFew: '{n} مواعيد فاضية', arMany: '{n} موعد فاضي', en1: '1 free time', en: '{n} free times');

// ── counts ────────────────────────────────────────────────────────────────────

/// The booking statuses of a package or a course, as counted by the server.
class PkdCounts {
  const PkdCounts({
    this.requested = 0,
    this.approved = 0,
    this.pendingPayment = 0,
    this.offered = 0,
    this.active = 0,
    this.waitlisted = 0,
    this.declined = 0,
    this.cancelled = 0,
    this.expired = 0,
    this.refundDue = 0,
    int? open,
    this.acceptedPaying = 0,
    this.approvedBlocked = 0,
  }) : _open = open;

  /// [openKey]: the key of the server's own "open bookings" number, when it sends one. The desk's totals carry
  /// `open` = the open PACKAGES, so they read `bookings_open` instead (never the package count as bookings).
  factory PkdCounts.fromJson(Object? raw, {String openKey = 'open'}) {
    final j = _map(raw);
    return PkdCounts(
      requested: _int(j['requested']),
      approved: _int(j['approved']),
      pendingPayment: _int(j['pending_payment']),
      offered: _int(j['offered']),
      active: _int(j['active']),
      waitlisted: _int(j['waitlisted']),
      declined: _int(j['declined']),
      cancelled: _int(j['cancelled']),
      expired: _int(j['expired']),
      refundDue: _int(j['refund_due']),
      open: _intOrNull(j[openKey]),
      // the checkouts that came from the teacher's acceptance (the rest of pending_payment are plain auto checkouts)
      acceptedPaying: _int(j['pending_payment_accepted'] ?? j['accepted_paying'] ?? j['approved_paying']),
      approvedBlocked: _int(j['approved_blocked']),
    );
  }

  final int requested, approved, pendingPayment, offered, active, waitlisted, declined, cancelled, expired, refundDue;
  final int? _open;

  /// Of [pendingPayment]: the students at the checkout the teacher had accepted (0 = not told, an older server).
  final int acceptedPaying;

  /// Of [approved]: accepted students who cannot pay now (the package paused or full, the course closed); the
  /// server's `approved_blocked`, 0 = none or not told.
  final int approvedBlocked;

  /// «قبلتهم وما دفعوا» (the desk's second number, D-2939): the accepted requests not paid yet, the ones already at
  /// the checkout included. A plain auto checkout is not an acceptance: it is [paying].
  int get acceptedUnpaid => approved + acceptedPaying.clamp(0, pendingPayment);

  /// «يدفعون الحين»: the server's `paying` (pending_payment + offered: a seat is held for them until they pay), less
  /// the checkouts that came from an acceptance, which [acceptedUnpaid] already counts.
  int get paying => pendingPayment + offered - acceptedPaying.clamp(0, pendingPayment);

  /// Every live booking, exactly the server's `open` filter (package_desk.OPEN): waiting, accepted, paying, offered,
  /// paid, waitlisted. The server's own number wins when it sends one.
  int get open => _open ?? requested + approved + pendingPayment + offered + active + waitlisted;
  int get closed => declined + cancelled + expired + refundDue;

  /// Every booking of every status (the `all` filter).
  int get all => requested + approved + pendingPayment + offered + active + waitlisted + closed;

  /// The count of one filter of the bookings page.
  int of(String status) => switch (status) {
        'requested' => requested,
        'approved' => approved,
        'pending_payment' => pendingPayment,
        'offered' => offered,
        'active' => active,
        'waitlisted' => waitlisted,
        'declined' => declined,
        'cancelled' => cancelled,
        'expired' => expired,
        'refund_due' => refundDue,
        'open' => open,
        _ => all,
      };

  PkdCounts operator +(PkdCounts o) => PkdCounts(
        requested: requested + o.requested,
        approved: approved + o.approved,
        pendingPayment: pendingPayment + o.pendingPayment,
        offered: offered + o.offered,
        active: active + o.active,
        waitlisted: waitlisted + o.waitlisted,
        declined: declined + o.declined,
        cancelled: cancelled + o.cancelled,
        expired: expired + o.expired,
        refundDue: refundDue + o.refundDue,
        acceptedPaying: acceptedPaying + o.acceptedPaying,
        approvedBlocked: approvedBlocked + o.approvedBlocked,
      );
}

// ── the desk ──────────────────────────────────────────────────────────────────

class PkdPackage {
  const PkdPackage({
    required this.id,
    this.title = '',
    this.state = 'closed',
    this.isOpen = false,
    this.mode,
    this.place,
    this.groupType,
    this.timeMode,
    this.weeklySessions,
    this.price = 0,
    this.finalPrice = 0,
    this.currency = 'SAR',
    this.seatsTotal = 0,
    this.seatsTaken = 0,
    this.seatsLeft = 0,
    this.slotsFree,
    this.counts = const PkdCounts(),
    this.lastRequestAt,
    this.pausedByAdmin = false,
    this.hasSchedule,
    this.schedule,
    this.timeSlots = const [],
    this.sessionsCount = 0,
    this.noSeatLimit = false,
    this.keepsWaitlist = false,
    this.reviewReason,
  });

  factory PkdPackage.fromJson(Map<String, dynamic> j) {
    final total = _int(j['seats_total']), taken = _int(j['seats_taken']);
    final price = _dbl(j['price']);
    return PkdPackage(
      id: _int(j['id']),
      title: _str(j['title']),
      state: _str(j['state']).isEmpty ? (j['is_open'] == true ? 'open' : 'closed') : _str(j['state']),
      isOpen: j['is_open'] == true || (j['is_open'] == null && _str(j['state']) != 'closed'),
      mode: _strOrNull(j['mode']),
      place: _strOrNull(j['place']),
      groupType: _strOrNull(j['group_type']),
      timeMode: _strOrNull(j['time_mode']),
      weeklySessions: _intOrNull(j['weekly_sessions']),
      price: price,
      finalPrice: j['final_price'] == null ? price : _dbl(j['final_price']),
      currency: _str(j['currency']).isEmpty ? 'SAR' : _str(j['currency']).toUpperCase(),
      seatsTotal: total,
      seatsTaken: taken,
      seatsLeft: j['seats_left'] == null ? (total - taken).clamp(0, total) : _int(j['seats_left']),
      slotsFree: _intOrNull(j['slots_free']),
      // the row carries `approved_blocked` beside `counts` (package_desk.desk), an older fixture inside it
      counts: PkdCounts.fromJson({..._map(j['counts']), if (j['approved_blocked'] != null) 'approved_blocked': j['approved_blocked']}),
      lastRequestAt: parseServerUtc(j['last_request_at']),
      // the admins' pause: the server's flag, its state, or (a paused row) who paused it
      pausedByAdmin: j['paused_by_admin'] == true ||
          const {'paused_admin', 'admin_paused'}.contains(_str(j['state'])) ||
          (_str(j['status']) == 'paused' && (j['paused_by'] == 'admin' || j['paused_by'] is num)),
      // D-3102: the row says whether a group has its weekly schedule (`has_schedule`, or the `schedule` itself)
      hasSchedule: j['has_schedule'] is bool ? j['has_schedule'] as bool : (j.containsKey('schedule') ? j['schedule'] is Map : null),
      schedule: j['schedule'] is Map ? _map(j['schedule']) : null,
      timeSlots: PackageTime.listFrom(j['time_slots']),
      sessionsCount: _int(j['sessions_count']),
      noSeatLimit: j.containsKey('seats_total') && j['seats_total'] == null,
      // an older server does not say it: someone already waiting means the package keeps a list
      keepsWaitlist: j['keeps_waitlist'] is bool ? j['keeps_waitlist'] as bool : _int(_map(j['counts'])['waitlisted']) > 0,
      reviewReason: _strOrNull(j['review_reason']),
    );
  }

  final int id;
  final String title, state, currency;
  final bool isOpen;
  final String? mode, place, groupType, timeMode;
  final int? weeklySessions, slotsFree;
  final double price, finalPrice;
  final int seatsTotal, seatsTaken, seatsLeft;
  final PkdCounts counts;
  final DateTime? lastRequestAt;

  /// The super admin paused it (post-moderation, D-2930): not the teacher's own switch, and he cannot reopen it.
  final bool pausedByAdmin;

  /// A group's weekly schedule is set (D-3102); null = the server did not say.
  final bool? hasSchedule;

  /// A group's weekly rule, and the times of an individual package (the imposed ones when `fixed`), as sent.
  final Map<String, dynamic>? schedule;
  final List<PackageTime> timeSlots;
  final int sessionsCount;

  /// The days and times the teacher set, in the same words the student and the parent read; null when there are none
  /// yet (the nudge says so) or the student chooses them (the chips say so).
  String? get timesLine {
    if (mode == 'recorded') return null;
    final set = groupType == 'group' ? schedule != null : groupType == 'individual' && timeMode == 'fixed' && timeSlots.isNotEmpty;
    if (!set) return null;
    final l = packageTimesLine(PackageOffer(groupType: groupType, timeMode: timeMode, timeSlots: timeSlots), schedule: schedule, sessionsCount: sessionsCount);
    return l.isEmpty ? null : l;
  }

  /// The server said the package has no seat limit (`seats_total` null: a recorded package, open overbooking):
  /// its free seats are not a number.
  final bool noSeatLimit;

  /// A full package still takes students, on its waiting list (the server's `keeps_waitlist`).
  final bool keepsWaitlist;

  /// Why the admins did not approve it (a `rejected` package only).
  final String? reviewReason;

  /// A group students can see with no weekly schedule yet (D-3102): the desk nudges «حدّد مواعيد المجموعة».
  bool get needsSchedule => groupType == 'group' && hasSchedule == false && state != 'draft';

  /// A slots package with fewer free times than one student needs takes nobody more (D-2937).
  bool get slotsShort => timeMode == 'slots' && slotsFree != null && slotsFree! < (weeklySessions ?? 1);

  /// No seat left, or (slots) not enough free times.
  bool get isFull => (seatsTotal > 0 && seatsLeft <= 0) || slotsShort;

  /// Full with nobody in it: a one-to-one package whose times my other packages took (D-3160). «Full» would read as
  /// a student who does not exist.
  bool get busyElsewhere =>
      groupType == 'individual' && isOpen && seatsTaken == 0 && counts.active == 0 && counts.acceptedUnpaid == 0 && counts.paying == 0;

  /// What the card's state badge says: the admins' pause first, then the server's state.
  String get shownState => pausedByAdmin ? 'paused_admin' : state;

  /// The chips of the card: type · place · times (empty labels are left out). A recorded package has no group and
  /// no weekly times: its mode chip says it all.
  List<String> get chips => mode == 'recorded'
      ? const []
      : [
        pkdGroupTypeLabel(groupType),
        if (mode == 'in_person') pkdPlaceLabel(place),
        pkdTimeModeLabel(timeMode),
        if (groupType == 'individual' && (weeklySessions ?? 0) > 0) pkdWeeklyText(weeklySessions!),
      ].where((s) => s.isNotEmpty).toList();

  PkdPackage withOpen(bool open) => PkdPackage(
        id: id,
        title: title,
        state: open ? (isFull ? 'full' : 'open') : 'closed',
        isOpen: open,
        mode: mode,
        place: place,
        groupType: groupType,
        timeMode: timeMode,
        weeklySessions: weeklySessions,
        price: price,
        finalPrice: finalPrice,
        currency: currency,
        seatsTotal: seatsTotal,
        seatsTaken: seatsTaken,
        seatsLeft: seatsLeft,
        slotsFree: slotsFree,
        counts: counts,
        lastRequestAt: lastRequestAt,
        pausedByAdmin: pausedByAdmin,
        hasSchedule: hasSchedule,
        schedule: schedule,
        timeSlots: timeSlots,
        sessionsCount: sessionsCount,
        noSeatLimit: noSeatLimit,
        keepsWaitlist: keepsWaitlist,
        reviewReason: reviewReason,
      );
}

class PkdTotals {
  const PkdTotals({
    this.counts = const PkdCounts(),
    this.packages = 0,
    this.open = 0,
    this.students = 0,
    this.seatsTotal = 0,
    this.seatsTaken = 0,
    this.seatsLeft = 0,
    this.revenuePaid = 0,
  });

  factory PkdTotals.fromJson(Object? raw) {
    final j = _map(raw);
    return PkdTotals(
      counts: PkdCounts.fromJson(j, openKey: 'bookings_open'),
      packages: _int(j['packages']),
      open: _int(j['open']),
      students: _int(j['students']),
      seatsTotal: _int(j['seats_total']),
      seatsTaken: _int(j['seats_taken']),
      seatsLeft: _int(j['seats_left']),
      revenuePaid: _dbl(j['revenue_paid']),
    );
  }

  /// The totals of [packages] when the server sent none (an older server).
  factory PkdTotals.sum(List<PkdPackage> packages) {
    var counts = const PkdCounts();
    var total = 0, taken = 0, left = 0;
    for (final p in packages) {
      counts = counts + p.counts;
      total += p.seatsTotal;
      taken += p.seatsTaken;
      left += p.seatsLeft;
    }
    return PkdTotals(
      counts: counts,
      packages: packages.length,
      open: packages.where((p) => p.isOpen).length,
      students: counts.active,
      seatsTotal: total,
      seatsTaken: taken,
      seatsLeft: left,
    );
  }

  /// The booking counts (`totals.requested`, … — the same object carries them flat).
  final PkdCounts counts;

  /// [open] = packages open for booking (not bookings: those are `counts.open`, the server's `bookings_open`).
  final int packages, open, students, seatsTotal, seatsTaken, seatsLeft;
  final double revenuePaid;
}

class PackagesDesk {
  const PackagesDesk({
    required this.courseId,
    this.nameAr = '',
    this.nameEn = '',
    this.bookingClosed = false,
    this.courseState = '',
    this.currency = 'SAR',
    this.totals = const PkdTotals(),
    this.packages = const [],
  });

  factory PackagesDesk.fromJson(Object? raw) {
    final j = _map(raw);
    final course = _map(j['course']);
    final packages = [for (final m in _maps(j['packages'])) PkdPackage.fromJson(m)];
    return PackagesDesk(
      courseId: _int(course['id']),
      nameAr: _str(course['name_ar']),
      nameEn: _str(course['name_en']),
      bookingClosed: course['booking_closed'] == true,
      courseState: _str(course['state']),
      currency: _str(j['currency']).isEmpty ? 'SAR' : _str(j['currency']).toUpperCase(),
      totals: j['totals'] is Map ? PkdTotals.fromJson(j['totals']) : PkdTotals.sum(packages),
      packages: packages,
    );
  }

  final int courseId;
  final String nameAr, nameEn, courseState, currency;
  final bool bookingClosed;
  final PkdTotals totals;
  final List<PkdPackage> packages;

  String get courseName => _lang(nameAr, nameEn);

  /// The course is not published yet (`draft` / `in_review`): no student sees its packages, whatever their state.
  bool get courseUnpublished => courseState == 'draft' || courseState == 'in_review';

  /// A package students can book now has no seat limit: «مقاعد فاضية» is «بلا حد», never the 0 the sum would say.
  bool get freeSeatsUnlimited =>
      !bookingClosed && !courseUnpublished && packages.any((p) => p.noSeatLimit && p.state == 'open' && !p.pausedByAdmin);

  PackagesDesk withPackage(PkdPackage p) => PackagesDesk(
        courseId: courseId,
        nameAr: nameAr,
        nameEn: nameEn,
        bookingClosed: bookingClosed,
        courseState: courseState,
        currency: currency,
        totals: totals,
        packages: [for (final x in packages) x.id == p.id ? p : x],
      );
}

// ── the bookings ──────────────────────────────────────────────────────────────

/// The filters of the bookings page, in their order. The quiet ones are shown only while they have rows.
const kPkdFilters = ['open', 'requested', 'approved', 'pending_payment', 'offered', 'active', 'waitlisted', 'declined', 'cancelled', 'expired', 'refund_due'];
const kPkdCoreFilters = {'open', 'requested', 'active'};

String pkdFilterLabel(String s) => switch (s) {
      'open' => 'pkd_filter_open'.tr,
      'requested' => 'pkd_filter_requested'.tr,
      'approved' => 'pkd_filter_approved'.tr,
      'pending_payment' => 'pkd_filter_paying'.tr,
      'offered' => 'pkd_filter_offered'.tr,
      'refund_due' => 'pkd_filter_refund_due'.tr,
      'active' => 'pkd_filter_active'.tr,
      'waitlisted' => 'pkd_filter_waitlisted'.tr,
      'declined' => 'pkd_filter_declined'.tr,
      'cancelled' => 'pkd_filter_cancelled'.tr,
      'expired' => 'pkd_filter_expired'.tr,
      _ => 'pkd_filter_all'.tr,
    };

class PkdBooking {
  const PkdBooking({
    required this.enrollmentId,
    required this.packageId,
    this.packageTitle = '',
    this.groupType,
    this.place,
    this.studentId,
    this.studentName = '',
    this.studentAvatar,
    this.status = '',
    this.createdAt,
    this.approvedAt,
    this.paidAt,
    this.holdUntil,
    this.times = const [],
    this.declineReason,
    this.byParent = false,
    this.parentName,
    this.contact,
    this.amountPaid,
    this.currency = 'SAR',
    this.mode,
    this.timeMode,
    this.requestedAt,
    this.queuePosition,
    this.canAccept,
    this.acceptBlocked,
    this.canWithdraw,
    this.clashes = false,
    this.clashTimes = const [],
    this.needsTimes = false,
  });

  factory PkdBooking.fromJson(Map<String, dynamic> j) {
    final s = _map(j['student']);
    final c = j['contact'];
    SeatContact? contact;
    if (c is Map) {
      final base = SeatContact.fromJson(c);
      final area = _strOrNull(c['area_name']) ?? base.areaName;
      contact = SeatContact(
          name: base.name, phone: base.phone, address: base.address, landmark: base.landmark, notes: base.notes, areaId: base.areaId, areaName: area);
      if (contact.name.isEmpty && contact.phone.isEmpty && contact.address.isEmpty) contact = null;
    }
    return PkdBooking(
      enrollmentId: _int(j['enrollment_id'] ?? j['id']),
      packageId: _int(j['package_id']),
      packageTitle: _str(j['package_title']),
      groupType: _strOrNull(j['group_type']),
      place: _strOrNull(j['place']),
      studentId: _intOrNull(s['user_id'] ?? s['id']),
      studentName: _str(s['name']),
      studentAvatar: _strOrNull(s['avatar_url']),
      status: _str(j['status']),
      createdAt: parseServerUtc(j['created_at']),
      approvedAt: parseServerUtc(j['approved_at']),
      paidAt: parseServerUtc(j['paid_at']),
      holdUntil: parseServerUtc(j['hold_until']),
      times: pkdTimes(j['times']),
      declineReason: _strOrNull(j['decline_reason']),
      byParent: j['by_parent'] == true,
      parentName: _strOrNull(j['parent_name']),
      contact: contact,
      amountPaid: j['amount_paid'] == null ? null : _dbl(j['amount_paid']),
      currency: _str(j['currency']).isEmpty ? 'SAR' : _str(j['currency']).toUpperCase(),
      mode: _strOrNull(j['mode']),
      timeMode: _strOrNull(j['time_mode']),
      requestedAt: parseServerUtc(j['requested_at']),
      queuePosition: _intOrNull(j['queue_position'] ?? j['position']),
      canAccept: j['can_accept'] is bool ? j['can_accept'] as bool : null,
      acceptBlocked: _strOrNull(j['accept_blocked'] ?? j['blocked_reason']),
      canWithdraw: j['can_withdraw'] is bool ? j['can_withdraw'] as bool : null,
      clashes: pkdClashFlag(j['clashes']),
      clashTimes: pkdClashTimes(j['clashes']),
      needsTimes: j['needs_times'] == true,
    );
  }

  /// The student's times clash with another booking the teacher holds (the server's `clashes`: a list of the
  /// clashing times, a count or true) — the teacher sees it before accepting.
  final bool clashes;
  final List<PkdTime> clashTimes;

  /// A one-to-one booking that should carry weekly times and has none (the server's `needs_times`): «ما اختار
  /// مواعيد».
  final bool needsTimes;

  final int enrollmentId, packageId;
  final String packageTitle, studentName, status, currency;
  final String? groupType, place, studentAvatar, declineReason, parentName;
  final int? studentId;
  final DateTime? createdAt, approvedAt, paidAt, holdUntil;
  final List<PkdTime> times;
  final bool byParent;
  final SeatContact? contact;
  final double? amountPaid;
  final String? mode, timeMode;

  /// When the student asked (the server's `requested_at`; an older server: `created_at`).
  final DateTime? requestedAt;

  /// The place in the waiting list (waitlisted only).
  final int? queuePosition;

  /// The server's answer to "may the teacher accept it now" and why not (package_paused · paused_admin ·
  /// course_closed · full); null = an older server, the page decides from the desk.
  final bool? canAccept;
  final String? acceptBlocked;

  /// The server's "may the teacher withdraw the acceptance" (approved and unpaid); null = decided by the status.
  final bool? canWithdraw;

  bool get waiting => status == 'requested';

  /// The time a waiting request is ordered and aged by.
  DateTime? get askedAt => requestedAt ?? createdAt;

  /// Accepted and not paid: the teacher may withdraw the acceptance (D-2940). Only `approved`: a student at the
  /// checkout (pending_payment) holds a seat and the server answers 409 request_closed.
  bool get acceptedUnpaid => status == 'approved' && (canWithdraw ?? true);

  /// An individual booking whose weekly times the student chose and the teacher confirms on accept (D-2936): the
  /// package's time mode is `slots` or `agreed`. A `fixed` one (D-3101) carries the teacher's own times and is a
  /// one-tap accept. The mode is the row's `time_mode`, else the desk's [package] row's; neither known (an older
  /// server) = not confirmed, so being individual alone never adds a request before Accept.
  bool confirmsTimesWith(PkdPackage? package) {
    if (groupType != 'individual' || times.isEmpty) return false;
    final m = timeMode ?? (package?.id == packageId ? package?.timeMode : null);
    return m == 'slots' || m == 'agreed';
  }

  /// [confirmsTimesWith] without the desk row.
  bool get confirmsTimes => confirmsTimesWith(null);
}

/// The server's `clashes` says something clashes: a non-empty list, a positive count or true.
bool pkdClashFlag(Object? v) => switch (v) {
      final bool b => b,
      final num n => n > 0,
      final List l => l.isNotEmpty,
      _ => false,
    };

/// The clashing times of the server's `clashes` list: {day, start} maps (or a map holding `time`); the rest is
/// ignored.
List<PkdTime> pkdClashTimes(Object? v) => [
      if (v is List)
        for (final e in v)
          if (e is Map)
            if (e['day'] != null && e['start'] != null)
              PkdTime.fromJson(e.cast<String, dynamic>())
            else if (e['time'] is Map && (e['time'] as Map)['day'] != null)
              PkdTime.fromJson((e['time'] as Map).cast<String, dynamic>()),
    ];

/// The warning of a request whose times clash with another booking: the times when the server names them.
String pkdClashText(PkdBooking b) => b.clashTimes.isEmpty
    ? 'pkd_r2_clash'.tr
    : 'pkd_r2_clash_times'.tr.replaceAll('{times}', b.clashTimes.map((t) => t.label).join('، '));

/// The times a 409 `time_taken` names (its `taken` list); empty = not told.
List<PkdTime> pkdTakenTimes(Object? v) => [for (final m in _maps(v)) if (m['day'] != null && m['start'] != null) PkdTime.fromJson(m)];

/// Why a waiting request cannot be accepted now (null = it can): the server's `can_accept` / `accept_blocked`, else
/// the desk's [package] row and [courseClosed].
String? pkdAcceptBlock(PkdBooking b, {PkdPackage? package, bool courseClosed = false}) {
  if (b.canAccept == true) return null;
  if (b.canAccept == false) return b.acceptBlocked ?? 'other';
  if (courseClosed) return 'course_closed';
  if (package == null) return null;
  if (package.pausedByAdmin) return 'paused_admin';
  if (!package.isOpen) return 'package_paused';
  if (package.isFull) return 'full';
  return null;
}

String pkdAcceptBlockText(String code) => switch (code) {
      'course_closed' => 'pkd_accept_blocked_course_closed'.tr,
      'package_paused' || 'paused' || 'closed' => 'pkd_accept_blocked_package_paused'.tr,
      'paused_admin' || 'admin_paused' => 'pkd_accept_blocked_paused_admin'.tr,
      'full' || 'package_full' => 'pkd_accept_blocked_full'.tr,
      _ => 'pkd_accept_blocked_other'.tr,
    };

/// The bookings in the order the page draws them: waiting requests first, the oldest ask on top (requested_at,
/// else created_at); the rest keep the server's order.
List<PkdBooking> pkdOrdered(List<PkdBooking> items) {
  final waiting = [for (final b in items) if (b.waiting) b];
  final others = [for (final b in items) if (!b.waiting) b];
  final far = DateTime.utc(9999);
  waiting.sort((a, b) => (a.askedAt ?? far).compareTo(b.askedAt ?? far));
  return [...waiting, ...others];
}

class PkdBookingsPage {
  const PkdBookingsPage({this.items = const [], this.total = 0, this.counts = const PkdCounts()});

  factory PkdBookingsPage.fromJson(Object? raw) {
    final j = _map(raw);
    final items = [for (final m in _maps(j['items'])) PkdBooking.fromJson(m)];
    return PkdBookingsPage(items: items, total: j['total'] == null ? items.length : _int(j['total']), counts: PkdCounts.fromJson(j['counts']));
  }

  final List<PkdBooking> items;
  final int total;
  final PkdCounts counts;
}

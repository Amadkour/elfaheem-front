// lib/features/teachers/booking/package_offer_read.dart — the student's read of a package (D-2930 family): a thin
// adapter over the SHARED offer model (`offer/package_offer.dart`: PackageOffer, PackageTime) and its words
// (`offer/offer_labels.dart`), so the teacher's form, the student's booking, the desk and the parent read one model.
// What it adds is the student's side only: my booking's extras (chosen times, the decline reason, pay by, the times the
// teacher changed, the amount due), an acceptance that ended unpaid, whether the package can be booked now, the calls
// with the offer, the header price and the booking errors in the student's words.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact;
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart';
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teachersErrorCode, teachersErrorText;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';

export 'package:flutter_education_app/features/teachers/offer/package_offer.dart' show PackageOffer, PackageTime, sortPackageTimes;

Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
String? _str(Object? v) {
  final s = v == null ? '' : '$v'.trim();
  return s.isEmpty ? null : s;
}

double? _num(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

/// A weekly time as the student sees it: «الأحد ٥:٠٠ م» (the shared words).
String bkTimeLabel(PackageTime t) => packageTimeText(t);

/// [t] is in [l] (same day and start, taken or not).
bool bkHasTime(Iterable<PackageTime> l, PackageTime t) => l.any(t.same);

/// A plain time (not taken) the student sends.
PackageTime bkTime(int day, String start) => PackageTime(day: day, start: start);

/// The student's reads of the shared offer.
extension BkOfferRead on PackageOffer {
  /// The student picks from the teacher's listed times.
  bool get picksSlots => isIndividual && timeMode == 'slots';

  /// The student proposes his own times (the teacher confirms them, D-2936).
  bool get proposesTimes => isIndividual && timeMode == 'agreed';

  /// How many times the student picks (at least one).
  int get timesNeeded => (weeklySessions ?? 1).clamp(1, kPackageMaxWeekly);

  /// The free listed times, as plain (not taken) times.
  List<PackageTime> get freeTimes => [for (final s in freeSlots) s.copyWith(taken: false)];
}

/// What `my_enrollment` adds to the existing PackageEnrollment.
class BkMine {
  const BkMine({
    required this.status,
    this.times = const [],
    this.declineReason,
    this.byParent = false,
    this.seriesId,
    this.payBy,
    this.approvalUntil,
    this.timesChanged = false,
    this.priceDue,
    this.payable,
    this.paid,
    this.paidAt,
    this.paidAmount,
  });

  static BkMine? fromJson(Object? raw) {
    final j = _map(raw);
    final s = _str(j['status']);
    if (s == null) return null;
    return BkMine(
      status: s,
      times: PackageTime.listFrom(j['times']),
      declineReason: _str(j['decline_reason']),
      byParent: j['by_parent'] == true,
      seriesId: j['series_id'] is num ? (j['series_id'] as num).toInt() : null,
      payBy: teachersParseUtc(j['pay_by']),
      approvalUntil: teachersParseUtc(j['approval_until']),
      timesChanged: j['times_changed'] == true,
      priceDue: _num(j['price_due']),
      payable: j['payable'] is bool ? j['payable'] as bool : null,
      // what I paid: `paid` true/false or an amount, `paid_at` (or `paid_amount`)
      paid: switch (j['paid']) { final bool b => b, final num n => n > 0, _ => switch (_num(j['paid_amount'])) { final double a => a > 0, _ => null } },
      paidAt: teachersParseUtc(j['paid_at']),
      paidAmount: switch (_num(j['paid_amount'])) { final double a when a > 0 => a, _ => null },
    );
  }

  final String status;
  final List<PackageTime> times;
  final String? declineReason;
  final bool byParent;

  /// My own weekly calendar series (an active individual booking, D-2945); null = none.
  final int? seriesId;

  /// An accepted, unpaid request: pay before this instant or it ends (D-2939).
  final DateTime? payBy;

  /// My seat is held for the payment now: until when the teacher's yes stays valid after the hold (D-3142); null =
  /// nothing outlives the hold.
  final DateTime? approvalUntil;

  /// The teacher confirmed other times than the ones I proposed.
  final bool timesChanged;

  /// The amount of the checkout open now (a price that changed meanwhile, a coupon); null = the package's price.
  final double? priceDue;

  /// The server's `my_enrollment.payable`: false = my accepted request can't be paid now (the group filled up
  /// meanwhile); null = not sent (payable).
  final bool? payable;

  /// I paid for this booking (the server's `paid` / `paid_amount`); null = not sent.
  final bool? paid;

  /// When I paid; null = not paid, or not sent.
  final DateTime? paidAt;

  /// What this seat was paid (the server's `paid_amount`: the payment's own amount, never the package's price now);
  /// null = nothing paid, or an older server.
  final double? paidAmount;
}

/// A booking of mine that ended (`ended_booking`): a seat hold that ran out, an acceptance that ran out unpaid or was
/// withdrawn, my own cancel, or the teacher closed the package. The server's `cause` says which (B1 #23); an older
/// server sends only the status (expired | cancelled | declined-by-close).
class BkEnded {
  const BkEnded({required this.status, this.reason, this.cause});

  static BkEnded? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final j = _map(raw);
    return BkEnded(status: _str(j['status']) ?? 'expired', reason: _str(j['reason']) ?? _str(j['decline_reason']), cause: _str(j['cause']));
  }

  /// expired | cancelled | declined-by-close | withdrawn (| declined).
  final String status;
  final String? reason;

  /// hold | acceptance | cancelled | left | closed | declined-by-close | withdrawn; null = not sent.
  final String? cause;

  /// What ended it, from the cause, else the status.
  String get kind {
    switch (cause) {
      case 'hold':
        return 'hold';
      case 'acceptance' || 'approval' || 'accepted':
        return 'acceptance';
      case 'cancelled' || 'left' || 'leave':
        return 'cancelled';
      case 'closed' || 'declined-by-close' || 'package_closed':
        return 'closed';
      case 'withdrawn':
        return 'withdrawn';
    }
    return switch (status) {
      'cancelled' || 'left' => 'cancelled',
      'declined-by-close' || 'closed' => 'closed',
      'withdrawn' => 'withdrawn',
      _ => 'acceptance',
    };
  }

  /// «انتهت مهلة حجز المقعد، تقدر تحجز مرة ثانية» / «انتهت مهلة الدفع بعد ما انقبل طلبك» / «ألغيت حجزك» /
  /// «المعلم قفل الباقة» / «المعلم سحب قبول طلبك».
  String get line => switch (kind) {
        'hold' => 'pkb_ended_hold'.tr,
        'cancelled' => 'pkb_ended_cancelled'.tr,
        'closed' => 'pkb_ended_closed'.tr,
        'withdrawn' => 'pkb_ended_withdrawn'.tr,
        _ => 'pkb_ended_expired'.tr,
      };

  /// The line under it: what I can do now; null = nothing (the hold line says it, a closed package takes no booking).
  String? get againLine => switch (kind) {
        'hold' || 'closed' => null,
        'cancelled' => 'pkb_ended_book_again'.tr,
        _ => 'pkb_ended_again'.tr,
      };
}

/// A package as the student's booking screens read it: the existing model plus the shared offer and my extras.
class BkPackage {
  const BkPackage(this.package, {this.offer, this.mine, this.ended, this.contactKind, this.bookableFlag, this.areaAr, this.areaEn});

  factory BkPackage.fromJson(Object? raw) {
    final j = _map(raw);
    final o = j['offer'];
    final offer = o is Map ? PackageOffer.fromJson(o, package: j) : null;
    // what a booking asks: none | basic | home (the shared offer's read; a kind it does not know is kept as sent)
    final contact = offer?.contact ?? (o is Map ? _str(o['contact']) : null);
    final bookable = o is Map && o['bookable'] is bool ? o['bookable'] as bool : (j['bookable'] is bool ? j['bookable'] as bool : null);
    // the area of a hidden centre address (both languages, picked when drawn): the offer's, else the package's own,
    // else the city (a plain string too)
    String? ar = offer?.areaNameAr, en = offer?.areaNameEn;
    if (ar == null && en == null) {
      final a = (o is Map ? o['area'] : null) ?? j['area'];
      if (a is String) ar = en = _str(a);
      if (a is Map) {
        ar = _str(a['name_ar']) ?? _str(a['name']);
        en = _str(a['name_en']);
      }
      if (ar == null && en == null) ar = en = _str(o is Map ? o['city'] : null) ?? _str(j['city']);
    }
    return BkPackage(
      TeacherPackage.fromJson(j),
      offer: offer,
      mine: BkMine.fromJson(j['my_enrollment']),
      ended: BkEnded.fromJson(j['ended_booking'] ?? _map(j['my_enrollment'])['ended_booking']),
      contactKind: contact,
      bookableFlag: bookable,
      areaAr: ar ?? en,
      areaEn: en ?? ar,
    );
  }

  final TeacherPackage package;
  final PackageOffer? offer;
  final BkMine? mine;

  /// My last acceptance ended unpaid (null = none).
  final BkEnded? ended;

  /// The server's `offer.contact`: none | basic (name + phone) | home (+ the address); null = an older server.
  final String? contactKind;

  /// The server's `offer.bookable` (open, the course open, not paused); null = an older server.
  final bool? bookableFlag;

  /// The area (or city) to show where the exact centre address is hidden, in both languages.
  final String? areaAr, areaEn;

  /// The area in the app's language (null = none).
  String? get area => AppConfig.lang == 'ar' ? (areaAr ?? areaEn) : (areaEn ?? areaAr);

  int get id => package.id;

  /// The exact centre address when I may see it (D-2935); null while the server hides it, and always for a place by
  /// agreement (no place is fixed: an address there would be a stale one, F07).
  String? get placeAddress => offer == null || offer!.placeAddressHidden || offer!.place == 'agreed' ? null : offer!.placeAddress;

  /// A centre whose exact address is still hidden from me (the area is shown instead).
  bool get addressHidden => offer?.place == 'center' && placeAddress == null;

  /// I hold something here: a request, an acceptance, a seat (held, offered, paid), a waiting-list place or a refund.
  bool get holdsSomething => const {'requested', 'approved', 'pending_payment', 'offered', 'active', 'waitlisted', 'refund_due'}
      .contains(package.myEnrollment?.status ?? mine?.status);

  /// My accepted request or held seat: the price I pay is the server's `price_due` (the checkout's, D-2972).
  bool get pricedForMe => const {'approved', 'pending_payment', 'offered'}.contains(package.myEnrollment?.status ?? mine?.status);

  /// The price to show me: what I owe on an accepted request or a held seat, else the package's price now.
  double get shownPrice => pricedForMe ? (mine?.priceDue ?? package.finalPrice) : package.finalPrice;

  /// I paid for my seat: the server's `paid`, else a payment date, else an active seat with an amount due (F12: what I
  /// paid, never the package's price now). Only an active seat counts.
  bool get paidSomething {
    if ((package.myEnrollment?.status ?? mine?.status) != 'active') return false;
    final m = mine;
    if (m == null) return !package.isFree;
    if (m.paid != null) return m.paid!;
    if (m.paidAt != null) return true;
    return (m.priceDue ?? 0) > 0;
  }

  /// My accepted request can't be paid now (`my_enrollment.payable` false: the group filled up meanwhile).
  bool get notPayable => mine?.payable == false;

  /// A Pay / continue-pay now (an accepted request, a held or offered seat, a retried payment): the enroll says
  /// `intent: pay`, so the server never turns it into a new request (B1 #4).
  bool get paysNow => pricedForMe || package.hub.retryPayment;

  /// The booking goes to the teacher first: the server's word, else the offer's.
  bool get approves => package.needsApproval || (offer?.needsApproval ?? false);

  /// The booking asks my details: the server's `offer.contact`, else (older server) a request or a home visit.
  bool get asksDetails {
    final k = contactKind;
    if (k != null) return k == 'basic' || k == 'home';
    return approves || package.asksAddress;
  }

  /// The details include my address (the teacher comes to my home).
  bool get asksAddress => contactKind == null ? package.asksAddress : contactKind == 'home';

  /// The course is closed for new bookings.
  bool get courseClosed => package.courseClosed;

  /// The package is paused (by its teacher or the platform): nothing new is booked or paid.
  bool get paused => package.status == 'paused';

  /// A new booking can start now: the server's word, else published and the course open (D-2932).
  bool get bookable => bookableFlag ?? (!courseClosed && !paused && package.status == 'published');

  /// An individual package never queues (a waiting list can't hold a weekly time): View only when full.
  bool get noWaitlist => offer?.isIndividual ?? false;
}

/// My booking is live: the page watches `package_request_updated` while one is (D-2956): an acceptance, a decline, an
/// acceptance withdrawn, a seat offered from the waiting list, a hold that ran out.
const Set<String> kBkLiveStatuses = {'requested', 'approved', 'pending_payment', 'offered', 'waitlisted'};

/// The join state the student's screens act on: the model's, with an individual package's waiting list turned into
/// «مكتملة» (D-2956) and a new booking on a closed course or a paused package turned into «not open» (a seat already
/// held or an accepted request on a closed course keeps its state).
PackageJoinState bkJoinState(BkPackage b) {
  final s = packageJoinState(b.package);
  if (s == PackageJoinState.joinWaitlist && b.noWaitlist) return PackageJoinState.full;
  const fresh = {PackageJoinState.join, PackageJoinState.pay, PackageJoinState.joinWaitlist, PackageJoinState.retryPayment};
  final accepted = b.package.myEnrollment?.status == 'approved';
  if (fresh.contains(s) && (b.paused || (!b.bookable && !accepted))) return PackageJoinState.notOpen;
  return s;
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
          if (e is Map && e['id'] is num) (e['id'] as num).toInt(): BkPackage.fromJson(e),
    });
  }

  final CoursePackagesList list;
  final Map<int, BkPackage> byId;

  BkPackage of(TeacherPackage p) => byId[p.id] ?? BkPackage(p);

  bool get _closed => list.courseClosed || list.bookingState == 'closed';

  List<TeacherPackage> get _open => [for (final p in list.items) if (p.state == 'open') p];

  /// The lowest price of a package open for booking now (null = none open).
  TeacherPackage? get cheapestOpen {
    if (_closed) return null;
    TeacherPackage? best;
    for (final p in _open) {
      if (best == null || p.finalPrice < best.finalPrice) best = p;
    }
    return best;
  }

  /// The header price of a course sold by package: «من ٣٠٠ ر.س»; «مجاني · ومن ٣٠٠ ر.س» when the cheapest is free and
  /// paid ones exist; «مجاني» when every open package is free (never «من مجاني»). null = nothing open.
  String? get headerPrice {
    final c = cheapestOpen;
    if (c == null) return null;
    if (!c.isFree) return 'pkb_from'.tr.replaceAll('{price}', packagePriceLabel(c.finalPrice, c.currency));
    TeacherPackage? paid;
    for (final p in _open) {
      if (p.isFree) continue;
      if (paid == null || p.finalPrice < paid.finalPrice) paid = p;
    }
    final free = packagePriceLabel(0, c.currency);
    if (paid == null) return free;
    return 'pkb_free_and_from'.tr.replaceAll('{free}', free).replaceAll('{price}', packagePriceLabel(paid.finalPrice, paid.currency));
  }
}

/// The student's calls (the same routes TeachersApi uses, read with the offer).
class BkPackagesApi {
  BkPackagesApi({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  Future<BkCoursePackages> coursePackages(int courseId) async => BkCoursePackages.fromJson(await _api.get('/api/v1/courses/$courseId/packages'));

  Future<BkPackage> package(int id) async => BkPackage.fromJson(await _api.get('/api/v1/packages/$id'));

  /// POST /packages/{id}/enroll with the chosen [times] (an individual package), [contact] and [couponCode];
  /// [intent] `pay` on every Pay / continue-pay (an accepted request or a held seat, B1 #4).
  Future<PackageEnrollResult> enroll(int id, {String? couponCode, SeatContact? contact, List<PackageTime>? times, String? intent}) async {
    final body = {
      'intent': ?intent,
      'coupon_code': ?couponCode,
      if (contact != null) 'contact': contact.toJson(),
      if (times != null && times.isNotEmpty) 'times': [for (final t in times) t.toJson()],
    };
    return PackageEnrollResult.fromJson(await _api.post('/api/v1/packages/$id/enroll', body: body.isEmpty ? null : body));
  }

  Future<void> leave(int id) => _api.post('/api/v1/packages/$id/leave');
}

/// 409 `time_taken`: the times another student took meanwhile (empty when the server did not say).
List<PackageTime> bkTakenTimes(Object e) {
  if (e is! ApiException) return const [];
  final b = _map(e.body);
  final d = _map(b['detail']);
  return [for (final t in PackageTime.listFrom(d['taken'] ?? b['taken'])) t.copyWith(taken: false)];
}

/// The booking errors in the student's words (D-2930 codes first, then the package texts). [picks]: the student chose
/// the times (slots / agreed); without a picker a 409 `time_taken` means the teacher is no longer free at his times.
String bkBookingErrorText(Object e, {bool picks = true}) => switch (teachersErrorCode(e)) {
      'time_taken' => (picks ? 'pkb_err_time_taken' : 'r5_err_teacher_busy').tr,
      'times_required' => 'pkb_err_times_required'.tr,
      'times_invalid' => 'pkb_err_times_invalid'.tr,
      'times_locked' => 'pkb_err_times_locked'.tr,
      'package_full' => 'pkb_err_full'.tr,
      'request_closed' => 'pkb_err_state_changed'.tr,
      'package_locked' => 'pkb_err_request_closed'.tr,
      'paused_by_admin' => 'pkb_err_paused'.tr,
      'course_closed' => 'pkb_err_course_closed'.tr,
      _ => teachersErrorText(e),
    };

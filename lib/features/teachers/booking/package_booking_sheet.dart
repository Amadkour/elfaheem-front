// lib/features/teachers/booking/package_booking_sheet.dart — booking ONE package, in one sheet (D-2955):
//   1 times       an individual package whose times the student picks (slots) or proposes (agreed)
//   2 my details  the server asks them (`offer.contact` basic = name + phone, home = + the address; an older server:
//                 a request or a home visit). Only a home package draws the area / address / landmark fields.
//                 Skipped when the account already has the name and a valid phone and no address is needed: they are
//                 one row on the confirm step, «تعديل» opens this step.
//   3 confirm     the package, the place, the times, the price (the coupon box on a direct paid booking) and ONE
//                 primary button: «أرسل الطلب» (approval) or «كمّل للدفع» / «احجز» (direct)
// D-3101 / D-3102 (w27): times belong to the package. Only an individual package left to the student (slots, agreed)
// has the times step (`bkStudentPicksTimes`); a group (the teacher's weekly schedule) and an individual `fixed`
// (the teacher imposed the times) show them read only, «مواعيدك» (`BkImposedTimesBlock`), and never send times.
// An accepted request goes straight to step 3 (times and details were sent with it). The sheet sends the booking
// itself, so a 409 `time_taken` reloads the package, marks the times that went and returns to step 1 without
// closing; every other refusal stays on screen as one line. It resolves the server's answer (null = closed).
//
//   showPackageBookingSheet(context, package, enroll:, reload:)  the sheet
//   PackageBookingController                                     the steps and the answers (plain, testable)
//   PackageBookingSheetView                                      the drawing from a controller (the layout tests')
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart' show EduArea;
import 'package:flutter_education_app/design/app_bidi.dart' show ltrIsolate;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/edu_pickers.dart' show EduAreaLoader;
import 'package:flutter_education_app/features/courses/seats/seat_contact_form.dart' show SeatContactFields, seatAreaLoader, seatLoadPhoneCountries, seatPhoneOk;
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact;
import 'package:flutter_education_app/features/rewards/coupon_field.dart';
import 'package:flutter_education_app/features/rewards/rewards_models.dart' show CouponQuote, CouponTarget, couponsOff;
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/booking/package_times_picker.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teachersErrorCode;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show minutesText, packageScheduleText, sessionsText;

enum BkStep { times, details, confirm }

/// What the student sends.
class BkBookingChoice {
  const BkBookingChoice({this.times = const [], this.contact, this.couponCode});
  final List<PackageTime> times;
  final SeatContact? contact;
  final String? couponCode;
}

/// The student picks (slots) or proposes (agreed) the weekly times when he books: an individual package whose times
/// the teacher left to the student. A group, an individual `fixed`, a recorded package or an older one without an
/// offer: never (D-3101). The ONE rule for the times step and for sending `times`, here and on the parent's pages.
bool bkStudentPicksTimes(BkPackage p) {
  final o = p.offer;
  return o != null && o.isIndividual && (o.timeMode == 'slots' || o.timeMode == 'agreed');
}

/// The times the teacher set for a package, read only: an individual `fixed` package's imposed times, or a group's
/// weekly schedule in one sentence; [announced] = a group published without a schedule (D-3102).
class BkImposedTimes {
  const BkImposedTimes({this.times = const [], this.schedule});

  /// An individual `fixed` package: each weekly time.
  final List<PackageTime> times;

  /// A group: its weekly schedule in words.
  final String? schedule;

  /// Nothing set yet: «المواعيد يعلنها المعلم قبل البدء».
  bool get announced => times.isEmpty && schedule == null;

  /// One line: the times joined, the schedule, or the announced line.
  String get line => times.isNotEmpty ? [for (final t in sortPackageTimes(times)) bkTimeLabel(t)].join('، ') : (schedule ?? 'w27b_times_announced'.tr);
}

/// The times the teacher set for [p] (null = the student picks them, a recorded package, or an older package
/// without an offer and without a schedule).
BkImposedTimes? bkImposedTimes(BkPackage p) {
  final o = p.offer;
  final pk = p.package;
  if (pk.isRecorded || bkStudentPicksTimes(p)) return null;
  final schedule = packageScheduleText(pk.schedule, pk.sessionsCount);
  if (o == null) return schedule == null ? null : BkImposedTimes(schedule: schedule);
  if (o.isIndividual && o.timeMode == 'fixed') {
    final listed = [for (final s in o.timeSlots) s.copyWith(taken: false)];
    final mine = p.mine?.times ?? const <PackageTime>[];
    // the imposed times (the offer's), else the ones the server copied into my booking; a schedule as the last word
    return BkImposedTimes(times: listed.isNotEmpty ? listed : mine, schedule: listed.isEmpty && mine.isEmpty ? schedule : null);
  }
  if (o.isGroup) return BkImposedTimes(schedule: schedule);
  return null;
}

/// The place of a package: center | home | agreed (null = not in person). The offer's, else the legacy fields.
String? bkPlaceOf(BkPackage p) {
  final pk = p.package;
  return p.offer?.place ?? (pk.mode == 'in_person' ? (pk.hub.arrangeWithStudent ? 'agreed' : pk.place) : null);
}

/// The place in the student's words, the SAME on the card, the sheet and the package page: the shared labels
/// («في المركز» / «في بيتك»), and «المكان بالاتفاق مع المعلم» for a place by agreement; null = online.
String? bkPlaceLabel(BkPackage p) {
  final place = bkPlaceOf(p);
  if (place == 'agreed') return 'pkb_place_agreed'.tr;
  final l = packagePlaceLabelV2(place, forStudent: true);
  return l.isEmpty ? null : l;
}

/// The place with what may be said of where: «في المركز · <the address>» once I may see it, «في المركز · جدة» (the
/// area) while the address is hidden (D-2935); a home or agreed place alone (never an address, F07). null = online.
/// The SAME line on the card, the sheet, the status block and the package page.
String? bkPlaceText(BkPackage p) {
  final label = bkPlaceLabel(p);
  if (label == null) return null;
  if (bkPlaceOf(p) != 'center') return label;
  return [label, ?(p.placeAddress ?? p.area)].join(' · ');
}

/// Who it is for («انفرادي» / «جماعي», the shared label); null for a recorded package or an older server.
String? bkTypeLabel(BkPackage p) {
  final l = packageTypeLabel(p.offer?.groupType);
  return l.isEmpty ? null : l;
}

/// The times in one line (D-3101): a group's schedule (or «المواعيد يعلنها المعلم قبل البدء»), a fixed package's imposed
/// times, «تختار ٢ من أوقات المعلم» (slots) or «تقترح أوقاتك» (agreed). [schedule]: the caller's schedule text.
String? bkTimesSummary(BkPackage p, {String? schedule}) {
  final o = p.offer;
  if (o != null && o.picksSlots) return 'w27b_times_slots'.tr.replaceAll('{n}', appNumber(o.timesNeeded));
  if (o != null && o.proposesTimes) return 'w27b_times_agreed'.tr;
  if (o == null || p.package.isRecorded) return schedule;
  if (o.isGroup && schedule != null) return schedule;
  return bkImposedTimes(p)?.line ?? schedule;
}

/// The contact box of an in-person package agrees only what is really open (D-2957): the place when it is by
/// agreement, the times when the student proposes them (or an older package has no schedule). Fixed or picked times
/// are never "agreed". [schedule]: the package has a fixed weekly schedule. [status]: my booking's status (default:
/// the package's own `my_enrollment`); once the teacher accepted (approved / pending_payment / offered / active) the
/// proposed times were confirmed with the acceptance, so only the place can still be open.
(bool place, bool time) bkContactOpen(BkPackage? p, {bool schedule = false, String? status}) {
  final o = p?.offer;
  final place = p != null && bkPlaceOf(p) == 'agreed';
  final st = status ?? p?.package.myEnrollment?.status ?? p?.mine?.status;
  // fixed (the teacher imposed them), slots (picked) and a group's schedule are never "agreed" for time
  final time = o == null ? !schedule : (o.isIndividual && o.timeMode == 'agreed' && !kBkAccepted.contains(st));
  return (place, time);
}

/// The booking states in which the teacher has accepted (or a seat is held): the times are settled.
const Set<String> kBkAccepted = {'approved', 'pending_payment', 'offered', 'active'};

/// The box agrees something with the teacher (else it only offers a message).
bool bkContactAgrees(BkPackage? p, {bool schedule = false, String? status}) {
  final (place, time) = bkContactOpen(p, schedule: schedule, status: status);
  return place || time;
}

/// The box's sentence: the place and the time / the place / the time / just a question; [seated] = I hold a seat.
String bkContactBody(BkPackage? p, {bool seated = false, bool schedule = false, String? status}) =>
    switch (bkContactOpen(p, schedule: schedule, status: status)) {
      (true, true) => (seated ? 'u6_agree_body_mine' : 'u6_agree_body').tr,
      (true, false) => (seated ? 'pkb_contact_place_mine' : 'pkb_contact_place').tr,
      (false, true) => (seated ? 'pkb_contact_time_mine' : 'pkb_contact_time').tr,
      (false, false) => (seated ? 'pkb_contact_any_mine' : 'pkb_contact_any').tr,
    };

/// The server's refusals of my details: the sheet answers them on the details step.
const Set<String> bkContactRefusals = {'contact_required', 'contact_invalid', 'outside_area'};

/// «العنوان يظهر لك بعد قبول المعلم» on a package the teacher approves first, «… بعد الحجز» on a direct one (nobody
/// accepts there: the address opens with the seat, D-2935). The SAME line on the sheet and the status block.
String bkAddressAfterText(BkPackage p) => (p.approves ? 'pkb_address_after' : 'pkb_address_after_book').tr;

/// Is a step needed for this package and this booking?
List<BkStep> bkStepsFor(BkPackage p) {
  final st = p.package.myEnrollment?.status;
  // accepted (or a seat already held): the times and the details went with the request — pay only
  if (st == 'approved' || st == 'pending_payment' || st == 'offered') return const [BkStep.confirm];
  return [
    if (bkStudentPicksTimes(p)) BkStep.times,
    if (p.asksDetails) BkStep.details,
    BkStep.confirm,
  ];
}

class PackageBookingController extends ChangeNotifier {
  PackageBookingController(
    BkPackage package, {
    this.enroll,
    this.reload,
    String prefillName = '',
    String prefillPhone = '',
    this.loadAreas,
    this.closesOn,
    List<PackageTime?>? times,
  })  : _p = package,
        times = times ?? [...package.mine?.times ?? const []] {
    final c = package.package.myEnrollment?.contact;
    name = TextEditingController(text: (c?.name ?? '').isNotEmpty ? c!.name : prefillName);
    phone = TextEditingController(text: (c?.phone ?? '').isNotEmpty ? c!.phone : prefillPhone);
    address = TextEditingController(text: c?.address ?? '');
    landmark = TextEditingController(text: c?.landmark ?? '');
    notes = TextEditingController(text: c?.notes ?? '');
    areaId = c?.areaId;
    if (c?.areaId != null && c?.areaName != null) area1 = EduArea(id: c!.areaId!, key: '', nameAr: c.areaName!, nameEn: c.areaName!);
    _skipsDetails = !package.asksAddress && detailsKnown;
    steps = _steps();
  }

  final Future<PackageEnrollResult> Function(BkBookingChoice choice)? enroll;
  final Future<BkPackage?> Function()? reload;
  final EduAreaLoader? loadAreas;

  /// A refusal the PAGE answers (429 seat_hold_limit: its countdown): the sheet closes on it.
  final bool Function(Object error)? closesOn;

  /// The last refusal was one of [closesOn].
  bool closed = false;

  BkPackage _p;
  BkPackage get package => _p;
  late List<BkStep> steps;
  int index = 0;
  List<PackageTime?> times;

  /// Times the server refused (409 time_taken), marked on the picker until picked again.
  List<PackageTime> refused = const [];
  late final TextEditingController name, phone, address, landmark, notes;
  EduArea? area1, area2;
  int? areaId;
  CouponQuote? coupon;
  bool tried = false, busy = false;
  String? error;

  /// The details are the account's own (name + a phone the server takes, no address asked): no step of their own.
  bool _skipsDetails = false;

  bool get detailsKnown => name.text.trim().isNotEmpty && seatPhoneOk(phone.text);

  List<BkStep> _steps() => [
        for (final s in bkStepsFor(_p))
          if (s != BkStep.details || !_skipsDetails) s,
      ];

  /// The booking sends my details, on a step of their own or as the confirm step's row.
  bool get sendsDetails => bkStepsFor(_p).contains(BkStep.details);

  /// The confirm step's «تعديل»: the details step, opened (it stays from here on).
  void editDetails() {
    _skipsDetails = false;
    steps = _steps();
    final at = steps.indexOf(BkStep.details);
    if (at < 0) return;
    index = at;
    tried = false;
    error = null;
    notifyListeners();
  }

  BkStep get step => steps[index.clamp(0, steps.length - 1)];
  bool get first => index == 0;
  bool get addressRequired => _p.asksAddress;

  /// A home package that names the area it covers: my area is asked up front (the server refuses a booking without
  /// it, 422 contact_invalid `area_id`, and one outside it, 422 outside_area).
  bool get areaRequired => addressRequired && _p.package.hub.areaId != null;

  List<PackageTime> get picked => [for (final t in times) ?t];

  /// What the step still lacks (null = may go on).
  String? get problem => switch (step) {
        BkStep.times => _p.offer == null ? null : bkTimesProblem(_p.offer!, times),
        BkStep.details => name.text.trim().isEmpty || phone.text.trim().isEmpty || (addressRequired && address.text.trim().isEmpty) || (areaRequired && areaId == null)
            ? 'r2_seat_contact_required'.tr
            // a number the server would refuse (422 contact_invalid) is caught here, on the step that asks it
            : (seatPhoneOk(phone.text) ? null : 'sa_phone_invalid'.tr),
        BkStep.confirm => null,
      };

  /// The confirm step's button: a request, or the payment / the seat.
  String get primaryLabel {
    if (step != BkStep.confirm) return 'continue'.tr;
    final st = _p.package.myEnrollment?.status;
    if (_p.approves && st != 'approved' && st != 'pending_payment' && st != 'offered') return 'pkb_send_request'.tr;
    if (_p.package.isFree) return 'pkb_book_free'.tr;
    return 'pkb_go_pay'.tr;
  }

  /// A direct paid booking shows the coupon box.
  bool get showsCoupon => step == BkStep.confirm && !_p.package.isFree && !primaryIsRequest && !couponsOff();
  bool get primaryIsRequest => primaryLabel == 'pkb_send_request'.tr;

  void setTimes(List<PackageTime?> next) {
    times = next;
    refused = [for (final r in refused) if (!next.any((t) => t != null && t.same(r))) r];
    error = null;
    notifyListeners();
  }

  void setArea(EduArea a, EduArea? b) {
    area1 = a;
    area2 = b;
    areaId = (b ?? a).id;
    notifyListeners();
  }

  void setCoupon(CouponQuote? q) {
    coupon = q;
    notifyListeners();
  }

  void back() {
    if (index > 0) index--;
    error = null;
    notifyListeners();
  }

  SeatContact? get contact => !sendsDetails
      ? null
      : addressRequired
          ? SeatContact(name: name.text, phone: phone.text, address: address.text, landmark: landmark.text, notes: notes.text, areaId: areaId)
          // not a home visit: the name and the phone only (no area, address or landmark is drawn or sent)
          : SeatContact(name: name.text, phone: phone.text, notes: notes.text);

  /// Times go only with a package whose times the student picks (a group or a fixed package sends none, D-3101).
  BkBookingChoice get choice =>
      BkBookingChoice(times: bkStudentPicksTimes(_p) ? picked : const [], contact: contact, couponCode: coupon?.coupon.code);

  /// The times the teacher set (read only), shown on the first step and in the summary; null = the student picks.
  BkImposedTimes? get imposed => bkImposedTimes(_p);

  /// Next step, or on the last one the booking itself; resolves the server's answer once it went through.
  Future<PackageEnrollResult?> next() async {
    if (busy) return null;
    if (problem != null) {
      tried = true;
      error = step == BkStep.details ? null : problem;
      notifyListeners();
      return null;
    }
    if (index < steps.length - 1) {
      index++;
      tried = false;
      error = null;
      notifyListeners();
      return null;
    }
    final send = enroll;
    if (send == null) return null;
    busy = true;
    error = null;
    notifyListeners();
    try {
      return await send(choice);
    } catch (e) {
      if (closesOn?.call(e) ?? false) {
        closed = true;
        return null;
      }
      await _refused(e);
      return null;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _refused(Object e) async {
    // a group or a fixed package has no picker to go back to: the teacher is busy then, not "pick other times" (T05-3)
    final picks = steps.contains(BkStep.times);
    error = bkBookingErrorText(e, picks: picks);
    final code = teachersErrorCode(e);
    // my details were refused (a phone, the area a home package covers): back on the step that asks them, the
    // reason under it, so nobody hunts for what to fix from the confirm step
    if (bkContactRefusals.contains(code)) {
      final why = error;
      if (sendsDetails) {
        editDetails();
        tried = true;
        error = why;
      }
      return;
    }
    if (code != 'time_taken' || !picks) return;
    // another student took a time meanwhile: read the package again, drop the lost times and go back to the picker
    final lost = bkTakenTimes(e);
    final fresh = reload == null ? null : await reload!();
    if (fresh != null) _p = fresh;
    final gone = [...lost, for (final s in _p.offer?.timeSlots ?? const <PackageTime>[]) if (s.taken) s.copyWith(taken: false)];
    refused = gone;
    times = [for (final t in times) if (t != null && !bkHasTime(gone, t)) t];
    if (_p.asksAddress) _skipsDetails = false; // the package read again is at my home now
    steps = _steps();
    final at = steps.indexOf(BkStep.times);
    if (at >= 0) index = at;
  }

  @override
  void dispose() {
    for (final c in [name, phone, address, landmark, notes]) {
      c.dispose();
    }
    super.dispose();
  }
}

/// Opens the sheet; resolves the server's answer (null = closed without booking).
Future<PackageEnrollResult?> showPackageBookingSheet(
  BuildContext context,
  BkPackage package, {
  required Future<PackageEnrollResult> Function(BkBookingChoice choice) enroll,
  Future<BkPackage?> Function()? reload,
  bool Function(Object error)? closesOn,
  String prefillName = '',
  String prefillPhone = '',
  String? country,
}) {
  if (package.asksDetails) seatLoadPhoneCountries();
  // made ONCE, outside the builder: the sheet is built again when the phone turns, and the picked times must stay
  final controller = PackageBookingController(package,
      enroll: enroll, reload: reload, closesOn: closesOn, prefillName: prefillName, prefillPhone: prefillPhone, loadAreas: seatAreaLoader(country));
  return showAppSheet<PackageEnrollResult>(
      context,
      (_) => _PackageBookingSheet(controller: controller),
    );
}

class _PackageBookingSheet extends StatefulWidget {
  const _PackageBookingSheet({required this.controller});
  final PackageBookingController controller;

  @override
  State<_PackageBookingSheet> createState() => _PackageBookingSheetState();
}

class _PackageBookingSheetState extends State<_PackageBookingSheet> {
  PackageBookingController get _c => widget.controller;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    final r = await _c.next();
    if ((r != null || _c.closed) && mounted) Navigator.of(context).pop(r);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _c,
        builder: (context, _) => PackageBookingSheetView(controller: _c, onNext: () => unawaited(_next())),
      );
}

/// The sheet's drawing, from the controller.
class PackageBookingSheetView extends StatelessWidget {
  const PackageBookingSheetView({super.key, required this.controller, this.onNext, this.coupon});

  final PackageBookingController controller;
  final VoidCallback? onNext;

  /// The coupon box (tests pass a plain one); null = the real CouponField.
  final Widget? coupon;

  @override
  Widget build(BuildContext context) {
    final k = controller;
    final c = context.colors;
    final p = k.package;
    final steps = k.steps;
    final title = switch (k.step) {
      BkStep.times => 'pkb_step_times'.tr,
      BkStep.details => 'pkb_step_details'.tr,
      BkStep.confirm => 'pkb_step_confirm'.tr,
    };
    final progress = steps.length > 1
        ? 'pkb_step_of'.tr.replaceAll('{n}', appNumber(k.index + 1)).replaceAll('{m}', appNumber(steps.length))
        : null;
    return AppSheetContent(
      key: ValueKey('pkb.sheet.${k.step.name}'),
      title: title,
      // the package first: a middle dot next to an Arabic-Indic digit reads as a zero («١ من ٢ ·» looked like «٠٢»)
      subtitle: [p.package.title, ?progress].join(' · '),
      icon: switch (k.step) {
        BkStep.times => Icons.schedule_rounded,
        BkStep.details => Icons.person_outline_rounded,
        BkStep.confirm => Icons.fact_check_outlined,
      },
      footer: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (k.error != null) ...[
          Text(k.error!, key: const ValueKey('pkb.error'), style: AppType.meta(context).copyWith(color: c.danger)),
          AppSpace.gapXs,
        ],
        AppButton.primary(
          key: const ValueKey('pkb.next'),
          label: k.primaryLabel,
          icon: k.step != BkStep.confirm ? null : (k.primaryIsRequest ? Icons.send_rounded : Icons.lock_rounded),
          busy: k.busy,
          expand: true,
          onPressed: k.busy ? null : onNext,
        ),
        if (!k.first) ...[
          AppSpace.gapXs,
          AppButton.ghost(key: const ValueKey('pkb.back'), label: 'pkb_back'.tr, size: AppButtonSize.sm, onPressed: k.busy ? null : k.back),
        ],
      ]),
      children: [
        switch (k.step) {
          BkStep.times => PackageTimesPicker(offer: p.offer ?? const PackageOffer(), times: k.times, refused: k.refused, onChanged: k.setTimes),
          BkStep.details => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              // the first step of a package whose times the teacher set: they are said before anything is asked
              if (k.imposed case final im? when k.first) ...[BkImposedTimesBlock(times: im), AppSpace.gapMd],
              Text((k.addressRequired ? 'pkb_details_home' : 'pkb_details_hint').tr, style: AppType.meta(context)),
              AppSpace.gapSm,
              SeatContactFields(
                name: k.name,
                phone: k.phone,
                address: k.address,
                landmark: k.landmark,
                notes: k.notes,
                loadAreas: k.loadAreas ?? seatAreaLoader(null),
                area1: k.area1,
                area2: k.area2,
                onArea: k.setArea,
                showErrors: k.tried,
                addressRequired: k.addressRequired,
                addressFields: k.addressRequired,
                areaRequired: k.areaRequired,
              ),
            ]),
          BkStep.confirm => _summary(context, k),
        },
        AppSpace.gapSm,
      ],
    );
  }

  Widget _summary(BuildContext context, PackageBookingController k) {
    final c = context.colors;
    final p = k.package;
    final pk = p.package;
    final place = bkPlaceText(p);
    final imposed = k.imposed;
    final times = imposed != null ? const <PackageTime>[] : (k.picked.isNotEmpty ? k.picked : (p.mine?.times ?? const <PackageTime>[]));
    final q = k.coupon;
    // an accepted request or a held seat pays what the server says it owes (`price_due`)
    final price = q == null ? packagePriceLabel(p.shownPrice, pk.currency) : packagePriceLabel(q.priceAfter, pk.currency);
    final rows = <(IconData, String, String)>[
      (Icons.inventory_2_outlined, 'pkb_sum_package'.tr, pk.title),
      if (bkTypeLabel(p) case final t?) (Icons.person_outline_rounded, 'pkb_sum_type'.tr, t),
      if (place != null) (Icons.place_outlined, 'pkb_sum_place'.tr, place),
      if (times.isNotEmpty) (Icons.schedule_rounded, 'pkb_sum_times'.tr, [for (final t in sortPackageTimes(times)) bkTimeLabel(t)].join('، ')),
      if (!pk.isRecorded) (Icons.event_repeat_rounded, 'pkb_sum_sessions'.tr, '${sessionsText(pk.sessionsCount)} × ${minutesText(pk.sessionMinutes)}'),
      (Icons.payments_outlined, 'pkb_sum_price'.tr, price),
    ];
    return Column(key: const ValueKey('pkb.summary'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final (icon, label, value) in rows) ...[
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: AppIconSize.sm, color: c.textMedium),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '$label: ', style: AppType.meta(context)),
              TextSpan(text: value, style: AppType.body(context).copyWith(color: c.textDark)),
            ])),
          ),
        ]),
        AppSpace.gapXs,
      ],
      if (k.sendsDetails) _MyDetailsRow(name: k.name.text.trim(), phone: k.phone.text.trim(), onEdit: k.busy ? null : k.editDetails),
      if (imposed != null) ...[
        AppSpace.gapXs,
        BkImposedTimesBlock(times: imposed),
        AppSpace.gapSm,
      ],
      if (place != null && p.addressHidden) ...[
        Text(bkAddressAfterText(p), key: const ValueKey('pkb.address_after'), style: AppType.meta(context)),
        AppSpace.gapXs,
      ],
      AppSpace.gapXs,
      Text(k.primaryIsRequest ? 'pkb_request_note'.tr : (pk.isFree ? 'pkb_free_note'.tr : bkPayNote(p)), key: const ValueKey('pkb.pay_note'), style: AppType.meta(context)),
      if (k.showsCoupon) ...[
        AppSpace.gapSm,
        coupon ?? CouponField(key: const ValueKey('pkb.coupon'), target: CouponTarget.package, targetId: pk.id, onChanged: k.setCoupon),
      ],
    ]);
  }
}

/// What happens to the seat while I pay; an accepted request also reads how long the teacher's yes stays valid.
String bkPayNote(BkPackage p) => switch (p.mine?.payBy) {
      final DateTime until => 'pkb_pay_note_accepted'.tr.replaceAll('{until}', AppTime.dateTime(until)),
      _ => 'pkb_pay_note'.tr,
    };

/// The confirm step's «بياناتك»: the name and the phone the booking sends, who reads them, and «تعديل».
class _MyDetailsRow extends StatelessWidget {
  const _MyDetailsRow({required this.name, required this.phone, required this.onEdit});

  final String name, phone;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(key: const ValueKey('pkb.my_details'), children: [
      Icon(Icons.badge_outlined, size: AppIconSize.sm, color: c.textMedium),
      const SizedBox(width: AppSpace.xs),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text.rich(TextSpan(children: [
            TextSpan(text: '${'pkb_step_details'.tr}: ', style: AppType.meta(context)),
            TextSpan(text: '$name · ${ltrIsolate(phone)}', style: AppType.body(context).copyWith(color: c.textDark)),
          ])),
          Text('pkb_details_hint'.tr, style: AppType.meta(context)),
        ]),
      ),
      const SizedBox(width: AppSpace.xs),
      AppButton.ghost(key: const ValueKey('pkb.edit_details'), label: 'edit'.tr, size: AppButtonSize.sm, onPressed: onEdit),
    ]);
  }
}

/// «مواعيدك», read only (D-3101 / D-3102): each weekly time the teacher set, or the group's schedule, then «المعلم
/// حدّد المواعيد»; a group without a schedule says «المواعيد يعلنها المعلم قبل البدء». Plain values (the layout tests').
class BkImposedTimesBlock extends StatelessWidget {
  const BkImposedTimesBlock({super.key, required this.times});

  final BkImposedTimes times;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final body = AppType.body(context).copyWith(color: c.textDark);
    return Container(
      key: const ValueKey('pkb.imposed'),
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.06), borderRadius: AppRadius.cardAll),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          ExcludeSemantics(child: Icon(Icons.event_available_rounded, size: AppIconSize.sm, color: c.primary)),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text('w27b_your_times'.tr, style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
        ]),
        AppSpace.gapXs,
        if (times.times.isNotEmpty)
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final t in sortPackageTimes(times.times))
              AppStatusBadge(key: ValueKey('pkb.imposed.${t.day}@${t.start}'), label: bkTimeLabel(t), tone: AppTone.brand, dense: true),
          ])
        else
          Text(times.line, key: const ValueKey('pkb.imposed.line'), style: body),
        AppSpace.gapXs,
        Text((times.announced ? 'w27b_times_announced_body' : 'w27b_teacher_set_times').tr, style: AppType.meta(context)),
      ]),
    );
  }
}

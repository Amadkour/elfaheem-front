// lib/features/parent/pay/pa_package_card.dart — the plain-value cards of a parent's teacher bookings (D-2966).
//
//   PaPackageCard  one booking of a child: the teacher, the course, the package, its chips (individual / group ·
//                  place · times), the status in words, the chosen times, the address once the teacher allows it,
//                  who the teacher calls (editable), the deadline to pay, the place in the queue, the price, ONE
//                  primary action («ادفع الحين») and Cancel as a quiet red link under it (a paid booking too)
//   PaOfferCard    one package of a course as the parent books it for the child: the same chips, the price, the
//                  seats left and ONE button (book / request / pay / none)
// Fix round 2: the amount is the booking's price_due (what the checkout charges), «المعلم غيّر المواعيد» when the
// teacher confirmed other times, Pay drawn off with the reason when the seat cannot be paid now (the group filled),
// a declined / expired booking has its own «اطلب مرة ثانية», an agreed place never shows an address line.
// No calls here: the page (pa_packages_page.dart) passes the values and the taps.
library;

import 'package:flutter_education_app/core/money_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact;
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show packageScheduleText, packageTakesText;

import '../pa_kit.dart';
import 'pa_packages_api.dart';

/// "SAR 450" / "Free".
/// The child picks (slots) or proposes (agreed) the weekly times when the parent books: an individual package whose
/// times the teacher left to the student. A group or an individual `fixed` never asks (the parent's side of
/// `bkStudentPicksTimes`, D-3101).
bool paChildPicksTimes(PaOfferPackage p) => p.shape.individual && (p.shape.timeMode == 'slots' || p.shape.timeMode == 'agreed');

/// The times the teacher imposed on an individual `fixed` package (the listed ones, else the child's booking's).
List<PaTime> paImposedTimes(PaOfferPackage p) {
  if (!p.shape.individual || p.shape.timeMode != 'fixed') return const [];
  return [for (final t in (p.slots.isNotEmpty ? p.slots : p.myTimes)) PaTime(t.day, t.start)];
}

/// The card's line for times the teacher set: «المعلم حدّد المواعيد: …» (fixed) or «مواعيد المجموعة ثابتة يحددها
/// المعلم» (a group); null = the child picks them, or a recorded package.
String? paImposedTimesLine(PaOfferPackage p) {
  if (p.shape.mode == 'recorded' || paChildPicksTimes(p)) return null;
  final fixed = paImposedTimes(p);
  if (fixed.isNotEmpty) return paFmt('w27b_parent_fixed_line', {'times': paTimesLabel(fixed)});
  if (p.shape.groupType == 'group') return paGroupScheduleText(p) ?? 'w27b_parent_group_line'.tr;
  return null;
}

/// A group's days and time in one sentence (the package's schedule), or «المواعيد يعلنها المعلم قبل البدء» when the
/// teacher has not set it yet (D-3102); null for a package that is not a group.
String? paGroupScheduleText(PaOfferPackage p) => paGroupScheduleLine(p.shape, p.schedule);

/// [paGroupScheduleText] for any package shape and its schedule (the offer and the booked package).
String? paGroupScheduleLine(PaPackageShape shape, Map<String, dynamic>? schedule) {
  if (shape.groupType != 'group') return null;
  return packageScheduleText(schedule, shape.sessionsCount) ?? 'w27b_times_announced'.tr;
}

/// The days and time line of a child's BOOKED group (D-3102): drawn while the booking is open (asked, accepted,
/// paying, active); null for a closed booking or a package that is not a group.
String? paBookedScheduleLine(PaChildBooking b) => b.isOpen ? paGroupScheduleLine(b.package.shape, b.package.schedule) : null;

String paPackagePrice(double v, String currency) {
  if (v <= 0) return 'pkp_free'.tr;
  return moneyLabel(v, currency);
}

/// The status of a booking in words and its tone.
({String text, AppTone tone, IconData icon}) paBookingStatus(PaChildBooking b) {
  final reason = b.declineReason;
  return switch (b.status) {
    'requested' => (text: 'pkp_st_requested'.tr, tone: AppTone.warning, icon: Icons.hourglass_top_rounded),
    'approved' => (text: 'pkp_st_approved'.tr, tone: AppTone.info, icon: Icons.thumb_up_alt_outlined),
    'pending_payment' => (text: 'pkp_st_pending_payment'.tr, tone: AppTone.info, icon: Icons.payments_outlined),
    'offered' => (text: 'pkp_st_offered'.tr, tone: AppTone.info, icon: Icons.event_seat_outlined),
    'active' => (text: 'pkp_st_active'.tr, tone: AppTone.success, icon: Icons.verified_rounded),
    'waitlisted' => (text: 'pkp_st_waitlisted'.tr, tone: AppTone.warning, icon: Icons.format_list_numbered_rounded),
    'declined' => (
        text: reason == null ? 'pkp_st_declined'.tr : paFmt('pkp_st_declined_reason', {'reason': reason}),
        tone: AppTone.danger,
        icon: Icons.info_outline_rounded
      ),
    'cancelled' => (text: 'pkp_st_cancelled'.tr, tone: AppTone.neutral, icon: Icons.block_rounded),
    'expired' => (text: 'pkp_st_expired'.tr, tone: AppTone.neutral, icon: Icons.timer_off_outlined),
    'refund_due' => (text: 'pkp_st_refund_due'.tr, tone: AppTone.warning, icon: Icons.undo_rounded),
    _ => (text: b.status, tone: AppTone.neutral, icon: Icons.info_outline_rounded),
  };
}

/// Cancel in words: a request is withdrawn, a booking (accepted, paying, paid) is cancelled.
String paCancelLabel(String status) => const {'requested', 'waitlisted'}.contains(status) ? 'pkp_cancel_request'.tr : 'pkp_cancel_booking'.tr;

/// Who the teacher calls for a booking: name · phone, then the home address, landmark and notes; Edit at the end.
class PaContactBox extends StatelessWidget {
  const PaContactBox({super.key, required this.contact, this.onEdit});

  final SeatContact? contact;
  final Future<void> Function()? onEdit;

  @override
  Widget build(BuildContext context) {
    final c = contact;
    final c2 = context.colors;
    final lines = [
      if (c != null) [c.name, phoneText(c.phone)].where((x) => x.trim().isNotEmpty).join(' · '),
      if (c != null && c.address.isNotEmpty) c.address,
      if (c?.landmark case final String l when l.trim().isNotEmpty) l,
      if (c?.notes case final String n when n.trim().isNotEmpty) n,
    ].where((x) => x.isNotEmpty).toList();
    return Container(
      margin: const EdgeInsets.only(top: AppSpace.sm),
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c2.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: c2.kit.line, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.contact_phone_outlined, size: AppIconSize.sm, color: c2.textMedium),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text('pkp_contact_title'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context))),
          if (onEdit != null) PaTextLink(key: const ValueKey('pkp.contact.edit'), label: 'pkp_contact_edit'.tr, onTap: () => onEdit!()),
        ]),
        for (final l in lines) Padding(padding: const EdgeInsets.only(top: AppSpace.xxs), child: Text(l, style: AppType.meta(context))),
      ]),
    );
  }
}

/// The chips of a package: individual / group · place · times.
class PaShapeChips extends StatelessWidget {
  const PaShapeChips({super.key, required this.shape});

  final PaPackageShape shape;

  @override
  Widget build(BuildContext context) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final c in shape.chips()) AppStatusBadge(label: c, tone: AppTone.neutral, dense: true),
      ]);
}

/// A line with an icon at its start (the times, the address, the deadline); [warn] draws it in the warning colour.
class _Line extends StatelessWidget {
  const _Line({super.key, required this.icon, required this.text, this.warn = false});

  final IconData icon;
  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final ink = warn ? context.colors.warning : context.colors.textMedium;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xs),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: AppIconSize.sm, color: ink),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: Text(text, style: warn ? AppType.meta(context).copyWith(color: ink) : AppType.meta(context))),
      ]),
    );
  }
}

/// A booking that ended with no seat may be asked for again (its own button, never the Pay one).
bool paCanAskAgain(String status) => const {'declined', 'expired'}.contains(status);

/// The teacher's avatar and name over the course's name.
class _Who extends StatelessWidget {
  const _Who({required this.name, required this.sub, this.avatar});

  final String name, sub;
  final String? avatar;

  @override
  Widget build(BuildContext context) => Row(children: [
        AppAvatar(name: name.isEmpty ? '?' : name, url: avatar, size: AppDashSize.avatarSm),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name.isEmpty ? 'pkp_teacher'.tr : name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
            if (sub.isNotEmpty) Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
      ]);
}

/// One booking of a child with a teacher's package.
class PaPackageCard extends StatelessWidget {
  const PaPackageCard({super.key, required this.booking, this.onPay, this.onCancel, this.onEditContact, this.onAskAgain});

  final PaChildBooking booking;

  /// Null = the action is not drawn; the server's can_pay / can_cancel decide whether each one shows.
  final Future<void> Function()? onPay, onCancel;

  /// Edit who the teacher calls (null, or a closed booking / one whose contact cannot be edited: no link).
  final Future<void> Function()? onEditContact;

  /// Ask for the package again after a decline or an expiry (null: not drawn).
  final Future<void> Function()? onAskAgain;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final p = b.package;
    final st = paBookingStatus(b);
    final tone = appKitTone(context, st.tone);
    final price = paPackagePrice(b.amount, p.currency);
    final stopped = b.payStopped && onPay != null;
    final pay = b.canPay && !stopped ? onPay : null;
    final again = paCanAskAgain(b.status) && b.courseId != null ? onAskAgain : null;
    final cancel = b.canCancel ? onCancel : null;
    final contact = b.contact;
    final edit = b.isOpen && b.contactEditable ? onEditContact : null;
    final deadline = pay == null ? null : b.payDeadline;
    final by = b.bookedByLabel;
    final groupTimes = paBookedScheduleLine(b);
    return AppCard(
      key: ValueKey('pkp.booking.${b.enrollmentId}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Who(name: b.teacherName, sub: b.courseName, avatar: b.teacherAvatar),
        const SizedBox(height: AppSpace.sm),
        Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
        const SizedBox(height: AppSpace.xs),
        PaShapeChips(shape: p.shape),
        const SizedBox(height: AppSpace.sm),
        Semantics(
          liveRegion: true,
          child: Container(
            key: ValueKey('pkp.booking.${b.enrollmentId}.status'),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(st.icon, size: AppIconSize.sm, color: tone.ink),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: Text(st.text, style: AppType.row(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700))),
            ]),
          ),
        ),
        if (groupTimes != null) _Line(key: ValueKey('pkp.booking.${b.enrollmentId}.schedule'), icon: Icons.schedule_rounded, text: groupTimes),
        if (b.times.isNotEmpty && groupTimes == null) _Line(icon: Icons.schedule_rounded, text: paTimesLabel(b.times)),
        if (b.timesChanged && b.times.isNotEmpty && b.status != 'declined')
          _Line(key: ValueKey('pkp.booking.${b.enrollmentId}.changed'), icon: Icons.edit_calendar_outlined, text: 'pkp_times_changed'.tr, warn: true),
        if (b.status == 'active' && b.nextSession != null)
          _Line(icon: Icons.event_rounded, text: paFmt('pkp_next_session', {'when': AppTime.dateTime(b.nextSession!)})),
        if (p.placeAddress != null) _Line(icon: Icons.place_outlined, text: p.placeAddress!),
        if (deadline != null)
          _Line(
            icon: Icons.timer_outlined,
            text: b.status == 'approved'
                ? paFmt('pkp_pay_by_accept', {'when': AppTime.dateTime(deadline)})
                : paFmt('pkp_pay_before', {'when': AppTime.dateTime(deadline)}),
          ),
        if (b.status == 'waitlisted' && b.position != null)
          _Line(icon: Icons.format_list_numbered_rounded, text: paFmt('pkp_wait_position', {'n': appNumber(b.position!)})),
        if (by != null) _Line(icon: Icons.family_restroom_rounded, text: by),
        if (contact != null || edit != null) PaContactBox(key: ValueKey('pkp.booking.${b.enrollmentId}.contact'), contact: contact, onEdit: edit),
        const SizedBox(height: AppSpace.sm),
        Row(children: [
          Expanded(child: Text(price, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context))),
          if (p.shape.sessionsCount > 0)
            Flexible(
              child: Text(
                countText(p.shape.sessionsCount, ar1: 'حصة وحدة', ar2: 'حصتين', arFew: '{n} حصص', arMany: '{n} حصة', en1: '1 session', en: '{n} sessions'),
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context),
              ),
            ),
        ]),
        if (stopped) ...[
          _Line(key: ValueKey('pkp.booking.${b.enrollmentId}.blocked'), icon: Icons.group_off_outlined, text: paPayBlockedText(b.payBlocked), warn: true),
          const SizedBox(height: AppSpace.sm),
          AppButton.primary(key: ValueKey('pkp.booking.${b.enrollmentId}.pay'), label: 'pkp_pay_now'.tr, expand: true, onPressed: null),
        ] else if (pay != null) ...[
          const SizedBox(height: AppSpace.sm),
          AppButton.primary(key: ValueKey('pkp.booking.${b.enrollmentId}.pay'), label: 'pkp_pay_now'.tr, expand: true, onPressed: pay),
        ],
        if (again != null) ...[
          const SizedBox(height: AppSpace.sm),
          AppButton.secondary(key: ValueKey('pkp.booking.${b.enrollmentId}.again'), label: 'pkp_request_again'.tr, expand: true, onPressed: again),
        ],
        if (cancel != null) ...[
          const SizedBox(height: AppSpace.xs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PaDangerLink(
              key: ValueKey('pkp.booking.${b.enrollmentId}.cancel'),
              label: paCancelLabel(b.status),
              onTap: () => cancel(),
            ),
          ),
        ],
      ]),
    );
  }
}

/// One package of a course as the parent books it for the child.
class PaOfferCard extends StatelessWidget {
  const PaOfferCard({super.key, required this.package, this.onAction});

  final PaOfferPackage package;

  /// The card's one button (null: drawn disabled).
  final Future<void> Function()? onAction;

  @override
  Widget build(BuildContext context) {
    final p = package;
    final action = paOfferAction(p);
    final again = p.myStatus != null && paCanAskAgain(p.myStatus!);
    final label = switch (action) {
      PaOfferAction.book => p.isFree ? 'pkp_book'.tr : 'pkp_book_pay'.tr,
      PaOfferAction.request => again ? 'pkp_request_again'.tr : 'pkp_request'.tr,
      PaOfferAction.pay => 'pkp_pay_now'.tr,
      PaOfferAction.waiting => 'pkp_st_requested'.tr,
      PaOfferAction.booked => 'pkp_st_active'.tr,
      PaOfferAction.none => p.full ? 'pkp_full'.tr : 'pkp_closed'.tr,
    };
    final stopped = action == PaOfferAction.pay && p.payStopped;
    final live = !stopped && const {PaOfferAction.book, PaOfferAction.request, PaOfferAction.pay}.contains(action);
    final seats = p.seatsLeft;
    return AppCard(
      key: ValueKey('pkp.offer.${p.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
        if (p.description.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(p.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ],
        const SizedBox(height: AppSpace.xs),
        PaShapeChips(shape: p.shape),
        if (p.shape.timeMode == 'slots' && p.slots.isNotEmpty)
          _Line(icon: Icons.schedule_rounded, text: countText(p.freeSlots,
                  ar0: 'ما فيه مواعيد متاحة بالأسبوع', ar1: 'موعد واحد متاح بالأسبوع', ar2: 'موعدين متاحة بالأسبوع', arFew: '{n} مواعيد متاحة بالأسبوع', arMany: '{n} موعد متاح بالأسبوع',
                  en0: 'No free times this week', en1: '1 free time this week', en: '{n} free times this week')),
        // the times the teacher set (a group, an individual fixed): said on the card, nothing to pick (D-3101)
        if (paImposedTimesLine(p) case final line? when p.myTimes.isEmpty || p.myStatus == null || paCanAskAgain(p.myStatus!))
          _Line(key: ValueKey('pkp.offer.${p.id}.imposed'), icon: Icons.event_available_rounded, text: line),
        if (p.placeAddress != null)
          _Line(icon: Icons.place_outlined, text: p.placeAddress!)
        else if (p.areaName != null)
          _Line(icon: Icons.place_outlined, text: p.areaName!),
        if (p.myTimes.isNotEmpty && p.myStatus != null && !paCanAskAgain(p.myStatus!)) _Line(icon: Icons.schedule_rounded, text: paTimesLabel(p.myTimes)),
        if (p.myTimesChanged && p.myTimes.isNotEmpty && p.myStatus != 'declined')
          _Line(key: ValueKey('pkp.offer.${p.id}.changed'), icon: Icons.edit_calendar_outlined, text: 'pkp_times_changed'.tr, warn: true),
        if (stopped) _Line(key: ValueKey('pkp.offer.${p.id}.blocked'), icon: Icons.group_off_outlined, text: paPayBlockedText(p.myPayBlocked), warn: true),
        if (p.myStatus == 'declined')
          _Line(icon: Icons.info_outline_rounded, text: p.myDeclineReason == null ? 'pkp_st_declined'.tr : paFmt('pkp_st_declined_reason', {'reason': p.myDeclineReason})),
        const SizedBox(height: AppSpace.sm),
        Row(children: [
          Expanded(child: Text(paPackagePrice(p.amount, p.currency), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context))),
          if (seats != null && !p.full)
            Flexible(
              child: Text(
                p.shape.individual && seats > 0
                    ? packageTakesText(seats)
                    : countText(seats, ar1: 'باقي مقعد واحد', ar2: 'باقي مقعدين', arFew: 'باقي {n} مقاعد', arMany: 'باقي {n} مقعد', en1: '1 seat left', en: '{n} seats left'),
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context),
              ),
            ),
        ]),
        const SizedBox(height: AppSpace.sm),
        live
            ? AppButton.primary(key: ValueKey('pkp.offer.${p.id}.go'), label: label, expand: true, onPressed: onAction)
            : AppButton.secondary(key: ValueKey('pkp.offer.${p.id}.go'), label: label, expand: true, onPressed: null),
      ]),
    );
  }
}

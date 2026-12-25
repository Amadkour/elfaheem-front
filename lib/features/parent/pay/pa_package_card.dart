// lib/features/parent/pay/pa_package_card.dart — the plain-value cards of a parent's teacher bookings (D-2966).
//
//   PaPackageCard  one booking of a child: the teacher, the course, the package, its chips (individual / group ·
//                  place · times), the status in words, the chosen times, the address once the teacher allows it,
//                  the price and ONE action by state («ادفع الآن» or «إلغاء الطلب» as a red link)
//   PaOfferCard    one package of a course as the parent books it for the child: the same chips, the price, the
//                  seats left and ONE button (book / request / pay / none)
// No calls here: the page (pa_packages_page.dart) passes the values and the taps.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../pa_kit.dart';
import 'pa_packages_api.dart';
import 'pa_payments_page.dart' show paCurrency;

/// "450 SAR" / "Free".
String paPackagePrice(double v, String currency) {
  if (v <= 0) return 'pkp_free'.tr;
  final n = appNumber(v, decimals: v == v.roundToDouble() ? 0 : 2);
  return currency.isEmpty ? n : '$n ${paCurrency(currency)}';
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

/// The chips of a package: individual / group · place · times.
class PaShapeChips extends StatelessWidget {
  const PaShapeChips({super.key, required this.shape});

  final PaPackageShape shape;

  @override
  Widget build(BuildContext context) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final c in shape.chips()) AppStatusBadge(label: c, tone: AppTone.neutral, dense: true),
      ]);
}

/// A line with an icon at its start (the times, the address, the deadline).
class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.xs),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: AppIconSize.sm, color: context.colors.textMedium),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(text, style: AppType.meta(context))),
        ]),
      );
}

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
  const PaPackageCard({super.key, required this.booking, this.onPay, this.onCancel});

  final PaChildBooking booking;

  /// Null = the action is not drawn (the server's can_pay / can_cancel decide which one the page passes).
  final Future<void> Function()? onPay, onCancel;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final p = b.package;
    final st = paBookingStatus(b);
    final tone = appKitTone(context, st.tone);
    final price = paPackagePrice(p.finalPrice, p.currency);
    final pay = b.canPay ? onPay : null;
    final cancel = pay == null && b.canCancel ? onCancel : null;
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
        if (b.times.isNotEmpty) _Line(icon: Icons.schedule_rounded, text: paTimesLabel(b.times)),
        if (b.status == 'active' && b.nextSession != null)
          _Line(icon: Icons.event_rounded, text: paFmt('pkp_next_session', {'when': AppTime.dateTime(b.nextSession!)})),
        if (p.placeAddress != null) _Line(icon: Icons.place_outlined, text: p.placeAddress!),
        if (pay != null && b.holdUntil != null && b.status == 'pending_payment')
          _Line(icon: Icons.timer_outlined, text: paFmt('pkp_pay_before', {'when': AppTime.time(b.holdUntil!)})),
        if (b.byParent) _Line(icon: Icons.family_restroom_rounded, text: 'pkp_by_you'.tr),
        const SizedBox(height: AppSpace.sm),
        Row(children: [
          Expanded(child: Text(price, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context))),
          if (p.shape.sessionsCount > 0)
            Flexible(
              child: Text(
                countText(p.shape.sessionsCount, ar1: 'حصة واحدة', ar2: 'حصتان', arFew: '{n} حصص', arMany: '{n} حصة', en1: '1 session', en: '{n} sessions'),
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context),
              ),
            ),
        ]),
        if (pay != null) ...[
          const SizedBox(height: AppSpace.sm),
          AppButton.primary(key: ValueKey('pkp.booking.${b.enrollmentId}.pay'), label: 'pkp_pay_now'.tr, expand: true, onPressed: pay),
        ] else if (cancel != null) ...[
          const SizedBox(height: AppSpace.xs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PaDangerLink(key: ValueKey('pkp.booking.${b.enrollmentId}.cancel'), label: 'pkp_cancel_request'.tr, onTap: () => cancel()),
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
    final label = switch (action) {
      PaOfferAction.book => p.isFree ? 'pkp_book'.tr : 'pkp_book_pay'.tr,
      PaOfferAction.request => 'pkp_request'.tr,
      PaOfferAction.pay => 'pkp_pay_now'.tr,
      PaOfferAction.waiting => 'pkp_st_requested'.tr,
      PaOfferAction.booked => 'pkp_st_active'.tr,
      PaOfferAction.none => p.full ? 'pkp_full'.tr : 'pkp_closed'.tr,
    };
    final live = const {PaOfferAction.book, PaOfferAction.request, PaOfferAction.pay}.contains(action);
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
          _Line(icon: Icons.schedule_rounded, text: paFmt('pkp_slots_free', {'n': appNumber(p.freeSlots)})),
        if (p.placeAddress != null)
          _Line(icon: Icons.place_outlined, text: p.placeAddress!)
        else if (p.areaName != null)
          _Line(icon: Icons.place_outlined, text: p.areaName!),
        if (p.myStatus == 'declined')
          _Line(icon: Icons.info_outline_rounded, text: p.myDeclineReason == null ? 'pkp_st_declined'.tr : paFmt('pkp_st_declined_reason', {'reason': p.myDeclineReason})),
        const SizedBox(height: AppSpace.sm),
        Row(children: [
          Expanded(child: Text(paPackagePrice(p.finalPrice, p.currency), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context))),
          if (seats != null && !p.full)
            Flexible(
              child: Text(
                countText(seats, ar1: 'مقعد واحد متبقٍ', ar2: 'مقعدان متبقيان', arFew: '{n} مقاعد متبقية', arMany: '{n} مقعدًا متبقيًا', en1: '1 seat left', en: '{n} seats left'),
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

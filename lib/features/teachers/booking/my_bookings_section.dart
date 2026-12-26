// lib/features/teachers/booking/my_bookings_section.dart — «حجوزاتي» on My teachers (D-3125): every package booking of
// mine that is not a seat yet, so an accepted, unpaid booking is always one tab away and never only in a notification.
//
//   fetchMyBookings       GET /api/v1/me/package-bookings: the parent's list's rows (PaChildBooking), what waits for me
//                         first, the nearest deadline first (the server's order is kept)
//   MyBookingsSection     one card «حجوزاتي» with a block per booking; nothing at all without a booking
//   MyBookingTile         one booking: the package, its teacher and course, the state, ONE next step («ادفع الحين», or
//                         the state itself while the teacher answers) and Cancel in the ⋮ menu
// Plain values: the page (MyTeachersPage) makes the calls. Paying opens the package's page, which runs the payment.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/parent/pay/pa_packages_api.dart' show PaChildBooking, paPayBlockedText;
import 'package:flutter_education_app/features/teachers/booking/package_booking_status.dart' show bkPayByText;
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show packagePriceLabel;

Future<List<PaChildBooking>> fetchMyBookings({ApiClient? api}) async =>
    myBookingsFromJson(await (api ?? ApiClient()).get('/api/v1/me/package-bookings'));

List<PaChildBooking> myBookingsFromJson(Object? raw) {
  final items = raw is Map ? raw['items'] : raw;
  return [if (items is List) for (final e in items) PaChildBooking.fromJson(e)];
}

/// What I do next with a booking of mine.
enum MyBookingStep { pay, confirm, blocked, waitTeacher, waitSeat, refund }

/// An accepted, held or offered booking is paid (or confirmed, when nothing is left to pay) unless the server says it
/// cannot be now.
MyBookingStep myBookingStep(PaChildBooking b) => switch (b.status) {
      'approved' || 'pending_payment' || 'offered' => b.payStopped ? MyBookingStep.blocked : (b.amount > 0 ? MyBookingStep.pay : MyBookingStep.confirm),
      'waitlisted' => MyBookingStep.waitSeat,
      'refund_due' => MyBookingStep.refund,
      _ => MyBookingStep.waitTeacher,
    };

class MyBookingsSection extends StatelessWidget {
  const MyBookingsSection({super.key, required this.items, this.onOpen, this.onPay, this.onCancel});

  final List<PaChildBooking> items;

  /// [onOpen]: the package's page; [onPay]: the same page with the payment (or the confirmation) started.
  final ValueChanged<PaChildBooking>? onOpen, onPay, onCancel;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return AppCard(
      title: 'mbk_title'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final (i, b) in items.indexed) ...[
          if (i > 0) const Divider(height: AppSpace.xl),
          MyBookingTile(
            key: ValueKey('mbk.${b.enrollmentId}'),
            booking: b,
            onOpen: onOpen == null ? null : () => onOpen!(b),
            onPay: onPay == null ? null : () => onPay!(b),
            onCancel: onCancel == null ? null : () => onCancel!(b),
          ),
        ],
      ]),
    );
  }
}

class MyBookingTile extends StatelessWidget {
  const MyBookingTile({super.key, required this.booking, this.onOpen, this.onPay, this.onCancel});

  final PaChildBooking booking;
  final VoidCallback? onOpen, onPay, onCancel;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final c = context.colors;
    final step = myBookingStep(b);
    final waitsForMe = step == MyBookingStep.pay || step == MyBookingStep.confirm;
    final (String label, AppTone tone, IconData icon) = switch (step) {
      MyBookingStep.pay || MyBookingStep.confirm || MyBookingStep.blocked => b.status == 'offered'
          ? ('mbk_offered'.tr, AppTone.info, Icons.event_seat_outlined)
          : ('mbk_accepted'.tr, AppTone.info, Icons.thumb_up_alt_outlined),
      MyBookingStep.waitTeacher => ('mbk_wait_teacher'.tr, AppTone.warning, Icons.hourglass_top_rounded),
      MyBookingStep.waitSeat => ('pkp_st_waitlisted'.tr, AppTone.warning, Icons.format_list_numbered_rounded),
      MyBookingStep.refund => ('mbk_refund'.tr, AppTone.neutral, Icons.undo_rounded),
    };
    final deadline = waitsForMe ? b.payDeadline : null;
    final note = switch (step) {
      MyBookingStep.blocked => paPayBlockedText(b.payBlocked),
      MyBookingStep.waitTeacher => 'mbk_wait_teacher_note'.tr,
      MyBookingStep.waitSeat => b.position == null ? null : 'pkp_wait_position'.tr.replaceAll('{n}', appNumber(b.position!)),
      MyBookingStep.refund => 'pkp_st_refund_due'.tr,
      _ => deadline == null ? null : (b.status == 'approved' ? bkPayByText(deadline) : 'pkp_pay_before'.tr.replaceAll('{when}', AppTime.dateTime(deadline))),
    };
    final urgent = deadline != null || step == MyBookingStep.blocked;
    final who = [b.teacherName, b.courseName].where((x) => x.isNotEmpty).join(' · ');
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(b.package.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
              if (who.isNotEmpty) Text(who, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          if (b.canCancel && onCancel != null)
            PopupMenuButton<void>(
              key: ValueKey('mbk.${b.enrollmentId}.menu'),
              tooltip: 'more'.tr,
              icon: Icon(Icons.more_vert_rounded, size: AppIconSize.md, color: c.textMedium),
              itemBuilder: (_) => [
                PopupMenuItem<void>(
                  key: ValueKey('mbk.${b.enrollmentId}.cancel'),
                  onTap: onCancel,
                  child: Text(
                    (const {'requested', 'waitlisted'}.contains(b.status) ? 'pkp_cancel_request' : 'pkp_cancel_booking').tr,
                    style: AppType.body(context).copyWith(color: c.danger),
                  ),
                ),
              ],
            ),
        ]),
        const SizedBox(height: AppSpace.xs),
        Align(alignment: AlignmentDirectional.centerStart, child: AppStatusBadge(label: label, tone: tone, icon: icon)),
        if (note != null) ...[
          const SizedBox(height: AppSpace.xs),
          Text(note, key: ValueKey('mbk.${b.enrollmentId}.note'), style: urgent ? AppType.meta(context).copyWith(color: c.warning) : AppType.meta(context)),
        ],
        if (waitsForMe) ...[
          const SizedBox(height: AppSpace.sm),
          AppButton.primary(
            key: ValueKey('mbk.${b.enrollmentId}.go'),
            label: step == MyBookingStep.pay ? 'pkb_pay_now'.tr : 'mbk_confirm'.tr,
            expand: true,
            onPressed: onPay,
          ),
          if (step == MyBookingStep.pay) ...[
            const SizedBox(height: AppSpace.xs),
            Text(packagePriceLabel(b.amount, b.package.currency), textAlign: TextAlign.center, style: AppType.meta(context)),
          ],
        ],
      ]),
    );
  }
}

// lib/features/teachers/booking/package_booking_status.dart — what my booking of a package carries (D-2957), under the
// package page's state box: the times I chose (or proposed), where the classes are (the exact centre address once the
// teacher accepted me or I hold a seat, else the area and «العنوان يظهر لك بعد قبول المعلم»), the teacher's reason
// when they declined, and that a parent booked it. Plain values; nothing for a package I have not booked.
//
// D-2957 round 2: «ادفع قبل <date>» on an accepted request (`pay_by`), a line when the teacher confirmed other times
// (`times_changed`), the amount of the checkout open now (`price_due`), the area or city of a centre address that is
// still hidden, and an acceptance that ended unpaid (`ended_booking`: the page's button then says «اطلب مرة ثانية»).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart' show bkAddressAfterText, bkPlaceText;
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show packagePriceLabel;
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show UserText;

/// The statuses the block speaks for.
const Set<String> kBkStatusShown = {'requested', 'approved', 'declined', 'pending_payment', 'offered', 'active'};

/// True when [p] has something to say (a booking in one of [kBkStatusShown], or an acceptance that ended unpaid).
bool bkStatusShows(BkPackage p) => kBkStatusShown.contains(p.package.myEnrollment?.status ?? p.mine?.status) || _endedShows(p);

/// An ended acceptance speaks only while no newer booking is open.
bool _endedShows(BkPackage p) => p.ended != null && !kBkStatusShown.contains(p.package.myEnrollment?.status ?? p.mine?.status);

/// «ادفع قبل الأحد ١٢ يناير ٥:٠٠ م».
String bkPayByText(DateTime utc) => 'pkb_pay_by'.tr.replaceAll('{when}', AppTime.dateTime(utc));

/// Under the countdown of a seat held for my payment: what happens when it ends (the seat goes, a teacher's yes stays).
String bkHoldBody(BkPackage? p) => switch (p?.mine?.approvalUntil) {
      final DateTime until => 'pkb_hold_body_accepted'.tr.replaceAll('{until}', AppTime.dateTime(until)),
      _ => 'u6_hold_body'.tr,
    };

/// The line of a status, for the block's head.
String bkStatusLine(String status) => switch (status) {
      'requested' => 'pkb_st_requested'.tr,
      'approved' => 'pkb_st_approved'.tr,
      'declined' => 'pkb_st_declined'.tr,
      'pending_payment' || 'offered' => 'pkb_st_holding'.tr,
      'active' => 'pkb_st_active'.tr,
      _ => '',
    };

class PackageBookingStatus extends StatelessWidget {
  const PackageBookingStatus({super.key, required this.package, this.saidStatus = false, this.saidAmount = false, this.saidNotPayable = false});

  final BkPackage package;

  /// Under the package page's state box: what the box already says (where the booking stands, the amount to pay, why
  /// it cannot be paid now) is not said a second time here.
  final bool saidStatus, saidAmount, saidNotPayable;

  /// False when the state box above said everything there is to say: the page draws no empty card.
  bool showsAnything(BuildContext context) => _endedShows(package) || _rows(context).isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final p = package;
    final c = context.colors;
    final body = AppType.body(context).copyWith(color: c.textDark);
    if (_endedShows(p)) {
      final e = p.ended!;
      return AppCard(
        key: const ValueKey('pkb.status.ended'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.history_rounded, size: AppIconSize.md, color: c.textMedium),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(e.line, style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
          ]),
          if (e.reason != null) ...[
            const SizedBox(height: AppSpace.xs),
            UserText(e.reason!, key: const ValueKey('pkb.status.ended.reason'), style: body),
          ],
          if (e.againLine case final again?) ...[
            const SizedBox(height: AppSpace.xs),
            Text(again, key: const ValueKey('pkb.status.ended.again'), style: AppType.meta(context)),
          ],
        ]),
      );
    }
    final rows = _rows(context);
    if (rows.isEmpty) return const SizedBox.shrink();
    return AppCard(
      key: ValueKey('pkb.status.$_status'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: rows),
    );
  }

  String get _status => package.package.myEnrollment?.status ?? package.mine?.status ?? '';

  List<Widget> _rows(BuildContext context) {
    final p = package;
    final c = context.colors;
    final body = AppType.body(context).copyWith(color: c.textDark);
    final status = _status;
    if (!kBkStatusShown.contains(status)) return const [];
    // a fixed package (D-3101): the teacher's times are mine even before the server copied them into my booking
    final fixed = (p.offer?.isIndividual ?? false) && p.offer?.timeMode == 'fixed';
    final mineTimes = p.mine?.times ?? const <PackageTime>[];
    final times = sortPackageTimes(fixed && mineTimes.isEmpty ? [for (final s in p.offer!.timeSlots) s.copyWith(taken: false)] : mineTimes);
    final place = bkPlaceText(p);
    final hidden = p.addressHidden;
    final reason = status == 'declined' ? p.mine?.declineReason : null;
    final payBy = status == 'approved' ? p.mine?.payBy : null;
    final changed = (p.mine?.timesChanged ?? false) && status != 'declined' && times.isNotEmpty;
    final due = !saidAmount && (status == 'pending_payment' || status == 'offered') ? p.mine?.priceDue : null;
    // my receipt: what this seat was paid and when (the payment's own amount, the same the parent and the teacher see)
    final paid = status == 'active' ? p.mine?.paidAmount : null;
    final paidAt = paid == null ? null : p.mine?.paidAt;
    final (IconData icon, Color tone) = switch (status) {
      'requested' => (Icons.hourglass_top_rounded, c.warning),
      'declined' => (Icons.info_outline_rounded, c.textMedium),
      'active' => (Icons.check_circle_rounded, c.success),
      _ => (Icons.check_circle_outline_rounded, c.primary),
    };
    Widget row(IconData i, String label, Widget value) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(i, size: AppIconSize.sm, color: c.textMedium),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(label, style: AppType.meta(context)),
                value,
              ]),
            ),
          ]),
        );
    return [
        if (!saidStatus)
          Row(children: [
            Icon(icon, size: AppIconSize.md, color: tone),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(bkStatusLine(status), style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
          ]),
        if (payBy != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Text(bkPayByText(payBy), key: const ValueKey('pkb.status.pay_by'), style: AppType.meta(context).copyWith(color: c.warning)),
          ),
        if (due != null)
          row(Icons.payments_outlined, 'pkb_amount_due'.tr, Text(packagePriceLabel(due, p.package.currency), key: const ValueKey('pkb.status.due'), style: body)),
        if (paid != null)
          row(
            Icons.receipt_long_outlined,
            'pkb_paid_amount'.tr,
            Text(
              [packagePriceLabel(paid, p.package.currency), if (paidAt != null) AppTime.date(paidAt)].join(AppConfig.lang == 'ar' ? '، ' : ', '),
              key: const ValueKey('pkb.status.paid'),
              style: body,
            ),
          ),
        if (reason != null)
          row(Icons.chat_bubble_outline_rounded, 'pkb_reason'.tr, UserText(reason, key: const ValueKey('pkb.status.reason'), style: body)),
        if (times.isNotEmpty)
          // a request still open or declined: the times I chose from the teacher's (slots) or proposed (agreed);
          // once accepted they are simply mine, and a fixed package's were never mine to pick
          row(Icons.schedule_rounded,
              ((status == 'requested' || status == 'declined') && !fixed
                      ? ((p.offer?.picksSlots ?? false) ? 'pkb_times_chosen' : 'pkb_times_proposed')
                      : 'pkb_times_mine')
                  .tr,
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text([for (final t in times) bkTimeLabel(t)].join('، '), key: const ValueKey('pkb.status.times'), style: body),
                if (changed) Text('pkb_times_changed'.tr, key: const ValueKey('pkb.status.changed'), style: AppType.meta(context).copyWith(color: c.warning)),
              ])),
        if (place != null && status != 'declined')
          row(
            Icons.place_outlined,
            'pkb_sum_place'.tr,
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(place, key: const ValueKey('pkb.status.place'), style: body),
              if (hidden) Text(bkAddressAfterText(p), key: const ValueKey('pkb.status.hidden'), style: AppType.meta(context)),
            ]),
          ),
        // B1 #6: accepted, but the group filled up meanwhile: no payment now
        if (!saidNotPayable && p.notPayable && status == 'approved')
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Text('pkb_not_payable'.tr, key: const ValueKey('pkb.status.not_payable'), style: AppType.meta(context).copyWith(color: c.warning)),
          ),
        if (p.mine?.byParent ?? false) row(Icons.family_restroom_rounded, 'pkb_by_parent'.tr, const SizedBox.shrink()),
    ];
  }
}

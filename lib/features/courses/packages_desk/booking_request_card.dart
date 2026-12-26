// lib/features/courses/packages_desk/booking_request_card.dart — one booking of a course's package on the teacher's
// bookings page (D-2961), plain values: who (and the parent who booked for them), which package, its status and
// when, the chosen or proposed times, the contact details while they matter, the decline reason, what was paid.
// One answer per state: a waiting request = Accept (primary) + Decline (ghost), or only Decline and the reason when
// it cannot be accepted now ([acceptBlocked]); accepted and unpaid (approved only) = a quiet «سحب القبول»; everything
// else has no button. A waiting request is aged from when it was asked; a waitlisted one shows its queue position.
// D-3101: a booking on a package whose times the teacher set (an individual `fixed`, a group) shows them as the
// package's times («مواعيد الباقة»), never as the student's proposal, and is accepted in one tap.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/courses/seats/seat_contact_card.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart' show currencySymbolFor;
import 'package:flutter_education_app/features/profile/student_open.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_students_logic.dart' show agoText;
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show packageEnrollmentStatusLabel;

AppTone pkdStatusTone(String s) => switch (s) {
      'requested' => AppTone.warning,
      'approved' => AppTone.info,
      'pending_payment' => AppTone.warning,
      'offered' => AppTone.brand,
      'active' => AppTone.success,
      'waitlisted' => AppTone.info,
      'declined' => AppTone.danger,
      _ => AppTone.neutral,
    };

/// The bookings the teacher may write to the student about (a live booking).
const _chatStatuses = {'requested', 'approved', 'pending_payment', 'offered', 'active', 'waitlisted'};

/// The booking is on a package whose times the teacher set: a group, or an individual `fixed` (D-3101).
bool pkdTeacherSetTimes(PkdBooking b) => b.groupType == 'group' || (b.groupType == 'individual' && b.timeMode == 'fixed');

class BookingRequestCard extends StatelessWidget {
  const BookingRequestCard({
    super.key,
    required this.booking,
    this.onAccept,
    this.onDecline,
    this.onWithdraw,
    this.onChat,
    this.busy = false,
    this.showPackage = true,
    this.courseId,
    this.now,
    this.acceptBlocked,
  });

  final PkdBooking booking;
  final VoidCallback? onAccept, onDecline, onWithdraw;

  /// «راسل الطالب» (POST …/enrollments/{eid}/chat, then the chat); null = hidden (chat off, or an older server).
  final VoidCallback? onChat;
  final bool busy;

  /// The package's name in the meta line (off when the page is one package's).
  final bool showPackage;

  /// The course the student's profile opens on.
  final int? courseId;

  /// The clock "x ago" is measured from (tests pin it).
  final DateTime? now;

  /// Why the request cannot be accepted now (pkdAcceptBlock's code): Accept is hidden and the reason is said.
  final String? acceptBlocked;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = booking;
    final name = b.studentName.isEmpty ? 'seat_inbox_student'.tr : b.studentName;
    final at = b.waiting ? b.askedAt : b.createdAt;
    final meta = [
      if (showPackage && b.packageTitle.isNotEmpty) b.packageTitle,
      if (at != null) agoText(at, now ?? DateTime.now().toUtc()),
    ].join(' · ');
    final showContact = b.contact != null && const {'requested', 'approved', 'pending_payment', 'offered', 'active'}.contains(b.status);
    final teacherSet = pkdTeacherSetTimes(b);
    final timesTitle = teacherSet ? 'w27b_desk_package_times'.tr : (b.waiting ? 'pkd_times_proposed'.tr : 'pkd_times'.tr);
    return AppCard(
      key: ValueKey('pkd.booking.${b.enrollmentId}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          StudentTap(id: b.studentId, name: name, imageUrl: b.studentAvatar, courseId: courseId, child: AppAvatar(name: name, url: b.studentAvatar, size: AppTouch.min)),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: StudentTap(
              id: b.studentId,
              name: name,
              imageUrl: b.studentAvatar,
              courseId: courseId,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                if (meta.isNotEmpty) Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                if (b.byParent)
                  Text(
                    (b.parentName ?? '').isEmpty ? 'pkd_by_parent_anon'.tr : 'pkd_by_parent'.tr.replaceAll('{name}', b.parentName!),
                    key: ValueKey('pkd.booking.${b.enrollmentId}.parent'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.meta(context).copyWith(color: c.textDark),
                  ),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppStatusBadge(key: ValueKey('pkd.booking.${b.enrollmentId}.status'), label: packageEnrollmentStatusLabel(b.status), tone: pkdStatusTone(b.status), dense: true),
          if (pkdGroupTypeLabel(b.groupType) case final g when g.isNotEmpty) AppStatusBadge(label: g, tone: AppTone.neutral, dense: true),
          if (pkdPlaceLabel(b.place) case final p when p.isNotEmpty) AppStatusBadge(label: p, tone: AppTone.neutral, dense: true),
          // a one-to-one booking with no weekly times yet (the server's `needs_times`)
          if (b.needsTimes && b.times.isEmpty && !teacherSet)
            AppStatusBadge(key: ValueKey('pkd.booking.${b.enrollmentId}.needs_times'), label: 'pkd_r2_needs_times'.tr, tone: AppTone.warning, dense: true),
        ]),
        if (b.times.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          Row(children: [
            ExcludeSemantics(child: Icon(Icons.schedule_rounded, size: AppIconSize.sm, color: c.textMedium)),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(timesTitle, style: AppType.label(context).copyWith(color: c.textDark))),
          ]),
          const SizedBox(height: AppSpace.xxs),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final t in b.times) AppStatusBadge(label: t.label, tone: AppTone.brand, dense: true),
          ]),
        ],
        // a group: the package's fixed weekly schedule (the student picked nothing)
        if (b.groupType == 'group' && b.times.isEmpty && b.mode != 'recorded') ...[
          const SizedBox(height: AppSpace.sm),
          Row(key: ValueKey('pkd.booking.${b.enrollmentId}.group_times'), crossAxisAlignment: CrossAxisAlignment.start, children: [
            ExcludeSemantics(child: Icon(Icons.event_available_rounded, size: AppIconSize.sm, color: c.textMedium)),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text('w27b_desk_group_times'.tr, style: AppType.meta(context).copyWith(color: c.textDark))),
          ]),
        ],
        if (b.clashes && const {'requested', 'approved'}.contains(b.status)) ...[
          const SizedBox(height: AppSpace.sm),
          Row(key: ValueKey('pkd.booking.${b.enrollmentId}.clash'), crossAxisAlignment: CrossAxisAlignment.start, children: [
            ExcludeSemantics(child: Icon(Icons.warning_amber_rounded, size: AppIconSize.sm, color: c.warning)),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(pkdClashText(b), style: AppType.meta(context).copyWith(color: c.textDark))),
          ]),
        ],
        if (b.status == 'waitlisted' && b.queuePosition != null) ...[
          const SizedBox(height: AppSpace.sm),
          Text('pkd_queue_position'.tr.replaceAll('{n}', appNumber(b.queuePosition!)),
              key: ValueKey('pkd.booking.${b.enrollmentId}.queue'), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
        ],
        if (b.status == 'declined' && (b.declineReason ?? '').isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          Text('${'pkd_reason'.tr}: ${b.declineReason}', style: AppType.body(context).copyWith(color: c.textDark)),
        ],
        if (b.status == 'pending_payment' && b.holdUntil != null) ...[
          const SizedBox(height: AppSpace.sm),
          Text('pkd_hold_until'.tr.replaceAll('{time}', AppTime.time(b.holdUntil!)), style: AppType.meta(context)),
        ],
        if (b.status == 'approved' && b.approvedAt != null) ...[
          const SizedBox(height: AppSpace.sm),
          Text('pkd_approved_on'.tr.replaceAll('{date}', AppTime.date(b.approvedAt!)), style: AppType.meta(context)),
        ],
        if (b.status == 'active') ...[
          const SizedBox(height: AppSpace.sm),
          Text(
            [
              if (b.amountPaid != null) 'pkd_paid_amount'.tr.replaceAll('{amount}', appMoney(b.amountPaid!, currencySymbolFor(b.currency))),
              if (b.paidAt != null) AppTime.date(b.paidAt!),
            ].join(' · '),
            key: ValueKey('pkd.booking.${b.enrollmentId}.paid'),
            style: AppType.bodyStrong(context).copyWith(color: c.textDark),
          ),
        ],
        if (showContact) ...[
          const SizedBox(height: AppSpace.sm),
          SeatContactCard(contact: b.contact!, title: b.place == 'home' ? null : 'bkr_contact_card_title'.tr),
        ],
        // a quiet way to write to the student, next to the contact's call / copy
        if (onChat != null && b.studentId != null && _chatStatuses.contains(b.status)) ...[
          const SizedBox(height: AppSpace.xs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.ghost(
              key: ValueKey('pkd.chat.${b.enrollmentId}'),
              label: 'pkd_r2_chat'.tr,
              icon: Icons.chat_bubble_outline_rounded,
              size: AppButtonSize.sm,
              onPressed: busy ? null : onChat,
            ),
          ),
        ],
        if (b.waiting && acceptBlocked != null) ...[
          const SizedBox(height: AppSpace.md),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ExcludeSemantics(child: Icon(Icons.info_outline_rounded, size: AppIconSize.sm, color: c.warning)),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Text(pkdAcceptBlockText(acceptBlocked!),
                  key: ValueKey('pkd.booking.${b.enrollmentId}.blocked'), style: AppType.meta(context).copyWith(color: c.textDark)),
            ),
          ]),
          if (onDecline != null)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: AppButton.ghost(key: ValueKey('pkd.decline.${b.enrollmentId}'), label: 'pkd_decline'.tr, onPressed: busy ? null : onDecline),
            ),
        ] else if (b.waiting && (onAccept != null || onDecline != null)) ...[
          const SizedBox(height: AppSpace.md),
          AppButtonRow(
            primary: AppButton.primary(
              key: ValueKey('pkd.accept.${b.enrollmentId}'),
              label: 'pkd_accept'.tr,
              icon: Icons.check_rounded,
              busy: busy,
              onPressed: busy ? null : onAccept,
            ),
            secondary: [
              AppButton.ghost(key: ValueKey('pkd.decline.${b.enrollmentId}'), label: 'pkd_decline'.tr, onPressed: busy ? null : onDecline),
            ],
          ),
        ] else if (b.acceptedUnpaid && onWithdraw != null) ...[
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton.ghost(
                key: ValueKey('pkd.withdraw.${b.enrollmentId}'), label: 'pkd_withdraw'.tr, busy: busy, onPressed: busy ? null : onWithdraw),
          ),
        ],
      ]),
    );
  }
}

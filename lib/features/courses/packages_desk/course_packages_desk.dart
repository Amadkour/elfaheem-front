// lib/features/courses/packages_desk/course_packages_desk.dart — «الباقات» on the teacher's course page, Home tab
// (D-2960): the course's own packages, their prices and how many students asked and paid, from ONE server
// computation (GET /courses/{id}/packages/desk, D-2944).
//
//   four numbers   new requests · accepted, not paid (approved + the checkouts that came from an acceptance) · paid ·
//                  free seats; each opens the bookings page filtered. Under them: the plain auto checkouts («يدفعون
//                  الحين») and the accepted students who cannot pay now (`approved_blocked`), when there are any.
//                  «مقاعد فاضية» reads «بلا حد» when a bookable package has no seat limit (never a false 0); the
//                  students / seats line is said only when it adds to «دفعوا»; a course not published yet says
//                  that no student sees its packages
//   one card       per package: name, type / place / times, price, seats bar, «N طلب · M دفعوا», the waiting list,
//                  state (the admins' pause apart from the teacher's own; in review = «تنفتح بعد الموافقة», never
//                  «الحجز مفتوح»), the open switch and Edit (the package
//                  form); tapping it opens that package's students
//   one primary    «باقة جديدة» (the same form, this course fixed)
//   a calm nudge   under a published group with no weekly schedule (D-3102): «حدّد مواعيد المجموعة» opens its form
//
// Draws nothing for anyone but the course's teacher / an admin (the server answers 404), nor for a course that
// neither sells by package nor has packages. Follows `package_request_updated` of the course (EventOrPoll).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_space/course_section_box.dart';
import 'package:flutter_education_app/features/courses/packages_desk/package_bookings_page.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_api.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart' show CourseWithPackages, packageModeLabel;
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show isPackageClash, openPackageForm, resolvePackageClash;
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show packagePriceLabel;
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show UserText;
import 'package:flutter_education_app/utils/live_events.dart';

class PackagesDeskController extends ChangeNotifier {
  PackagesDeskController({required this.courseId, PackagesDeskApi? api}) : _api = api ?? PackagesDeskApi();

  final int courseId;
  final PackagesDeskApi _api;

  PackagesDesk? desk;
  Object? error;

  /// The server said this course is not mine (404 / 403): nothing is drawn, ever.
  bool hidden = false;
  bool loading = false;
  bool _disposed = false;

  Future<void> load() async {
    if (hidden) return;
    loading = true;
    _tell();
    try {
      desk = await _api.desk(courseId);
      error = null;
    } catch (e) {
      final code = e is ApiException ? e.statusCode : 0;
      if (code == 404 || code == 403) hidden = true;
      error = e;
    }
    loading = false;
    _tell();
  }

  /// The card shows the switch's new value before the server answers.
  void setLocal(PkdPackage p) {
    final d = desk;
    if (d == null) return;
    desk = d.withPackage(p);
    _tell();
  }

  void _tell() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class CoursePackagesDesk extends StatefulWidget {
  const CoursePackagesDesk({
    super.key,
    required this.courseId,
    this.sellsByPackage = false,
    this.padding = EdgeInsets.zero,
    this.api,
    this.teachersApi,
  });

  final int courseId;

  /// The course is sold only through its packages: the block shows even with none yet (to add the first).
  final bool sellsByPackage;
  final EdgeInsetsGeometry padding;
  final PackagesDeskApi? api;
  final TeachersApi? teachersApi;

  @override
  State<CoursePackagesDesk> createState() => _CoursePackagesDeskState();
}

class _CoursePackagesDeskState extends State<CoursePackagesDesk> {
  late final PackagesDeskController _c = PackagesDeskController(courseId: widget.courseId, api: widget.api);
  late final TeachersApi _teachers = widget.teachersApi ?? TeachersApi();
  late final PackagesDeskApi _api = widget.api ?? PackagesDeskApi();
  EventOrPoll? _watch;
  final Set<int> _busy = {};
  bool _busyCourse = false;

  bool get _off => AppConfig.disableList.contains('packages');

  @override
  void initState() {
    super.initState();
    if (_off) return;
    unawaited(_c.load().then((_) {
      if (!mounted || _c.hidden) return;
      _watch = EventOrPoll(
        names: const {LiveEvents.packageRequestUpdated},
        match: (e) => '${e.data['course_id'] ?? ''}' == '${widget.courseId}',
        every: const Duration(seconds: 45),
        fallbackEvery: const Duration(minutes: 5),
        poll: _c.load,
      )..start();
    }));
  }

  @override
  void dispose() {
    _watch?.stop();
    _c.dispose();
    super.dispose();
  }

  Future<void> _bookings({int? packageId, String? title, String status = 'open'}) async {
    await openPackageBookings(context, widget.courseId, packageId: packageId, packageTitle: title, status: status, api: _api);
    if (mounted) unawaited(_c.load());
  }

  Future<void> _edit(PkdPackage p) async {
    if (_busy.contains(p.id)) return;
    setState(() => _busy.add(p.id));
    try {
      final full = await _teachers.package(p.id);
      if (!mounted) return;
      setState(() => _busy.remove(p.id));
      final saved = await openPackageForm(context, api: _teachers, package: full);
      if (saved != null && mounted) unawaited(_c.load());
    } catch (e) {
      if (mounted) {
        setState(() => _busy.remove(p.id));
        showAppNotice(teachersErrorText(e), error: true);
      }
    }
  }

  /// «نسخة بمواعيد ثانية»: a closed copy, opened in the form at once so its times are changed first.
  Future<void> _duplicate(PkdPackage p) async {
    if (_busy.contains(p.id)) return;
    setState(() => _busy.add(p.id));
    try {
      final copy = await _teachers.duplicatePackage(p.id);
      if (!mounted) return;
      setState(() => _busy.remove(p.id));
      showAppNotice('w31_dup_done'.tr);
      await openPackageForm(context, api: _teachers, package: copy);
    } catch (e) {
      if (mounted) setState(() => _busy.remove(p.id));
      showAppNotice(teachersErrorText(e), error: true);
    }
    if (mounted) unawaited(_c.load());
  }

  Future<void> _new() async {
    // the form fixes the course from its brief (modes, places, currency): one call finds it among my courses
    CourseWithPackages? mine;
    try {
      mine = (await _teachers.coursesPackages()).where((c) => c.course.id == widget.courseId).firstOrNull;
    } catch (_) {} // the form asks for the course then
    if (!mounted) return;
    final saved = await openPackageForm(context, api: _teachers, course: mine);
    if (saved != null && mounted) unawaited(_c.load());
  }

  Future<void> _open(PkdPackage p, bool open) async {
    if (_busy.contains(p.id)) return;
    setState(() => _busy.add(p.id));
    _c.setLocal(p.withOpen(open));
    try {
      await _teachers.quickPackage(p.id, open: open);
      showAppNotice(open ? 'pkd_package_opened'.tr : 'pkd_package_closed'.tr);
    } catch (e) {
      _c.setLocal(p);
      if (open && isPackageClash(e) && mounted) {
        await resolvePackageClash(context, api: _teachers, packageId: p.id, error: e);
      } else {
        showAppNotice(teachersErrorText(e), error: true);
      }
    }
    if (mounted) setState(() => _busy.remove(p.id));
    unawaited(_c.load());
  }

  Future<void> _openCourse() async {
    if (_busyCourse) return;
    setState(() => _busyCourse = true);
    try {
      await _teachers.setCourseBooking(widget.courseId, open: true);
      showAppNotice('pkd_course_opened'.tr);
    } catch (e) {
      showAppNotice(teachersErrorText(e), error: true);
    }
    if (mounted) setState(() => _busyCourse = false);
    unawaited(_c.load());
  }

  @override
  Widget build(BuildContext context) {
    if (_off) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final d = _c.desk;
        if (_c.hidden || d == null) return const SizedBox.shrink();
        if (d.packages.isEmpty && !widget.sellsByPackage) return const SizedBox.shrink();
        final waiting = d.totals.counts.requested;
        return Padding(
          padding: widget.padding,
          child: CourseSectionBox(
            key: ValueKey('course_packages_desk.${widget.courseId}'),
            icon: Icons.inventory_2_outlined,
            title: 'pkd_title'.tr,
            count: waiting > 0 ? waiting : null,
            initiallyOpen: true,
            builder: (_) => PackagesDeskView(
              desk: d,
              busy: _busy,
              busyCourse: _busyCourse,
              onTile: (status) => _bookings(status: status),
              onPackage: (p) => _bookings(packageId: p.id, title: p.title),
              onEdit: _edit,
              onDuplicate: _duplicate,
              onOpen: _open,
              onNew: _new,
              onOpenCourse: _openCourse,
            ),
          ),
        );
      },
    );
  }
}

/// The block's body (plain values; the layout tests pump it).
class PackagesDeskView extends StatelessWidget {
  const PackagesDeskView({
    super.key,
    required this.desk,
    this.busy = const {},
    this.busyCourse = false,
    this.onTile,
    this.onPackage,
    this.onEdit,
    this.onDuplicate,
    this.onOpen,
    this.onNew,
    this.onOpenCourse,
  });

  final PackagesDesk desk;
  final Set<int> busy;
  final bool busyCourse;

  /// A number of the strip: the bookings page on its filter.
  final ValueChanged<String>? onTile;
  final ValueChanged<PkdPackage>? onPackage, onEdit, onDuplicate;
  final void Function(PkdPackage, bool)? onOpen;
  final VoidCallback? onNew, onOpenCourse;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = desk.totals;
    if (desk.packages.isEmpty) {
      return AppEmpty(
        key: const ValueKey('pkd.empty'),
        icon: Icons.inventory_2_outlined,
        title: 'pkd_empty_packages'.tr,
        message: 'pkd_empty_packages_sub'.tr,
        actionLabel: 'pkd_new_package'.tr,
        actionIcon: Icons.add_rounded,
        onAction: onNew,
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      PkdStatStrip(totals: t, onTile: onTile, freeUnlimited: desk.freeSeatsUnlimited),
      if (t.counts.paying > 0 || t.counts.approvedBlocked > 0) ...[
        const SizedBox(height: AppSpace.xs),
        Text(
          [
            if (t.counts.paying > 0) pkdPayingText(t.counts.paying),
            if (t.counts.approvedBlocked > 0) pkdBlockedText(t.counts.approvedBlocked),
          ].join(' · '),
          key: const ValueKey('pkd.paying_line'),
          style: AppType.meta(context),
        ),
      ],
      // said only when it adds to the «دفعوا» number: a student on two packages, or seats held by students still paying
      if (t.students > 0 && (t.students != t.counts.active || t.seatsTaken != t.counts.active)) ...[
        const SizedBox(height: AppSpace.xs),
        Text(
          '${pkdStudentsText(t.students)} · ${pkdSeatsTakenText(t.seatsTaken)}',
          key: const ValueKey('pkd.students_line'),
          style: AppType.meta(context),
        ),
      ],
      if (desk.courseUnpublished && !desk.bookingClosed) ...[
        const SizedBox(height: AppSpace.sm),
        Row(key: const ValueKey('pkd.course_unpublished'), crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExcludeSemantics(child: Icon(Icons.visibility_off_outlined, size: AppIconSize.md, color: c.warning)),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text((desk.courseState == 'in_review' ? 'w28d_course_in_review' : 'w28d_course_draft').tr,
                style: AppType.label(context).copyWith(color: c.textDark)),
          ),
        ]),
      ],
      if (desk.bookingClosed) ...[
        const SizedBox(height: AppSpace.sm),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExcludeSemantics(child: Icon(Icons.lock_outline_rounded, size: AppIconSize.md, color: c.warning)),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text('pkd_course_closed'.tr, style: AppType.label(context).copyWith(color: c.textDark))),
        ]),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: AppButton.ghost(key: const ValueKey('pkd.open_course'), label: 'pkd_open_course'.tr, busy: busyCourse, onPressed: busyCourse ? null : onOpenCourse),
        ),
      ],
      const SizedBox(height: AppSpace.md),
      for (final p in desk.packages) ...[
        PkdPackageCard(
          package: p,
          busy: busy.contains(p.id),
          courseClosed: desk.bookingClosed,
          courseUnpublished: desk.courseUnpublished,
          onTap: onPackage == null ? null : () => onPackage!(p),
          onEdit: onEdit == null ? null : () => onEdit!(p),
          onDuplicate: onDuplicate == null ? null : () => onDuplicate!(p),
          onOpen: onOpen == null ? null : (v) => onOpen!(p, v),
        ),
        const SizedBox(height: AppSpace.sm),
      ],
      const SizedBox(height: AppSpace.xs),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppButton.primary(key: const ValueKey('pkd.new'), label: 'pkd_new_package'.tr, icon: Icons.add_rounded, onPressed: onNew),
      ),
    ]);
  }
}

/// The filter the «قبلتهم وما دفعوا» number opens: approved, or the checkouts when every acceptance is already there.
String pkdUnpaidFilter(PkdCounts k) => k.approved == 0 && k.acceptedPaying > 0 ? 'pending_payment' : 'approved';

/// The four numbers: a strip of 4 on a wide box, 2 × 2 on a phone.
class PkdStatStrip extends StatelessWidget {
  const PkdStatStrip({super.key, required this.totals, this.onTile, this.freeUnlimited = false});

  final PkdTotals totals;

  /// A bookable package has no seat limit: the last number reads «بلا حد».
  final bool freeUnlimited;
  final ValueChanged<String>? onTile;

  @override
  Widget build(BuildContext context) {
    final k = totals.counts;
    final c = context.colors;
    final tiles = [
      AppStatTile(
          key: const ValueKey('pkd.stat.requested'),
          icon: Icons.mark_email_unread_outlined,
          label: 'pkd_stat_requested'.tr,
          value: appNumber(k.requested),
          color: c.warning,
          onTap: onTile == null ? null : () => onTile!('requested')),
      AppStatTile(
          key: const ValueKey('pkd.stat.accepted'),
          icon: Icons.how_to_reg_outlined,
          label: 'pkd_r2_stat_accepted'.tr,
          value: appNumber(k.acceptedUnpaid),
          color: c.primary,
          onTap: onTile == null ? null : () => onTile!(pkdUnpaidFilter(k))),
      AppStatTile(
          key: const ValueKey('pkd.stat.paid'),
          icon: Icons.verified_outlined,
          label: 'pkd_stat_paid'.tr,
          value: appNumber(k.active),
          color: c.success,
          onTap: onTile == null ? null : () => onTile!('active')),
      AppStatTile(
          key: const ValueKey('pkd.stat.free'),
          icon: Icons.event_seat_outlined,
          label: 'pkd_stat_free'.tr,
          value: freeUnlimited ? 'w28d_no_limit'.tr : appNumber(totals.seatsLeft),
          onTap: onTile == null ? null : () => onTile!('open')),
    ];
    return LayoutBuilder(builder: (context, box) {
      final perRow = box.maxWidth >= 640 ? 4 : 2;
      final rows = <Widget>[];
      for (var i = 0; i < tiles.length; i += perRow) {
        if (rows.isNotEmpty) rows.add(const SizedBox(height: AppSpace.sm));
        rows.add(IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var j = i; j < i + perRow && j < tiles.length; j++) ...[
              if (j > i) const SizedBox(width: AppSpace.sm),
              Expanded(child: tiles[j]),
            ],
          ]),
        ));
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: rows);
    });
  }
}

/// One package of the desk (plain values).
class PkdPackageCard extends StatelessWidget {
  const PkdPackageCard(
      {super.key, required this.package, this.busy = false, this.courseClosed = false, this.courseUnpublished = false, this.onTap, this.onEdit, this.onDuplicate, this.onOpen});

  final PkdPackage package;
  final bool busy, courseClosed;

  /// The course is not published yet: an open package is not bookable, so its badge is not the green «مفتوحة».
  final bool courseUnpublished;
  final VoidCallback? onTap, onEdit, onDuplicate;
  final ValueChanged<bool>? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = package;
    final chips = [if (p.mode != null) packageModeLabel(p.mode!), ...p.chips];
    final open = p.isOpen && !courseClosed && !p.pausedByAdmin;
    final state = courseClosed ? 'closed' : p.shownState;
    final inReview = state == 'in_review';
    final stateTone = switch (state) { 'open' => courseUnpublished ? AppTone.neutral : AppTone.success, 'full' => AppTone.warning, 'paused_admin' => AppTone.danger, _ => AppTone.neutral };
    final counts = '${pkdRequestsText(p.counts.requested)} · ${pkdPaidText(p.counts.active)}';
    final radius = BorderRadius.circular(AppRadius.tile);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey('pkd.package.${p.id}'),
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(color: c.cardBg, borderRadius: radius, border: Border.all(color: c.kit.line, width: AppBorder.strong)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(p.title.isEmpty ? 'pkd_untitled'.tr : p.title,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
                  const SizedBox(height: AppSpace.xxs),
                  AppStatusBadge(key: ValueKey('pkd.package.${p.id}.state'), label: state == 'full' && p.busyElsewhere ? 'w32_state_busy'.tr : pkdStateLabel(state), tone: stateTone, dense: true),
                ]),
              ),
              const SizedBox(width: AppSpace.xs),
              if (onDuplicate != null && p.mode != 'recorded') ...[
                AppIconButton(key: ValueKey('pkd.duplicate.${p.id}'), icon: Icons.copy_rounded, tooltip: 'w31_dup_times'.tr, onPressed: busy ? null : onDuplicate),
                const SizedBox(width: AppSpace.xs),
              ],
              AppIconButton(key: ValueKey('pkd.edit.${p.id}'), icon: Icons.edit_outlined, tooltip: 'pkd_edit'.tr, busy: busy, onPressed: busy ? null : onEdit),
            ]),
            if (state == 'rejected' && p.reviewReason != null) ...[
              const SizedBox(height: AppSpace.xs),
              UserText('${'pkd_reason'.tr}: ${p.reviewReason}',
                  key: ValueKey('pkd.package.${p.id}.review_reason'), style: AppType.meta(context).copyWith(color: c.textDark)),
            ],
            if (chips.isNotEmpty) ...[
              const SizedBox(height: AppSpace.sm),
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                for (final s in chips) AppStatusBadge(label: s, tone: AppTone.info, dense: true),
              ]),
            ],
            if (p.timesLine case final times?) ...[
              const SizedBox(height: AppSpace.xs),
              AppInfoRow(Icons.schedule_rounded, times, key: ValueKey('pkd.package.${p.id}.times')),
            ],
            const SizedBox(height: AppSpace.sm),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(p.finalPrice <= 0 ? 'pkd_free'.tr : packagePriceLabel(p.finalPrice, p.currency),
                      key: ValueKey('pkd.package.${p.id}.price'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.figure(context)),
                  // the price the student pays is the discounted one: the teacher's own price is said beside it
                  if (p.price > p.finalPrice && p.finalPrice > 0)
                    Text('w28d_was_price'.tr.replaceAll('{price}', packagePriceLabel(p.price, p.currency)),
                        key: ValueKey('pkd.package.${p.id}.was'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ]),
              ),
              if (p.seatsTotal > 0) ...[
                const SizedBox(width: AppSpace.md),
                // at the row's end on a wide card too (the bar has its own width, the slot is half the row)
                Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, child: _PkdSeatsBar(taken: p.seatsTaken, total: p.seatsTotal))),
              ],
            ]),
            const SizedBox(height: AppSpace.xs),
            Text(counts, key: ValueKey('pkd.package.${p.id}.counts'), style: AppType.meta(context).copyWith(color: c.textDark)),
            if (p.counts.acceptedUnpaid > 0)
              Text(pkdAcceptedUnpaidText(p.counts.acceptedUnpaid),
                  key: ValueKey('pkd.package.${p.id}.accepted'), style: AppType.meta(context)),
            if (p.counts.paying > 0)
              Text(pkdPayingText(p.counts.paying),
                  key: ValueKey('pkd.package.${p.id}.paying'), style: AppType.meta(context)),
            if (p.counts.approvedBlocked > 0)
              Text(pkdBlockedText(p.counts.approvedBlocked),
                  key: ValueKey('pkd.package.${p.id}.blocked'), style: AppType.meta(context).copyWith(color: c.textDark)),
            if (p.counts.waitlisted > 0)
              Text(pkdWaitlistedText(p.counts.waitlisted), key: ValueKey('pkd.package.${p.id}.waitlisted'), style: AppType.meta(context)),
            if (p.timeMode == 'slots' && p.slotsFree != null) Text(pkdSlotsFreeText(p.slotsFree!), style: AppType.meta(context)),
            if (p.needsSchedule) ...[
              const SizedBox(height: AppSpace.xs),
              PkdScheduleNudge(key: ValueKey('pkd.package.${p.id}.schedule_nudge'), onTap: busy ? null : onEdit),
            ],
            const SizedBox(height: AppSpace.xs),
            Row(children: [
              AppSwitch(
                key: ValueKey('pkd.open.${p.id}'),
                semanticLabel: 'pkd_open_switch'.tr,
                value: open,
                onChanged: busy || courseClosed || p.pausedByAdmin || onOpen == null ? null : onOpen,
              ),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Text(
                    p.pausedByAdmin
                        ? 'pkd_paused_admin_note'.tr
                        : !open
                            ? 'pkd_booking_closed'.tr
                            : inReview
                                ? 'w28d_in_review_note'.tr
                                // full: who comes now waits in the list, or cannot book until a place frees
                                : state == 'full'
                                    ? (p.busyElsewhere ? 'w32_busy_note' : p.keepsWaitlist ? 'pkd_full_waitlist' : 'pkd_full_closed').tr
                                    : 'pkd_booking_open'.tr,
                    key: ValueKey('pkd.package.${p.id}.switch_text'), style: AppType.meta(context)),
              ),
              ExcludeSemantics(child: Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textMedium)),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _PkdSeatsBar extends StatelessWidget {
  const _PkdSeatsBar({required this.taken, required this.total});

  final int taken, total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: 'pkd_seats_semantic'.tr.replaceAll('{taken}', '$taken').replaceAll('{total}', '$total'),
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppDashSize.courseTile * .6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text('pkd_seats'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
            Text('${appNumber(taken)}/${appNumber(total)}', style: AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: AppSpace.xxs),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: (taken / total).clamp(0.0, 1.0),
              minHeight: AppSpace.xs,
              color: AppAreaScope.of(context).a,
              backgroundColor: c.kit.track,
            ),
          ),
        ]),
      ),
    );
  }
}

/// Under a published group with no weekly schedule (D-3102): its students read «المواعيد يعلنها المعلم» until the
/// teacher sets it; one calm row that opens the package form.
class PkdScheduleNudge extends StatelessWidget {
  const PkdScheduleNudge({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: true,
      label: '${'w27t_desk_nudge'.tr}. ${'w27t_desk_nudge_sub'.tr}',
      excludeSemantics: true,
      child: Material(
        color: c.kit.well,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              child: Row(children: [
                Icon(Icons.event_note_outlined, size: AppIconSize.md, color: c.primary),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text('w27t_desk_nudge'.tr, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                    Text('w27t_desk_nudge_sub'.tr, style: AppType.meta(context)),
                  ]),
                ),
                const SizedBox(width: AppSpace.xs),
                Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textMedium),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

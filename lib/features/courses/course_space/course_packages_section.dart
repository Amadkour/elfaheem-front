// lib/features/courses/course_space/course_packages_section.dart — the student's «الباقات» on the course page (PLAN §2):
// GET /courses/{id}/packages (a visitor reads it too), the AVAILABLE packages only (open, a waiting list, or one I hold
// or asked for), one card each (how it is taught, sessions, the server's real price, seats left) and ONE button that
// opens the package's own page with the booking already started (autoJoin): my details for a package the teacher
// approves first (D-2920), else the existing join / seat hold / payment. No payment code here.
//
// D-2920 pending → payment: while a card says «قيد الانتظار» the section watches `package_request_updated` (EventOrPoll,
// a slow poll only as the fallback); the moment the teacher accepts, the package page opens on the payment by itself.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/live/event_wait.dart' show EventOrPoll;
import 'package:flutter_education_app/utils/live_events.dart' show LiveEvents;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredPackagePage;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show UserText;
import 'package:flutter_education_app/utils/widget/base_page.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// What the booking says when the course cannot be booked right now: null = it can.
String? courseBookingNote(CourseModel c) {
  final closed = c.bookingClosed || c.bookingState == 'closed';
  if (closed) return _t('الحجز مغلق', 'Booking is closed');
  if (c.sellsByPackage && c.bookingState != 'open') return _t('مو متاحة للحجز الحين', 'Not available for booking right now');
  return null;
}

/// Opens the package list of [course] on its own page (the enrol button of a course sold by package leads here).
Future<void> openCoursePackages(BuildContext context, CourseModel course, {String? title}) => Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/course/packages'),
      builder: (_) => CoursePackagesPage(courseId: int.tryParse(course.id) ?? 0, title: title ?? ''),
    ));

class CoursePackagesPage extends StatelessWidget {
  const CoursePackagesPage({super.key, required this.courseId, this.title = '', this.api});

  final int courseId;
  final String title;
  final TeachersApi? api;

  @override
  Widget build(BuildContext context) => BasePage(
        enableFooterWidget: false,
        appBar: AppHeader(title: _t('الباقات', 'Packages')),
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.md),
          children: [
            if (title.isNotEmpty) ...[UserText(title, style: AppType.section(context)), AppSpace.gapMd],
            CoursePackagesSection(courseId: courseId, api: api, heading: false),
          ],
        ),
      );
}

/// The section: loads the course's packages once; draws nothing when there are none (and the course is not sold by
/// package) or while the kill switch is off.
class CoursePackagesSection extends StatefulWidget {
  const CoursePackagesSection({super.key, required this.courseId, this.api, this.heading = true, this.showNote = true, this.onBook});

  /// false: the page already says why booking is shut (its call to action carries the note).
  final bool showNote;

  final int courseId;
  final TeachersApi? api;
  final bool heading;

  /// Default: the package's own page (the existing booking flow).
  final ValueChanged<TeacherPackage>? onBook;

  @override
  State<CoursePackagesSection> createState() => _CoursePackagesSectionState();
}

class _CoursePackagesSectionState extends State<CoursePackagesSection> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  CoursePackagesList? _list;
  bool _loading = true;
  String? _error;

  /// The packages I asked for and the teacher has not answered (D-2920): watched while there is one.
  EventOrPoll? _watch;
  Set<int> _waiting = const {};
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    if (!packagesOff()) unawaited(_load());
  }

  @override
  void dispose() {
    _watch?.stop();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final r = await _api.coursePackages(widget.courseId);
      if (!mounted) return;
      setState(() {
        _list = r;
        _loading = false;
      });
      _afterLoad(r);
    } catch (e) {
      if (quiet) return;
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = teachersErrorText(e);
      });
    }
  }

  void _afterLoad(CoursePackagesList l) {
    final now = {for (final p in l.items) if (p.myEnrollment?.status == 'requested') p.id};
    final accepted = [for (final p in l.items) if (_waiting.contains(p.id) && p.myEnrollment?.status == 'approved') p];
    _waiting = now;
    if (now.isNotEmpty && _watch == null) {
      _watch = EventOrPoll(
        names: const {LiveEvents.packageRequestUpdated},
        match: (e) => '${e.data['course_id'] ?? ''}' == '${widget.courseId}',
        every: const Duration(seconds: 20),
        fallbackEvery: const Duration(minutes: 2),
        poll: () => _load(quiet: true),
      )..start();
    } else if (now.isEmpty && _watch != null) {
      _watch!.stop();
      _watch = null;
    }
    // accepted while I was on this page: straight to the payment (only when this page is the one in front)
    final route = ModalRoute.of(context);
    if (accepted.isNotEmpty && (route == null || route.isCurrent)) {
      showAppNotice('pkr_accepted_notice'.tr);
      unawaited(_book(accepted.first));
    }
  }

  Future<void> _book(TeacherPackage p) async {
    if (widget.onBook != null) return widget.onBook!(p);
    if (_opening) return;
    _opening = true;
    // the page starts the booking itself, except to look at a seat I hold or a request still waiting
    final start = packageRequestState(p) != PackageRequestState.waiting && packageJoinActionable(packageJoinState(p));
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(
          settings: RouteSettings(name: '/packages/${p.id}'), builder: (_) => deferredPackagePage(p.id, autoJoin: start)));
    } finally {
      _opening = false;
    }
    if (mounted) unawaited(_load(quiet: true));
  }

  @override
  Widget build(BuildContext context) {
    if (packagesOff()) return const SizedBox.shrink();
    final l = _list;
    if (l == null) {
      if (_loading) return const AppListSkeleton(items: 2, withAvatar: false);
      return AppCard(child: AppErrorState(message: _error, onRetry: _load));
    }
    if (l.items.isEmpty && !l.sellsByPackage) return const SizedBox.shrink();
    return CoursePackagesView(list: l, heading: widget.heading, showNote: widget.showNote, onBook: _book);
  }
}

/// Plain values: the list and what a tap does (the layout test's subject).
class CoursePackagesView extends StatelessWidget {
  const CoursePackagesView({super.key, required this.list, this.heading = true, this.showNote = true, this.onBook});

  final bool showNote;

  final CoursePackagesList list;
  final bool heading;
  final ValueChanged<TeacherPackage>? onBook;

  /// A package the student can still book (or queue for) now.
  static bool bookable(TeacherPackage p, bool courseClosed) => !courseClosed && (p.state == 'open' || p.state == 'full');

  /// Shown to a student at all: open, full with a waiting list, or one I hold or asked for (D-2920: «الباقات المتاحة»).
  static bool shown(TeacherPackage p) {
    final st = p.myEnrollment?.status;
    if ((p.myEnrollment?.live ?? false) || st == 'requested' || st == 'approved' || st == 'refund_due') return true;
    return p.state == 'open' || (p.state == 'full' && p.overbook == 'waitlist');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final closed = list.courseClosed || list.bookingState == 'closed';
    final items = [for (final p in list.items) if (shown(p)) p];
    final any = items.any((p) => !closed && p.state == 'open');
    final note = closed
        ? _t('الحجز مغلق', 'Booking is closed')
        : (!any && list.bookingState != 'open') || (!any && list.sellsByPackage)
            ? 'pkr_none'.tr
            : null;
    return Column(
      key: const ValueKey('course.packages'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (heading) ...[Text('pkr_packages_title'.tr, style: AppType.section(context)), AppSpace.gapSm],
        if (note != null && showNote) ...[
          Semantics(
            container: true,
            child: Container(
              key: const ValueKey('course.packages.note'),
              padding: const EdgeInsets.all(AppSpace.sm),
              decoration: BoxDecoration(color: c.warning.withValues(alpha: 0.10), borderRadius: AppRadius.cardAll),
              child: Row(children: [
                Icon(closed ? Icons.lock_outline_rounded : Icons.info_outline_rounded, size: AppIconSize.md, color: c.warning),
                AppSpace.gapSm,
                Expanded(child: Text(note, style: AppType.body(context).copyWith(color: c.textDark))),
              ]),
            ),
          ),
          if (items.isNotEmpty) AppSpace.gapSm,
        ],
        for (final p in items) ...[
          CoursePackageCard(package: p, canBook: bookable(p, closed), closed: closed, onBook: onBook == null ? null : () => onBook!(p)),
          AppSpace.gapSm,
        ],
      ],
    );
  }
}

/// One package for a student.
class CoursePackageCard extends StatelessWidget {
  const CoursePackageCard({super.key, required this.package, this.canBook = true, this.closed = false, this.onBook});

  /// The course is closed: no booking button (a package the student already holds still opens).
  final bool closed;

  final TeacherPackage package;
  final bool canBook;
  final VoidCallback? onBook;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = package;
    final mine = p.myEnrollment?.status == 'active';
    final held = p.myEnrollment?.live ?? false;
    final req = packageRequestState(p);
    final waiting = req == PackageRequestState.waiting;
    final full = p.state == 'full' || p.isFull;
    final left = p.seatsLeft;
    final facts = [
      if (p.mode != null) packageModeLabel(p.mode!),
      if (p.mode == 'in_person' && p.place != null) packagePlaceLabel(p.place!, forStudent: true),
      countText(p.sessionsCount, ar1: 'حصة واحدة', ar2: 'حصتان', arFew: '${appNumber(p.sessionsCount)} حصص', arMany: '${appNumber(p.sessionsCount)} حصة', en1: '1 session', en: '${p.sessionsCount} sessions'),
      _t('${appNumber(p.sessionMinutes)} دقيقة', '${p.sessionMinutes} min'),
      if (p.durationWeeks != null) countText(p.durationWeeks!, ar1: 'أسبوع واحد', ar2: 'أسبوعان', arFew: '${appNumber(p.durationWeeks!)} أسابيع', arMany: '${appNumber(p.durationWeeks!)} أسبوعاً', en1: '1 week', en: '${p.durationWeeks} weeks'),
    ].join(' · ');
    final seats = p.isRecorded
        ? null
        : full
            ? _t('مكتملة', 'Full')
            : left == null
                ? null
                : countText(left, ar1: 'متبقٍّ مقعد واحد', ar2: 'متبقٍّ مقعدان', arFew: 'متبقٍّ ${appNumber(left)} مقاعد', arMany: 'متبقٍّ ${appNumber(left)} مقعداً', en1: '1 seat left', en: '$left seats left');
    return AppCard(
      key: ValueKey('course.package.${p.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: UserText(block: false, p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
          if (mine) ...[AppSpace.gapXs, AppStatusBadge(label: _t('مشترك', 'Joined'), tone: AppTone.success)],
        ]),
        if (facts.isNotEmpty) Text(facts, style: AppType.meta(context)),
        // D-2920: where my request stands, on a line of its own (a badge never squeezes the title)
        if (waiting || req == PackageRequestState.approved) ...[
          AppSpace.gapXs,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: waiting
                ? AppStatusBadge(key: ValueKey('course.package.pending.${p.id}'), label: 'pkr_waiting_badge'.tr, tone: AppTone.warning, icon: Icons.hourglass_top_rounded)
                : AppStatusBadge(label: 'pkr_status_approved'.tr, tone: AppTone.success, icon: Icons.check_rounded),
          ),
        ],
        if (waiting || req == PackageRequestState.declined || req == PackageRequestState.ask) ...[
          AppSpace.gapXs,
          Text(
            waiting ? 'pkr_waiting_body'.tr : req == PackageRequestState.declined ? 'pkr_declined_title'.tr : 'pkr_ask_note'.tr,
            style: AppType.meta(context).copyWith(color: waiting ? c.textDark : c.textMedium),
          ),
        ],
        AppSpace.gapSm,
        LayoutBuilder(builder: (context, box) {
          // a narrow card (a phone, large text): the price above, the button the card's full width under it
          final stacked = box.maxWidth < 340;
          final price = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(packagePriceLabel(p.finalPrice, p.currency), style: AppType.figure(context)),
            ),
            if (seats != null) Text(seats, style: AppType.meta(context).copyWith(color: full ? c.warning : c.textMedium)),
          ]);
          final tap = onBook == null ? null : () async => onBook!();
          final Widget? action = waiting
              ? AppButton.secondary(key: ValueKey('course.package.open.${p.id}'), label: _t('عرض', 'View'), expand: stacked, onPressed: tap)
              : req == PackageRequestState.approved
                  ? AppButton.primary(key: ValueKey('course.package.pay.${p.id}'), label: 'pkr_pay_now'.tr, expand: stacked, onPressed: tap)
                  : mine || held
                      ? AppButton.secondary(
                          key: ValueKey('course.package.open.${p.id}'), label: mine ? _t('عرض', 'View') : _t('أكمل الحجز', 'Continue'), expand: stacked, onPressed: tap)
                      : !closed && (req == PackageRequestState.ask || req == PackageRequestState.declined) && !full
                          ? AppButton.primary(
                              key: ValueKey('course.package.ask.${p.id}'),
                              label: (req == PackageRequestState.declined ? 'pkr_ask_again' : 'pkr_ask').tr,
                              expand: stacked,
                              onPressed: !canBook ? null : tap,
                            )
                          : !closed
                              ? AppButton.primary(
                                  key: ValueKey('course.package.book.${p.id}'),
                                  label: full && p.overbook == 'waitlist' ? _t('قائمة الانتظار', 'Waiting list') : full ? _t('عرض', 'View') : _t('احجز', 'Book'),
                                  expand: stacked,
                                  onPressed: !canBook ? null : tap,
                                )
                              : null;
          if (action == null) return price;
          if (stacked) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [price, AppSpace.gapSm, action]);
          return Row(children: [Expanded(child: price), AppSpace.gapSm, action]);
        }),
      ]),
    );
  }
}

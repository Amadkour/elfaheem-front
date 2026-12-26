// lib/features/courses/course_space/course_packages_section.dart — the student's «الباقات» on the course page (PLAN §2):
// GET /courses/{id}/packages (a visitor reads it too), the AVAILABLE packages only (open, a waiting list, or one I hold
// or asked for), one card each (how it is taught, sessions, the server's real price, seats left) and ONE button that
// opens the package's own page with the booking already started (autoJoin): my details for a package the teacher
// approves first (D-2920), else the existing join / seat hold / payment. No payment code here.
//
// D-2920 pending → payment: while a card says «قيد الانتظار» the section watches `package_request_updated` (EventOrPoll,
// a slow poll only as the fallback); the moment the teacher accepts, the package page opens on the payment by itself.
//
// D-2955: the list is read with each package's `offer` (BkPackagesApi), so a card says who it is for (انفرادي /
// جماعي), where (في المركز / في بيتك / بالاتفاق) and how the times go, and the course page learns the cheapest open
// price (`onLoaded`) for its header. A course sold by package with nothing open says «المعلم ما فتح الحجز للحين».
//
// D-2956 round 2: a FULL package stays listed («مكتملة», View); «المعلم ما فتح الحجز» only when no package is published
// and «كل المقاعد محجوزة» when every published one is full. An individual package never offers the waiting list (a
// weekly time can't queue). The list is watched while any of my bookings is live (requested, approved, holding,
// offered, waitlisted), so an acceptance withdrawn, a seat offered or a hold that ran out refresh it by themselves. A
// paused package shows «متوقفة مؤقتاً» and its Pay is off; a closed course still lets an accepted request pay.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/live/event_wait.dart' show EventOrPoll;
import 'package:flutter_education_app/utils/live_events.dart' show LiveEvents;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredPackagePage, loadDeferredShown;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;
import 'package:flutter_education_app/features/parent/pay/pa_book_page.dart' deferred as pa_book;
import 'package:flutter_education_app/features/parent/pay/pa_packages_page.dart' deferred as pa_packages;
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart' show bkPlaceText, bkTimesSummary, bkTypeLabel;
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show UserText, packageScheduleText, packageTakesText;
import 'package:flutter_education_app/utils/widget/base_page.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// A count from four pkb_ keys (`<prefix>_1`, `_2`, `_few`, `_many`; each `{n}`), so the Arabic is the product's own
/// wording (Saudi in Alfaheem) and never a formal string written here (F10).
String pkbCount(int n, String prefix) => countText(n,
    ar1: '${prefix}_1'.tr, ar2: '${prefix}_2'.tr, arFew: '${prefix}_few'.tr, arMany: '${prefix}_many'.tr, en1: '${prefix}_1'.tr, en: '${prefix}_many'.tr);

/// «باقي ٣ مقاعد» on a package card.
String pkbSeatsLeftText(int n) => pkbCount(n, 'pkb_seats_left');

/// The free places of [p] as its cards say them: a group's seats, or how many students a one-to-one teacher still takes.
String pkbPlacesText(TeacherPackage p, int left) => p.offer.isIndividual && left > 0 ? packageTakesText(left) : pkbSeatsLeftText(left);

/// What the booking says when the course cannot be booked right now: null = it can.
String? courseBookingNote(CourseModel c) {
  final closed = c.bookingClosed || c.bookingState == 'closed';
  if (closed) return _t('الحجز مغلق', 'Booking is closed');
  if (c.sellsByPackage && c.bookingState != 'open') return _t('مو متاحة للحجز الحين', 'Not available for booking right now');
  return null;
}

/// The packages a student can book right now (open, the course not closed), cheapest first (D-3105: what «اختر باقة»
/// offers). A full package stays on the page's list, never in the chooser.
List<TeacherPackage> bkOpenPackages(BkCoursePackages l) {
  final closed = l.list.courseClosed || l.list.bookingState == 'closed';
  final open = [for (final p in l.list.items) if (CoursePackagesView.bookable(p, closed) && p.state == 'open') p];
  open.sort((a, b) => a.finalPrice.compareTo(b.finalPrice));
  return open;
}

/// THE way into one package from the course page: its own page, with the booking already started (autoJoin) unless I
/// only look at it (a seat I hold, a request still waiting, a full package). The section's cards and the chooser
/// sheet (D-3105) both open a package through here.
Future<void> openCoursePackage(BuildContext context, TeacherPackage p, {BkCoursePackages? list}) {
  final b = list?.of(p) ?? BkPackage(p);
  final start = packageRequestState(p) != PackageRequestState.waiting && packageJoinActionable(bkJoinState(b));
  return Navigator.of(context).push(MaterialPageRoute<void>(
      settings: RouteSettings(name: '/packages/${p.id}'), builder: (_) => deferredPackagePage(p.id, autoJoin: start, fromCourse: true)));
}

/// Opens the package list of [course] on its own page (the enrol button of a course sold by package leads here).
Future<void> openCoursePackages(BuildContext context, CourseModel course, {String? title}) => Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/course/packages'),
      builder: (_) => CoursePackagesPage(courseId: int.tryParse(course.id) ?? 0, title: title ?? ''),
    ));

/// A parent who tried a package as a guest lands, after signing in, on that course's packages for a linked child
/// (D-2942, D-2958): one child opens straight away, several are asked once, none opens «احجز لابنك» to link one. The
/// booking is the child's; a parent never books on their own account (no 403 students_only).
Future<void> openParentCoursePackages(NavigatorState nav, int courseId, {ApiClient? api}) async {
  List<Map<String, dynamic>> kids = const [];
  try {
    final r = await (api ?? ApiClient()).get('/api/v1/parent/children');
    final l = r is Map ? (r['items'] ?? r['children']) : r;
    kids = [for (final c in l is List ? l : const []) if (c is Map && c['id'] is num) Map<String, dynamic>.from(c)];
  } catch (_) {}
  if (!nav.mounted) return;
  if (kids.isEmpty) {
    if (!await loadDeferredShown('pa_book', pa_book.loadLibrary)) return;
    if (!nav.mounted) return;
    showAppNotice('pkb_parent_no_child'.tr);
    unawaited(nav.push(MaterialPageRoute<void>(settings: const RouteSettings(name: '/parent/book'), builder: (_) => pa_book.ParentBookPage())));
    return;
  }
  var kid = kids.first;
  if (kids.length > 1) {
    final ctx = nav.overlay?.context ?? nav.context;
    if (!ctx.mounted) return;
    final picked = await showAppSheet<Map<String, dynamic>>(ctx, (c) => ParentChildPickSheet(children: kids, onPick: (k) => Navigator.of(c).pop(k)));
    if (picked == null || !nav.mounted) return;
    kid = picked;
  }
  if (!await loadDeferredShown('pa_packages', pa_packages.loadLibrary)) return;
  if (!nav.mounted) return;
  unawaited(nav.push(MaterialPageRoute<void>(
    settings: RouteSettings(name: '/courses/$courseId/packages'),
    builder: (_) => pa_packages.PaCoursePackagesPage(
        courseId: courseId, courseName: _t('الباقات', 'Packages'), childId: (kid['id'] as num).toInt(), childName: '${kid['name'] ?? ''}'),
  )));
}

/// «لمين تحجز؟»: the linked children, one tap each (plain values).
class ParentChildPickSheet extends StatelessWidget {
  const ParentChildPickSheet({super.key, required this.children, required this.onPick});

  final List<Map<String, dynamic>> children;
  final ValueChanged<Map<String, dynamic>> onPick;

  @override
  Widget build(BuildContext context) => AppSheetContent(
        title: 'pkb_parent_pick_child'.tr,
        icon: Icons.family_restroom_rounded,
        children: [
          for (final k in children) ...[
            AppCard(
              key: ValueKey('pkb.parent.child.${k['id']}'),
              onTap: () => onPick(k),
              child: Row(children: [
                Icon(Icons.person_outline_rounded, size: AppIconSize.md, color: context.colors.textMedium),
                AppSpace.gapSm,
                Expanded(child: UserText('${k['name'] ?? ''}', block: false, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context))),
              ]),
            ),
            AppSpace.gapSm,
          ],
        ],
      );
}

class CoursePackagesPage extends StatelessWidget {
  const CoursePackagesPage({super.key, required this.courseId, this.title = '', this.api});

  final int courseId;
  final String title;
  final BkPackagesApi? api;

  @override
  Widget build(BuildContext context) => BasePage(
        enableFooterWidget: false,
        appBar: AppHeader(title: _t('الباقات', 'Packages')),
        // a reading column on a wide window: a package card never stretches across a desktop screen
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.md),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: AppWidth.reading.max),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  if (title.isNotEmpty) ...[UserText(title, style: AppType.section(context)), AppSpace.gapMd],
                  CoursePackagesSection(courseId: courseId, api: api, heading: false),
                ]),
              ),
            ),
          ],
        ),
      );
}

/// The section: loads the course's packages once; draws nothing when there are none (and the course is not sold by
/// package) or while the kill switch is off.
class CoursePackagesSection extends StatefulWidget {
  const CoursePackagesSection({super.key, required this.courseId, this.api, this.heading = true, this.showNote = true, this.onBook, this.onLoaded, this.reload});

  /// Ticks when the page booked something outside this section («اختر باقة»): the list is read again, quietly, so a
  /// card never keeps «احجز» for a package I have just asked for or paid.
  final Listenable? reload;

  /// The list arrived (the course page's header price «من …», D-2955).
  final ValueChanged<BkCoursePackages>? onLoaded;

  /// false: the page already says why booking is shut (its call to action carries the note).
  final bool showNote;

  final int courseId;
  final BkPackagesApi? api;
  final bool heading;

  /// Default: the package's own page (the existing booking flow).
  final ValueChanged<TeacherPackage>? onBook;

  @override
  State<CoursePackagesSection> createState() => _CoursePackagesSectionState();
}

class _CoursePackagesSectionState extends State<CoursePackagesSection> {
  late final BkPackagesApi _api = widget.api ?? BkPackagesApi();
  BkCoursePackages? _list;
  bool _loading = true;
  String? _error;

  /// My live bookings (D-2920, D-2956): watched while there is one, by package id → its last status.
  EventOrPoll? _watch;
  Map<int, String> _live = const {};
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    if (!packagesOff()) unawaited(_load());
    widget.reload?.addListener(_reload);
  }

  void _reload() {
    if (mounted && !packagesOff()) unawaited(_load(quiet: true));
  }

  @override
  void didUpdateWidget(CoursePackagesSection old) {
    super.didUpdateWidget(old);
    if (old.reload != widget.reload) {
      old.reload?.removeListener(_reload);
      widget.reload?.addListener(_reload);
    }
  }

  @override
  void dispose() {
    widget.reload?.removeListener(_reload);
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
      widget.onLoaded?.call(r);
      _afterLoad(r.list);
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
    final was = _live;
    final now = {for (final p in l.items) if (kBkLiveStatuses.contains(p.myEnrollment?.status)) p.id: p.myEnrollment!.status};
    final accepted = [for (final p in l.items) if (was[p.id] == 'requested' && p.myEnrollment?.status == 'approved') p];
    // the teacher said no (a request, or an acceptance withdrawn before I paid)
    final declined = l.items.any((p) => (was[p.id] == 'requested' || was[p.id] == 'approved') && p.myEnrollment?.status == 'declined');
    _live = now;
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
    if (declined && accepted.isEmpty) showAppNotice('pkr_declined_notice'.tr, error: true);
    if (accepted.isNotEmpty && (route == null || route.isCurrent)) {
      showAppNotice('pkr_accepted_notice'.tr);
      unawaited(_book(accepted.first));
    }
  }

  Future<void> _book(TeacherPackage p) async {
    if (widget.onBook != null) return widget.onBook!(p);
    if (_opening) return;
    _opening = true;
    try {
      await openCoursePackage(context, p, list: _list);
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
    if (l.list.items.isEmpty && !l.list.sellsByPackage) return const SizedBox.shrink();
    return CoursePackagesView(list: l.list, offers: l.byId, heading: widget.heading, showNote: widget.showNote, onBook: _book);
  }
}

/// Plain values: the list and what a tap does (the layout test's subject).
class CoursePackagesView extends StatelessWidget {
  const CoursePackagesView({super.key, required this.list, this.heading = true, this.showNote = true, this.onBook, this.offers = const {}});

  final bool showNote;

  /// Each package's offer and my booking's extras by package id (D-2955); a missing one draws the older card.
  final Map<int, BkPackage> offers;

  final CoursePackagesList list;
  final bool heading;
  final ValueChanged<TeacherPackage>? onBook;

  /// A package the student can still book (or queue for, or look at when full) now.
  static bool bookable(TeacherPackage p, bool courseClosed) => !courseClosed && (p.state == 'open' || p.state == 'full');

  /// Published: open or full (a full one stays listed as «مكتملة», D-2956).
  static bool published(TeacherPackage p) => p.state == 'open' || p.state == 'full';

  /// Shown to a student at all: published (open or full), or one I hold or asked for (D-2920: «الباقات المتاحة»).
  static bool shown(TeacherPackage p) {
    final st = p.myEnrollment?.status;
    if ((p.myEnrollment?.live ?? false) || st == 'requested' || st == 'approved' || st == 'refund_due') return true;
    return published(p);
  }

  /// The one note above the list (null = none): booking closed; nothing published yet; every published package full.
  static String? noteFor(CoursePackagesList list) {
    final closed = list.courseClosed || list.bookingState == 'closed';
    if (closed) return _t('الحجز مغلق', 'Booking is closed');
    final pub = [for (final p in list.items) if (published(p)) p];
    if (pub.isEmpty) return list.sellsByPackage ? 'pkb_not_open'.tr : (list.bookingState != 'open' ? 'pkr_none'.tr : null);
    if (!pub.any((p) => p.state == 'open')) return 'pkb_all_full'.tr;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final closed = list.courseClosed || list.bookingState == 'closed';
    final items = [for (final p in list.items) if (shown(p)) p];
    final note = noteFor(list);
    return Column(
      key: const ValueKey('course.packages'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // «اختر باقتك» only over packages to choose from: with none listed the note says it all
        if (heading && items.isNotEmpty) ...[Text('pkr_packages_title'.tr, style: AppType.section(context)), AppSpace.gapSm],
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
        // a gap between the cards only: the page spaces what follows the list
        for (final (i, p) in items.indexed) ...[
          if (i > 0) AppSpace.gapSm,
          CoursePackageCard(package: p, booking: offers[p.id], canBook: bookable(p, closed), closed: closed, onBook: onBook == null ? null : () => onBook!(p)),
        ],
      ],
    );
  }
}

/// One package for a student.
class CoursePackageCard extends StatelessWidget {
  const CoursePackageCard({super.key, required this.package, this.canBook = true, this.closed = false, this.onBook, this.booking});

  /// The offer (type, place, times) and my booking's extras (the decline reason); null = an older server.
  final BkPackage? booking;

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
    final bk = booking ?? BkPackage(p);
    // F19: the server says this package can't be booked now (paused, the course closed, home visits off) and I hold
    // nothing on it: the button is off and one line says why (the package page's packageJoinState says the same)
    final notOpen = bk.bookableFlag == false && !bk.holdsSomething;
    var req = packageRequestState(p);
    // the offer says the teacher approves first although an older field does not (D-2938)
    if (req == null && bk.approves && !mine && !held && p.myEnrollment?.status != 'refund_due') req = PackageRequestState.ask;
    final waiting = req == PackageRequestState.waiting;
    final full = p.state == 'full' || p.isFull;
    final paused = bk.paused;
    // a weekly time can't queue: an individual package that is full is View only (D-2956)
    final waitlist = full && p.overbook == 'waitlist' && !bk.noWaitlist;
    final again = bk.ended != null && req == PackageRequestState.ask;
    final left = p.seatsLeft;
    final reason = req == PackageRequestState.declined ? bk.mine?.declineReason : null;
    final place = bkPlaceText(bk);
    // B1 #6: accepted, and the group filled up meanwhile: no payment now
    final notPayable = req == PackageRequestState.approved && bk.notPayable;
    final book = canBook && !notOpen;
    final times = p.isRecorded ? null : bkTimesSummary(bk, schedule: bk.offer == null || bk.offer!.isGroup ? packageScheduleText(p.schedule, p.sessionsCount) : null);
    final facts = [
      if (p.mode != null) packageModeLabel(p.mode!),
      ?bkTypeLabel(bk),
      if (place != null) place else if (p.mode == 'in_person' && p.place != null) packagePlaceLabel(p.place!, forStudent: true),
      ?times,
      pkbCount(p.sessionsCount, 'pkb_n_sessions'),
      countText(p.sessionMinutes, ar1: 'دقيقة وحدة', ar2: 'دقيقتين', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 min', en: '{n} min'),
      if (p.durationWeeks != null) pkbCount(p.durationWeeks!, 'pkb_n_weeks'),
    ].join(' · ');
    final seats = p.isRecorded
        ? null
        : full
            ? 'pkb_card_full'.tr
            : left == null
                ? null
                : pkbPlacesText(p, left);
    return AppCard(
      key: ValueKey('course.package.${p.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: UserText(block: false, p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
          if (mine) ...[AppSpace.gapXs, AppStatusBadge(label: 'pkb_card_joined'.tr, tone: AppTone.success)],
        ]),
        if (facts.isNotEmpty) Text(facts, style: AppType.meta(context)),
        // D-2920: where my request stands, on a line of its own (a badge never squeezes the title)
        if (waiting || req == PackageRequestState.approved || (paused && (mine || held))) ...[
          AppSpace.gapXs,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: paused
                ? AppStatusBadge(key: ValueKey('course.package.paused.${p.id}'), label: 'pkb_paused'.tr, tone: AppTone.neutral, icon: Icons.pause_circle_outline_rounded)
                : waiting
                    ? AppStatusBadge(key: ValueKey('course.package.pending.${p.id}'), label: 'pkr_waiting_badge'.tr, tone: AppTone.warning, icon: Icons.hourglass_top_rounded)
                    : AppStatusBadge(label: 'pkr_status_approved'.tr, tone: AppTone.success, icon: Icons.check_rounded),
          ),
        ],
        if (waiting || req == PackageRequestState.declined || req == PackageRequestState.ask) ...[
          AppSpace.gapXs,
          Text(
            waiting ? 'pkb_waiting_line'.tr : req == PackageRequestState.declined ? 'pkr_declined_title'.tr : 'pkr_ask_note'.tr,
            style: AppType.meta(context).copyWith(color: waiting ? c.textDark : c.textMedium),
          ),
        ],
        if (notOpen || notPayable) ...[
          AppSpace.gapXs,
          Text((notPayable ? 'pkb_not_payable' : 'pkb_card_not_open').tr,
              key: ValueKey('course.package.${notPayable ? 'not_payable' : 'not_open'}.${p.id}'), style: AppType.meta(context).copyWith(color: c.warning)),
        ],
        // D-2940: the teacher's reason, under the title
        if (reason != null) ...[
          AppSpace.gapXs,
          UserText(reason, key: ValueKey('course.package.reason.${p.id}'), maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textDark)),
        ],
        AppSpace.gapSm,
        LayoutBuilder(builder: (context, box) {
          // a narrow card (a phone, large text): the price above, the button the card's full width under it
          final stacked = box.maxWidth < 340;
          final price = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              // what I owe on an accepted request or a held seat (`price_due`), else the package's price now
              child: Text(packagePriceLabel(bk.shownPrice, p.currency), key: ValueKey('course.package.price.${p.id}'), style: AppType.figure(context)),
            ),
            if (seats != null) Text(seats, style: AppType.meta(context).copyWith(color: full ? c.warning : c.textMedium)),
          ]);
          final tap = onBook == null ? null : () async => onBook!();
          final Widget? action = waiting
              ? AppButton.secondary(key: ValueKey('course.package.open.${p.id}'), label: 'pkb_card_view'.tr, expand: stacked, onPressed: tap)
              : req == PackageRequestState.approved
                  // an accepted request pays on a closed course too, never on a paused package or a full group
                  ? AppButton.primary(key: ValueKey('course.package.pay.${p.id}'), label: 'pkb_pay_now'.tr, expand: stacked, onPressed: paused || notPayable ? null : tap)
                  : mine || held
                      ? (mine || p.myEnrollment?.status == 'waitlisted'
                          ? AppButton.secondary(key: ValueKey('course.package.open.${p.id}'), label: 'pkb_card_view'.tr, expand: stacked, onPressed: tap)
                          // a seat held for my payment: finish paying
                          : AppButton.primary(key: ValueKey('course.package.hold.${p.id}'), label: 'pkb_continue_pay'.tr, expand: stacked, onPressed: paused || bk.notPayable ? null : tap))
                      : !closed && (req == PackageRequestState.ask || req == PackageRequestState.declined) && !full
                          ? AppButton.primary(
                              key: ValueKey('course.package.ask.${p.id}'),
                              label: (req == PackageRequestState.declined || again ? 'pkr_ask_again' : 'pkr_ask').tr,
                              expand: stacked,
                              onPressed: !book ? null : tap,
                            )
                          : closed
                              ? null
                              // F10: a full package without a waiting list is looked at, not booked: the quiet button
                              : full && !waitlist
                                  ? AppButton.secondary(
                                      key: ValueKey('course.package.open.${p.id}'), label: 'pkb_card_view'.tr, expand: stacked, onPressed: !book ? null : tap)
                                  : AppButton.primary(
                                      key: ValueKey('course.package.book.${p.id}'),
                                      // a recorded package is joined, not booked (F09)
                                      label: (waitlist ? 'pkb_card_waitlist' : p.isRecorded ? 'pkb_card_join' : 'pkb_card_book').tr,
                                      expand: stacked,
                                      onPressed: !book ? null : tap,
                                    );
          if (action == null) return price;
          if (stacked) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [price, AppSpace.gapSm, action]);
          return Row(children: [Expanded(child: price), AppSpace.gapSm, action]);
        }),
      ]),
    );
  }
}

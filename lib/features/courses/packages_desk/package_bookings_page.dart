// lib/features/courses/packages_desk/package_bookings_page.dart — the students who booked a course's packages
// (D-2961), pushed from the course page's «الباقات» block: filter chips with the server's counts, one card per booking
// (BookingRequestCard), Accept / Decline on a waiting request (Accept on an individual booking with times opens
// BookingAcceptTimesSheet: the teacher may confirm other times, D-2936), «سحب القبول» on an unpaid acceptance only,
// no Accept (and the reason) while the package or the course cannot take the student, paging with «عرض المزيد». It follows `package_request_updated` of its course (EventOrPoll, a slow poll only as the fallback),
// so a student's new request shows up while the page is open.
//
//   PackageBookingsController   the filter, the pages, the counts and the answers
//   PackageBookingsPage         the pushed page
//   PackageBookingsList         what the page draws (plain controller; the layout tests pump it)
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/packages_desk/booking_accept_times_sheet.dart';
import 'package:flutter_education_app/features/courses/packages_desk/booking_request_card.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_api.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/courses/seats/seat_inbox.dart' show SeatReasonBody, seatDeclineReasons;
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// The text of a failed answer: the request was answered meanwhile, the time is held by another student, or the
/// server's own message.
String pkdDecideErrorText(Object e) {
  final x = ApiException.from(e);
  return switch (x.code) {
    'request_closed' => 'pkd_err_request_closed'.tr,
    // the times the server names, when it does: «الموعد الأحد ٤:٠٠ م صار محجوز لطالب ثاني»
    'time_taken' => switch (pkdTakenTimes(x.detail['taken'])) {
        final l when l.isNotEmpty => 'pkd_r2_time_taken_at'.tr.replaceAll('{times}', l.map((t) => t.label).join('، ')),
        _ => 'pkd_err_time_taken'.tr,
      },
    'times_invalid' => 'pkd_times_invalid'.tr,
    'times_required' => 'pkd_times_invalid'.tr,
    'package_full' => 'pkd_err_full'.tr,
    _ => apiErrorText(x),
  };
}

class PackageBookingsController extends ChangeNotifier {
  PackageBookingsController({required this.courseId, this.packageId, String status = 'open', PackagesDeskApi? api})
      : status = kPkdFilters.contains(status) || status == 'all' ? status : 'open',
        _api = api ?? PackagesDeskApi();

  final int courseId;
  final PackagesDeskApi _api;

  /// One package's bookings; null = every package of the course.
  int? packageId;
  String status;

  List<PkdBooking> items = const [];
  int total = 0;
  PkdCounts counts = const PkdCounts();
  bool loaded = false, loading = false, loadingMore = false;
  Object? error;

  /// The course's desk, read only when the server's rows do not say whether a request can be accepted (an older
  /// server without `can_accept`): the packages' states and the course's switch decide then.
  PackagesDesk? desk;

  /// The bookings being answered right now.
  final Set<int> busy = {};

  /// «راسل الطالب» is offered: the chat is on (kill switch `chat`) and the server has the route (a 404 hides it).
  bool chatOn = !AppConfig.disableList.contains('chat');

  /// Opens (or finds) the chat with [b]'s student; resolves to the person to open it with, null = not now.
  Future<int?> chatWith(PkdBooking b) async {
    if (!chatOn || !busy.add(b.enrollmentId)) return null;
    _tell();
    int? peer;
    try {
      final r = await _api.chat(b.packageId, b.enrollmentId);
      peer = r.peerId ?? b.studentId;
    } catch (e) {
      final x = ApiException.from(e);
      if (x.statusCode == 404) {
        chatOn = false; // an older server: no such route
      } else {
        showAppNotice(apiErrorText(x), error: true);
      }
    }
    busy.remove(b.enrollmentId);
    _tell();
    return peer;
  }
  bool _disposed = false;
  int _gen = 0;

  bool get hasMore => items.length < total;

  /// Reloads the first page of the filter ([quiet]: the list stays on screen meanwhile).
  Future<void> load({bool quiet = false}) async {
    final gen = ++_gen;
    loading = true;
    if (!quiet) error = null;
    _tell();
    try {
      final r = await _api.bookings(courseId, status: status, packageId: packageId);
      if (gen != _gen) return;
      items = pkdOrdered(r.items);
      total = r.total;
      counts = r.counts;
      loaded = true;
      error = null;
      if ((desk == null || !quiet) && items.any((b) => b.waiting && b.canAccept == null)) await _loadDesk(gen);
    } catch (e) {
      if (gen != _gen) return;
      error = e;
    }
    loading = false;
    _tell();
  }

  Future<void> more() async {
    if (loadingMore || !hasMore) return;
    final gen = _gen;
    loadingMore = true;
    _tell();
    try {
      final r = await _api.bookings(courseId, status: status, packageId: packageId, skip: items.length);
      if (gen == _gen) {
        final seen = {for (final b in items) b.enrollmentId};
        items = pkdOrdered([...items, for (final b in r.items) if (!seen.contains(b.enrollmentId)) b]);
        total = r.total;
        counts = r.counts;
      }
    } catch (e) {
      showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    }
    loadingMore = false;
    _tell();
  }

  void setStatus(String s) {
    if (s == status) return;
    status = s;
    items = const [];
    loaded = false;
    unawaited(load());
  }

  void clearPackage() {
    if (packageId == null) return;
    packageId = null;
    items = const [];
    loaded = false;
    unawaited(load());
  }

  Future<void> _loadDesk(int gen) async {
    try {
      final d = await _api.desk(courseId);
      if (gen == _gen) desk = d;
    } catch (_) {} // the server answers a blocked accept itself then
  }

  /// Why [b] cannot be accepted now (a code for [pkdAcceptBlockText]); null = it can.
  String? acceptBlock(PkdBooking b) {
    if (!b.waiting) return null;
    final d = desk;
    return pkdAcceptBlock(b, package: d?.packages.where((p) => p.id == b.packageId).firstOrNull, courseClosed: d?.bookingClosed ?? false);
  }

  /// The package's offer (time mode, free slots) for the accept sheet.
  Future<({String? timeMode, List<PkdTime> free})> offerOf(int packageId) async {
    final r = await _api.package(packageId);
    return (
      timeMode: r.offer.timeMode,
      free: [for (final t in r.offer.timeSlots) if (!t.taken) PkdTime(t.day, t.start)],
    );
  }

  /// Accept or decline / withdraw. Resolves to the text of a refusal (null = done); always reloads, so the list and
  /// the counts are the server's. [times]: the teacher confirms other weekly times on accept (D-2936).
  Future<String?> tryDecide(PkdBooking b, {required bool accept, String? reason, List<PkdTime>? times}) async {
    if (!busy.add(b.enrollmentId)) return null;
    _tell();
    String? failed;
    try {
      await _api.decide(b.packageId, b.enrollmentId, accept: accept, reason: reason, times: times);
      showAppNotice(accept ? 'pkd_accepted_done'.tr : (b.waiting ? 'pkd_declined_done'.tr : 'pkd_withdrawn_done'.tr));
    } catch (e) {
      failed = pkdDecideErrorText(e);
    }
    busy.remove(b.enrollmentId);
    await load(quiet: true);
    return failed;
  }

  /// [tryDecide] with the refusal as a notice.
  Future<bool> decide(PkdBooking b, {required bool accept, String? reason, List<PkdTime>? times}) async {
    final failed = await tryDecide(b, accept: accept, reason: reason, times: times);
    if (failed != null) showAppNotice(failed, error: true);
    return failed == null;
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

/// Opens the bookings page; resolves when it closes (the desk reloads then).
Future<void> openPackageBookings(BuildContext context, int courseId, {int? packageId, String? packageTitle, String status = 'open', PackagesDeskApi? api}) =>
    Navigator.of(context).push<void>(MaterialPageRoute(
      settings: RouteSettings(name: '/teacher/courses/$courseId/bookings'),
      builder: (_) => PackageBookingsPage(courseId: courseId, packageId: packageId, packageTitle: packageTitle, status: status, api: api),
    ));

class PackageBookingsPage extends StatefulWidget {
  const PackageBookingsPage({super.key, required this.courseId, this.packageId, this.packageTitle, this.status = 'open', this.api});

  final int courseId;
  final int? packageId;
  final String? packageTitle;
  final String status;
  final PackagesDeskApi? api;

  @override
  State<PackageBookingsPage> createState() => _PackageBookingsPageState();
}

class _PackageBookingsPageState extends State<PackageBookingsPage> {
  late final PackageBookingsController _c =
      PackageBookingsController(courseId: widget.courseId, packageId: widget.packageId, status: widget.status, api: widget.api);
  EventOrPoll? _watch;

  @override
  void initState() {
    super.initState();
    unawaited(_c.load());
    _watch = EventOrPoll(
      names: const {LiveEvents.packageRequestUpdated},
      match: (e) => '${e.data['course_id'] ?? ''}' == '${widget.courseId}',
      every: const Duration(seconds: 30),
      fallbackEvery: const Duration(minutes: 5),
      poll: () => _c.load(quiet: true),
    )..start();
  }

  @override
  void dispose() {
    _watch?.stop();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) => BasePage(
        appBar: AppHeader(
          title: 'pkd_bookings_title'.tr,
          subtitle: _c.packageId != null && (widget.packageTitle ?? '').isNotEmpty ? widget.packageTitle : null,
        ),
        width: AppWidth.reading,
        child: RefreshIndicator(
          onRefresh: () => _c.load(quiet: true),
          // the shell's bottom bar floats over the page: the last card's buttons scroll clear of it
          child: ListView(
              padding: EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.md + MediaQuery.paddingOf(context).bottom),
              children: [PackageBookingsList(controller: _c)]),
        ),
      ),
    );
  }
}

/// The filters and the list (inside the page's scroll).
class PackageBookingsList extends StatelessWidget {
  const PackageBookingsList({super.key, required this.controller, this.now});

  final PackageBookingsController controller;

  /// The clock of "x ago" (tests pin it).
  final DateTime? now;

  /// Accept: one tap, or (an individual booking with weekly times) the sheet where the teacher confirms them.
  Future<void> _accept(BuildContext context, PkdBooking b) async {
    if (!b.confirmsTimesWith(controller.desk?.packages.where((p) => p.id == b.packageId).firstOrNull)) {
      if (!await _clashOk(context, b)) return;
      await controller.decide(b, accept: true);
      return;
    }
    ({String? timeMode, List<PkdTime> free}) offer;
    try {
      offer = await controller.offerOf(b.packageId);
    } catch (e) {
      showAppNotice(apiErrorText(ApiException.from(e)), error: true);
      return;
    }
    final mode = offer.timeMode ?? b.timeMode;
    if (mode != 'slots' && mode != 'agreed') {
      if (!context.mounted || !await _clashOk(context, b)) return;
      await controller.decide(b, accept: true);
      return;
    }
    if (!context.mounted) return;
    await showBookingAcceptTimes(context,
        booking: b, timeMode: mode!, freeSlots: offer.free, onSubmit: (times) => controller.tryDecide(b, accept: true, times: times));
  }

  /// A request whose times clash with another booking: the teacher confirms before a one-tap accept.
  Future<bool> _clashOk(BuildContext context, PkdBooking b) async {
    if (!b.clashes) return true;
    return await appConfirm(context, message: pkdClashText(b), confirmLabel: 'pkd_accept'.tr) == true;
  }

  Future<void> _chat(BuildContext context, PkdBooking b) async {
    final nav = Navigator.of(context);
    final peer = await controller.chatWith(b);
    if (peer == null) return;
    await nav.pushNamed('/chat', arguments: {'peer_id': peer, 'course_id': controller.courseId});
  }

  Future<void> _decline(BuildContext context, PkdBooking b) async {
    final reason = await showAppSheet<String>(
        context,
        (_) => SeatReasonBody(
              title: b.waiting ? 'pkd_decline_title'.tr : 'pkd_withdraw_title'.tr,
              confirmLabel: b.waiting ? 'pkd_decline'.tr : 'pkd_withdraw'.tr,
              studentName: b.studentName,
              quickReasons: b.waiting ? seatDeclineReasons() : const [],
            ));
    if (reason == null) return; // closed without an answer
    await controller.decide(b, accept: false, reason: reason);
  }

  @override
  Widget build(BuildContext context) {
    final p = controller;
    final c = context.colors;
    return ListenableBuilder(
      listenable: p,
      builder: (context, _) {
        final counts = p.counts;
        final filters = [for (final f in kPkdFilters) if (kPkdCoreFilters.contains(f) || f == p.status || counts.of(f) > 0) f];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (p.packageId != null) ...[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppChoiceChip(
              key: const ValueKey('pkd.filter.all_packages'),
              label: 'pkd_all_packages'.tr,
              icon: Icons.close_rounded,
              onTap: p.clearPackage,
            ),
          ),
          const SizedBox(height: AppSpace.xs),
        ],
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final f in filters)
            AppChoiceChip(
              key: ValueKey('pkd.filter.$f'),
              label: pkdFilterLabel(f),
              selected: p.status == f,
              count: p.loaded && counts.of(f) > 0 ? counts.of(f) : null,
              onTap: () => p.setStatus(f),
            ),
        ]),
        const SizedBox(height: AppSpace.md),
        if (!p.loaded && p.error != null)
          AppErrorState(message: apiErrorText(ApiException.from(p.error!)), onRetry: p.load)
        else if (!p.loaded)
          const AppListSkeleton(items: 3, padding: EdgeInsets.zero)
        else if (p.items.isEmpty)
          AppEmpty(
            key: const ValueKey('pkd.bookings.empty'),
            icon: p.status == 'requested' ? Icons.task_alt_rounded : Icons.groups_outlined,
            title: p.status == 'requested' ? 'pkd_empty_requested'.tr : 'pkd_empty'.tr,
          )
        else ...[
          for (final b in p.items) ...[
            BookingRequestCard(
              booking: b,
              busy: p.busy.contains(b.enrollmentId),
              showPackage: p.packageId == null,
              courseId: p.courseId,
              now: now,
              acceptBlocked: p.acceptBlock(b),
              onAccept: () => _accept(context, b),
              onDecline: () => _decline(context, b),
              onWithdraw: () => _decline(context, b),
              onChat: p.chatOn ? () => _chat(context, b) : null,
            ),
            const SizedBox(height: AppSpace.sm),
          ],
          if (p.hasMore)
            Center(
              child: AppButton.ghost(
                key: const ValueKey('pkd.bookings.more'),
                label: 'pkd_show_more'.tr,
                busy: p.loadingMore,
                onPressed: p.loadingMore ? null : p.more,
              ),
            )
          else if (p.items.length > 3)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: Text('pkd_end_of_list'.tr, textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ),
        ],
      ]);
      },
    );
  }
}

/// A package notification / the «طلبات حجز» attention item opened by the teacher (D-2962): the course's bookings page,
/// on [packageId] when the notice names one. The package's course is asked when only the package is known; no
/// course at all → the notifications list.
Future<void> openPackageBookingsLink(NavigatorState nav,
    {int? courseId, int? packageId, String? packageTitle, String status = 'open', PackagesDeskApi? api}) async {
  final a = api ?? PackagesDeskApi();
  var cid = courseId;
  if (cid == null && packageId != null) {
    try {
      cid = (await a.package(packageId)).courseId;
    } catch (_) {} // the list then
  }
  if (cid == null) {
    await nav.pushNamed('/notifications');
    return;
  }
  final course = cid;
  await nav.push<void>(MaterialPageRoute(
    settings: RouteSettings(name: '/teacher/courses/$course/bookings'),
    builder: (_) => PackageBookingsPage(courseId: course, packageId: packageId, packageTitle: packageTitle, status: status, api: a),
  ));
}

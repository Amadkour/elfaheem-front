// lib/features/parent/pay/pa_packages_page.dart — «حجوزات المعلمين»: a parent, a child and a teacher's package (D-2965).
//
//   PaPackagesPage        one child's bookings (GET /parent/children/{id}/packages): what waits for the parent first
//                         («ادفع الحين»), then the teacher's answers; any open booking can be cancelled (a paid one
//                         with its own warning: no automatic refund) and its contact edited. The child switcher
//                         moves to another child in place. A child no longer linked gets the calm state.
//                         Live: package_request_updated for this child in EVERY status, for as long as the page is
//                         open (EventOrPoll; a slow poll as the fallback, slower when nothing waits).
//   PaCoursePackagesPage  one course's packages as this child would book them (GET /courses/{id}/packages?student_id=)
//   PaPackageBookPage     the booking steps, one primary button each: the times (an individual package whose times
//                         the child picks or proposes; nothing is prefilled, Next waits for every weekly time) → who
//                         the teacher calls (name + phone; at home also the address, landmark and notes; the last
//                         request's contact prefills it after a decline) → confirm → the request is sent, or the
//                         payment page opens (openPointsPaymentPage), or the seat is booked (free). A group or an
//                         individual `fixed` package has no times step: its times are said read only (D-3101).
// The booking is the child's; the parent pays (D-2942). Every call carries `student_id`.
// Fix round 2: «ادفع الحين» first says the amount the checkout charges (price_due) and posts `intent: 'pay'`; a
// request the teacher answered meanwhile (409 request_closed) reloads and says «المعلم اعتذر: السبب»; asking again
// after a decline or an expiry is its own button, opening the course's packages for this child.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/live/event_wait.dart' show EventOrPoll;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact;
import 'package:flutter_education_app/features/payments/points/points_card_checkout.dart' show openPointsPaymentPage;
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show PackageEnrollResult;
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceWeekOrder;
import 'package:flutter_education_app/utils/live_events.dart' show LiveEvents;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import '../pa_kit.dart';
import '../parent_link_providers.dart';
import 'pa_book_page.dart' show ParentBookPage;
import 'pa_package_card.dart';
import 'pa_packages_api.dart';

/// After an enrol answer: the payment page when there is one, a word for the rest. True when something changed.
Future<bool> paAfterEnroll(BuildContext context, PackageEnrollResult r) async {
  if (r.needsPayment) {
    await openPointsPaymentPage(context, r.checkoutUrl);
    return true;
  }
  if (r.requested) {
    showAppNotice('pkp_sent'.tr);
  } else if (r.waitlisted) {
    showAppNotice('pkp_st_waitlisted'.tr);
  } else if (r.status == 'active') {
    showAppNotice('pkp_st_active'.tr);
  }
  return true;
}

/// Asks before paying, with the amount the checkout charges. A free seat has nothing to confirm.
Future<bool> paConfirmPay(BuildContext context, {required String title, required double amount, required String currency, required String childName}) {
  if (amount <= 0) return Future.value(true);
  return appConfirm(
    context,
    message: paFmt(childName.trim().isEmpty ? 'pkp_pay_confirm_plain' : 'pkp_pay_confirm', {
      'amount': paPackagePrice(amount, currency),
      'title': title,
      'name': childName.trim(),
    }),
    confirmLabel: 'pkp_pay_now'.tr,
  );
}

/// Why a payment was refused because the request is no longer open (read after the reload): the teacher's reason
/// when he declined, else a plain "it changed".
String paRequestClosedText(String? status, String? reason) {
  if (status == 'declined') return reason == null ? 'pkp_st_declined'.tr : paFmt('pkp_st_declined_reason', {'reason': reason});
  return 'pkp_err_request_closed'.tr;
}

/// The linked children as switcher chips (the page's own list when no dashboard is above it).
List<PaKid> _kidsOf(ParentLinkProvider? p) => [
      for (final c in p?.children ?? const <Map<String, dynamic>>[])
        if (c['id'] is num) PaKid(id: (c['id'] as num).toInt(), name: '${c['name'] ?? ''}', grade: '${c['grade_name'] ?? ''}'),
    ];

/// Reads the parent's children from the dashboard's provider, or loads them itself (a page opened from a notice).
mixin _OwnChildren<T extends StatefulWidget> on State<T> {
  ParentLinkProvider? own;

  void ensureChildren() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        context.read<ParentLinkProvider>().ensureLoaded();
      } on ProviderNotFoundException {
        setState(() => own = ParentLinkProvider()..loadAll());
      }
    });
  }

  ParentLinkProvider? watchChildren(BuildContext context) {
    try {
      return context.watch<ParentLinkProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  Widget withOwn(Widget Function(BuildContext) build) {
    final o = own;
    return o == null ? Builder(builder: build) : ChangeNotifierProvider.value(value: o, child: Builder(builder: build));
  }

  @override
  void dispose() {
    own?.dispose();
    super.dispose();
  }
}

/// "Pick 3 weekly times", the noun after its count.
String _pickTimesText(int n) => countText(n,
    ar1: 'اختر موعد واحد بالأسبوع', ar2: 'اختر موعدين بالأسبوع', arFew: 'اختر {n} مواعيد بالأسبوع', arMany: 'اختر {n} موعد بالأسبوع',
    en1: 'Pick 1 weekly time', en: 'Pick {n} weekly times');

/// One child's «حجوزات المعلمين».
class PaPackagesPage extends StatefulWidget {
  const PaPackagesPage({super.key, this.childId, this.api});

  /// Null = the first linked child.
  final int? childId;
  final PaPackagesApi? api;

  @override
  State<PaPackagesPage> createState() => _PaPackagesPageState();
}

class _PaPackagesPageState extends State<PaPackagesPage> with _OwnChildren {
  late final PaPackagesApi _api = widget.api ?? PaPackagesApi();
  int? _child;
  PaChildBookings? _data;
  String? _error;
  bool _loading = false;
  EventOrPoll? _watch;

  /// The picked child's name (the pay confirmation and the course page say it).
  String _childName = '';

  @override
  void initState() {
    super.initState();
    _child = widget.childId;
    ensureChildren();
    if (_child != null) _load();
  }

  @override
  void dispose() {
    _watch?.stop();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    final id = _child;
    if (id == null) return;
    if (!quiet) setState(() => _loading = true);
    try {
      final r = await _api.childPackages(id);
      if (!mounted || id != _child) return;
      setState(() {
        _data = r;
        _error = null;
      });
      _rewatch(r);
    } catch (e) {
      if (mounted && id == _child) setState(() => _error = paPackagesErrorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Whether the watch runs at the quick pace (something waits for the teacher or the parent).
  bool? _watchQuick;

  /// Watches this child's bookings for as long as the page is open: every `package_request_updated` (requested,
  /// approved, declined, pending_payment, offered, waitlisted, active, cancelled, expired) reloads the list; the
  /// fallback poll is quick while something waits and slow otherwise.
  void _rewatch(PaChildBookings r) {
    final quick = r.items.any((b) => const {'requested', 'approved', 'pending_payment', 'offered', 'waitlisted'}.contains(b.status));
    if (_child == null || (_watch != null && _watchQuick == quick)) return;
    _watch?.stop();
    _watchQuick = quick;
    _watch = EventOrPoll(
      names: const {LiveEvents.packageRequestUpdated},
      match: (e) => '${e.data['student_id'] ?? ''}' == '$_child',
      every: quick ? const Duration(seconds: 30) : const Duration(minutes: 2),
      fallbackEvery: quick ? const Duration(minutes: 3) : const Duration(minutes: 10),
      poll: () => _load(quiet: true),
    )..start();
  }

  void _pick(int? id) {
    if (id == null || id == _child) return;
    PaKids.maybeOf(context, listen: false)?.select(id);
    _watch?.stop();
    _watch = null;
    _watchQuick = null;
    setState(() {
      _child = id;
      _data = null;
      _error = null;
    });
    _load();
  }

  Future<void> _pay(PaChildBooking b) async {
    final id = _child;
    if (id == null) return;
    final ok = await paConfirmPay(context, title: b.package.title, amount: b.amount, currency: b.package.currency, childName: _childName);
    if (!ok || !mounted) return;
    var closed = false;
    try {
      final r = await _api.enroll(b.package.id, id, pay: true);
      if (!mounted) return;
      await paAfterEnroll(context, r);
    } catch (e) {
      if (e is ApiException && e.code == 'request_closed') {
        closed = true;
      } else {
        showAppNotice(paPackagesErrorText(e), error: true);
      }
    }
    if (!mounted) return;
    await _load(quiet: true);
    if (closed && mounted) {
      final now = _data?.items.where((x) => x.enrollmentId == b.enrollmentId).firstOrNull;
      showAppNotice(paRequestClosedText(now?.status, now?.declineReason), error: true);
    }
  }

  /// Asks for the package again: the course's packages for this child, the declined one among them.
  Future<void> _askAgain(PaChildBooking b) async {
    final id = _child;
    final course = b.courseId;
    if (id == null || course == null) return;
    await paPush<void>(context, PaCoursePackagesPage(courseId: course, courseName: b.courseName, childId: id, childName: _childName, api: _api));
    if (mounted) await _load(quiet: true);
  }

  Future<void> _cancel(PaChildBooking b) async {
    final id = _child;
    if (id == null) return;
    // a paid booking says plainly that nothing comes back by itself (D-2940)
    final ok = await appConfirm(
      context,
      message: (b.status == 'active' ? 'pkp_cancel_paid_confirm' : 'pkp_cancel_confirm').tr,
      danger: true,
      confirmLabel: paCancelLabel(b.status),
      cancelLabel: 'ds_back'.tr,
    );
    if (!ok || !mounted) return;
    try {
      await _api.leave(b.package.id, id);
      showAppNotice('pkp_cancelled_notice'.tr);
    } catch (e) {
      showAppNotice(paPackagesErrorText(e), error: true);
    }
    if (mounted) await _load(quiet: true);
  }

  Future<void> _editContact(PaChildBooking b) async {
    final id = _child;
    if (id == null) return;
    final saved = await showAppSheet<bool>(
      context,
      (_) => paRole(PaContactSheet(
        contact: b.contact,
        home: b.package.shape.place == 'home',
        onSave: (c) => _api.updateContact(b.package.id, id, c),
      )),
    );
    if (saved == true && mounted) await _load(quiet: true);
  }

  void _book() => paPush<void>(context, ParentBookPage(childId: _child)).then((_) {
        if (mounted) _load(quiet: true);
      });

  @override
  Widget build(BuildContext context) => paRole(withOwn(_build));

  Widget _build(BuildContext context) {
    final p = watchChildren(context);
    final kids = _kidsOf(p);
    if (_child == null && kids.isNotEmpty) {
      _child = kids.first.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
    final kid = kids.where((k) => k.id == _child).firstOrNull;
    _childName = kid?.name ?? '';
    final shared = PaKids.maybeOf(context);
    return BasePage(
      appBar: ScreenAppBar(title: 'pkp_title'.tr, actions: paBarTools(context), onRefresh: _load),
      child: Column(children: [
        PaSwitcherBand(showAll: false, selectedId: _child, kids: shared == null || shared.kids.isEmpty ? kids : null, onSelect: _pick),
        Expanded(
          child: PaPackagesView(
            childId: _child ?? 0,
            childName: kid?.name ?? '',
            data: _data,
            loading: _loading || (_data == null && _error == null),
            error: _error,
            onRetry: _load,
            onRefresh: _load,
            onPay: _pay,
            onCancel: _cancel,
            onEditContact: _editContact,
            onAskAgain: _askAgain,
            onBook: _book,
          ),
        ),
      ]),
    );
  }
}

/// The list with plain values (the page above passes them; the layout tests too).
class PaPackagesView extends StatelessWidget {
  const PaPackagesView({
    super.key,
    required this.childId,
    required this.childName,
    required this.data,
    this.loading = false,
    this.error,
    this.onRetry,
    this.onRefresh,
    this.onPay,
    this.onCancel,
    this.onEditContact,
    this.onAskAgain,
    this.onBook,
  });

  final int childId;
  final String childName;
  final PaChildBookings? data;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry, onBook;
  final Future<void> Function()? onRefresh;
  final Future<void> Function(PaChildBooking b)? onPay, onCancel, onEditContact, onAskAgain;

  @override
  Widget build(BuildContext context) {
    final d = data;
    final first = childName.trim().split(RegExp(r'\s+')).first;
    final toPay = d?.count({'approved', 'pending_payment', 'offered'}) ?? 0;
    final waiting = d?.count({'requested', 'waitlisted'}) ?? 0;
    final booked = d?.count({'active'}) ?? 0;
    final hero = PaHero(
      kicker: childName.isEmpty ? 'pkp_title'.tr : paFmt('pkp_kicker', {'name': childName}),
      plainKicker: true,
      title: d == null || d.unlinked
          ? 'pkp_title'.tr
          : d.items.isEmpty
              ? 'pkp_hero_empty'.tr
              : toPay > 0
                  ? paFmt('pkp_hero_to_pay', {'n': appNumber(toPay)})
                  : countText(d.items.length,
                      ar1: 'حجز واحد مع المعلمين', ar2: 'حجزين مع المعلمين', arFew: '{n} حجوزات مع المعلمين', arMany: '{n} حجز مع المعلمين',
                      en1: '1 booking with teachers', en: '{n} bookings with teachers'),
      subtitle: first.isEmpty ? 'pkp_hero_sub'.tr : paFmt('pkp_hero_sub_name', {'name': first}),
      leading: childId == 0 ? null : PaKidAvatar(id: childId, name: childName, size: AppHero.leadingSize(paWide(context))),
      stats: d == null || d.unlinked || d.items.isEmpty
          ? const []
          : [
              PaHeroStat(valueFirst: true, label: 'pkp_stat_to_pay'.tr, value: appNumber(toPay)),
              PaHeroStat(valueFirst: true, label: 'pkp_stat_waiting'.tr, value: appNumber(waiting)),
              PaHeroStat(valueFirst: true, label: 'pkp_stat_booked'.tr, value: appNumber(booked)),
            ],
    );
    final Widget body;
    if (d == null && error != null) {
      body = AppCard(child: AppErrorState(message: error, onRetry: onRetry));
    } else if (d == null || (loading && d.items.isEmpty && !d.unlinked)) {
      body = const AppListSkeleton(items: 3, padding: EdgeInsets.zero);
    } else if (d.unlinked) {
      body = AppCard(
        child: AppEmpty(
          key: const ValueKey('pkp.unlinked'),
          icon: Icons.link_off_rounded,
          title: 'pkp_unlinked_title'.tr,
          message: 'pkp_unlinked_body'.tr,
        ),
      );
    } else if (d.items.isEmpty) {
      body = AppCard(
        child: AppEmpty(
          key: const ValueKey('pkp.empty'),
          icon: Icons.event_available_rounded,
          title: 'pkp_empty_title'.tr,
          message: 'pkp_empty_body'.tr,
          actionLabel: onBook == null ? null : 'pkp_book_teacher'.tr,
          onAction: onBook,
        ),
      );
    } else {
      final cards = [
        for (final b in d.items)
          PaPackageCard(
            booking: b,
            onPay: onPay == null ? null : () => onPay!(b),
            onCancel: onCancel == null ? null : () => onCancel!(b),
            onEditContact: onEditContact == null ? null : () => onEditContact!(b),
            onAskAgain: onAskAgain == null ? null : () => onAskAgain!(b),
          ),
      ];
      body = PaStack(children: [
        if (paWide(context)) PaGrid(columns: 2, stretch: false, children: cards) else ...cards,
        if (onBook != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PaTextLink(key: const ValueKey('pkp.book_more'), label: 'pkp_book_another'.tr, onTap: onBook!),
          ),
      ]);
    }
    return PaHeroPage(onRefresh: onRefresh, hero: hero, body: body);
  }
}

/// One course's packages as the child would book them.
class PaCoursePackagesPage extends StatefulWidget {
  const PaCoursePackagesPage({super.key, required this.courseId, required this.courseName, required this.childId, required this.childName, this.api});

  final int courseId, childId;
  final String courseName, childName;
  final PaPackagesApi? api;

  @override
  State<PaCoursePackagesPage> createState() => _PaCoursePackagesPageState();
}

class _PaCoursePackagesPageState extends State<PaCoursePackagesPage> {
  late final PaPackagesApi _api = widget.api ?? PaPackagesApi();
  List<PaOfferPackage>? _items;
  bool _unlinked = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _api.coursePackages(widget.courseId, widget.childId);
      if (!mounted) return;
      setState(() {
        _unlinked = r == null;
        _items = r ?? const [];
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = paPackagesErrorText(e));
    }
  }

  Future<void> _go(PaOfferPackage p) async {
    var closed = false;
    if (paOfferAction(p) == PaOfferAction.pay) {
      final ok = await paConfirmPay(context, title: p.title, amount: p.amount, currency: p.currency, childName: widget.childName);
      if (!ok || !mounted) return;
      try {
        final r = await _api.enroll(p.id, widget.childId, pay: true);
        if (mounted) await paAfterEnroll(context, r);
      } catch (e) {
        if (e is ApiException && e.code == 'request_closed') {
          closed = true;
        } else {
          showAppNotice(paPackagesErrorText(e), error: true);
        }
      }
    } else {
      await paPush<bool>(context, PaPackageBookPage(package: p, childId: widget.childId, childName: widget.childName, api: _api));
    }
    if (!mounted) return;
    await _load();
    if (closed && mounted) {
      final now = _items?.where((x) => x.id == p.id).firstOrNull;
      showAppNotice(paRequestClosedText(now?.myStatus, now?.myDeclineReason), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final Widget body;
    if (items == null) {
      body = _error == null ? const AppListSkeleton(items: 2, padding: EdgeInsets.zero) : AppCard(child: AppErrorState(message: _error, onRetry: _load));
    } else if (_unlinked) {
      body = AppCard(child: AppEmpty(icon: Icons.link_off_rounded, title: 'pkp_unlinked_title'.tr, message: 'pkp_unlinked_body'.tr));
    } else if (items.isEmpty) {
      body = AppCard(child: AppEmpty(icon: Icons.inventory_2_outlined, title: 'pkp_no_packages'.tr));
    } else {
      body = PaStack(children: [for (final p in items) PaOfferCard(package: p, onAction: () => _go(p))]);
    }
    final teacher = items?.map((p) => p.teacherName).firstWhere((n) => n.isNotEmpty, orElse: () => '') ?? '';
    return paRole(BasePage(
      appBar: ScreenAppBar(title: 'pkp_packages_title'.tr, actions: paBarTools(context), onRefresh: _load),
      child: PaHeroPage(
        onRefresh: _load,
        hero: PaHero(
          kicker: paFmt('pkp_kicker', {'name': widget.childName}),
          plainKicker: true,
          title: widget.courseName,
          subtitle: teacher.isEmpty ? null : paFmt('pkp_with_teacher', {'name': teacher}),
          leading: PaKidAvatar(id: widget.childId, name: widget.childName, size: AppHero.leadingSize(paWide(context))),
        ),
        body: body,
      ),
    ));
  }
}

enum _Step { times, details, confirm }

/// The booking steps for one package and one child. Pops true once something was sent.
class PaPackageBookPage extends StatefulWidget {
  const PaPackageBookPage({super.key, required this.package, required this.childId, required this.childName, this.api});

  final PaOfferPackage package;
  final int childId;
  final String childName;
  final PaPackagesApi? api;

  @override
  State<PaPackageBookPage> createState() => _PaPackageBookPageState();
}

class _PaPackageBookPageState extends State<PaPackageBookPage> {
  late final PaPackagesApi _api = widget.api ?? PaPackagesApi();
  late final List<_Step> _steps = [
    if (paChildPicksTimes(widget.package)) _Step.times,
    // the parent's own name and phone are known: shown at the confirm step with an edit link, not asked again. The
    // child's home always asks for the address.
    if (widget.package.asksDetails && (_home || !_contact.valid(home: false))) _Step.details,
    _Step.confirm,
  ];
  int _at = 0;
  late final List<PaTime> _picked = [...widget.package.myTimes];
  final _contact = PaContactControllers();
  bool _showErrors = false;

  PaOfferPackage get _p => widget.package;
  int get _weekly => _p.shape.weeklySessions ?? 1;
  bool get _home => _p.shape.place == 'home';

  @override
  void initState() {
    super.initState();
    // the last request's contact (asked again after a decline), else the parent's own name and phone
    final last = _p.myContact;
    if (last != null) {
      _contact.fill(last);
    } else {
      try {
        final u = context.read<MyAuthProvider>().currentUser;
        _contact.fill(SeatContact(name: u?.name ?? '', phone: u?.phone ?? ''));
      } on ProviderNotFoundException {
        // a host without the app's providers (a test)
      }
    }
    // a proposal is only what the family picked: nothing is prefilled (D-2936)
    if (_picked.length != _weekly) _picked.clear();
  }

  @override
  void dispose() {
    _contact.dispose();
    super.dispose();
  }

  bool get _timesOk => _picked.length == _weekly && _picked.toSet().length == _picked.length;
  bool get _detailsOk => _contact.valid(home: _home);

  Future<void> _next() async {
    final step = _steps[_at];
    if (step == _Step.times && !_timesOk) {
      showAppNotice(_pickTimesText(_weekly), error: true);
      return;
    }
    if (step == _Step.details && !_detailsOk) {
      setState(() => _showErrors = true);
      return;
    }
    if (step != _Step.confirm) {
      setState(() => _at++);
      return;
    }
    try {
      final r = await _api.enroll(
        _p.id,
        widget.childId,
        // a group or a fixed package sends no times (the teacher set them)
        times: paChildPicksTimes(_p) ? _picked : null,
        contact: _p.asksDetails ? _contact.value(home: _home) : null,
      );
      if (!mounted) return;
      await paAfterEnroll(context, r);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      showAppNotice(paPackagesErrorText(e), error: true);
      final code = e is ApiException ? e.code : null;
      if (mounted && const {'time_taken', 'times_required', 'times_invalid'}.contains(code) && _steps.contains(_Step.times)) {
        setState(() => _at = _steps.indexOf(_Step.times));
      }
    }
  }

  void _editContact() => setState(() {
        if (!_steps.contains(_Step.details)) _steps.insert(_steps.indexOf(_Step.confirm), _Step.details);
        _at = _steps.indexOf(_Step.details);
      });

  void _back() {
    if (_at == 0) {
      Navigator.of(context).maybePop();
    } else {
      setState(() => _at--);
    }
  }

  String get _primary {
    if (_steps[_at] != _Step.confirm) return 'pkp_next'.tr;
    if (_p.asksApproval) return 'pkp_send_request'.tr;
    return _p.isFree ? 'pkp_book'.tr : 'pkp_book_pay'.tr;
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_at];
    final Widget content = switch (step) {
      _Step.times => _p.shape.timeMode == 'slots'
          ? PaSlotPicker(slots: _p.slots, picked: _picked, weekly: _weekly, onChanged: (v) => setState(() => _picked..clear()..addAll(v)))
          : PaTimesProposer(weekly: _weekly, initial: _picked, onChanged: (v) => setState(() => _picked..clear()..addAll(v))),
      _Step.details => _details(context),
      _Step.confirm => _confirm(context),
    };
    final imposed = paImposedTimesLine(_p);
    final title = switch (step) {
      _Step.times => _p.shape.timeMode == 'slots' ? 'pkp_step_slots'.tr : 'pkp_step_agreed'.tr,
      _Step.details => 'pkp_step_details'.tr,
      _Step.confirm => 'pkp_step_confirm'.tr,
    };
    return paRole(BasePage(
      appBar: ScreenAppBar(title: _p.title.isEmpty ? 'pkp_packages_title'.tr : _p.title, actions: paBarTools(context)),
      child: ListView(
        padding: const EdgeInsets.all(AppSpace.md),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: AppWidth.form.max),
              child: PaStack(children: [
                if (_steps.length > 1)
                  Text(paFmt('pkp_step_of', {'n': appNumber(_at + 1), 'm': appNumber(_steps.length)}), style: AppType.meta(context)),
                // the first step of a package whose times the teacher set: said before anything is asked
                if (imposed != null && _at == 0 && step != _Step.confirm) PaImposedTimesNote(package: _p),
                AppCard(title: title, child: content),
                AppButton.primary(
                  key: const ValueKey('pkp.book.next'),
                  label: _primary,
                  expand: true,
                  // the times step waits for every weekly time
                  onPressed: step == _Step.times && !_timesOk ? null : _next,
                ),
                if (_at > 0)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: PaTextLink(key: const ValueKey('pkp.book.back'), label: 'pkp_back'.tr, onTap: _back),
                  ),
              ]),
            ),
          ),
        ],
      ),
    ));
  }

  Widget _details(BuildContext context) => PaStack(gap: AppSpace.sm, children: [
        Text('pkp_details_why'.tr, style: AppType.meta(context)),
        PaContactFields(controllers: _contact, home: _home, showErrors: _showErrors, onChanged: () => setState(() {})),
      ]);

  Widget _confirm(BuildContext context) {
    final p = _p;
    return PaStack(gap: AppSpace.sm, children: [
      _SumRow(label: 'pkp_sum_child'.tr, value: widget.childName),
      _SumRow(label: 'pkp_sum_package'.tr, value: p.title),
      if (p.teacherName.isNotEmpty) _SumRow(label: 'pkp_teacher'.tr, value: p.teacherName),
      PaShapeChips(shape: p.shape),
      if (paChildPicksTimes(p) && _picked.isNotEmpty) _SumRow(label: 'pkp_sum_times'.tr, value: paTimesLabel(_picked)),
      if (paImposedTimesLine(p) != null) PaImposedTimesNote(package: p),
      if (p.asksDetails)
        _SumRow(
          label: 'pkp_sum_contact'.tr,
          value: [_contact.name.text.trim(), phoneText(_contact.phone.text), if (_home) _contact.address.text.trim()].where((x) => x.isNotEmpty).join(' · '),
        ),
      if (p.asksDetails)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: PaTextLink(key: const ValueKey('pkp.book.edit_contact'), label: 'w31_edit_contact'.tr, onTap: _editContact),
        ),
      _SumRow(label: 'pkp_sum_price'.tr, value: paPackagePrice(p.finalPrice, p.currency), strong: true),
      PaNote(text: p.asksApproval ? 'pkp_note_request'.tr : (p.isFree ? 'pkp_note_free'.tr : 'pkp_note_pay'.tr)),
    ]);
  }
}

/// The teacher's weekly times as chips: the child picks exactly [weekly]; a taken one cannot be picked.
class PaSlotPicker extends StatelessWidget {
  const PaSlotPicker({super.key, required this.slots, required this.picked, required this.weekly, required this.onChanged});

  final List<PaTime> slots, picked;
  final int weekly;
  final ValueChanged<List<PaTime>> onChanged;

  @override
  Widget build(BuildContext context) {
    final free = slots.where((s) => !s.taken).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(paFmt('pkp_picked_of', {'n': appNumber(picked.length), 'm': appNumber(weekly)}), style: AppType.meta(context)),
      const SizedBox(height: AppSpace.sm),
      if (free.isEmpty)
        Text('pkp_no_slots'.tr, style: AppType.body(context))
      else
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final s in slots)
            Opacity(
              opacity: s.taken ? .5 : 1,
              child: AppChip(
                key: ValueKey('pkp.slot.${s.day}.${s.start}'),
                label: s.taken ? '${s.label} · ${'pkp_slot_taken'.tr}' : s.label,
                selected: picked.contains(s),
                onTap: s.taken
                    ? null
                    : () {
                        final next = [...picked];
                        if (next.contains(s)) {
                          next.remove(s);
                        } else if (next.length < weekly) {
                          next.add(PaTime(s.day, s.start));
                        } else {
                          showAppNotice(_pickTimesText(weekly));
                          return;
                        }
                        onChanged(next);
                      },
              ),
            ),
        ]),
    ]);
  }
}

/// The child's own weekly times (by agreement): one day and one time per weekly session. Every row starts empty;
/// [onChanged] gets only the rows with both a day and a time, so Next waits until all [weekly] are picked.
class PaTimesProposer extends StatefulWidget {
  const PaTimesProposer({super.key, required this.weekly, this.initial = const [], required this.onChanged});

  final int weekly;

  /// The times proposed before (a request asked again); empty = every row empty.
  final List<PaTime> initial;
  final ValueChanged<List<PaTime>> onChanged;

  /// Every half hour from 07:00 to 22:00.
  static final List<String> clock = [for (var m = 7 * 60; m <= 22 * 60; m += 30) '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}'];

  @override
  State<PaTimesProposer> createState() => _PaTimesProposerState();
}

class _PaTimesProposerState extends State<PaTimesProposer> {
  late final List<int?> _days = [for (var i = 0; i < widget.weekly; i++) i < widget.initial.length ? widget.initial[i].day : null];
  late final List<String?> _starts = [
    for (var i = 0; i < widget.weekly; i++)
      i < widget.initial.length && PaTimesProposer.clock.contains(widget.initial[i].start) ? widget.initial[i].start : null,
  ];

  List<PaTime> get _complete => [
        for (var i = 0; i < widget.weekly; i++)
          if (_days[i] != null && _starts[i] != null) PaTime(_days[i]!, _starts[i]!),
      ];

  void _set(int i, {int? day, String? start}) {
    setState(() {
      if (day != null) _days[i] = day;
      if (start != null) _starts[i] = start;
    });
    widget.onChanged(_complete);
  }

  @override
  Widget build(BuildContext context) {
    final done = _complete;
    return PaStack(gap: AppSpace.sm, children: [
      Text('pkp_agreed_hint'.tr, style: AppType.meta(context)),
      Text(paFmt('pkp_picked_of', {'n': appNumber(done.length), 'm': appNumber(widget.weekly)}), style: AppType.meta(context)),
      for (var i = 0; i < widget.weekly; i++)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(paFmt('pkp_session_n', {'n': appNumber(i + 1)}), style: AppType.label(context)),
          const SizedBox(height: AppSpace.xxs),
          AppDropdown<int>(
            key: ValueKey('pkp.times.$i.day'),
            value: _days[i],
            hint: Text('pkp_pick_day'.tr, maxLines: 1, overflow: TextOverflow.ellipsis),
            items: [
              for (final d in recurrenceWeekOrder())
                DropdownMenuItem(value: d, child: Text(AppTime.wall(DateTime(2024, 1, 1 + d), pattern: 'EEEE'), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (d) => d == null ? null : _set(i, day: d),
          ),
          const SizedBox(height: AppSpace.xs),
          AppDropdown<String>(
            key: ValueKey('pkp.times.$i.start'),
            value: _starts[i],
            hint: Text('pkp_pick_time'.tr, maxLines: 1, overflow: TextOverflow.ellipsis),
            items: [for (final c in PaTimesProposer.clock) DropdownMenuItem(value: c, child: Text(AppTime.clock(c), maxLines: 1, overflow: TextOverflow.ellipsis))],
            onChanged: (st) => st == null ? null : _set(i, start: st),
          ),
        ]),
      if (done.toSet().length != done.length) Text('pkp_times_repeat'.tr, style: AppType.meta(context).copyWith(color: context.colors.kit.live.ink)),
    ]);
  }
}

/// The controllers of who the teacher calls (the booking steps and the edit sheet share them).
class PaContactControllers {
  final name = TextEditingController(), phone = TextEditingController(), address = TextEditingController();
  final landmark = TextEditingController(), notes = TextEditingController();
  int? _areaId;

  void fill(SeatContact c) {
    name.text = c.name;
    phone.text = c.phone;
    address.text = c.address;
    landmark.text = c.landmark ?? '';
    notes.text = c.notes ?? '';
    _areaId = c.areaId;
  }

  static int digits(String v) => v.replaceAll(RegExp(r'[^0-9]'), '').length;

  bool nameOk() => name.text.trim().length >= 2;
  bool phoneOk() => digits(phone.text) >= 8;
  bool addressOk() => address.text.trim().length >= 5;
  bool valid({required bool home}) => nameOk() && phoneOk() && (!home || addressOk());

  /// The body: at the child's home the address, landmark and notes too; elsewhere the name and phone only.
  SeatContact value({required bool home}) => home
      ? SeatContact(name: name.text, phone: phone.text, address: address.text, landmark: landmark.text, notes: notes.text, areaId: _areaId)
      : SeatContact(name: name.text, phone: phone.text);

  void dispose() {
    for (final c in [name, phone, address, landmark, notes]) {
      c.dispose();
    }
  }
}

/// The contact fields: name and phone; at the child's home also the address, a landmark and notes.
class PaContactFields extends StatelessWidget {
  const PaContactFields({super.key, required this.controllers, required this.home, this.showErrors = false, this.onChanged});

  final PaContactControllers controllers;
  final bool home, showErrors;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = controllers;
    void changed(String _) => onChanged?.call();
    return PaStack(gap: AppSpace.sm, children: [
      AppField(
        key: const ValueKey('pkp.contact.name'),
        controller: c.name,
        label: 'pkp_contact_name'.tr,
        required: true,
        onChanged: changed,
        errorText: showErrors && !c.nameOk() ? 'pkp_contact_name_err'.tr : null,
      ),
      AppField(
        key: const ValueKey('pkp.contact.phone'),
        controller: c.phone,
        label: 'pkp_contact_phone'.tr,
        keyboard: TextInputType.phone,
        ltr: true,
        required: true,
        onChanged: changed,
        errorText: showErrors && !c.phoneOk() ? 'pkp_contact_phone_err'.tr : null,
      ),
      if (home) ...[
        AppField(
          key: const ValueKey('pkp.contact.address'),
          controller: c.address,
          label: 'pkp_contact_address'.tr,
          maxLines: 2,
          required: true,
          onChanged: changed,
          errorText: showErrors && !c.addressOk() ? 'pkp_contact_address_err'.tr : null,
        ),
        AppField(key: const ValueKey('pkp.contact.landmark'), controller: c.landmark, label: 'pkp_contact_landmark'.tr, onChanged: changed),
        AppField(key: const ValueKey('pkp.contact.notes'), controller: c.notes, label: 'pkp_contact_notes'.tr, maxLines: 3, onChanged: changed),
      ],
    ]);
  }
}

/// Edits who the teacher calls for one booking (PUT …/enrollment/contact with the child's id). Pops true once saved.
class PaContactSheet extends StatefulWidget {
  const PaContactSheet({super.key, required this.contact, required this.home, required this.onSave});

  final SeatContact? contact;
  final bool home;
  final Future<Object?> Function(SeatContact c) onSave;

  @override
  State<PaContactSheet> createState() => _PaContactSheetState();
}

class _PaContactSheetState extends State<PaContactSheet> {
  final _c = PaContactControllers();
  bool _showErrors = false, _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.contact != null) _c.fill(widget.contact!);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_c.valid(home: widget.home)) {
      setState(() => _showErrors = true);
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.onSave(_c.value(home: widget.home));
      showAppNotice('pkp_contact_saved'.tr);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      showAppNotice(paPackagesErrorText(e), error: true);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppSheetContent(
        title: 'pkp_contact_title'.tr,
        icon: Icons.contact_phone_outlined,
        children: [
          Text('pkp_details_why'.tr, style: AppType.meta(context)),
          const SizedBox(height: AppSpace.sm),
          PaContactFields(controllers: _c, home: widget.home, showErrors: _showErrors, onChanged: () => setState(() {})),
          const SizedBox(height: AppSpace.md),
          AppButton.primary(key: const ValueKey('pkp.contact.save'), label: 'pkp_contact_save'.tr, expand: true, busy: _busy, onPressed: _busy ? null : _save),
        ],
      );
}

/// One label / value line of the summary.
class _SumRow extends StatelessWidget {
  const _SumRow({required this.label, required this.value, this.strong = false});

  final String label, value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(label, style: AppType.meta(context))),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          flex: 2,
          child: Text(value, textAlign: TextAlign.end, style: strong ? AppType.tileTitle(context) : AppType.row(context)),
        ),
      ]);
}

/// «مواعيد طفلك», read only, for a package whose times the teacher set (D-3101): an individual `fixed` package's
/// times, or a group's fixed schedule; then «المعلم حدّد المواعيد». Plain values.
class PaImposedTimesNote extends StatelessWidget {
  const PaImposedTimesNote({super.key, required this.package});

  final PaOfferPackage package;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fixed = paImposedTimes(package);
    return Container(
      key: ValueKey('pkp.imposed.${package.id}'),
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.06), borderRadius: AppRadius.cardAll),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          ExcludeSemantics(child: Icon(Icons.event_available_rounded, size: AppIconSize.sm, color: c.primary)),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text('w27b_child_times'.tr, style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
        ]),
        AppSpace.gapXs,
        if (fixed.isNotEmpty)
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final t in fixed) AppStatusBadge(label: t.label, tone: AppTone.brand, dense: true),
          ])
        else
          Text(paGroupScheduleText(package) ?? 'w27b_parent_group_line'.tr,
              style: AppType.body(context).copyWith(color: c.textDark)),
        AppSpace.gapXs,
        Text('w27b_teacher_set_times'.tr, style: AppType.meta(context)),
      ]),
    );
  }
}

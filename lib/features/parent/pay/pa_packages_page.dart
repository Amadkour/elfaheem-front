// lib/features/parent/pay/pa_packages_page.dart — «حجوزات المعلمين»: a parent, a child and a teacher's package (D-2965).
//
//   PaPackagesPage        one child's bookings (GET /parent/children/{id}/packages): what waits for the parent first
//                         («ادفع الآن»), then the teacher's answers; a waiting request can be cancelled. The child
//                         switcher moves to another child in place. A child no longer linked gets the calm state.
//                         Live: package_request_updated for this child (EventOrPoll, a slow poll as the fallback).
//   PaCoursePackagesPage  one course's packages as this child would book them (GET /courses/{id}/packages?student_id=)
//   PaPackageBookPage     the booking steps, one primary button each: the times (an individual package whose times
//                         the child picks or proposes) → who the teacher calls (when asked) → confirm → the request is
//                         sent, or the payment page opens (openPointsPaymentPage), or the seat is booked (free).
// The booking is the child's; the parent pays (D-2942). Every call carries `student_id`.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/live/event_wait.dart' show EventOrPoll;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact;
import 'package:flutter_education_app/features/payments/points/points_card_checkout.dart' show openPointsPaymentPage;
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show PackageEnrollResult;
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

  /// Watches the teacher's answers while anything is still open for this child.
  void _rewatch(PaChildBookings r) {
    final open = r.items.any((b) => const {'requested', 'approved', 'pending_payment', 'offered', 'waitlisted'}.contains(b.status));
    final id = _child;
    if (open && _watch == null && id != null) {
      _watch = EventOrPoll(
        names: const {LiveEvents.packageRequestUpdated},
        match: (e) => '${e.data['student_id'] ?? ''}' == '$_child',
        every: const Duration(seconds: 30),
        fallbackEvery: const Duration(minutes: 3),
        poll: () => _load(quiet: true),
      )..start();
    } else if (!open && _watch != null) {
      _watch!.stop();
      _watch = null;
    }
  }

  void _pick(int? id) {
    if (id == null || id == _child) return;
    PaKids.maybeOf(context, listen: false)?.select(id);
    _watch?.stop();
    _watch = null;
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
    try {
      final r = await _api.enroll(b.package.id, id);
      if (!mounted) return;
      await paAfterEnroll(context, r);
    } catch (e) {
      showAppNotice(paPackagesErrorText(e), error: true);
    }
    if (mounted) await _load(quiet: true);
  }

  Future<void> _cancel(PaChildBooking b) async {
    final id = _child;
    if (id == null) return;
    final ok = await appConfirm(context, message: 'pkp_cancel_confirm'.tr, danger: true, confirmLabel: 'pkp_cancel_request'.tr);
    if (!ok || !mounted) return;
    try {
      await _api.leave(b.package.id, id);
      showAppNotice('pkp_cancelled_notice'.tr);
    } catch (e) {
      showAppNotice(paPackagesErrorText(e), error: true);
    }
    if (mounted) await _load(quiet: true);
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
    this.onBook,
  });

  final int childId;
  final String childName;
  final PaChildBookings? data;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry, onBook;
  final Future<void> Function()? onRefresh;
  final Future<void> Function(PaChildBooking b)? onPay, onCancel;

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
                  : paFmt('pkp_hero_count', {'n': appNumber(d.items.length)}),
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
    if (paOfferAction(p) == PaOfferAction.pay) {
      try {
        final r = await _api.enroll(p.id, widget.childId);
        if (mounted) await paAfterEnroll(context, r);
      } catch (e) {
        showAppNotice(paPackagesErrorText(e), error: true);
      }
    } else {
      await paPush<bool>(context, PaPackageBookPage(package: p, childId: widget.childId, childName: widget.childName, api: _api));
    }
    if (mounted) await _load();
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
    if (widget.package.shape.needsTimes) _Step.times,
    if (widget.package.asksDetails) _Step.details,
    _Step.confirm,
  ];
  int _at = 0;
  late final List<PaTime> _picked = [...widget.package.myTimes];
  final _name = TextEditingController(), _phone = TextEditingController(), _address = TextEditingController();
  bool _showErrors = false;

  PaOfferPackage get _p => widget.package;
  int get _weekly => _p.shape.weeklySessions ?? 1;
  bool get _home => _p.shape.place == 'home';

  @override
  void initState() {
    super.initState();
    try {
      final u = context.read<MyAuthProvider>().currentUser;
      _name.text = u?.name ?? '';
      _phone.text = u?.phone ?? '';
    } on ProviderNotFoundException {
      // a host without the app's providers (a test)
    }
    if (_p.shape.timeMode == 'agreed' && _picked.isEmpty) {
      _picked.addAll([for (var i = 0; i < _weekly; i++) PaTime((6 + i * 2) % 7, '16:00')]);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  bool get _timesOk => _picked.length == _weekly && _picked.toSet().length == _picked.length;
  bool get _detailsOk => _name.text.trim().length >= 2 && _phone.text.replaceAll(RegExp(r'[^0-9]'), '').length >= 8 && (!_home || _address.text.trim().length >= 5);

  Future<void> _next() async {
    final step = _steps[_at];
    if (step == _Step.times && !_timesOk) {
      showAppNotice(paFmt('pkp_pick_n', {'n': appNumber(_weekly)}), error: true);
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
        times: _p.shape.needsTimes ? _picked : null,
        contact: _p.asksDetails ? SeatContact(name: _name.text, phone: _phone.text, address: _address.text) : null,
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
          : PaTimesProposer(times: _picked, onChanged: (v) => setState(() => _picked..clear()..addAll(v))),
      _Step.details => _details(context),
      _Step.confirm => _confirm(context),
    };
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
                AppCard(title: title, child: content),
                AppButton.primary(key: const ValueKey('pkp.book.next'), label: _primary, expand: true, onPressed: _next),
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
        AppField(
          controller: _name,
          label: 'pkp_contact_name'.tr,
          required: true,
          onChanged: (_) => setState(() {}),
          errorText: _showErrors && _name.text.trim().length < 2 ? 'pkp_contact_name_err'.tr : null,
        ),
        AppField(
          controller: _phone,
          label: 'pkp_contact_phone'.tr,
          keyboard: TextInputType.phone,
          ltr: true,
          required: true,
          onChanged: (_) => setState(() {}),
          errorText: _showErrors && _phone.text.replaceAll(RegExp(r'[^0-9]'), '').length < 8 ? 'pkp_contact_phone_err'.tr : null,
        ),
        if (_home)
          AppField(
            controller: _address,
            label: 'pkp_contact_address'.tr,
            maxLines: 2,
            required: true,
            onChanged: (_) => setState(() {}),
            errorText: _showErrors && _address.text.trim().length < 5 ? 'pkp_contact_address_err'.tr : null,
          ),
      ]);

  Widget _confirm(BuildContext context) {
    final p = _p;
    return PaStack(gap: AppSpace.sm, children: [
      _SumRow(label: 'pkp_sum_child'.tr, value: widget.childName),
      _SumRow(label: 'pkp_sum_package'.tr, value: p.title),
      if (p.teacherName.isNotEmpty) _SumRow(label: 'pkp_teacher'.tr, value: p.teacherName),
      PaShapeChips(shape: p.shape),
      if (p.shape.needsTimes && _picked.isNotEmpty) _SumRow(label: 'pkp_sum_times'.tr, value: paTimesLabel(_picked)),
      if (p.asksDetails) _SumRow(label: 'pkp_sum_contact'.tr, value: [_name.text.trim(), _phone.text.trim()].where((x) => x.isNotEmpty).join(' · ')),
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
                          showAppNotice(paFmt('pkp_pick_n', {'n': appNumber(weekly)}));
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

/// The child's own weekly times (by agreement): one day and one time per weekly session.
class PaTimesProposer extends StatelessWidget {
  const PaTimesProposer({super.key, required this.times, required this.onChanged});

  final List<PaTime> times;
  final ValueChanged<List<PaTime>> onChanged;

  /// Every half hour from 07:00 to 22:00.
  static final List<String> _clock = [for (var m = 7 * 60; m <= 22 * 60; m += 30) '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}'];

  @override
  Widget build(BuildContext context) {
    void set(int i, PaTime t) => onChanged([for (var j = 0; j < times.length; j++) j == i ? t : times[j]]);
    return PaStack(gap: AppSpace.sm, children: [
      Text('pkp_agreed_hint'.tr, style: AppType.meta(context)),
      for (final (i, t) in times.indexed)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(paFmt('pkp_session_n', {'n': appNumber(i + 1)}), style: AppType.label(context)),
          const SizedBox(height: AppSpace.xxs),
          AppDropdown<int>(
            key: ValueKey('pkp.times.$i.day'),
            value: t.day,
            items: [
              for (var d = 0; d < 7; d++)
                DropdownMenuItem(value: d, child: Text(AppTime.wall(DateTime(2024, 1, 1 + d), pattern: 'EEEE'), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (d) => d == null ? null : set(i, PaTime(d, t.start)),
          ),
          const SizedBox(height: AppSpace.xs),
          AppDropdown<String>(
            key: ValueKey('pkp.times.$i.start'),
            value: _clock.contains(t.start) ? t.start : null,
            items: [for (final c in _clock) DropdownMenuItem(value: c, child: Text(AppTime.clock(c), maxLines: 1, overflow: TextOverflow.ellipsis))],
            onChanged: (s) => s == null ? null : set(i, PaTime(t.day, s)),
          ),
        ]),
      if (times.toSet().length != times.length) Text('pkp_times_repeat'.tr, style: AppType.meta(context).copyWith(color: context.colors.kit.live.ink)),
    ]);
  }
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

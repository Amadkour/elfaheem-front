// lib/features/admin/approvals/admin_device_requests_page.dart
//
// The admins' page of the device-change requests (the design's AdmApprovals devices, reference 036). A teacher keeps the
// swipe list, TeacherDeviceRequestsScreen: same queue, same decisions.
//
//   GET  /api/v1/devices/teacher/switch-requests       {items, total} + optional {policy: {max_devices,
//        switch_period_days}, approved_month}, and on each item optional {devices, last_switch_at, note, student_level}
//   GET  /api/v1/admin/users/{id}/devices              the student's devices, when the item does not carry them
//   GET  /api/v1/admin/settings                        max_devices, device_switch_days, when the answer has no policy
//   POST /api/v1/devices/teacher/switch-requests/{id}/approve · /reject   (through TeacherDeviceRequestsProvider: its
//        badge follows)
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart' show StuHome;
import 'package:flutter_education_app/features/profile/teacher/switch_device_requests/teacher_device_requests_provider.dart';
import 'package:provider/provider.dart';

import '../adm_hub.dart';
import '../adm_kit.dart';
import '../sup/sup_parts_k.dart' show showSupReason;
import 'admin_request.dart' show admAgeText;

/// What a decision does with one device.
enum AdmDeviceFate { keeps, removed, added }

/// One device of a request (plain values).
class AdmDevice {
  const AdmDevice({required this.name, required this.fate, this.boundAt, this.seenAt});

  final String name;
  final AdmDeviceFate fate;

  /// UTC.
  final DateTime? boundAt, seenAt;

  bool get isComputer => RegExp('windows|mac|laptop|desktop|linux|chrome|pc|لابتوب|كمبيوتر', caseSensitive: false).hasMatch(name);
}

/// A device-change request as the admins read it.
class AdmDeviceRequest {
  const AdmDeviceRequest({
    required this.id,
    required this.student,
    this.studentId,
    this.line = '',
    this.note,
    this.devices = const [],
    this.newDevice = '',
    this.at,
    this.lastSwitchAt,
  });

  final int id;
  final int? studentId;
  final String student, line, newDevice;

  /// Why the student asks (optional).
  final String? note;
  final List<AdmDevice> devices;
  final DateTime? at, lastSwitchAt;

  static DateTime? _d(dynamic v) {
    final d = v == null ? null : DateTime.tryParse('$v');
    return d == null || d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second);
  }

  static String _name(dynamic v) {
    final s = '${v ?? ''}';
    try {
      return Uri.decodeComponent(s);
    } catch (_) {
      return s;
    }
  }

  /// [raw] with the student's [devices] (`device_name`, `bound_at`, `last_seen_at`): the one used longest ago is what
  /// the server replaces.
  static AdmDeviceRequest of(Map raw, List devices) {
    final own = [for (final d in devices) if (d is Map) d]
      ..sort((a, b) {
        final x = _d(a['last_seen_at'] ?? a['bound_at']), y = _d(b['last_seen_at'] ?? b['bound_at']);
        if (x == null || y == null) return x == y ? 0 : (x == null ? 1 : -1);
        return y.compareTo(x);
      });
    final fresh = _name(raw['new_device_name']);
    return AdmDeviceRequest(
      id: (raw['id'] as num).toInt(),
      studentId: (raw['student_id'] as num?)?.toInt(),
      student: '${raw['student_name'] ?? ''}',
      line: [raw['student_level'], raw['course_name']].where((x) => x != null && '$x'.isNotEmpty).join('، '),
      note: '${raw['note'] ?? ''}'.trim().isEmpty ? null : '${raw['note']}'.trim(),
      newDevice: fresh,
      at: _d(raw['created_at']),
      lastSwitchAt: _d(raw['last_switch_at']),
      devices: [
        for (var i = 0; i < own.length; i++)
          AdmDevice(
            name: _name(own[i]['device_name']).isEmpty ? 'ad6_unknown_device'.tr : _name(own[i]['device_name']),
            fate: i == own.length - 1 ? AdmDeviceFate.removed : AdmDeviceFate.keeps,
            boundAt: _d(own[i]['bound_at']),
            seenAt: _d(own[i]['last_seen_at']),
          ),
        AdmDevice(name: fresh.isEmpty ? 'ad6_unknown_device'.tr : fresh, fate: AdmDeviceFate.added),
      ],
    );
  }
}

class AdminDeviceRequestsPage extends StatefulWidget {
  const AdminDeviceRequestsPage({super.key});

  @override
  State<AdminDeviceRequestsPage> createState() => _AdminDeviceRequestsPageState();
}

class _AdminDeviceRequestsPageState extends State<AdminDeviceRequestsPage> {
  List<AdmDeviceRequest>? _items;
  String? _error;
  int? _max, _days, _month;
  final _busy = <int>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  static Future<T?> _try<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return null;
    }
  }

  Future<void> _load() async {
    final api = ApiClient.instance;
    try {
      final r = await api.get('/api/v1/devices/teacher/switch-requests');
      final raw = [for (final e in (r is Map ? r['items'] as List? : null) ?? const []) if (e is Map) e];
      final items = await Future.wait([
        for (final x in raw)
          () async {
            final own = x['devices'] is List
                ? x['devices'] as List
                : x['student_id'] == null
                    ? const []
                    : await _try(() => api.get('/api/v1/admin/users/${x['student_id']}/devices'));
            return AdmDeviceRequest.of(x, own is List ? own : (own is Map ? own['items'] as List? ?? own['devices'] as List? ?? const [] : const []));
          }(),
      ]);
      Map? policy = r is Map && r['policy'] is Map ? r['policy'] as Map : null;
      final settings = policy == null ? await _try(() => api.get('/api/v1/admin/settings')) : null;
      if (settings is Map) policy = settings['settings'] is Map ? settings['settings'] as Map : settings;
      final month = r is Map ? r['approved_month'] as num? : null;
      final hub = month == null ? await AdmHubData.fetch('approvals') : null;
      if (!mounted) return;
      int? n(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
      setState(() {
        _items = items;
        _error = null;
        _max = n(policy?['max_devices']);
        _days = n(policy?['switch_period_days'] ?? policy?['device_switch_days']);
        _month = (month ?? hub?.figure('devices_approved_month'))?.toInt();
      });
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    }
  }

  Future<void> _decide(AdmDeviceRequest r, bool approve) async {
    final p = context.read<TeacherDeviceRequestsProvider>();
    var reason = '';
    if (!approve) {
      final got = await showSupReason(
        context,
        title: 'ad6_reject_request'.tr,
        line: 'ad6_reject_request_d'.tr,
        confirmLabel: 'a2k_tr_reject_send'.tr,
        reasons: ['device_reason_monthly_limit'.tr, 'device_reason_unknown_device'.tr],
        radio: true,
        framed: true,
        optional: true,
        hint: 'ad6_reason_hint'.tr,
      );
      if (got == null || !mounted) return;
      reason = got.trim();
    }
    setState(() => _busy.add(r.id));
    final ok = approve ? await p.approve(r.id) : await p.reject(r.id, reason);
    if (ok) p.removeItem(r.id);
    showAppNotice(
      ok
          ? (approve ? 'device_request_approved'.tr : 'request_rejected'.tr)
          : (p.errorMessage ?? (approve ? 'device_approve_failed'.tr : 'request_reject_failed'.tr)),
      error: !ok,
    );
    if (!mounted) return;
    setState(() {
      _busy.remove(r.id);
      if (ok) _items = [for (final x in _items!) if (x.id != r.id) x];
    });
  }

  static String _perStudent(int n) =>
      countText(n, ar1: 'جهاز واحد', ar2: 'جهازان', arFew: '{n} أجهزة', arMany: '{n} جهازًا', en1: 'one device', en: '{n} devices');

  static String _dayText(int n) => countText(n, ar1: 'يوم', ar2: 'يومان', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days');

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final n = items?.length ?? 0;
    return AdmPage(
      kicker: 'ad6_dev_kicker'.tr,
      title: 'ad6_dev_kicker'.tr,
      headline: items == null
          ? 'ad6_dev_kicker'.tr
          : countText(n,
              ar0: 'لا طلبات تغيير جهاز الآن',
              ar1: 'طلب واحد لتغيير جهاز',
              ar2: 'طلبان لتغيير جهاز',
              arFew: '{n} طلبات لتغيير جهاز',
              arMany: '{n} طلبًا لتغيير جهاز',
              en0: 'No device change waits',
              en1: 'One device change waits',
              en: '{n} device changes wait'),
      subtitle: 'ad6_dev_line'.tr,
      onRefresh: _load,
      width: AppWidth.full,
      ride: true,
      stats: [
        if (items != null) AppHeroStat(value: appNumber(n), label: 'ad6_waiting'.tr),
        if (_max != null) AppHeroStat(value: appNumber(_max!), label: 'ad6_dev_per_student'.tr),
        if (_days != null) AppHeroStat(value: _dayText(_days!), label: 'ad6_dev_between'.tr),
        if (_month != null) AppHeroStat(value: appNumber(_month!), label: 'ad6_approved_month'.tr),
      ],
      body: AdmSplit(
        children: (context, _) => [
          if (_max != null && _days != null)
            AdmNoticeBanner(
              icon: Icons.smartphone_rounded,
              text: 'ad6_dev_policy'.tr.replaceAll('{max}', _perStudent(_max!)).replaceAll('{days}', _dayText(_days!)),
            ),
          if (items == null)
            _error != null ? AppErrorState(message: _error, onRetry: _load) : const AppListSkeleton(items: 3)
          else if (items.isEmpty)
            AppCard(child: AppEmpty(icon: Icons.phonelink_rounded, title: 'a1_inbox_empty'.tr, message: 'a1_inbox_empty_d'.tr))
          else
            for (final r in items)
              AdmDeviceCard(
                key: ValueKey('device_requests.${r.id}'),
                request: r,
                periodDays: _days,
                busy: _busy.contains(r.id),
                onApprove: () => _decide(r, true),
                onReject: () => _decide(r, false),
              ),
        ],
      ),
    );
  }
}

/// One request: who asks, what stays, what goes and what comes, then the decision.
class AdmDeviceCard extends StatelessWidget {
  const AdmDeviceCard({super.key, required this.request, required this.onApprove, required this.onReject, this.periodDays, this.busy = false});

  final AdmDeviceRequest request;
  final int? periodDays;
  final bool busy;
  final VoidCallback onApprove, onReject;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final now = DateTime.now().toUtc();
    final last = r.lastSwitchAt, days = periodDays;
    // the request tag: inside the waiting period or after it; its age when the server does not say
    final early = last == null || days == null ? null : now.difference(last).inDays < days;
    final line = [
      if (r.line.isNotEmpty) r.line,
      if (last != null) 'ad6_last_change'.tr.replaceAll('{x}', admAgeText(last, now)),
    ].join('، ');
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: AdmPersonCell(name: r.student, line: line.isEmpty ? null : line, seed: r.studentId ?? r.id, size: AppTouch.min)),
          AppSpace.gapXs,
          if (early != null)
            AppStatusBadge(label: (early ? 'ad6_dev_early' : 'ad6_dev_in_time').tr, tone: early ? AppTone.warning : AppTone.success, dense: true)
          else if (r.at != null)
            AppStatusBadge(label: admAgeText(r.at, now), dense: true),
        ]),
        const SizedBox(height: StuHome.cardInnerGap),
        LayoutBuilder(builder: (context, box) {
          final tiles = [for (final d in r.devices) AdmDeviceTile(device: d, now: now)];
          if (box.maxWidth < AppWidth.strip) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < tiles.length; i++) ...[if (i > 0) AppSpace.gapXs, tiles[i]],
            ]);
          }
          return Column(children: [
            for (var i = 0; i < tiles.length; i += 3) ...[
              if (i > 0) AppSpace.gapXs,
              IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var j = i; j < i + 3; j++) ...[
                    if (j > i) AppSpace.gapXs,
                    Expanded(child: j < tiles.length ? tiles[j] : const SizedBox.shrink()),
                  ],
                ]),
              ),
            ],
          ]);
        }),
        const SizedBox(height: StuHome.cardInnerGap),
        LayoutBuilder(builder: (context, box) {
          final note = r.note == null ? null : Text('«${r.note}»', style: AppType.meta(context));
          final buttons = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppButton.primary(
              key: const ValueKey('device_requests.approve'),
              label: 'ad6_approve_replace'.tr,
              icon: Icons.sync_rounded,
              size: AppButtonSize.sm,
              busy: busy,
              onPressed: busy ? null : onApprove,
            ),
            AppButton.danger(
              key: const ValueKey('device_requests.reject'),
              label: 'pl_reject'.tr,
              size: AppButtonSize.sm,
              dangerOutline: true,
              onPressed: busy ? null : onReject,
            ),
          ]);
          if (box.maxWidth < AppWidth.strip) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [if (note != null) ...[note, AppSpace.gapSm], buttons]);
          }
          return Row(children: [Expanded(child: note ?? const SizedBox.shrink()), AppSpace.gapSm, buttons]);
        }),
      ]),
    );
  }
}

/// One device: its name, when it was used, and whether it stays, goes (dashed, faded) or is the new one (outlined).
class AdmDeviceTile extends StatelessWidget {
  const AdmDeviceTile({super.key, required this.device, required this.now});

  final AdmDevice device;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final d = device;
    final line = switch (d.fate) {
      AdmDeviceFate.added => 'ad6_dev_asked'.tr,
      AdmDeviceFate.removed when d.seenAt != null => 'ad6_dev_seen'.tr.replaceAll('{x}', admAgeText(d.seenAt, now)),
      _ => [
          if (d.boundAt != null) 'ad6_dev_since'.tr.replaceAll('{x}', AppTime.date(d.boundAt!)),
          if (d.seenAt != null) 'ad6_dev_active'.tr.replaceAll('{x}', admAgeText(d.seenAt, now)),
        ].join('، '),
    };
    final (String tag, AppTone tone) = switch (d.fate) {
      AdmDeviceFate.keeps => ('ad6_dev_keeps'.tr, AppTone.success),
      AdmDeviceFate.removed => ('ad6_dev_removed'.tr, AppTone.danger),
      AdmDeviceFate.added => ('ad6_dev_new'.tr, AppTone.info),
    };
    final added = d.fate == AdmDeviceFate.added, removed = d.fate == AdmDeviceFate.removed;
    final tile = Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: added ? Color.alphaBlend(set.tint.withValues(alpha: .4), c.cardBg) : c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: removed ? null : Border.all(color: added ? set.mark : c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(d.isComputer ? Icons.laptop_rounded : Icons.smartphone_rounded, size: AppIconSize.sm, color: set.ink),
          const SizedBox(width: AppSpace.xxs + AppSpace.hair),
          Expanded(child: Text(appDigits(d.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context))),
        ]),
        if (line.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ],
        const SizedBox(height: AppSpace.xxs),
        AppStatusBadge(label: tag, tone: tone, dense: true),
      ]),
    );
    if (!removed) return tile;
    return CustomPaint(foregroundPainter: _Dashed(c.kit.line), child: Opacity(opacity: .75, child: tile));
  }
}

class _Dashed extends CustomPainter {
  const _Dashed(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(AppRadius.tile)).deflate(AppBorder.strong / 2));
    for (final m in path.computeMetrics()) {
      for (var at = 0.0; at < m.length; at += AppSpace.xs) {
        canvas.drawPath(m.extractPath(at, at + AppSpace.xxs), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashed old) => old.color != color;
}

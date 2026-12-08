// lib/features/profile/security_devices_card.dart — the student's "where you are signed in" card (redesign
// Stu2Profile screen=security): one row per device, a phone or laptop well, what it is, where from and when, and
// "This device" on the one in hand. SecDeviceRow is plain values (test/ui/sd_profile_layout_test.dart);
// SecDevicesCard loads GET /api/v1/auth/me/sessions, and signs the other devices out (DELETE …/sessions/others) when the
// answer says it can (`can_end_others`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap, asStr;
import 'package:flutter_education_app/features/courses/student/security/device_id_service.dart';
import 'package:flutter_education_app/design/app_icons.dart';

/// (name, is a phone) from a user agent.
(String, bool) describeUserAgent(String ua) {
  final u = ua.toLowerCase();
  final os = u.contains('iphone')
      ? 'iPhone'
      : u.contains('ipad')
          ? 'iPad'
          : u.contains('android')
              ? 'Android'
              : u.contains('windows')
                  ? 'Windows'
                  : u.contains('mac os') || u.contains('macintosh')
                      ? 'Mac'
                      : u.contains('linux')
                          ? 'Linux'
                          : '';
  final browser = u.contains('edg/')
      ? 'Edge'
      : u.contains('chrome/')
          ? 'Chrome'
          : u.contains('firefox/')
              ? 'Firefox'
              : u.contains('safari/')
                  ? 'Safari'
                  : u.startsWith('dart/') || u.contains('okhttp') || u.contains('nextbrain')
                      ? 'a2_acc_app'.tr
                      : '';
  final phone = os == 'iPhone' || os == 'Android';
  final name = [os, browser].where((s) => s.isNotEmpty).join(AppConfig.lang == 'ar' ? '، ' : ', ');
  return (name.isEmpty ? 'a2_acc_unknown_device'.tr : name, phone);
}

class SecDeviceRow extends StatelessWidget {
  const SecDeviceRow({super.key, required this.name, required this.sub, required this.phone, this.here = false});

  final String name, sub;
  final bool phone, here;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: LayoutBuilder(builder: (context, box) {
        // the "This device" tag sits at the end of the row, or under the name on a narrow card
        final tagBelow = box.maxWidth < AppWidth.form.max * .6;
        final tag = AppStatusBadge(label: 'a2_acc_this_device'.tr, tone: AppTone.success, dense: true);
        return Row(children: [
        Container(
          width: AppSpace.xxl,
          height: AppSpace.xxl,
          decoration: BoxDecoration(color: c.kit.accent(AppAccent.sky).tint, borderRadius: AppRadius.controlAll),
          child: Center(child: KitLineIcon(phone ? 'phone' : 'laptop', size: AppIconSize.md, color: c.kit.accent(AppAccent.sky).ink)),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
            if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            if (here && tagBelow) ...[const SizedBox(height: AppSpace.xxs), Align(alignment: AlignmentDirectional.centerStart, child: tag)],
          ]),
        ),
        if (here && !tagBelow) ...[const SizedBox(width: AppSpace.sm), tag],
        ]);
      }),
    );
  }
}

/// The card with its title and rows (or the loading / empty / failed line).
class SecDevicesView extends StatelessWidget {
  const SecDevicesView({super.key, required this.rows, this.failed = false, this.onEndOthers, this.ending = false});

  /// "Sign out of the other devices" (null: none to sign out).
  final VoidCallback? onEndOthers;
  final bool ending;

  /// Null while loading.
  final List<SecDeviceRow>? rows;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final r = rows;
    final Widget body = r == null
        ? (failed
            ? Text('a2_acc_devices_failed'.tr, style: AppType.meta(context))
            : const SizedBox(height: AppTouch.min * 2, child: AppListSkeleton(items: 2, padding: EdgeInsets.zero)))
        : r.isEmpty
            ? Text('a2_acc_devices_none'.tr, style: AppType.meta(context))
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < r.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: context.colors.kit.line),
                  r[i],
                ],
              ]);
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(header: true, child: Text('a2_acc_devices'.tr, style: AppType.section(context))),
        const SizedBox(height: AppSpace.sm),
        body,
        if (onEndOthers != null) ...[
          const SizedBox(height: AppSpace.sm),
          AppButton.ghost(
            key: const ValueKey('security.endOthers'),
            label: 'w3_end_others'.tr,
            icon: DirIcons.logout,
            busy: ending,
            expand: true,
            onPressed: ending ? null : onEndOthers,
          ),
        ],
      ]),
    );
  }
}

class SecDevicesCard extends StatefulWidget {
  const SecDevicesCard({super.key});

  @override
  State<SecDevicesCard> createState() => _SecDevicesCardState();
}

class _SecDevicesCardState extends State<SecDevicesCard> {
  List<SecDeviceRow>? _rows;
  bool _failed = false, _canEnd = false, _ending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _endOthers() async {
    final ok = await appConfirm(context, danger: true, confirmLabel: 'w3_end_confirm'.tr, message: 'w3_end_msg'.tr);
    if (!ok || !mounted) return;
    setState(() => _ending = true);
    try {
      await ApiClient().delete('/api/v1/auth/me/sessions/others');
      showAppNotice('w3_end_done'.tr);
      await _load();
    } catch (e) {
      showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    }
    if (mounted) setState(() => _ending = false);
  }

  Future<void> _load() async {
    try {
      final raw = await ApiClient().get('/api/v1/auth/me/sessions');
      var id = '';
      try {
        id = await DeviceIdService.instance.id();
      } catch (_) {/* no "This device" mark then */}
      final items = raw is Map ? raw['items'] : raw;
      final rows = <SecDeviceRow>[];
      for (final r in (items is List ? items : const [])) {
        if (r is! Map) continue;
        final m = asMap(r);
        final (name, phone) = describeUserAgent(asStr(m['user_agent']));
        final at = DateTime.tryParse(asStr(m['last_used_at'])) ?? DateTime.tryParse(asStr(m['created_at']));
        rows.add(SecDeviceRow(
          name: name,
          phone: phone,
          sub: [if (asStr(m['ip']).isNotEmpty) asStr(m['ip']), if (at != null) AppTime.dateTime(at)].join(' · '),
          here: id.isNotEmpty && asStr(m['device_id']) == id,
        ));
        if (rows.length == 5) break;
      }
      final others = rows.any((r) => !r.here) && rows.length > 1;
      if (mounted) {
        setState(() {
          _rows = rows;
          _canEnd = others && raw is Map && raw['can_end_others'] == true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => SecDevicesView(rows: _rows, failed: _failed, ending: _ending, onEndOthers: _canEnd ? _endOthers : null);
}

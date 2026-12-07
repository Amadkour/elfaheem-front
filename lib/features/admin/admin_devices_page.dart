// lib/features/admin/admin_devices_page.dart
// Admin settings for devices allowed per student, device-switch interval, monthly video views, and resubscription
// permission (the reference's SupPlatform `tab=dev`): a "Devices and viewing" card of three typed numbers, a
// "Re-subscribing" card of switches, and the sticky "unsaved changes" bar.
//
// DevicesSettingsForm is the form: alone it is the AdminDevicesPage (its own frame), with `embedded: true` it is the
// Devices tab of the super admin's General settings page, which provides the AdminSettingsProvider.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/design/app_kit.dart';
import 'admin_common.dart' show t;
import 'adm_kit.dart' show AdmPage;
import 'admin_providers.dart';
import 'sup/sup_kit.dart' show SupPage;
import 'sup/sup_parts_d.dart';

class AdminDevicesPage extends StatelessWidget {
  const AdminDevicesPage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => AdminSettingsProvider()..load(),
        child: const DevicesSettingsForm(),
      );
}

/// The devices form over the [AdminSettingsProvider] above it. [embedded]: the body only (a tab of another page),
/// with its own unsaved-changes guard; else the whole page.
class DevicesSettingsForm extends StatefulWidget {
  const DevicesSettingsForm({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<DevicesSettingsForm> createState() => _DevicesSettingsFormState();
}

class _DevicesSettingsFormState extends State<DevicesSettingsForm> {
  // null = the field holds something that is not a valid number in range (Save stays off)
  int? _devices = 1;
  int? _videos = 1;
  int? _days = 30;
  bool _filled = false;
  bool _allowResub = true;
  bool _reminder = false;
  bool _busy = false;
  // what the server holds (the unsaved-changes guard)
  int _sDevices = 1, _sVideos = 1, _sDays = 30;
  bool _sResub = true;
  bool? _sReminder;
  DateTime? _loadedAt;
  // bumped on Undo / reload so the typed fields show the saved numbers again
  int _gen = 0;

  void _fill(AdminSettingsProvider s) {
    if (_filled || s.values.isEmpty) return;
    _filled = true;
    _loadedAt = DateTime.now();
    _devices = _sDevices = s.maxDevices.clamp(1, 10);
    _videos = _sVideos = s.maxVideos.clamp(1, 1000);
    _days = _sDays = s.switchDays.clamp(1, 365);
    _allowResub = _sResub = s.allowResubscribe;
    final reminder = s.values['subscription_end_reminder'];
    _sReminder = reminder == null ? null : reminder == true || '$reminder' == 'true';
    _reminder = _sReminder ?? false;
  }

  static int? _inRange(num? v, int min, int max) => v == null || v < min || v > max ? null : v.toInt();

  bool get _valid => _devices != null && _videos != null && _days != null;

  int get _changes => !_filled
      ? 0
      : [_devices != _sDevices, _videos != _sVideos, _days != _sDays, _allowResub != _sResub, _sReminder != null && _reminder != _sReminder].where((x) => x).length;

  bool get _dirty => _changes > 0;

  void _undo() => setState(() {
        _devices = _sDevices;
        _videos = _sVideos;
        _days = _sDays;
        _allowResub = _sResub;
        _reminder = _sReminder ?? false;
        _gen++;
      });

  Future<void> _save(AdminSettingsProvider s) async {
    if (_busy || !_valid) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final ok = await s.save({
        'max_devices': _devices!.clamp(1, 10),
        'device_switch_days': _days!.clamp(1, 365),
        'max_monthly_view': _videos!.clamp(1, 1000),
        'allow_resubscribe': _allowResub,
        if (_sReminder != null) 'subscription_end_reminder': _reminder,
      });
      if (ok) {
        _sDevices = _devices!;
        _sVideos = _videos!;
        _sDays = _days!;
        _sResub = _allowResub;
        if (_sReminder != null) _sReminder = _reminder;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reload(AdminSettingsProvider s) async {
    await s.load();
    if (!mounted) return;
    setState(() {
      _filled = false;
      _fill(s);
      _gen++;
    });
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LangProvider>();
    final s = context.watch<AdminSettingsProvider>();
    _fill(s);

    final empty = s.values.isEmpty;
    Widget body;
    if (empty && s.isLoading) {
      body = const AppListSkeleton();
    } else if (empty) {
      body = Center(
        child: AppErrorState(message: s.error ?? 'admin_could_not_load_data'.tr, onRetry: () => _reload(s)),
      );
    } else {
      body = SupSaveDock(
        bar: _dirty
            ? SupSaveBar(
                count: _changes,
                busy: _busy,
                onUndo: _undo,
                onSave: _valid ? () => _save(s) : null,
              )
            : null,
        child: ListView(
          padding: SupPage.bodyPadding(context, fab: true, edge: widget.embedded),
          children: [
            SupGrid(children: [
              SupPanel(title: 'a2d_dev_card'.tr, children: [
                SupGrid(stretch: false, gap: AppSpace.sm, runGap: 0, min: AppWidth.control, children: [
                  AppNumberField.plain(
                    key: ValueKey('devices.max.$_gen'),
                    label: 'a2d_dev_per_student'.tr,
                    initialValue: _devices,
                    min: 1,
                    max: 10,
                    unit: 'a2d_unit_device'.tr,
                    helper: 'a2d_range'.tr.replaceAll('{a}', '1').replaceAll('{b}', '10'),
                    onChanged: (v) => setState(() => _devices = _inRange(v, 1, 10)),
                  ),
                  AppNumberField.plain(
                    key: ValueKey('devices.days.$_gen'),
                    label: 'a2d_dev_switch_days'.tr,
                    initialValue: _days,
                    min: 1,
                    max: 365,
                    unit: 'a2d_unit_day'.tr,
                    helper: 'a2d_range'.tr.replaceAll('{a}', '1').replaceAll('{b}', '365'),
                    onChanged: (v) => setState(() => _days = _inRange(v, 1, 365)),
                  ),
                  AppNumberField.plain(
                    key: ValueKey('devices.views.$_gen'),
                    label: 'a2d_dev_views'.tr,
                    initialValue: _videos,
                    min: 1,
                    max: 1000,
                    unit: 'a2d_unit_view'.tr,
                    helper: 'a2d_range'.tr.replaceAll('{a}', '1').replaceAll('{b}', '1000'),
                    onChanged: (v) => setState(() => _videos = _inRange(v, 1, 1000)),
                  ),
                ]),
                Text('admin_a_student_may_request_one_device'.tr, style: AppType.meta(context)),
              ]),
              SupPanel(title: 'admin_resubscribe_section'.tr, gap: 0, children: [
                SupSwitchRow(
                  title: 'admin_global_allow_resubscribe'.tr,
                  subtitle: 'admin_global_allow_resubscribe_hint'.tr,
                  value: _allowResub,
                  last: _sReminder == null,
                  onChanged: (v) => setState(() => _allowResub = v),
                ),
                // a server without the reminder sends no value: the row is not drawn
                if (_sReminder != null)
                  SupSwitchRow(
                    key: const ValueKey('devices.reminder'),
                    title: t('إشعار قبل انتهاء الاشتراك', 'Reminder before a subscription ends'),
                    subtitle: t('قبل ٣ أيام وقبل يوم', '3 days and 1 day before'),
                    value: _reminder,
                    last: true,
                    onChanged: (v) => setState(() => _reminder = v),
                  ),
              ]),
            ]),
          ],
        ),
      );
    }

    if (widget.embedded) return AppUnsavedGuard(dirty: _dirty, child: body);
    return AdmPage(
      kicker: 'admin_group_support'.tr,
      width: AppWidth.content,
      title: 'admin_devices'.tr,
      subtitle: 'svc_devices_d'.tr,
      icon: Icons.devices_other_rounded,
      onRefresh: s.isLoading || _busy ? null : () => _reload(s),
      updatedAt: _loadedAt,
      dirty: _dirty,
      body: body,
    );
  }
}

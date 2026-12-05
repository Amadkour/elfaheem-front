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
  bool _busy = false;
  // what the server holds (the unsaved-changes guard)
  int _sDevices = 1, _sVideos = 1, _sDays = 30;
  bool _sResub = true;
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
  }

  bool get _valid => _devices != null && _videos != null && _days != null;

  int get _changes => !_filled
      ? 0
      : [_devices != _sDevices, _videos != _sVideos, _days != _sDays, _allowResub != _sResub].where((x) => x).length;

  bool get _dirty => _changes > 0;

  void _undo() => setState(() {
        _devices = _sDevices;
        _videos = _sVideos;
        _days = _sDays;
        _allowResub = _sResub;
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
      });
      if (ok) {
        _sDevices = _devices!;
        _sVideos = _videos!;
        _sDays = _days!;
        _sResub = _allowResub;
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
          padding: SupPage.bodyPadding(context, fab: true),
          children: [
            SupGrid(children: [
              SupPanel(title: 'a2d_dev_card'.tr, children: [
                SupGrid(stretch: false, gap: AppSpace.sm, min: AppWidth.control, children: [
                  _NumberField(
                    key: ValueKey('devices.max.$_gen'),
                    label: 'a2d_dev_per_student'.tr,
                    value: _devices,
                    min: 1,
                    max: 10,
                    unit: 'a2d_unit_device'.tr,
                    onChanged: (v) => setState(() => _devices = v),
                  ),
                  _NumberField(
                    key: ValueKey('devices.days.$_gen'),
                    label: 'a2d_dev_switch_days'.tr,
                    value: _days,
                    min: 1,
                    max: 365,
                    unit: 'a2d_unit_day'.tr,
                    onChanged: (v) => setState(() => _days = v),
                  ),
                  _NumberField(
                    key: ValueKey('devices.views.$_gen'),
                    label: 'a2d_dev_views'.tr,
                    value: _videos,
                    min: 1,
                    max: 1000,
                    unit: 'a2d_unit_view'.tr,
                    onChanged: (v) => setState(() => _videos = v),
                  ),
                ]),
                Text('admin_a_student_may_request_one_device'.tr, style: AppType.meta(context)),
              ]),
              SupPanel(title: 'admin_resubscribe_section'.tr, gap: 0, children: [
                SupSwitchRow(
                  title: 'admin_global_allow_resubscribe'.tr,
                  subtitle: 'admin_global_allow_resubscribe_hint'.tr,
                  value: _allowResub,
                  last: true,
                  onChanged: (v) => setState(() => _allowResub = v),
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

/// A label, a typed number with its unit at the end, and "from [min] to [max]" under it (digits only, range
/// checked). [onChanged] gets null while the text is empty or out of range.
class _NumberField extends StatefulWidget {
  const _NumberField({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.onChanged,
  });

  final String label;
  final int? value;
  final int min, max;
  final String unit;
  final ValueChanged<int?> onChanged;

  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<_NumberField> {
  late final TextEditingController _ctl = TextEditingController(text: '${widget.value ?? ''}');

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _typed(String text) {
    final n = int.tryParse(text);
    widget.onChanged(n != null && n >= widget.min && n <= widget.max ? n : null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final invalid = widget.value == null;
    final range = 'a2d_range'.tr.replaceAll('{a}', '${widget.min}').replaceAll('{b}', '${widget.max}');
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
      borderSide: BorderSide(color: invalid ? c.danger : c.divider, width: AppBorder.strong),
    );
    return SupField(
      label: widget.label,
      helper: invalid
          ? t('أدخل رقمًا من ${widget.min} إلى ${widget.max}', 'Enter a number from ${widget.min} to ${widget.max}')
          : range,
      child: TextField(
        controller: _ctl,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
        style: AppType.bodyStrong(context).copyWith(color: c.textDark),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: c.inputBg,
          suffixText: widget.unit,
          suffixStyle: AppType.meta(context),
          enabledBorder: border,
          focusedBorder: border.copyWith(
              borderSide: BorderSide(color: invalid ? c.danger : c.primary, width: AppBorder.focus)),
          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.xxs / 2, vertical: AppSpace.sm),
        ),
        onChanged: _typed,
      ),
    );
  }
}

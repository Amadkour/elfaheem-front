import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_time_picker.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';
import 'package:flutter_education_app/features/courses/course_profile/t1_class_rules.dart' show clParseInt;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/utils/helpers.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_provider.dart';

/// Opens the Add/Edit Lesson UI: the app's sheet (a bottom sheet on phones, the side panel on wide windows).
Future<void> showSessionFormSheet(
    BuildContext context, {
      TeacherSessionItem? existing,
      TeacherSessionItem? draft,
      bool? openLive,
    }) async {
  final provider = context.read<TeacherCourseScreenProvider>();
  await showAppSideSheet<void>(
    context, mode: AppSheetMode.side,
    builder: (_) => ChangeNotifierProvider.value(
      value: provider,
      child: SessionFormSheet(existing: existing, draft: draft, provider: provider, openLive: openLive),
    ),
  );
}

class SessionFormSheet extends StatefulWidget {
  final TeacherSessionItem? existing;

  /// A new session that starts from these values.
  final TeacherSessionItem? draft;
  final TeacherCourseScreenProvider provider;
  final bool? openLive;

  const SessionFormSheet({
    super.key,
    this.existing,
    this.draft,
    required this.provider,
    this.openLive,
  });

  @override
  State<SessionFormSheet> createState() => _SessionFormSheetState();
}

class _SessionFormSheetState extends State<SessionFormSheet> {
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _durCtrl = TextEditingController(text: appDigits('60'));
  late int _order; // 1-based, the server's is 0-based
  String _type = 'pre-recorded';
  String _track = 'lecture';   // lecture (teacher) · section (assistant)
  bool _recordEnabled = false; // live sessions: "Record this session" (off until the host turns it on, D-1503)
  DateTime? _scheduled;

  String? _nameError;
  String? _dateError;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final s = widget.existing ?? widget.draft;
    // a new session goes to the end of the list
    _order = (s?.order ?? widget.provider.sessions.length) + 1;
    if (s != null) {
      if (s.durationMinutes > 0) _durCtrl.text = appNumber(s.durationMinutes);
      _nameCtrl.text = s.name;
      _descCtrl.text = s.description ?? '';
      _type = s.type ?? 'pre-recorded';
      _track = s.track;
      _recordEnabled = s.recordEnabled;
      _scheduled = s.scheduledAt?.toLocal();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _durCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduled ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).colorScheme.copyWith(primary: context.colors.primary),
        ),
        child: child!,
      ),
    );
    if (date == null || !mounted) return;
    final time = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduled ?? DateTime.now()),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).colorScheme.copyWith(primary: context.colors.primary),
        ),
        child: child!,
      ),
    );
    if (time == null || !mounted) return;
    setState(() {
      _scheduled = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _dateError = null;
    });
  }

  Future<void> _submit() async {
    final nameError =
    _nameCtrl.text.trim().isEmpty ? 'session_name_validator'.tr : null;
    final dateError = (_type == 'live' && _scheduled == null)
        ? 'pick_live_datetime'.tr
        : null;

    setState(() {
      _nameError = nameError;
      _dateError = dateError;
    });

    if (nameError != null || dateError != null) {
      HapticFeedback.selectionClick();
      return;
    }

    bool ok;
    TeacherSessionItem? r;
    if (_isEdit) {
      r = await widget.provider.updateSession(
        widget.existing!.id,
        name: _nameCtrl.text.trim(),
        description: _descCtrl.text.trim().isEmpty
            ? null
            : _descCtrl.text.trim(),
        type: _type,
        scheduledAt: _scheduled?.toUtc().toIso8601String(),
        durationMinutes: clParseInt(_durCtrl.text),
        order: _order - 1,
        track: _track,
        recordEnabled: _type == 'live' ? _recordEnabled : null,
      );
      ok = r != null;
    } else {
      r = await widget.provider.createSession(
        name: _nameCtrl.text.trim(),
        type: _type,
        description: _descCtrl.text.trim().isEmpty
            ? null
            : _descCtrl.text.trim(),
        scheduledAt: _scheduled?.toUtc().toIso8601String(),
        durationMinutes: clParseInt(_durCtrl.text) ?? 60,
        order: _order - 1,
        track: _track,
        recordEnabled: _type == 'live' ? _recordEnabled : null,
      );
      ok = r != null;
    }

    Helpers.showMessage(
      ok
          ? (_isEdit ? 'session_edited_success'.tr : 'session_added_success'.tr)
          : 'generic_error'.tr,
      isError: !ok,
    );
    if ((widget.openLive ?? false) && ok) {
      await widget.provider.startLive(r!.id);
      if (mounted) {
        await widget.provider.joinLive(context, r.id, r.courseId, 200, false);
      }
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }


  @override
  Widget build(BuildContext context) {
    final loading = context.watch<TeacherCourseScreenProvider>().submitLoading;
    final live = _type == 'live';
    return Directionality(
      textDirection: Helpers.pageDirection,
      child: T2Scope(
        child: ClSheet(
          title: _isEdit ? 't1_cp_sf_edit'.tr : 't1_cp_sf_title'.tr,
          subtitle: _isEdit ? 'edit_session_subtitle'.tr : 't1_cp_sf_sub'.tr,
          busy: loading,
          footer: [
            AppButton.primary(
              label: _isEdit ? 'save_changes'.tr : 't1_cp_sf_add'.tr,
              icon: _isEdit ? Icons.check_rounded : Icons.add_rounded,
              size: AppButtonSize.lg,
              expand: true,
              busy: loading,
              onPressed: _submit,
            ),
            AppButton.secondary(label: 't1_cp_cancel'.tr, size: AppButtonSize.lg, onPressed: loading ? null : () => Navigator.of(context).pop()),
          ],
          children: [
            ClField(
              controller: _nameCtrl,
              label: 't1_cp_sf_name'.tr,
              errorText: _nameError,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
            AppSpace.gapMd,
            ClField(controller: _descCtrl, label: 't1_cp_sf_desc'.tr, note: 't1_cp_optional'.tr, minLines: 2, maxLines: 5),
            AppSpace.gapMd,
            ClLabel('t1_cp_sf_type'.tr),
            AppTabs(
              expand: true,
              index: live ? 0 : 1,
              items: [AppTabItem('live_type'.tr, icon: Icons.sensors_rounded), AppTabItem('t1_cp_sf_prerec'.tr)],
              onChanged: (i) {
                HapticFeedback.selectionClick();
                setState(() {
                  _type = i == 0 ? 'live' : 'pre-recorded';
                  if (i != 0) _dateError = null;
                });
              },
            ),
            AppSpace.gapMd,
            LayoutBuilder(builder: (context, box) {
              final length = ClField(
                controller: _durCtrl,
                label: 't1_cp_sf_duration'.tr,
                keyboard: TextInputType.number,
              );
              if (!live) return length;
              final when = _WhenField(scheduled: _scheduled, errorText: _dateError, onTap: _pickDateTime);
              if (box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 380) {
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [when, AppSpace.gapMd, length]);
              }
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: when), AppSpace.gapSm, Expanded(child: length)]);
            }),
            if (live) ...[
              AppSpace.gapMd,
              ClSettingsBox(children: [
                ClToggleRow(
                  key: const ValueKey('session_form.record'),
                  title: 't1_cp_sf_rec_title'.tr,
                  subtitle: 't1_cp_sf_rec_sub'.tr,
                  value: _recordEnabled,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _recordEnabled = v);
                  },
                ),
              ]),
            ],
            AppSpace.gapXs,
            ClSettingRow(
              title: 'order_label'.tr,
              subtitle: t('مكانها في قائمة الحصص', 'Its place in the list of sessions'),
              trailing: ClStepper(
                key: const ValueKey('session_form.order'),
                value: _order,
                min: 1,
                text: appNumber(_order),
                label: 'order_label'.tr,
                onChanged: (v) => setState(() => _order = v),
              ),
            ),
            ClLabel(t('تظهر ضمن', 'Listed under')),
            AppTabs(
              expand: true,
              index: _track == 'section' ? 1 : 0,
              items: [AppTabItem(t('المحاضرات', 'Lectures')), AppTabItem(t('السكاشن', 'Sections'))],
              onChanged: (i) => setState(() => _track = i == 1 ? 'section' : 'lecture'),
            ),
          ],
        ),
      ),
    );
  }
}

/// When a live session starts: drawn as the fields beside it, a tap opens the date then the time.
class _WhenField extends StatelessWidget {
  const _WhenField({required this.scheduled, required this.onTap, this.errorText});

  final DateTime? scheduled;
  final String? errorText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = scheduled;
    final text = s == null
        ? 'pick_live_datetime'.tr
        : '${AppTime.wall(s, pattern: 'EEEE d MMMM')}${t('، ', ', ')}${AppTime.clockMinutes(s.hour * 60 + s.minute)}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClLabel('t1_cp_sf_when'.tr),
      Semantics(
        button: true,
        label: 't1_cp_sf_when'.tr,
        child: InkWell(
          key: const ValueKey('session_form.when'),
          borderRadius: AppRadius.controlAll,
          onTap: onTap,
          child: InputDecorator(
            decoration: appFieldDecoration(context,
                errorText: errorText, suffix: Icon(Icons.calendar_today_rounded, size: AppIconSize.sm + 2, color: c.textDark)),
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: appFieldTextStyle(context).copyWith(color: s == null ? c.textLight : c.textDark)),
          ),
        ),
      ),
    ]);
  }
}

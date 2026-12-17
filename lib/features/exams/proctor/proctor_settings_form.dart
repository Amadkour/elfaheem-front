// The exam hall's settings form, plain values only (the layout harness pumps it): three preset cards (Off / Standard /
// Strict, one plain line each), then "Adjust" with a switch or number per option (§2.4). A row the platform fixed shows
// "Set by the platform" and cannot be changed; with `teacher_can_change` off the whole form reads, nothing edits.
// [ProctorLimitsForm] is the same idea for the limits (the super admin's, and an organization's, which can only tighten).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_icons.dart' show DirIcons;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/admin/sup/sup_parts_d.dart' show SupGrid;
import 'package:flutter_education_app/features/exams/paper/exam_setup_wizard.dart' show SetupChoiceTile;
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';

IconData _presetIcon(String p) => switch (p) {
      'standard' => Icons.shield_outlined,
      'strict' => Icons.verified_user_outlined,
      _ => Icons.lock_open_rounded,
    };

String _platformSet() => t('تحددها المنصة', 'Set by the platform');

/// The three preset cards. [onPick] is null when the preset cannot be changed.
class ProctorPresetCards extends StatelessWidget {
  const ProctorPresetCards({super.key, required this.value, required this.onPick});

  final String value;
  final ValueChanged<String>? onPick;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final p in kProctorPresets) ...[
          SetupChoiceTile(
            key: ValueKey('proctor.preset.$p'),
            icon: _presetIcon(p),
            title: proctorPresetName(p),
            subtitle: proctorPresetLine(p),
            selected: value == p,
            onTap: onPick == null ? null : () => onPick!(p),
          ),
          if (p != kProctorPresets.last) AppSpace.gapXs,
        ],
        if (value == 'custom') ...[
          AppSpace.gapXs,
          Text(t('إعدادات مخصصة: عدّلتَ ما بعد الاختيار', 'Custom settings: you adjusted a preset'), style: AppType.meta(context)),
        ],
      ]);
}

/// One exam's hall options: preset cards, then the adjust list. [limits] decide what is locked.
class ProctorSettingsForm extends StatefulWidget {
  const ProctorSettingsForm({super.key, required this.options, required this.limits, required this.onChanged, this.presetsOnly = false, this.adjustOpen = false});

  final ProctorOptions options;
  final ProctorLimits limits;
  final ValueChanged<ProctorOptions> onChanged;

  /// The wizard shows the three cards only.
  final bool presetsOnly;
  final bool adjustOpen;

  @override
  State<ProctorSettingsForm> createState() => _ProctorSettingsFormState();
}

class _ProctorSettingsFormState extends State<ProctorSettingsForm> {
  late bool _open = widget.adjustOpen;

  ProctorOptions get o => widget.options;
  ProctorLimits get l => widget.limits;
  bool get _edit => l.teacherCanChange;

  void _set(ProctorOptions n) => widget.onChanged(n.clamp(l));

  Widget _sw(String key, String title, bool value, ValueChanged<bool> on, {String? sub, String? forcedKey, bool blocked = false, String? blockedWhy, IconData? icon}) {
    final fixed = forcedKey != null && l.forced.contains(forcedKey);
    final off = !_edit || fixed || blocked;
    return AppSwitchTile(
      key: ValueKey('proctor.$key'),
      icon: icon,
      title: title,
      subtitle: fixed ? _platformSet() : (blocked ? blockedWhy : sub),
      value: value,
      onChanged: off ? null : on,
    );
  }

  Widget _consequence(ProctorConsequence cur, ValueChanged<ProctorConsequence> on) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final c in ProctorConsequence.values)
          if (l.allowLock || c != ProctorConsequence.lock || cur == c)
            AppChoiceChip(label: proctorConsequenceName(c), selected: cur == c, onTap: _edit && (l.allowLock || c != ProctorConsequence.lock) ? () => on(c) : null),
      ]);

  Widget _num(String key, String label, num value, num min, num max, ValueChanged<num> on, {String? unit}) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.xs),
        child: AppNumberField.plain(
          key: ValueKey('proctor.$key.$min.$max'),
          label: label,
          unit: unit,
          initialValue: value,
          min: min,
          max: max,
          enabled: _edit,
          onChanged: (v) => v == null ? null : on(v),
        ),
      );

  Widget _sub(List<Widget> children) =>
      Padding(padding: const EdgeInsetsDirectional.only(start: AppSpace.md, bottom: AppSpace.xs), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final presetOn = _edit
        ? (String p) {
            final n = ProctorOptions.preset(p).clamp(l);
            widget.onChanged(n);
          }
        : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!_edit) ...[
        AppBanner(icon: Icons.lock_outline_rounded, text: l.summary),
        AppSpace.gapSm,
      ],
      ProctorPresetCards(value: o.preset, onPick: presetOn),
      if (!widget.presetsOnly) ...[
        AppSpace.gapSm,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.link(
            key: const ValueKey('proctor.adjust'),
            label: _open ? t('إخفاء التعديل', 'Hide adjustments') : t('تعديل', 'Adjust'),
            onPressed: () => setState(() => _open = !_open),
          ),
        ),
        if (_open) ...[
          _sw('device_check', t('فحص الجهاز قبل البدء', 'Device check before starting'), o.deviceCheck, (v) => _set(o.copyWith(deviceCheck: v)),
              forcedKey: 'device_check', icon: Icons.devices_rounded),
          _sw('camera', t('الكاميرا مطلوبة', 'Camera required'), o.cameraRequired, (v) => _set(o.copyWith(cameraRequired: v)),
              forcedKey: 'camera_required', icon: Icons.videocam_outlined),
          _sw('mic', t('الميكروفون مطلوب', 'Microphone required'), o.micRequired, (v) => _set(o.copyWith(micRequired: v)),
              forcedKey: 'mic_required', icon: Icons.mic_none_rounded),
          _sw('fullscreen', t('ملء الشاشة (على الويب)', 'Full screen (on the web)'), o.fullscreen, (v) => _set(o.copyWith(fullscreen: v)),
              forcedKey: 'fullscreen', icon: Icons.fullscreen_rounded),
          _sw('leave', t('قفل الاختبار عند الخروج منه', 'Lock the exam when the student leaves it'), o.leave.enabled,
              (v) => _set(o.copyWith(leave: o.leave.copyWith(enabled: v))),
              forcedKey: 'leave', icon: DirIcons.exitToApp),
          if (o.leave.enabled)
            _sub([
              _num('leave_s', t('مهلة العودة', 'Time to come back'), o.leave.seconds, l.leaveMin, l.leaveMax,
                  (v) => _set(o.copyWith(leave: o.leave.copyWith(enabled: true, seconds: v.toInt()))),
                  unit: t('ثانية', 'seconds')),
              AppSpace.gapXs,
              _consequence(o.leave.consequence, (x) => _set(o.copyWith(leave: o.leave.copyWith(enabled: true, consequence: x)))),
              _sw('leave_total', t('احتساب مجموع وقت الخروج', 'Count the total time away'), o.leave.cumulative,
                  (v) => _set(o.copyWith(leave: o.leave.copyWith(cumulative: v))),
                  sub: t('تُجمَع كل مرات الخروج في الاختبار، لا المرة الواحدة', 'Every time away in the exam is added up, not one time alone'),
                  icon: Icons.timelapse_rounded),
              if (o.fullscreen)
                _sw('leave_fs', t('الخروج من ملء الشاشة خروج من الاختبار', 'Leaving full screen counts as leaving'), o.leave.fullscreen,
                    (v) => _set(o.copyWith(leave: o.leave.copyWith(fullscreen: v))), icon: Icons.fullscreen_exit_rounded),
            ]),
          _sw('look', t('كشف الالتفات وغياب الوجه', 'Detect looking away and no face'), o.look.enabled,
              (v) => _set(o.copyWith(look: _look(enabled: v), cameraRequired: v ? true : null)),
              forcedKey: 'look', icon: Icons.visibility_outlined),
          if (o.look.enabled)
            _sub([
              _num('look_max', t('عدد الالتفاتات المسموحة', 'Look-aways allowed'), o.look.max, l.lookMin, l.lookMax, (v) => _set(o.copyWith(look: _look(max: v.toInt())))),
              AppSpace.gapXs,
              _consequence(o.look.consequence, (x) => _set(o.copyWith(look: _look(consequence: x)))),
            ]),
          _sw('audio', t('كشف الكلام والأصوات', 'Detect speech and other voices'), o.audio.enabled,
              (v) => _set(o.copyWith(audio: _audio(enabled: v), micRequired: v ? true : null)),
              forcedKey: 'audio', icon: Icons.record_voice_over_outlined),
          if (o.audio.enabled)
            _sub([
              _num('audio_max', t('عدد المرات المسموحة', 'Times allowed'), o.audio.max, 1, 50, (v) => _set(o.copyWith(audio: _audio(max: v.toInt())))),
              AppSpace.gapXs,
              _consequence(o.audio.consequence, (x) => _set(o.copyWith(audio: _audio(consequence: x)))),
            ]),
          _sw('photos', t('صور الأدلة', 'Evidence photos'), o.evidence.photos, (v) => _set(o.copyWith(evidence: ProctorEvidence(photos: v, maxPhotos: o.evidence.maxPhotos))),
              forcedKey: 'evidence_photos',
              blocked: !l.allowEvidencePhotos,
              blockedWhy: t('لا تسمح المنصة بصور الأدلة', 'The platform does not allow evidence photos'),
              sub: t('يراها معلم الاختبار والمشرفون فقط، وتُحذف بعد ${l.retentionDays} يومًا',
                  'Only the exam\'s teacher and admins see them; deleted after ${l.retentionDays} days'),
              icon: Icons.photo_camera_outlined),
          _sw('rules_ack', t('صفحة قواعد يؤكدها الطالب قبل البدء', 'A rules page the student ticks before starting'), o.rulesAck,
              (v) => _set(o.copyWith(rulesAck: v)),
              sub: t('كل قاعدة بعلامة، ويُحفَظ التأكيد مع المحاولة', 'One tick per rule; the acceptance is kept with the attempt'),
              icon: Icons.fact_check_outlined),
          _sw('pin_screen', t('تثبيت شاشة الهاتف حتى التسليم', 'Pin the phone screen until hand-in'), o.pinScreen,
              (v) => _set(o.copyWith(pinScreen: v)),
              sub: t('على أندرويد تُثبَّت الشاشة، وعلى آيفون يُمنع الرجوع ويُقفَل الاختبار عند الخروج',
                  'Android pins the screen; on iPhone going back is blocked and leaving locks the exam'),
              icon: Icons.push_pin_outlined),
          _sw('warn_each', t('تحذير في كل مرة', 'Warn every time'), o.warnEach, (v) => _set(o.copyWith(warnEach: v)),
              sub: t('يرى الطالب «تحذير ١ من ٢» قبل أي قفل', 'The student sees "Warning 1 of 2" before any lock'), icon: Icons.notifications_active_outlined),
          if (!o.any) Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: Text(t('لا مراقبة مفعّلة', 'No supervision is on'), style: AppType.meta(context).copyWith(color: c.textLight))),
        ],
      ],
    ]);
  }

  ProctorLook _look({bool? enabled, int? max, ProctorConsequence? consequence}) => ProctorLook(
        enabled: enabled ?? o.look.enabled,
        seconds: o.look.seconds,
        max: max ?? o.look.max,
        consequence: consequence ?? o.look.consequence,
        noFaceSeconds: o.look.noFaceSeconds,
        sensitivity: o.look.sensitivity,
      );

  ProctorAudio _audio({bool? enabled, int? max, ProctorConsequence? consequence}) => ProctorAudio(
        enabled: enabled ?? o.audio.enabled,
        sustainSeconds: o.audio.sustainSeconds,
        max: max ?? o.audio.max,
        consequence: consequence ?? o.audio.consequence,
      );
}

/// The limits: what a teacher may do. With a [ceiling] (an organization's page) nothing can go looser than it: a switch
/// the platform already restricts is locked, a number stays inside the ceiling's range.
class ProctorLimitsForm extends StatelessWidget {
  const ProctorLimitsForm({super.key, required this.limits, required this.onChanged, this.ceiling});

  final ProctorLimits limits;
  final ValueChanged<ProctorLimits> onChanged;
  final ProctorLimits? ceiling;

  @override
  Widget build(BuildContext context) {
    final l = limits, ce = ceiling;
    Widget sw(String key, String title, String sub, bool value, bool ceilingValue, ValueChanged<bool> on) => AppSwitchTile(
          key: ValueKey('proctor.limit.$key'),
          title: title,
          subtitle: ce != null && !ceilingValue ? _platformSet() : sub,
          value: value,
          onChanged: ce != null && !ceilingValue ? null : on,
        );
    Widget num(String key, String label, int value, int min, int max, ValueChanged<int> on, {String? unit, String? helper}) => AppNumberField.plain(
          key: ValueKey('proctor.limit.$key.$min.$max'),
          label: label,
          unit: unit,
          helper: helper,
          initialValue: value,
          min: min,
          max: max,
          onChanged: (v) => v == null ? null : on(v.toInt()),
        );
    final forceable = [
      for (final k in kProctorForceable)
        AppChoiceChip(
          key: ValueKey('proctor.limit.force.$k'),
          label: proctorForcedName(k),
          selected: l.forced.contains(k),
          onTap: ce != null && ce.forced.contains(k)
              ? null
              : () => onChanged(l.copyWith(forced: {...l.forced.where((x) => x != k), if (!l.forced.contains(k)) k})),
        ),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      sw('teacher', t('يغيّر المعلم إعدادات القاعة', 'Teachers may change the exam hall'), t('وإلا يبدأ كل اختبار من الافتراضي ولا يتغير', 'Otherwise every exam keeps the default'),
          l.teacherCanChange, ce?.teacherCanChange ?? true, (v) => onChanged(l.copyWith(teacherCanChange: v))),
      sw('lock', t('السماح بقفل الاختبار', 'Allow locking the exam'), t('وإلا تُعلَّم المحاولة للمراجعة فقط', 'Otherwise the attempt is only flagged'), l.allowLock,
          ce?.allowLock ?? true, (v) => onChanged(l.copyWith(allowLock: v))),
      sw('photos', t('السماح بصور الأدلة', 'Allow evidence photos'), t('كاميرا الطالب عند مخالفة محسوبة', 'The student\'s camera at a counted event'), l.allowEvidencePhotos,
          ce?.allowEvidencePhotos ?? true, (v) => onChanged(l.copyWith(allowEvidencePhotos: v))),
      AppSpace.gapSm,
      Text(t('خيارات تفرضها على كل اختبار', 'Options required on every exam'), style: AppType.section(context)),
      AppSpace.gapXs,
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: forceable),
      AppSpace.gapSm,
      SupGrid(stretch: false, gap: AppSpace.sm, runGap: AppSpace.xs, min: AppWidth.control, children: [
        num('leave_min', t('أقل مهلة خروج', 'Shortest leave time'), l.leaveMin, ce?.leaveMin ?? 1, l.leaveMax, (v) => onChanged(l.copyWith(leaveMin: v)), unit: t('ثانية', 'seconds')),
        num('leave_max', t('أطول مهلة خروج', 'Longest leave time'), l.leaveMax, l.leaveMin, ce?.leaveMax ?? 600, (v) => onChanged(l.copyWith(leaveMax: v)), unit: t('ثانية', 'seconds')),
        num('look_min', t('أقل التفاتات', 'Fewest look-aways'), l.lookMin, ce?.lookMin ?? 1, l.lookMax, (v) => onChanged(l.copyWith(lookMin: v))),
        num('look_max', t('أكثر التفاتات', 'Most look-aways'), l.lookMax, l.lookMin, ce?.lookMax ?? 50, (v) => onChanged(l.copyWith(lookMax: v))),
        num('retention', t('حفظ صور الأدلة', 'Keep evidence photos'), l.retentionDays, 1, ce?.retentionDays ?? 365, (v) => onChanged(l.copyWith(retentionDays: v)),
            unit: t('يومًا', 'days')),
      ]),
    ]);
  }
}

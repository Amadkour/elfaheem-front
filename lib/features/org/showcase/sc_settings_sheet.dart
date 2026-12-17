// lib/features/org/showcase/sc_settings_sheet.dart — «إعدادات المعرض» (faculty admin only, SHOWCASE_PLAN §6.6): switch the
// showcase on, open or close student submissions, require a supervisor, set how many projects the faculty front
// holds, the video size limit and the award names. The server replaces the whole object, so the save sends every
// field (`ScSettings.toBody`); the public page switch (Phase 3) is not offered yet and keeps its value.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../admin/admin_common.dart' show t;
import 'sc_highlights_editor.dart' show scAwardChoices;
import 'sc_models.dart';
import 'sc_texts.dart';

/// The form (plain values: it hands the edited settings to [onSave] and closes when that answers true).
class ScSettingsSheet extends StatefulWidget {
  const ScSettingsSheet({super.key, required this.initial, required this.onSave});

  final ScSettings initial;
  final Future<bool> Function(ScSettings settings) onSave;

  @override
  State<ScSettingsSheet> createState() => _ScSettingsSheetState();
}

class _ScSettingsSheetState extends State<ScSettingsSheet> {
  late ScSettings _s = widget.initial.copyWith(awards: scAwardChoices(widget.initial));
  late final List<TextEditingController> _ar = [for (final a in _s.awards) TextEditingController(text: a.labelAr ?? '')];
  late final List<TextEditingController> _en = [for (final a in _s.awards) TextEditingController(text: a.labelEn ?? '')];
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [..._ar, ..._en]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _stepper(String label, int value, int min, int max, int step, ValueChanged<int> on, {String? unit, required String id}) {
    final c = context.colors;
    return Row(children: [
      Expanded(child: Text(label, style: AppType.row(context))),
      IconButton(
        key: ValueKey('sc.settings.$id.minus'),
        tooltip: t('أقل', 'Less'),
        constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
        onPressed: value - step < min ? null : () => on(value - step),
        icon: const Icon(Icons.remove_circle_outline_rounded),
      ),
      SizedBox(
        width: AppSpace.xxxl,
        child: Text(unit == null ? '$value' : '$value $unit', textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
      ),
      IconButton(
        key: ValueKey('sc.settings.$id.plus'),
        tooltip: t('أكثر', 'More'),
        constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
        onPressed: value + step > max ? null : () => on(value + step),
        icon: const Icon(Icons.add_circle_outline_rounded),
      ),
    ]);
  }

  /// The settings as edited, award names included.
  ScSettings get edited => _s.copyWith(awards: [
        for (final (i, a) in _s.awards.indexed)
          ScAward(
            key: a.key,
            labelAr: _ar[i].text.trim().isEmpty ? null : _ar[i].text.trim(),
            labelEn: _en[i].text.trim().isEmpty ? null : _en[i].text.trim(),
          ),
      ]);

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await widget.onSave(edited);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(
      title: t('إعدادات المعرض', 'Showcase settings'),
      icon: Icons.tune_rounded,
      footer: AppButton(key: const ValueKey('sc.settings.save'), label: t('حفظ', 'Save'), expand: true, busy: _busy, onPressed: _busy ? null : _save),
      children: [
        AppSwitchTile(key: const ValueKey('sc.settings.enabled'), title: t('تفعيل المعرض', 'Showcase on'), subtitle: t('يخفي المعرض كله عن الأعضاء عند الإيقاف', 'Hides the whole showcase from members when off'), value: _s.enabled, onChanged: (v) => setState(() => _s = _s.copyWith(enabled: v))),
        AppSwitchTile(key: const ValueKey('sc.settings.submit'), title: t('السماح للطلاب بإضافة مشاريعهم', 'Let students add their projects'), value: _s.allowSubmit, onChanged: (v) => setState(() => _s = _s.copyWith(allowSubmit: v))),
        AppSwitchTile(key: const ValueKey('sc.settings.supervisor'), title: t('اشتراط مشرف على المشروع', 'Require a supervisor'), value: _s.requireSupervisor, onChanged: (v) => setState(() => _s = _s.copyWith(requireSupervisor: v))),
        AppSpace.gapSm,
        _stepper(t('أقصى عدد في واجهة الكلية', 'Most projects on the faculty front'), _s.maxFeatured, 1, 24, 1, (v) => setState(() => _s = _s.copyWith(maxFeatured: v)), id: 'max'),
        _stepper(t('أقصى حجم للفيديو', 'Video size limit'), _s.videoMaxMb, 50, 2000, 50, (v) => setState(() => _s = _s.copyWith(videoMaxMb: v)), unit: t('م.ب', 'MB'), id: 'video'),
        AppSpace.gapMd,
        Text(t('أسماء التكريمات', 'Award names'), style: AppType.section(context)),
        AppSpace.gapXs,
        for (final (i, a) in _s.awards.indexed) ...[
          Text(scAwardLabel(a.key), style: AppType.label(context)),
          AppSpace.gapXs,
          LayoutBuilder(builder: (context, box) {
            final fa = AppField(key: ValueKey('sc.settings.award.${a.key}.ar'), controller: _ar[i], label: t('بالعربية', 'Arabic'), hint: scAwardLabel(a.key), maxLength: 40);
            final fe = AppField(key: ValueKey('sc.settings.award.${a.key}.en'), controller: _en[i], label: t('بالإنجليزية', 'English'), hint: scAwardLabel(a.key), maxLength: 40, ltr: true);
            return box.maxWidth >= 480
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: fa), AppSpace.gapSm, Expanded(child: fe)])
                : Column(children: [fa, AppSpace.gapSm, fe]);
          }),
          AppSpace.gapSm,
        ],
      ],
    );
  }
}

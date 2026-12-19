// The settings page's pieces (exams redesign P3, png/t14*). Plain values only.
//
//   WsSettingsNav       the sections: a side list on a wide page
//   WsSettingsCard      one section: its title, its rows with hairlines, the limits line under them
//   WsSwitchFact        a label and a switch on one line
//   askWsNumber         «المدة لكل طالب» / «عدد المحاولات»: a stepper (and quick picks) in a small sheet
//   askWsChoice         one of a few, as radio rows in a small sheet
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/hub/tea_sections.dart' show TeaStepper;
import 'package:flutter_education_app/features/exams/workspace/frame/settings_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/ws_layout.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

IconData wsSectionIcon(WsSettingsSection s) => switch (s) {
      WsSettingsSection.time => Icons.schedule_rounded,
      WsSettingsSection.entry => Icons.lock_outline_rounded,
      WsSettingsSection.students => Icons.groups_2_outlined,
      WsSettingsSection.results => Icons.visibility_outlined,
      WsSettingsSection.proctoring => Icons.verified_user_outlined,
      WsSettingsSection.fields => Icons.description_outlined,
      WsSettingsSection.scope => Icons.layers_outlined,
      WsSettingsSection.paper => Icons.print_outlined,
    };

class WsSettingsNav extends StatelessWidget {
  const WsSettingsNav({super.key, required this.sections, required this.selected, required this.onSelected});
  final List<WsSettingsSection> sections;
  final WsSettingsSection selected;
  final ValueChanged<WsSettingsSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.primaryTone;
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final (i, s) in sections.indexed) ...[
          if (i > 0) const WsHairline(),
          Semantics(
            selected: s == selected,
            button: true,
            child: Material(
              color: s == selected ? Color.lerp(c.cardBg, tone.tint, 0.5) : Colors.transparent,
              borderRadius: AppRadius.controlAll,
              child: InkWell(
                key: ValueKey('xw.set.nav.${s.name}'),
                onTap: () => onSelected(s),
                borderRadius: AppRadius.controlAll,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.sm),
                  child: Row(children: [
                    Container(
                      width: AppSpace.xl + AppSpace.xxs,
                      height: AppSpace.xl + AppSpace.xxs,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: s == selected ? tone.tint : c.kit.track, borderRadius: AppRadius.chipAll),
                      child: Icon(wsSectionIcon(s), size: AppIconSize.sm, color: s == selected ? tone.ink : c.textMedium),
                    ),
                    AppSpace.gapSm,
                    Expanded(child: Text(wsSectionTitle(s), style: AppType.row(context))),
                  ]),
                ),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

class WsSettingsCard extends StatelessWidget {
  const WsSettingsCard({super.key, required this.section, required this.children, this.limits = const [], this.note});
  final WsSettingsSection section;
  final List<Widget> children;
  final List<String> limits;

  /// A sentence under the title.
  final String? note;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Semantics(header: true, child: Text(wsSectionTitle(section), style: AppType.section(context))),
          if (note != null) Text(note!, style: AppType.meta(context)),
          AppSpace.gapXs,
          for (final (i, w) in children.indexed) ...[if (i > 0) const WsHairline(), w],
          for (final l in limits) Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: Text(l, style: AppType.meta(context))),
        ]),
      );
}

class WsSwitchFact extends StatelessWidget {
  const WsSwitchFact({super.key, required this.label, required this.value, required this.onChanged, this.lockReason});
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? lockReason;

  @override
  Widget build(BuildContext context) {
    final locked = lockReason != null;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        MergeSemantics(
          child: Row(children: [
            Expanded(child: Text(label, style: AppType.body(context).copyWith(color: context.colors.textMedium))),
            AppSpace.gapXs,
            AppSwitch(value: value, onChanged: locked ? null : onChanged),
          ]),
        ),
        if (locked && lockReason!.isNotEmpty)
          Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: Text(lockReason!, style: AppType.meta(context))),
      ]),
    );
  }
}

typedef WsNumberAnswer = ({int? value});

/// [none]: what null means («حتى الإغلاق»); without it the number has a floor of [min]. Pops the chosen number.
Future<WsNumberAnswer?> askWsNumber(BuildContext context,
        {required String title,
        required int? value,
        required String Function(int n) words,
        String? none,
        String? line,
        int step = 1,
        int min = 1,
        int max = 1440,
        List<int> quick = const []}) =>
    showAppSheet<WsNumberAnswer>(
        context, (_) => _NumberSheet(title: title, value: value, words: words, none: none, line: line, step: step, min: min, max: max, quick: quick));

class _NumberSheet extends StatefulWidget {
  const _NumberSheet({required this.title, required this.value, required this.words, this.none, this.line, required this.step, required this.min, required this.max, required this.quick});
  final String title;
  final int? value;
  final String Function(int n) words;
  final String? none, line;
  final int step, min, max;
  final List<int> quick;

  @override
  State<_NumberSheet> createState() => _NumberSheetState();
}

class _NumberSheetState extends State<_NumberSheet> {
  late int? _v = widget.value;

  @override
  Widget build(BuildContext context) {
    final v = _v, w = widget;
    return AppSheetContent(
      icon: Icons.tune_rounded,
      title: w.title,
      footer: AppButton.primary(key: const ValueKey('xw.n.done'), label: xw('xw_done'), expand: true, onPressed: () => Navigator.of(context).pop((value: _v))),
      children: [
        if (w.line != null) ...[Text(w.line!, style: AppType.meta(context)), AppSpace.gapSm],
        Center(
          child: TeaStepper(
            valueKey: const ValueKey('xw.n.value'),
            value: v == null ? w.none ?? '—' : w.words(v),
            width: AppTouch.min * 3,
            label: w.title,
            less: xw('xw_less'),
            more: xw('xw_more_n'),
            onMinus: v == null || v <= w.min ? null : () => setState(() => _v = (v - w.step).clamp(w.min, w.max)),
            onPlus: v != null && v >= w.max ? null : () => setState(() => _v = ((v ?? w.min - w.step) + w.step).clamp(w.min, w.max)),
          ),
        ),
        if (w.quick.isNotEmpty || w.none != null) ...[
          AppSpace.gapMd,
          Wrap(alignment: WrapAlignment.center, spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final q in w.quick) AppChip(key: ValueKey('xw.n.$q'), label: w.words(q), selected: v == q, onTap: () => setState(() => _v = q)),
            if (w.none != null) AppChip(key: const ValueKey('xw.n.none'), label: w.none!, selected: v == null, onTap: () => setState(() => _v = null)),
          ]),
        ],
      ],
    );
  }
}

Future<String?> askWsChoice(BuildContext context,
        {required String title, required String value, required List<({String id, String label, String? line})> options}) =>
    showAppSheet<String>(
        context,
        (ctx) => AppSheetContent(icon: Icons.tune_rounded, title: title, children: [
              for (final o in options) ...[
                AppTile(
                  key: ValueKey('xw.choice.${o.id}'),
                  title: o.label,
                  subtitle: o.line,
                  selected: o.id == value,
                  trailing: Icon(o.id == value ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      color: o.id == value ? ctx.colors.primary : ctx.colors.textLight),
                  onTap: () => Navigator.of(ctx).pop(o.id),
                ),
                AppSpace.gapXs,
              ],
            ]));

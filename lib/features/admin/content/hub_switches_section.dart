// lib/features/admin/content/hub_switches_section.dart — the "Learning hubs" group of the module switches page (super
// admin): each hub's main switch, and its parts under it. A switch is saved at once, on every platform (the apps follow
// by themselves); switching a whole hub off asks first. GET | PUT /api/v1/admin/hubs (api_content.md §5).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/hubs/admin_content.dart';

import '../adm_kit.dart';
import '../sup/sup_parts_d.dart';
import 'content_words.dart';

class HubSwitchesSection extends StatefulWidget {
  const HubSwitchesSection({super.key, this.api, this.onChanged});

  final AdminContentApi? api;

  /// After a saved switch (the page's other lists show the same keys).
  final VoidCallback? onChanged;

  @override
  State<HubSwitchesSection> createState() => _HubSwitchesSectionState();
}

class _HubSwitchesSectionState extends State<HubSwitchesSection> {
  late final AdminContentApi _api = widget.api ?? AdminContentApi();
  List<HubSwitchGroup>? _hubs;
  String? _error;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final h = await _api.hubs();
      if (mounted) setState(() => _hubs = h);
    } catch (e) {
      if (mounted) setState(() => _error = contentErrorText(e));
    }
  }

  Future<void> _set(HubSwitchGroup g, HubSwitch s, bool on) async {
    if (!on && s.main) {
      final ok = await showSupConfirm(
        context,
        title: 'cm_hub_off_q'.tr.replaceAll('{x}', s.title.text),
        confirmLabel: 'cm_hub_off'.tr,
        icon: Icons.power_settings_new_rounded,
        danger: true,
        consequences: [SupConsequence('cm_hub_off_c1'.tr, warn: true), SupConsequence('cm_hub_off_c2'.tr)],
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy.add(s.key));
    try {
      final h = await _api.setSwitches({s.key: on});
      if (!mounted) return;
      setState(() => _hubs = h);
      showAppNotice((on ? 'cm_hub_on_done' : 'cm_hub_off_done').tr.replaceAll('{x}', s.title.text));
      widget.onChanged?.call();
    } catch (e) {
      showAppNotice(contentErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(s.key));
    }
  }

  @override
  Widget build(BuildContext context) {
    final hubs = _hubs;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AdmSecHeading(title: 'cm_hubs'.tr),
      Text('cm_hubs_d'.tr, style: AppType.meta(context)),
      AppSpace.gapSm,
      if (hubs != null)
        SupGrid(min: AppWidth.reading.max, children: [
          for (final g in hubs) HubSwitchesCard(key: ValueKey('hubs.${g.key}'), group: g, busy: _busy, onSet: (s, on) => _set(g, s, on)),
        ])
      else if (_error != null)
        AppCard(child: AppErrorState(message: _error, onRetry: _load))
      else
        const AppListSkeleton(items: 2, padding: EdgeInsets.zero),
    ]);
  }
}

/// One hub: its main switch, then its parts (the first few, the rest on demand).
class HubSwitchesCard extends StatefulWidget {
  const HubSwitchesCard({super.key, required this.group, required this.onSet, this.busy = const {}});

  final HubSwitchGroup group;
  final Set<String> busy;
  final void Function(HubSwitch s, bool on) onSet;

  @override
  State<HubSwitchesCard> createState() => _HubSwitchesCardState();
}

class _HubSwitchesCardState extends State<HubSwitchesCard> {
  static const _few = 4;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final kit = context.colors.kit;
    final (IconData icon, KitTone tone) = switch (g.key) {
      'games' => (Icons.sports_esports_rounded, kit.accent(AppAccent.grape)),
      'quran' => (Icons.menu_book_rounded, kit.ok),
      'nahw' => (Icons.spellcheck_rounded, kit.accent(AppAccent.sky)),
      'admin' => (Icons.admin_panel_settings_outlined, kit.accent(AppAccent.sun)),
      _ => (Icons.widgets_outlined, kit.accent(AppAccent.mint)),
    };
    final main = [for (final s in g.switches) if (s.main) s];
    final rest = [for (final s in g.switches) if (!s.main) s];
    final off = rest.where((s) => !s.on).length;
    final shown = _all || rest.length <= _few + 1 ? rest : rest.take(_few).toList();
    Widget row(HubSwitch s, {bool last = false, Widget? leading}) => SupSwitchRow(
          key: ValueKey('hubs.switch.${s.key}'),
          title: s.title.isEmpty ? s.key : s.title.text,
          subtitle: s.main ? 'cm_hub_main_d'.tr : null,
          leading: leading,
          value: s.on,
          last: last,
          badges: [if (s.partial) SupTag('cm_hub_partial'.tr.replaceAll('{x}', s.platformsOff.map((p) => contentWord('cm_pf_$p', p)).join('، ')), tone: kit.warn)],
          onChanged: widget.busy.contains(s.key) ? null : (v) => widget.onSet(s, v),
        );
    // the same box as the module cards above it
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: SupPanel.pad - AppSpace.xxs, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: context.colors.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.cardWide),
        border: Border.all(color: context.colors.divider, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (main.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Row(children: [AdmGlyph(icon, tone), AppSpace.gapSm, Expanded(child: Text(g.title.text, style: AppType.bodyStrong(context)))]),
          ),
        for (final s in main) row(s, last: rest.isEmpty, leading: AdmGlyph(icon, tone)),
        for (final (i, s) in shown.indexed) row(s, last: i == shown.length - 1),
        if (rest.length > _few + 1)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AdmLink(
              label: _all
                  ? 'cm_hub_fewer'.tr
                  : 'cm_hub_all'.tr.replaceAll('{n}', appNumber(rest.length)) + (off == 0 ? '' : ' (${'cm_hub_n_off'.tr.replaceAll('{n}', appNumber(off))})'),
              onTap: () => setState(() => _all = !_all),
            ),
          ),
      ]),
    );
  }
}

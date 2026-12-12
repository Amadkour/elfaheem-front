// lib/features/admin/governance/role_reach.dart
//
// How much of a permission area a role holds (all of it, part of it, none), its words, its mark in the roles table and
// the short "what they can do" list of the invite sheet.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'gov_api.dart' show PermGroup;

enum RoleReach { full, part, none }

RoleReach reachOf(Iterable<String> permissions, PermGroup g) {
  final n = g.items.where((i) => permissions.contains(i.key)).length;
  return n == 0 ? RoleReach.none : (n == g.items.length ? RoleReach.full : RoleReach.part);
}

String reachText(RoleReach r) => switch (r) { RoleReach.full => 'a2i_ro_full'.tr, RoleReach.part => 'a2i_ro_part'.tr, RoleReach.none => 'a2i_ro_none'.tr };

/// The table's mark: a green check, a sky eye, a quiet cross.
class RoleReachMark extends StatelessWidget {
  const RoleReachMark(this.reach, {super.key, this.small = false});

  final RoleReach reach;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (tone, icon) = switch (reach) {
      RoleReach.full => (c.kit.ok, Icons.check_rounded),
      RoleReach.part => (c.kit.accent(AppAccent.sky), Icons.visibility_outlined),
      RoleReach.none => (KitTone(c.kit.line, c.kit.line.withValues(alpha: c.kit.line.a * .6), c.textLight), Icons.close_rounded),
    };
    final solid = reach == RoleReach.full;
    final side = small ? AppSpace.md + AppSpace.hair : AppSpace.lg;
    return Semantics(
      label: reachText(reach),
      child: Container(
        width: side,
        height: side,
        decoration: BoxDecoration(color: solid ? tone.color : tone.tint, borderRadius: BorderRadius.circular(AppRadius.chip - AppSpace.hair)),
        child: Icon(icon, size: small ? AppIconSize.xs : AppIconSize.sm, color: solid ? c.onHero : tone.ink),
      ),
    );
  }
}

/// "What they can do": one line per area with how much of it the role holds.
class RoleReachList extends StatelessWidget {
  const RoleReachList({super.key, required this.title, required this.catalog, required this.permissions});

  final String title;
  final List<PermGroup> catalog;
  final Iterable<String> permissions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md - AppSpace.hair),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.cardWide), border: Border.all(color: c.kit.line, width: AppBorder.hairline)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(title, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
        AppSpace.gapXs,
        for (final g in catalog)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs + AppBorder.hairline),
            child: Row(children: [
              Expanded(child: Text(g.title, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w500))),
              AppSpace.gapSm,
              AppStatusBadge(
                label: reachText(reachOf(permissions, g)),
                tone: switch (reachOf(permissions, g)) { RoleReach.full => AppTone.success, RoleReach.part => AppTone.warning, RoleReach.none => AppTone.neutral },
                dense: true,
              ),
            ]),
          ),
      ]),
    );
  }
}

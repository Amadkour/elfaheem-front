// lib/features/org/govorg/go_common.dart — what every gov-org page shares: the loader (with the «off» state),
// the unit tile, the kind icons and the push helper.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import 'go_models.dart';

Future<void> goPush(BuildContext context, Widget page) => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));

IconData goKindIcon(String kind) => switch (kind) {
      'academic_department' => Icons.school_rounded,
      'administration' => Icons.badge_rounded,
      'special_unit' => Icons.hub_rounded,
      'council' => Icons.gavel_rounded,
      'committee' => Icons.groups_rounded,
      'control' => Icons.fact_check_rounded,
      'office' => Icons.meeting_room_rounded,
      _ => Icons.account_tree_rounded,
    };

/// A Unit as a UX-R16 tile: name, the head's name (or «شاغر»), the status chip when it is not active.
Widget goUnitTile(BuildContext context, GoUnit u, {VoidCallback? onTap}) {
  final head = u.isCouncil ? null : (u.vacant ? '${u.headTitle.isEmpty ? gs('head') : u.headTitle}: ${gs('vacant')}' : u.headName);
  return GovTile(
    icon: goKindIcon(u.kind),
    title: u.name,
    description: head ?? (u.mission.isEmpty ? null : u.mission),
    chip: u.status == 'active' ? null : GovStatusChip(label: gs('unit_${u.status}'), category: GovChipCategory.inactive),
    onTap: onTap,
  );
}

/// Loads [load] once (and again on retry / [GoLoaderState.reload]); `gov_org_off` draws the «off» state.
class GoLoader<T> extends StatefulWidget {
  const GoLoader({super.key, required this.load, required this.builder});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<GoLoader<T>> createState() => GoLoaderState<T>();
}

class GoLoaderState<T> extends State<GoLoader<T>> {
  T? _data;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() => _loading = true);
    try {
      final d = await widget.load();
      if (!mounted) return;
      setState(() {
        _data = d;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = _error;
    if (_data == null && e != null) {
      final code = ApiException.from(e).code;
      if (code == 'gov_org_off') return AppEmpty(icon: Icons.account_balance_rounded, title: gs('off_title'), message: gs('off_body'));
      if (code == 'gov_forbidden') return AppEmpty(icon: Icons.lock_outline_rounded, title: gs('forbidden_title'), message: gs('forbidden_body'));
    }
    return AppStateView<T>(loading: _loading, error: e, data: _data, onRetry: reload, builder: (ctx, d) => widget.builder(ctx, d, reload));
  }
}

/// A titled section of a page (a zone of the role home, a block of a tab).
class GoSection extends StatelessWidget {
  const GoSection({super.key, required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Semantics(header: true, child: Text(title, style: AppType.section(context)))),
          if (trailing != null) Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, child: trailing!)),   // a long action label wraps, never overflows
        ]),
        const SizedBox(height: AppSpace.sm),
        child,
      ]),
    );
  }
}

/// A one-line empty state inside a section (the zone exists, its content arrives in a later phase or is empty).
class GoQuiet extends StatelessWidget {
  const GoQuiet(this.text, {super.key, this.icon = Icons.inbox_outlined});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      variant: AppCardVariant.flat,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Row(children: [
        Icon(icon, size: AppIconSize.md, color: c.textMedium),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(text, style: AppType.body(context).copyWith(color: c.textMedium))),
      ]),
    );
  }
}

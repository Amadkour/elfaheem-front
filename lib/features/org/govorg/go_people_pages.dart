// lib/features/org/govorg/go_people_pages.dart — «المناصب» (positions with their holders: assign, end) and
// «ما يحتاج تأكيد الكلية» (the register of D1.8: confirm or defer each question, with the settings it governs).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import '../../admin/admin_common.dart' show confirm;
import '../governance/gov_ui.dart' show pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_api.dart';
import 'go_common.dart';
import 'go_models.dart';

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);

/// A position's holder line: «شاغر», or the name with the basis and the decision number.
String goHolderLine(GoPosition p) {
  final h = p.holder;
  if (h == null) return gs('vacant');
  final parts = [h.name ?? '#${h.userId}', gs('basis_${h.basis}'), if ((h.decisionNo ?? '').isNotEmpty) '${gs('decision_no')} ${h.decisionNo}'];
  return parts.join(' · ');
}

class GoPositionsPage extends StatelessWidget {
  const GoPositionsPage({super.key, required this.orgId});

  final int orgId;

  Future<void> _assign(BuildContext context, GoPosition p, Future<void> Function() reload) async {
    final who = await pickGovPerson(context, orgId, title: p.title, selectedId: p.holder?.userId);
    if (who == null) return;
    final r = await orgCall(() => GoApi(orgId).assign(p.id, {'user_id': who.id, 'basis': 'appointed'}), ok: gs('saved'));
    if (r.ok) await reload();
  }

  Future<void> _end(BuildContext context, GoPosition p, Future<void> Function() reload) async {
    if (!await confirm(context, message: gs('position_end_confirm'), danger: true)) return;
    final r = await orgCall(() => GoApi(orgId).endPosition(p.id), ok: gs('saved'));
    if (r.ok) await reload();
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('positions_title'),
      width: AppWidth.content,
      child: GoLoader<(List<GoPosition>, bool)>(
        load: () => GoApi(orgId).positions(),
        builder: (context, d, reload) {
          final (list, canAssign) = d;
          if (list.isEmpty) return Center(child: AppEmpty(icon: Icons.workspace_premium_rounded, title: gs('positions_empty')));
          return ListView(padding: _pad, children: [
            for (final p in list)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: AppCard(
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.title, style: AppType.bodyStrong(context)),
                        const SizedBox(height: AppSpace.xxs),
                        Text(goHolderLine(p), style: AppType.label(context).copyWith(color: context.colors.textMedium)),
                      ]),
                    ),
                    if (p.vacant) GovStatusChip(label: gs('vacant'), category: GovChipCategory.waitingApplicant),
                    if (canAssign)
                      PopupMenuButton<String>(
                        tooltip: gs('more'),
                        onSelected: (a) => a == 'end' ? _end(context, p, reload) : _assign(context, p, reload),
                        itemBuilder: (_) => [
                          PopupMenuItem(value: 'assign', child: Text(p.vacant ? gs('position_assign') : gs('position_replace'))),
                          if (!p.vacant) PopupMenuItem(value: 'end', child: Text(gs('position_end'))),
                        ],
                      ),
                  ]),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

GovChipCategory goConfirmCategory(String state) => switch (state) {
      'confirmed' || 'edited' => GovChipCategory.positive,
      'deferred' => GovChipCategory.waitingApplicant,
      _ => GovChipCategory.withUnit,
    };

class GoRegisterPage extends StatelessWidget {
  const GoRegisterPage({super.key, required this.orgId});

  final int orgId;

  Future<void> _decide(GoConfirmItem it, String action, Future<void> Function() reload) async {
    final r = await orgCall(() => GoApi(orgId).decide(it.key, action), ok: gs('saved'));
    if (r.ok) await reload();
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('register_title'),
      subtitle: gs('register_sub'),
      width: AppWidth.reading,
      child: GoLoader<(List<GoConfirmItem>, int)>(
        load: () => GoApi(orgId).register(),
        builder: (context, d, reload) {
          final (items, _) = d;
          if (items.isEmpty) return Center(child: AppEmpty(icon: Icons.fact_check_rounded, title: gs('register_empty')));
          final c = context.colors;
          return ListView(padding: _pad, children: [
            for (final it in items)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text(it.key, style: AppType.label(context).copyWith(color: c.textMedium))),
                      GovStatusChip(label: gs('confirm_${it.state}'), category: goConfirmCategory(it.state)),
                    ]),
                    const SizedBox(height: AppSpace.xs),
                    Text(it.question, style: AppType.bodyStrong(context)),
                    for (final s in it.settings) ...[
                      const SizedBox(height: AppSpace.xxs),
                      Text('${s.label}: ${s.valueText}', style: AppType.label(context).copyWith(color: c.textMedium)),
                    ],
                    if (it.pending) ...[
                      const SizedBox(height: AppSpace.sm),
                      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                        AppButton(label: gs('confirm_action'), icon: Icons.check_rounded, size: AppButtonSize.sm, onPressed: () => _decide(it, 'confirm', reload)),
                        if (it.state != 'deferred')
                          AppButton(label: gs('defer_action'), variant: AppButtonVariant.secondary, size: AppButtonSize.sm, onPressed: () => _decide(it, 'defer', reload)),
                      ]),
                    ],
                  ]),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

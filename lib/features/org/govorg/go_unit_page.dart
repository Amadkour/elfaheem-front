// lib/features/org/govorg/go_unit_page.dart — the unit shell (UX-R5): the fixed rail of eight tabs, in the fixed
// order, only the tabs the caller may open (the server decides, `tabs` of GET /units/{id}). Phase 1 fills
// «نظرة عامة», «الأعضاء والصلاحيات» (with «من يستقبل ماذا») and «الإعدادات»; Phase 2 the guide, services, inbox and
// people served (go_unit_tabs.dart); «التقارير» shows its designed empty state until its phase.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import '../../admin/admin_common.dart' show askText, confirm;
import '../governance/gov_ui.dart' show pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall, orgErrorText;
import 'go_api.dart';
import 'go_common.dart';
import 'go_acad_pages.dart' show goAcadUnitCards;
import 'go_fin_pages.dart' show goFinUnitCards;
import 'go_hr_pages.dart' show goHrUnitCards;
import 'go_pg_pages.dart' show goPgUnitCards;
import 'go_slc_pages.dart' show goSlcUnitCards;
import 'go_space_pages.dart' show goSpaceUnitCards;
import 'go_ctl_pages.dart' show goCtlUnitCards;
import 'go_prw_pages.dart' show goPrwUnitCards;
import 'go_sa_pages.dart' show GoSaHomePage;
import 'go_models.dart';
import 'go_unit_tabs.dart';

IconData goTabIcon(String key) => switch (key) {
      'overview' => Icons.dashboard_rounded,
      'regulation' => Icons.menu_book_rounded,
      'services' => Icons.room_service_rounded,
      'inbox' => Icons.inbox_rounded,
      'beneficiaries' => Icons.people_alt_rounded,
      'members' => Icons.manage_accounts_rounded,
      'reports' => Icons.insights_rounded,
      'settings' => Icons.tune_rounded,
      _ => Icons.circle_outlined,
    };

class GoUnitPage extends StatefulWidget {
  const GoUnitPage({super.key, required this.orgId, required this.unitId});

  final int orgId;
  final int unitId;

  @override
  State<GoUnitPage> createState() => _GoUnitPageState();
}

class _GoUnitPageState extends State<GoUnitPage> {
  String _tab = 'overview';
  final _loader = GlobalKey<GoLoaderState<GoUnit>>();

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('unit'),
      child: GoLoader<GoUnit>(
        key: _loader,
        load: () => GoApi(widget.orgId).unit(widget.unitId),
        builder: (context, u, reload) {
          final tabs = u.tabs.isEmpty ? const [GoTab('overview', '')] : u.tabs;
          final sel = tabs.any((t) => t.key == _tab) ? _tab : tabs.first.key;
          return AppSideTabsFrame(
            items: [for (final t in tabs) AppSideTabItem(id: t.key, label: gs('tab_${t.key}'), icon: goTabIcon(t.key))],
            selectedId: sel,
            onSelected: (k) => setState(() => _tab = k),
            child: switch (sel) {
              'overview' => _Overview(orgId: widget.orgId, unit: u),
              'members' => GoMembersTab(orgId: widget.orgId, unit: u),
              'regulation' => GoGuideTab(orgId: widget.orgId, unit: u),
              'services' => GoUnitServicesTab(orgId: widget.orgId, unit: u),
              'inbox' => GoInboxTab(orgId: widget.orgId, unit: u),
              'beneficiaries' => GoPeopleTab(orgId: widget.orgId, unit: u),
              'settings' => _Settings(orgId: widget.orgId, unit: u, reload: reload),
              _ => _Later(tab: sel),
            },
          );
        },
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.orgId, required this.unit});

  final int orgId;
  final GoUnit unit;

  @override
  Widget build(BuildContext context) {
    final u = unit;
    final c = context.colors;
    return ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
      Text(u.name, style: AppType.pageTitle(context)),
      const SizedBox(height: AppSpace.xs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppStatusBadge(label: gs('kind_${u.kind}'), icon: goKindIcon(u.kind), dense: true),
        GovStatusChip(label: gs('unit_${u.status}'), category: u.status == 'active' ? GovChipCategory.positive : GovChipCategory.inactive),
        if (u.restricted) AppStatusBadge(label: gs('restricted'), tone: AppTone.warning, icon: Icons.lock_rounded, dense: true),
      ]),
      if (u.mission.isNotEmpty) ...[
        const SizedBox(height: AppSpace.md),
        Text(u.mission, style: AppType.body(context)),
      ],
      const SizedBox(height: AppSpace.lg),
      if (u.templateKeys.contains('student_affairs')) ...[
        AppActionCard(icon: Icons.how_to_reg_rounded, title: gs('sa_title'), subtitle: gs('sa_card_sub'), onTap: () => goPush(context, GoSaHomePage(orgId: orgId))),
        const SizedBox(height: AppSpace.lg),
      ],
      for (final w in goAcadUnitCards(context, orgId, u)) ...[w, const SizedBox(height: AppSpace.sm)],
      for (final w in goSpaceUnitCards(context, orgId, u)) ...[w, const SizedBox(height: AppSpace.sm)],
      for (final w in goCtlUnitCards(context, orgId, u)) ...[w, const SizedBox(height: AppSpace.sm)],
      for (final w in goHrUnitCards(context, orgId, u)) ...[w, const SizedBox(height: AppSpace.sm)],
      for (final w in goFinUnitCards(context, orgId, u)) ...[w, const SizedBox(height: AppSpace.sm)],
      for (final w in goPrwUnitCards(context, orgId, u)) ...[w, const SizedBox(height: AppSpace.sm)],
      for (final w in goPgUnitCards(context, orgId, u)) ...[w, const SizedBox(height: AppSpace.sm)],
      ...goSlcUnitCards(context, orgId, u),
      if (!u.isCouncil)
        GoSection(
          title: u.headTitle.isEmpty ? gs('head') : u.headTitle,
          child: AppCard(
            child: Row(children: [
              Icon(u.vacant ? Icons.person_off_rounded : Icons.person_rounded, color: u.vacant ? c.textMedium : c.primary),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(u.vacant ? gs('vacant') : (u.headName ?? ''), style: AppType.bodyStrong(context))),
            ]),
          ),
        ),
      if (u.merged.isNotEmpty)
        GoSection(title: gs('merged'), child: Text(u.merged.join('، '), style: AppType.body(context))),
      GoSection(
        title: gs('children'),
        child: u.children.isEmpty
            ? GoQuiet(gs('children_empty'))
            : GovTileGrid(children: [for (final k in u.children) goUnitTile(context, k, onTap: () => goPush(context, GoUnitPage(orgId: orgId, unitId: k.id)))]),
      ),
    ]);
  }
}

/// A fixed tab whose content belongs to a later phase: its designed empty state.
class _Later extends StatelessWidget {
  const _Later({required this.tab});

  final String tab;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: AppEmpty(icon: goTabIcon(tab), title: gs('tab_$tab'), message: gs('empty_$tab')),
        ),
      );
}

/// «الأعضاء والصلاحيات»: members, the deputy, ending a membership (history stays), and the grid «من يستقبل ماذا».
class GoMembersTab extends StatefulWidget {
  const GoMembersTab({super.key, required this.orgId, required this.unit});

  final int orgId;
  final GoUnit unit;

  @override
  State<GoMembersTab> createState() => _GoMembersTabState();
}

class _GoMembersTabState extends State<GoMembersTab> {
  final _key = GlobalKey<GoLoaderState<(List<GoMember>, bool)>>();

  GoApi get _api => GoApi(widget.orgId);

  Future<void> _add() async {
    final p = await pickGovPerson(context, widget.orgId, title: gs('members_add'));
    if (p == null) return;
    final r = await orgCall(() => _api.addMember(widget.unit.id, p.id), ok: gs('saved'));
    if (r.ok) await _key.currentState?.reload();
  }

  Future<void> _menu(GoMember m, String action) async {
    if (action == 'end') {
      if (!await confirm(context, message: gs('members_end_confirm'), danger: true)) return;
      final r = await orgCall(() => _api.endMember(widget.unit.id, m.userId), ok: gs('saved'));
      if (r.ok) await _key.currentState?.reload();
    } else if (action == 'deputy') {
      final r = await orgCall(() => _api.setDeputy(widget.unit.id, m.isDeputy ? null : m.userId), ok: gs('saved'));
      if (r.ok) await _key.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GoLoader<(List<GoMember>, bool)>(
      key: _key,
      load: () => _api.members(widget.unit.id),
      builder: (context, d, reload) {
        final (members, canManage) = d;
        return ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
            if (canManage) AppButton(label: gs('members_add'), icon: Icons.person_add_alt_1_rounded, onPressed: _add),
            if (canManage)
              AppButton(
                label: gs('matrix_title'),
                icon: Icons.grid_view_rounded,
                variant: AppButtonVariant.secondary,
                onPressed: () => goPush(context, GoMatrixPage(orgId: widget.orgId, unit: widget.unit)),
              ),
          ]),
          const SizedBox(height: AppSpace.md),
          if (members.isEmpty) GoQuiet(gs('members_empty')),
          for (final m in members)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: AppCard(
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.name ?? '#${m.userId}', style: AppType.bodyStrong(context)),
                      const SizedBox(height: AppSpace.xxs),
                      Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
                        if (m.isHead) AppStatusBadge(label: m.acting ? gs('acting_head') : gs('head'), tone: AppTone.brand, dense: true),
                        if (m.isDeputy) AppStatusBadge(label: gs('deputy'), tone: AppTone.info, dense: true),
                        if (m.seatBasis != null) AppStatusBadge(label: gs('seat_${m.seatBasis}'), dense: true),
                        if ((m.title ?? '').isNotEmpty) AppStatusBadge(label: m.title!, dense: true),
                      ]),
                    ]),
                  ),
                  if (canManage && !m.isHead)
                    PopupMenuButton<String>(
                      tooltip: gs('more'),
                      onSelected: (a) => _menu(m, a),
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'deputy', child: Text(m.isDeputy ? gs('deputy_clear') : gs('deputy_set'))),
                        PopupMenuItem(value: 'end', child: Text(gs('members_end'))),
                      ],
                    ),
                ]),
              ),
            ),
        ]);
      },
    );
  }
}

/// «من يستقبل ماذا» (HandlerMatrix): per member, per request type, which caps; presets fill a member's row.
class GoMatrixPage extends StatefulWidget {
  const GoMatrixPage({super.key, required this.orgId, required this.unit});

  final int orgId;
  final GoUnit unit;

  @override
  State<GoMatrixPage> createState() => _GoMatrixPageState();
}

class _GoMatrixPageState extends State<GoMatrixPage> {
  final _key = GlobalKey<GoLoaderState<GoMatrix>>();

  GoApi get _api => GoApi(widget.orgId);

  Future<void> _toggle(GoMatrix m, int uid, String type, String cap, bool on) async {
    final caps = {...m.capsOf(uid, type)};
    on ? caps.add(cap) : caps.remove(cap);
    final r = await orgCall(() => _api.putMatrix(widget.unit.id, [
          {'user_id': uid, 'type_key': type, 'caps': caps.toList()},
        ]));
    if (r.ok) await _key.currentState?.reload();
  }

  Future<void> _preset(int uid, String preset) async {
    final r = await orgCall(() => _api.preset(widget.unit.id, uid, preset), ok: gs('saved'));
    if (r.ok) await _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('matrix_title'),
      subtitle: widget.unit.name,
      child: GoLoader<GoMatrix>(
        key: _key,
        load: () => _api.matrix(widget.unit.id),
        builder: (context, m, reload) {
          if (m.members.isEmpty) {
            return Center(child: AppEmpty(icon: Icons.grid_view_rounded, title: gs('matrix_title'), message: gs('matrix_no_members')));
          }
          return ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
            if (m.empty) ...[GoQuiet(gs('matrix_empty'), icon: Icons.info_outline_rounded), const SizedBox(height: AppSpace.md)],
            for (final p in m.members)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: AppCard(
                  title: p.name ?? '#${p.userId}',
                  action: PopupMenuButton<String>(
                    tooltip: gs('matrix_preset'),
                    icon: const Icon(Icons.auto_fix_high_rounded),
                    onSelected: (v) => _preset(p.userId, v),
                    itemBuilder: (_) => [
                      for (final k in const ['receive', 'receive_decide', 'all']) PopupMenuItem(value: k, child: Text(gs('preset_$k'))),
                    ],
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final (type, name) in m.rows) ...[
                      const SizedBox(height: AppSpace.xs),
                      Text(name, style: AppType.label(context)),
                      const SizedBox(height: AppSpace.xxs),
                      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                        for (final cap in m.caps)
                          FilterChip(
                            label: Text(gs('cap_${cap.replaceAll('.', '_')}')),
                            selected: m.capsOf(p.userId, type).contains(cap),
                            onSelected: (on) => _toggle(m, p.userId, type, cap, on),
                          ),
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

/// «الإعدادات»: rename, the head title, switching the unit on or off (with the server's consequence answers).
class _Settings extends StatelessWidget {
  const _Settings({required this.orgId, required this.unit, required this.reload});

  final int orgId;
  final GoUnit unit;
  final Future<void> Function() reload;

  Future<void> _rename(BuildContext context, String field, String title) async {
    final v = await askText(context, title: title);
    if (v == null || v.trim().isEmpty) return;
    final r = await orgCall(() => GoApi(orgId).patchUnit(unit.id, {field: v.trim()}), ok: gs('saved'));
    if (r.ok) await reload();
  }

  Future<void> _activate(BuildContext context, bool on) async {
    final api = GoApi(orgId);
    var r = await orgCall(() => api.activate(unit.id, on), quiet: true);
    if (!r.ok && r.code == 'standing_committee_warning' && context.mounted) {
      if (!await confirm(context, message: gs('standing_warning'), danger: true)) return;
      r = await orgCall(() => api.activate(unit.id, on, confirmWarning: true), quiet: true);
    }
    if (!r.ok && r.code == 'unit_has_work' && !on && context.mounted) {
      final to = await _pickUnit(context, gs('successor_pick'));       // GOV-AC5: the receiving unit
      if (to == null) return;
      r = await orgCall(() => api.activate(unit.id, on, confirmWarning: true, successorId: to), quiet: true);
    }
    if (!r.ok) {
      const known = {'unit_locked', 'unit_follows_department', 'unit_has_work'};
      showAppNotice(known.contains(r.code) ? gs('err_${r.code}') : orgErrorText(r.error!), error: true);
      return;
    }
    showAppNotice(gs('saved'));
    await reload();
  }

  /// Another active, non-council unit of the faculty (a successor or a merge target).
  Future<int?> _pickUnit(BuildContext context, String title) async {
    final s = await GoApi(orgId).structure();
    if (!context.mounted) return null;
    final units = [
      for (final b in s.bands)
        for (final u in b.units)
          if (u.id != unit.id && u.status == 'active' && !u.isCouncil) u,
    ];
    return showAppSheet<int>(
      context,
      (ctx) => AppSheetContent(title: title, children: [
        for (final u in units)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: AppActionCard(icon: goKindIcon(u.kind), title: u.name, onTap: () => Navigator.of(ctx).pop(u.id)),
          ),
      ]),
    );
  }

  Future<void> _merge(BuildContext context) async {
    final to = await _pickUnit(context, gs('merge_pick'));
    if (to == null || !context.mounted) return;
    if (!await confirm(context, message: gs('merge_confirm'), danger: true)) return;
    final r = await orgCall(() => GoApi(orgId).merge(unit.id, to), ok: gs('saved'));
    if (r.ok && context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppSwitchTile(
            title: gs('unit_on'),
            subtitle: gs('unit_on_sub'),
            value: unit.status == 'active',
            onChanged: (v) => _activate(context, v),
          ),
        ]),
      ),
      const SizedBox(height: AppSpace.md),
      AppActionCard(icon: Icons.edit_rounded, title: gs('rename_ar'), subtitle: unit.nameAr, onTap: () => _rename(context, 'name_ar', gs('rename_ar'))),
      const SizedBox(height: AppSpace.sm),
      AppActionCard(icon: Icons.translate_rounded, title: gs('rename_en'), subtitle: unit.nameEn.isEmpty ? '—' : unit.nameEn, onTap: () => _rename(context, 'name_en', gs('rename_en'))),
      if (!unit.isCouncil) ...[
        const SizedBox(height: AppSpace.sm),
        AppActionCard(icon: Icons.badge_rounded, title: gs('head_title_edit'), subtitle: unit.headTitle, onTap: () => _rename(context, 'head_title', gs('head_title_edit'))),
        const SizedBox(height: AppSpace.sm),
        AppActionCard(icon: Icons.merge_rounded, title: gs('merge_title'), subtitle: gs('merge_sub'), onTap: () => _merge(context)),
      ],
    ]);
  }
}

// lib/features/org/govorg/go_home_page.dart — the «الكلية» area (UX-R3): the role home with its fixed zones, the
// organization hub (unit tiles in bands by supervisor, with a search) and the «إدارة الكلية» hub.
// Zone ③ «طلباتي» and the services card fill from Phase 2; ② «مطلوب مني» and the leadership cards from Phase 12
// (go_ov_pages.dart); ① and ⑤ show their designed empty line until later.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import '../org_page_header.dart' show OrgPushedPage;
import '../../admin/admin_common.dart' show t;
import 'go_api.dart';
import 'go_common.dart';
import 'go_councils_pages.dart';
import 'go_models.dart';
import 'go_people_pages.dart';
import 'go_req_models.dart';
import 'go_requests_pages.dart';
import 'go_acad_pages.dart' show GoAcadHomeCards;
import 'go_fin_pages.dart' show goFinHomeCards;
import 'go_hr_pages.dart' show goHrHomeCards;
import 'go_pg_pages.dart' show GoPgHomeCards;
import 'go_slc_pages.dart' show GoSlcHomeCards;
import 'go_space_pages.dart' show GoSpaceHomeCards, GoTtTurnCard, GoVersionsPage;
import 'go_ctl_pages.dart' show GoCtlHomeCards;
import 'go_prw_pages.dart' show GoPrwHomeCards;
import 'go_ov_pages.dart' show GoLeadZone, GoOvStaffCards, goOvAdminTiles;
import 'go_sa_pages.dart' show GoSaJourneyCard;
import 'go_unit_page.dart';
import 'go_wizard_page.dart';
import 'timetable/go_tt_build.dart' show goTtS;
import 'timetable/go_tt_page.dart' show openGoTtMyWeek;

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);

Widget _group(BuildContext context, String title) => Padding(
      padding: const EdgeInsets.only(top: AppSpace.sm, bottom: AppSpace.sm),
      child: Semantics(header: true, child: Text(title, style: AppType.section(context))),
    );

/// The role home, the landing page of «الكلية». [embedded]: inside the org dashboard's own header.
class GoHomePage extends StatelessWidget {
  const GoHomePage({super.key, required this.orgId, this.embedded = true});

  final int orgId;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final body = GoLoader<GoMe>(
      load: () => GoApi(orgId).me(),
      builder: (context, me, reload) => ListView(padding: _pad, children: [
        if (!me.status.active && me.canSetup) ...[
          AppActionCard(
            icon: Icons.rocket_launch_rounded,
            title: gs('setup_card_title'),
            subtitle: gs('setup_card_body'),
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GoWizardPage(orgId: orgId)));
              await reload();
            },
          ),
          const SizedBox(height: AppSpace.md),
        ],
        GoSaJourneyCard(orgId: orgId),
        GoTtTurnCard(orgId: orgId),
        // two named groups: the person's own things, then the faculty's
        _group(context, t('خدماتي', 'Mine')),
        AppActionCard(icon: Icons.calendar_month_rounded, title: goTtS('gov_tt_my_title', 'جدولي', 'My timetable'), subtitle: goTtS('gov_tt_my_sub', 'محاضراتك هذا الأسبوع من الجدول المنشور', 'Your meetings this week from the published timetable'), onTap: () => openGoTtMyWeek(context, orgId)),
        const SizedBox(height: AppSpace.sm),
        // the planner's own work one tap from the faculty home, not three levels down in the unit (T11)
        if (me.units.any((u) => u.templateKeys.contains('planning_timetabling'))) ...[
          AppActionCard(icon: Icons.calendar_view_week_rounded, title: gs('tt_title'), subtitle: gs('tt_sub'), onTap: () => goPush(context, GoVersionsPage(orgId: orgId))),
          const SizedBox(height: AppSpace.sm),
        ],
        GoAcadHomeCards(orgId: orgId, staff: me.positions.isNotEmpty || me.units.isNotEmpty || me.canAdmin),
        GoSpaceHomeCards(orgId: orgId, staff: me.positions.isNotEmpty || me.units.isNotEmpty || me.canAdmin),
        GoCtlHomeCards(orgId: orgId),
        ...goHrHomeCards(context, orgId, staff: me.positions.isNotEmpty || me.units.isNotEmpty),
        ...goFinHomeCards(context, orgId, leader: me.canAdmin || me.positions.any((p) => const {'dean', 'vd_education', 'vd_postgrad', 'vd_community'}.contains(p.key))),
        GoPrwHomeCards(orgId: orgId, staff: me.positions.isNotEmpty || me.units.isNotEmpty || me.canAdmin),
        GoPgHomeCards(orgId: orgId, staff: me.positions.isNotEmpty || me.units.isNotEmpty || me.canAdmin),
        GoSlcHomeCards(orgId: orgId),
        GoOvStaffCards(orgId: orgId, staff: me.positions.isNotEmpty || me.units.isNotEmpty || me.canAdmin),
        _group(context, t('الكلية', 'The faculty')),
        AppActionCard(icon: Icons.room_service_rounded, title: gs('services_title'), subtitle: gs('services_new_sub'), onTap: () => goPush(context, GoServicesPage(orgId: orgId))),
        const SizedBox(height: AppSpace.sm),
        AppActionCard(icon: Icons.account_tree_rounded, title: gs('hub_title'), subtitle: gs('hub_sub'), onTap: () => goPush(context, GoHubPage(orgId: orgId))),
        const SizedBox(height: AppSpace.sm),
        AppActionCard(icon: Icons.gavel_rounded, title: gs('cn_title'), subtitle: gs('cn_sub'), onTap: () => goPush(context, GoCouncilsPage(orgId: orgId))),
        if (me.units.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          AppActionCard(icon: Icons.mark_email_read_rounded, title: gs('corr_title'), subtitle: gs('corr_sub'), onTap: () => goPush(context, GoCorrespondencePage(orgId: orgId))),
        ],
        if (me.canAdmin || me.delegationUnits.isNotEmpty || me.acting.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          AppActionCard(icon: Icons.assignment_ind_rounded, title: gs('dlg_title'), subtitle: gs('dlg_sub'), onTap: () => goPush(context, GoDelegationsPage(orgId: orgId))),
        ],
        if (me.canAdmin) ...[
          const SizedBox(height: AppSpace.sm),
          AppActionCard(icon: Icons.admin_panel_settings_rounded, title: gs('admin_title'), subtitle: gs('admin_sub'), onTap: () => goPush(context, GoAdminPage(orgId: orgId))),
        ],
        const SizedBox(height: AppSpace.lg),
        GoSection(title: gs('zone_unfinished'), child: GoQuiet(gs('zone_unfinished_empty'))),
        GoLeadZone(orgId: orgId),
        GoSection(
          title: gs('zone_requests'),
          trailing: AppButton(label: gs('see_all'), variant: AppButtonVariant.link, onPressed: () => goPush(context, GoMyRequestsPage(orgId: orgId))),
          child: GoLoader<List<GoRequest>>(
            load: () => GoApi(orgId).mine(),
            builder: (context, items, _) => items.isEmpty
                ? GoQuiet(gs('zone_requests_empty'))
                : Column(children: [
                    for (final r in items.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.xs),
                        child: GoRequestTile(request: r, onTap: () => goPush(context, GoRequestPage(orgId: orgId, requestId: r.id))),
                      ),
                  ]),
          ),
        ),
        GoSection(
          title: gs('zone_units'),
          child: me.units.isEmpty
              ? GoQuiet(gs('zone_units_empty'))
              : GovTileGrid(children: [for (final u in me.units) goUnitTile(context, u, onTap: () => goPush(context, GoUnitPage(orgId: orgId, unitId: u.id)))]),
        ),
        if (me.positions.isNotEmpty || me.acting.isNotEmpty)
          GoSection(
            title: gs('my_positions'),
            child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final p in me.positions)
                if (!me.acting.any((a) => a.title == p.title)) AppStatusBadge(label: p.title, tone: AppTone.brand, icon: Icons.workspace_premium_rounded),
              for (final a in me.acting)
                AppStatusBadge(label: '${a.label} ${a.title} — ${gs('dlg_until')} ${goDate(a.to)}', tone: AppTone.warning, icon: Icons.swap_horiz_rounded),
            ]),
          ),
        GoSection(title: gs('zone_news'), child: GoQuiet(gs('zone_news_empty'), icon: Icons.campaign_outlined)),
      ]),
    );
    return embedded ? body : OrgPushedPage(title: gs('area'), child: body);
  }
}

/// The organization hub: five lanes plus «المجالس واللجان», each band names its supervisor; the search filters tiles.
class GoHubPage extends StatefulWidget {
  const GoHubPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoHubPage> createState() => _GoHubPageState();
}

class _GoHubPageState extends State<GoHubPage> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('hub_title'),
      child: GoLoader<GoStructure>(
        load: () => GoApi(widget.orgId).structure(),
        builder: (context, s, reload) {
          final q = _q.text.trim();
          bool hit(GoUnit u) => q.isEmpty || u.nameAr.contains(q) || u.nameEn.toLowerCase().contains(q.toLowerCase());
          return ListView(padding: _pad, children: [
            AppSearchField(controller: _q, hint: gs('hub_search'), onChanged: (_) => setState(() {})),
            const SizedBox(height: AppSpace.md),
            for (final b in s.bands)
              GovBand(
                title: b.key == 'councils' ? gs('band_councils') : b.titleAr,
                supervisor: b.supervisor == null ? null : '${b.supervisor!.title}: ${b.supervisor!.holder?.name ?? gs('vacant')}',
                emptyText: gs('band_empty'),
                tiles: [
                  for (final u in b.units.where(hit))
                    goUnitTile(context, u, onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GoUnitPage(orgId: widget.orgId, unitId: u.id)));
                      await reload();
                    }),
                ],
              ),
          ]);
        },
      ),
    );
  }
}

/// «إدارة الكلية»: the screens that belong to no Unit (those built so far; later phases add their tiles).
class GoAdminPage extends StatelessWidget {
  const GoAdminPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('admin_title'),
      child: GoLoader<(GoMe, int)>(
        load: () async {
          final api = GoApi(orgId);
          final me = await api.me();
          final open = me.canSetup ? (await api.register()).$2 : 0;
          return (me, open);
        },
        builder: (context, d, reload) {
          final (me, open) = d;
          return ListView(padding: _pad, children: [
            GovTileGrid(children: [
              GovTile(icon: Icons.account_tree_rounded, title: gs('hub_title'), description: gs('hub_sub'), onTap: () => goPush(context, GoHubPage(orgId: orgId))),
              GovTile(icon: Icons.workspace_premium_rounded, title: gs('positions_title'), description: gs('positions_sub'), onTap: () => goPush(context, GoPositionsPage(orgId: orgId))),
              ...goOvAdminTiles(context, orgId, staff: me.positions.isNotEmpty || me.units.isNotEmpty || me.canAdmin),
              if (me.canSetup)
                GovTile(
                  icon: Icons.fact_check_rounded,
                  title: gs('register_title'),
                  description: gs('register_sub'),
                  number: open,
                  numberLabel: gs('register_open'),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GoRegisterPage(orgId: orgId)));
                    await reload();
                  },
                ),
              if (me.canSetup)
                GovTile(
                  icon: Icons.rocket_launch_rounded,
                  title: gs('wizard_title'),
                  description: me.status.active ? gs('wizard_done_sub') : gs('setup_card_body'),
                  onTap: () => goPush(context, GoWizardPage(orgId: orgId)),
                ),
            ]),
          ]);
        },
      ),
    );
  }
}

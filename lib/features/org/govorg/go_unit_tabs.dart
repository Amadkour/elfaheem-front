// lib/features/org/govorg/go_unit_tabs.dart — the unit shell's Phase 2 tabs: «اللائحة والدليل» (stored prose +
// the automatic services / documents / durations, REQ-AC15), «الخدمات», «الطلبات والشكاوى» (the inbox with its four
// views, UX-R20 chips) and «المستفيدون» (People served → Person 360).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_api.dart';
import 'go_common.dart';
import 'go_models.dart';
import 'go_req_models.dart';
import 'go_requests_pages.dart';

const _pad = EdgeInsets.all(AppSpace.md);

/// The guide's prose blocks, in the A2 order.
const goGuideKeys = ['about', 'commitments', 'required', 'hours', 'regulations'];

// ═════ «اللائحة والدليل» ═════

class GoGuideTab extends StatefulWidget {
  const GoGuideTab({super.key, required this.orgId, required this.unit});

  final int orgId;
  final GoUnit unit;

  @override
  State<GoGuideTab> createState() => _GoGuideTabState();
}

class _GoGuideTabState extends State<GoGuideTab> {
  final _key = GlobalKey<GoLoaderState<GoGuide>>();

  Future<void> _edit(GoGuide g) async {
    final ctl = {for (final k in goGuideKeys) k: TextEditingController(text: (g.draft ?? g.prose)[k] ?? '')};
    final publish = await showAppSheet<bool>(
      context,
      (ctx) => AppSheetContent(
        title: gs('guide_edit'),
        children: [
          for (final k in goGuideKeys) ...[
            AppField(controller: ctl[k]!, label: gs('guide_$k'), maxLines: 4),
            const SizedBox(height: AppSpace.sm),
          ],
          AppButtonRow(
            primary: AppButton(label: gs('guide_publish'), onPressed: () => Navigator.of(ctx).pop(true)),
            secondary: [AppButton(label: gs('guide_save_draft'), variant: AppButtonVariant.secondary, onPressed: () => Navigator.of(ctx).pop(false))],
          ),
        ],
      ),
    );
    final prose = {for (final e in ctl.entries) e.key: e.value.text.trim()};
    for (final c in ctl.values) {
      c.dispose();
    }
    if (publish == null) return;
    final r = await orgCall(() => GoApi(widget.orgId).saveGuide(widget.unit.id, prose, publish: publish), ok: gs('saved'));
    if (r.ok) await _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return GoLoader<GoGuide>(
      key: _key,
      load: () => GoApi(widget.orgId).guide(widget.unit.id),
      builder: (context, g, reload) => GoGuideView(guide: g, onEdit: g.canEdit ? () => _edit(g) : null),
    );
  }
}

/// The guide as plain values (the layout harness renders it).
class GoGuideView extends StatelessWidget {
  const GoGuideView({super.key, required this.guide, this.onEdit});

  final GoGuide guide;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final g = guide;
    final c = context.colors;
    return ListView(padding: _pad, children: [
      Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
        AppStatusBadge(label: g.status == 'published' ? '${gs('guide_published')} ${g.version}' : gs('guide_starter'), icon: Icons.menu_book_rounded, dense: true),
        if (onEdit != null) AppButton(label: gs('guide_edit'), icon: Icons.edit_rounded, size: AppButtonSize.sm, variant: AppButtonVariant.secondary, onPressed: onEdit),
      ]),
      const SizedBox(height: AppSpace.md),
      for (final k in goGuideKeys)
        if ((g.prose[k] ?? '').isNotEmpty) GoSection(title: gs('guide_$k'), child: Text(g.prose[k]!, style: AppType.body(context))),
      GoSection(
        title: gs('guide_services'),
        child: g.services.isEmpty
            ? GoQuiet(gs('guide_services_empty'))
            : Column(children: [
                for (final s in g.services)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xs),
                    child: AppCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text('${s['name_ar'] ?? ''}', style: AppType.bodyStrong(context)),
                        if ('${s['summary_ar'] ?? ''}'.isNotEmpty) Text('${s['summary_ar']}', style: AppType.body(context)),
                        if (s['sla_days'] != null) Text('${gs('guide_duration')}: ${s['sla_days']} ${gs('services_days')}', style: AppType.meta(context)),
                      ]),
                    ),
                  ),
              ]),
      ),
      if (g.documents.isNotEmpty)
        GoSection(
          title: gs('guide_documents'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final d in g.documents)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: Text('${d['service'] ?? ''}: ${d['name_ar'] ?? ''}${d['mandatory'] == true ? ' *' : ''}', style: AppType.body(context)),
              ),
          ]),
        ),
      Text(gs('guide_auto_note'), style: AppType.meta(context).copyWith(color: c.textMedium)),
    ]);
  }
}

// ═════ «الخدمات» ═════

class GoUnitServicesTab extends StatelessWidget {
  const GoUnitServicesTab({super.key, required this.orgId, required this.unit});

  final int orgId;
  final GoUnit unit;

  @override
  Widget build(BuildContext context) {
    return GoLoader<List<GoService>>(
      load: () => GoApi(orgId).unitServices(unit.id),
      builder: (context, list, reload) => ListView(padding: _pad, children: [
        if (list.isEmpty) AppEmpty(icon: Icons.room_service_outlined, title: gs('tab_services'), message: gs('empty_services')),
        GovTileGrid(children: [
          for (final s in list)
            GovTile(
              icon: goCategoryIcon(s.category),
              title: s.name,
              description: s.summary.isEmpty ? null : s.summary,
              number: s.slaDays,
              numberLabel: s.slaDays == null ? null : gs('services_days'),
              onTap: () => goPush(context, GoApplyPage(orgId: orgId, serviceKey: s.key)),
            ),
        ]),
      ]),
    );
  }
}

// ═════ «الطلبات والشكاوى» ═════

const goInboxViews = ['new', 'mine', 'elsewhere', 'done'];

class GoInboxTab extends StatefulWidget {
  const GoInboxTab({super.key, required this.orgId, required this.unit});

  final int orgId;
  final GoUnit unit;

  @override
  State<GoInboxTab> createState() => _GoInboxTabState();
}

class _GoInboxTabState extends State<GoInboxTab> {
  String _view = 'new';
  bool _overdue = false;
  final _key = GlobalKey<GoLoaderState<GoInbox>>();

  Future<void> _set(String v) async {
    setState(() => _view = v);
    await _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return GoLoader<GoInbox>(
      key: _key,
      load: () => GoApi(widget.orgId).inbox(widget.unit.id, view: _view, overdue: _overdue),
      builder: (context, ib, reload) => ListView(padding: _pad, children: [
        AppHScroll(
          child: AppUnderlineTabs(
            items: [for (final v in goInboxViews) AppTabItem(gs('inbox_$v'), count: ib.counts[v])],
            index: goInboxViews.indexOf(_view),
            onChanged: (i) => _set(goInboxViews[i]),
          ),
        ),
        AppSwitchTile(
          title: gs('inbox_overdue'),
          value: _overdue,
          onChanged: (v) async {
            setState(() => _overdue = v);
            await reload();
          },
        ),
        const SizedBox(height: AppSpace.sm),
        if (ib.items.isEmpty) GoQuiet(gs('empty_inbox')),
        for (final r in ib.items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: GoRequestTile(request: r, onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GoRequestPage(orgId: widget.orgId, requestId: r.id)));
              await reload();
            }),
          ),
      ]),
    );
  }
}

// ═════ «المستفيدون» → Person 360 ═════

class GoPeopleTab extends StatefulWidget {
  const GoPeopleTab({super.key, required this.orgId, required this.unit});

  final int orgId;
  final GoUnit unit;

  @override
  State<GoPeopleTab> createState() => _GoPeopleTabState();
}

class _GoPeopleTabState extends State<GoPeopleTab> {
  final _q = TextEditingController();
  final _key = GlobalKey<GoLoaderState<List<GoServed>>>();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GoLoader<List<GoServed>>(
      key: _key,
      load: () => GoApi(widget.orgId).people(widget.unit.id, q: _q.text.trim()),
      builder: (context, list, reload) => ListView(padding: _pad, children: [
        AppSearchField(controller: _q, hint: gs('people_search'), onChanged: (_) => reload()),
        const SizedBox(height: AppSpace.md),
        if (list.isEmpty) GoQuiet(gs('empty_beneficiaries')),
        for (final p in list)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: AppActionCard(
              icon: Icons.person_rounded,
              title: p.name,
              subtitle: '${gs('people_requests')}: ${p.requests} · ${gs('people_open')}: ${p.open}',
              onTap: () => goPush(context, GoPerson360Page(orgId: widget.orgId, userId: p.userId)),
            ),
          ),
      ]),
    );
  }
}

class GoPerson360Page extends StatelessWidget {
  const GoPerson360Page({super.key, required this.orgId, required this.userId});

  final int orgId;
  final int userId;

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('p360_title'),
      child: GoLoader<GoPerson360>(
        load: () => GoApi(orgId).person(userId),
        builder: (context, p, reload) => GoPerson360View(
          person: p,
          onRequest: (id) => goPush(context, GoRequestPage(orgId: orgId, requestId: id)),
        ),
      ),
    );
  }
}

/// Person 360 as plain values: the folder cover, then every section — a locked one shows its lock (REQ-R37).
class GoPerson360View extends StatelessWidget {
  const GoPerson360View({super.key, required this.person, this.onRequest});

  final GoPerson360 person;
  final void Function(int requestId)? onRequest;

  @override
  Widget build(BuildContext context) {
    final p = person;
    final c = context.colors;
    return ListView(padding: _pad, children: [
      Text(p.name, style: AppType.pageTitle(context)),
      const SizedBox(height: AppSpace.xs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppStatusBadge(label: gs('person_${p.type}'), icon: Icons.badge_rounded, dense: true),
        for (final h in p.holds) AppStatusBadge(label: '${gs('hold_${h.kind}')} — ${h.unitName ?? ''}', tone: AppTone.danger, icon: Icons.block_rounded, dense: true),
      ]),
      const SizedBox(height: AppSpace.md),
      for (final s in p.sections)
        GoSection(
          title: s.title,
          trailing: s.locked ? Icon(Icons.lock_rounded, size: AppIconSize.sm, color: c.textMedium) : null,
          child: s.locked
              ? GoQuiet(gs('p360_locked'), icon: Icons.lock_outline_rounded)
              : switch (s.key) {
                  'identity' => AppCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (final e in s.map.entries.where((e) => e.value != null && '${e.value}'.isNotEmpty))
                          Text('${gs('p360_${e.key}')}: ${e.value}', style: AppType.body(context)),
                      ]),
                    ),
                  'requests' => s.list.isEmpty
                      ? GoQuiet(gs('p360_none'))
                      : Column(children: [
                          for (final r in s.list.map(GoRequest.fromJson))
                            Padding(
                              padding: const EdgeInsets.only(bottom: AppSpace.xs),
                              child: GoRequestTile(request: r, onTap: onRequest == null ? null : () => onRequest!(r.id)),
                            ),
                        ]),
                  _ => s.list.isEmpty
                      ? GoQuiet(gs('p360_none'))
                      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          for (final i in s.list)
                            Text('${i['title_ar'] ?? i['kind'] ?? i['serial'] ?? i['label'] ?? i['action'] ?? ''} ${i['status'] ?? ''}'.trim(), style: AppType.body(context)),
                        ]),
                },
        ),
    ]);
  }
}

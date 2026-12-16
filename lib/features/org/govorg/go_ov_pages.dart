// lib/features/org/govorg/go_ov_pages.dart — gov-org Phase 12 screens (A2 screens 13, 16–18 and the leadership
// content of UX-R3; D-2700 – D-2719): the «مطلوب مني» zone and the leadership cards of the role home, the
// «إدارة الكلية» tiles, the bottleneck map, the KPIs, the quality shelf and course files, the legal register and the
// DPO console. No new dashboard template: role-home zones, tiles, cards and lists only. Each body takes plain values
// (the layout harness pumps them); the page around it loads and acts.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import '../../../core/plural.dart' show countText, daysText;
import '../../admin/admin_common.dart' show askText;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_common.dart';
import 'go_councils_pages.dart' show GoSessionPage;
import 'go_models.dart';
import 'go_ov_api.dart';
import 'go_ov_models.dart';
import 'go_requests_pages.dart' show GoRequestPage, goDate;

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);
const _gap = SizedBox(height: AppSpace.sm);

/// A letter due for review: its subject, or the number with «سري» when the subject is withheld (restricted / vault).
String goDueLetter(String number, String? subject) => subject == null || subject.trim().isEmpty ? '$number — ${gs('ov_confidential')}' : (number.isEmpty ? subject : '$number — $subject');

/// A stuck item's line: the number and title, or the number with «سري» when the title is withheld.
String goStuckTitle(GoStuckItem i) => i.title.trim().isEmpty ? '${i.number ?? ''} — ${gs('ov_confidential')}'.replaceFirst(RegExp(r'^ — '), '') : '${i.number ?? ''} ${i.title}'.trim();

String goOvStatus(String s) => gs('ov_st_$s') == 'gov.ov_st_$s' ? s : gs('ov_st_$s');

Widget _chip(String status) => GovStatusChip(label: goOvStatus(status), category: goOvChip(status));

/// Opens the one record a «مطلوب مني» row names.
Future<void> goOvOpen(BuildContext context, int orgId, GoOvNeed n) => switch (n.linkKind) {
      'request' => goPush(context, GoRequestPage(orgId: orgId, requestId: n.linkId)),
      'council_session' => goPush(context, GoSessionPage(orgId: orgId, sessionId: n.linkId)),
      'legal_case' => goPush(context, GoCasePage(orgId: orgId, caseId: n.linkId)),
      'course_file' => goPush(context, GoCourseFilesPage(orgId: orgId)),
      'breach' => goPush(context, GoDpoPage(orgId: orgId)),
      _ => Future<void>.value(),
    };

// ═════ the role home: «مطلوب مني» and the leadership cards (UX-R3, E2E-16) ═════

/// «مطلوب مني»: each row opens one record; overdue rows first.
class GoNeedsMeBody extends StatelessWidget {
  const GoNeedsMeBody({super.key, required this.rows, this.onOpen});

  final List<GoOvNeed> rows;
  final void Function(GoOvNeed)? onOpen;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return GoQuiet(gs('zone_mine_empty'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: AppCard(
            onTap: onOpen == null ? null : () => onOpen!(r),
            padding: const EdgeInsets.all(AppSpace.md),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(_needIcon(r.kind), size: AppIconSize.md, color: r.overdue ? context.colors.danger : context.colors.primary),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.title, style: AppType.body(context)),
                  if (r.overdue)
                    AppStatusBadge(label: gs('ov_overdue'), tone: AppTone.danger)
                  else if (r.days > 0)
                    AppStatusBadge(label: daysText(r.days), tone: AppTone.neutral),
                ]),
              ),
            ]),
          ),
        ),
    ]);
  }
}

IconData _needIcon(String kind) => switch (kind) {
      'approval' => Icons.task_alt_rounded,
      'decision' => Icons.gavel_rounded,
      'minutes' => Icons.outgoing_mail,
      'breach' => Icons.shield_outlined,
      _ => Icons.description_outlined,
    };

/// The leadership content of the role home: the zone «مطلوب مني» plus the cards the caller's roles open.
class GoLeadZone extends StatelessWidget {
  const GoLeadZone({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GoLeadHome?>(
      future: () async {
        try {
          return await GoOvApi(orgId).home();
        } catch (_) {
          return null;
        }
      }(),
      builder: (context, s) {
        final h = s.data;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GoSection(
            title: gs('zone_mine'),
            child: s.connectionState != ConnectionState.done
                ? const AppListSkeleton(items: 2)
                : GoNeedsMeBody(rows: h?.needsMe ?? const [], onOpen: (n) => goOvOpen(context, orgId, n)),
          ),
          if (h != null && h.seesReports) ...[
            GoLeadCardsBody(home: h, onOpen: (k) => _openKey(context, orgId, k)),
            const SizedBox(height: AppSpace.lg),
          ],
        ]);
      },
    );
  }
}

void _openKey(BuildContext context, int orgId, String key) {
  switch (key) {
    case 'bottleneck':
      goPush(context, GoBottleneckPage(orgId: orgId));
    case 'kpis':
      goPush(context, GoKpisPage(orgId: orgId));
  }
}

/// The leader's cards: the hub's pending units, vacant heads, delegations ending soon, the later phases' cards.
class GoLeadCardsBody extends StatelessWidget {
  const GoLeadCardsBody({super.key, required this.home, this.onOpen});

  final GoLeadHome home;
  final void Function(String key)? onOpen;

  @override
  Widget build(BuildContext context) {
    final busy = home.units.where((u) => u.pending > 0).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppActionCard(
        icon: Icons.traffic_rounded,
        title: gs('ov_bn_title'),
        subtitle: busy.isEmpty ? gs('ov_bn_clear') : countText(busy.where((u) => u.stuck > 0).length, ar1: 'وحدة واحدة لديها طلبات متوقفة أكثر من 15 يومًا', ar2: 'وحدتان لديهما طلبات متوقفة أكثر من 15 يومًا', arFew: '{n} وحدات لديها طلبات متوقفة أكثر من 15 يومًا', arMany: '{n} وحدة لديها طلبات متوقفة أكثر من 15 يومًا', ar0: 'لا توجد وحدة لديها طلبات متوقفة أكثر من 15 يومًا', en1: '1 unit holds requests for over 15 days', en: '{n} units hold requests for over 15 days'),
        onTap: onOpen == null ? null : () => onOpen!('bottleneck'),
      ),
      _gap,
      AppActionCard(icon: Icons.insights_rounded, title: gs('ov_kpi_title'), subtitle: gs('ov_kpi_sub'), onTap: onOpen == null ? null : () => onOpen!('kpis')),
      if (home.vacantHeads.isNotEmpty || home.expiring.isNotEmpty) ...[
        _gap,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (home.vacantHeads.isNotEmpty)
            AppStatusBadge(label: countText(home.vacantHeads.length, ar1: 'منصب شاغر واحد', ar2: 'منصبان شاغران', arFew: '{n} مناصب شاغرة', arMany: '{n} منصبًا شاغرًا', en1: '1 vacant post', en: '{n} vacant posts'), tone: AppTone.warning, icon: Icons.person_off_outlined),
          if (home.expiring.isNotEmpty)
            AppStatusBadge(label: countText(home.expiring.length, ar1: 'تفويض واحد ينتهي خلال سبعة أيام', ar2: 'تفويضان ينتهيان خلال سبعة أيام', arFew: '{n} تفويضات تنتهي خلال سبعة أيام', arMany: '{n} تفويضًا ينتهي خلال سبعة أيام', en1: '1 delegation ends within seven days', en: '{n} delegations end within seven days'), tone: AppTone.warning, icon: Icons.timer_outlined),
        ]),
      ],
      for (final c in home.cards) ...[
        _gap,
        AppCard(
          variant: AppCardVariant.flat,
          padding: const EdgeInsets.all(AppSpace.md),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(c.key == 'money' ? Icons.account_balance_wallet_outlined : Icons.monitor_heart_outlined, size: AppIconSize.md, color: context.colors.textMedium),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.title, style: AppType.body(context)),
                if (c.pending)
                  AppStatusBadge(label: gs('ov_card_pending'), tone: AppTone.neutral)
                else if (c.value != null)
                  AppStatusBadge(label: c.value!, tone: AppTone.brand),
              ]),
            ),
          ]),
        ),
      ],
    ]);
  }
}

/// The tiles Phase 12 adds to «إدارة الكلية» (UX-R3).
/// [staff] false hides the evidence shelf (the server answers 403 to anyone who is not staff).
List<Widget> goOvAdminTiles(BuildContext context, int orgId, {bool staff = true}) => [
      GovTile(icon: Icons.traffic_rounded, title: gs('ov_bn_title'), description: gs('ov_bn_tile'), onTap: () => goPush(context, GoBottleneckPage(orgId: orgId))),
      GovTile(icon: Icons.insights_rounded, title: gs('ov_kpi_title'), description: gs('ov_kpi_sub'), onTap: () => goPush(context, GoKpisPage(orgId: orgId))),
      if (staff) GovTile(icon: Icons.verified_rounded, title: gs('ov_qa_title'), description: gs('ov_qa_sub'), onTap: () => goPush(context, GoQualityPage(orgId: orgId))),
      GovTile(icon: Icons.balance_rounded, title: gs('ov_legal_title'), description: gs('ov_legal_sub'), onTap: () => goPush(context, GoLegalPage(orgId: orgId))),
      GovTile(icon: Icons.privacy_tip_rounded, title: gs('ov_dpo_title'), description: gs('ov_dpo_sub'), onTap: () => goPush(context, GoDpoPage(orgId: orgId))),
    ];

/// The cards every staff member's role home gains: «ملفات المقررات» and reporting a personal-data breach.
class GoOvStaffCards extends StatelessWidget {
  const GoOvStaffCards({super.key, required this.orgId, required this.staff});

  final int orgId;
  final bool staff;

  @override
  Widget build(BuildContext context) {
    if (!staff) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppActionCard(icon: Icons.folder_copy_rounded, title: gs('ov_cf_title'), subtitle: gs('ov_cf_sub'), onTap: () => goPush(context, GoCourseFilesPage(orgId: orgId))),
      _gap,
      AppActionCard(
        icon: Icons.report_gmailerrorred_rounded,
        title: gs('ov_breach_report'),
        subtitle: gs('ov_breach_report_sub'),
        onTap: () async {
          final t = await askText(context, title: gs('ov_breach_report'), hint: gs('ov_breach_hint'));
          if (t == null || t.trim().isEmpty) return;
          await orgCall(() => GoOvApi(orgId).reportBreach(t.trim()), ok: gs('ov_breach_sent'));
        },
      ),
      _gap,
    ]);
  }
}

// ═════ bottleneck map (A2 screen 13) ═════

class GoBottleneckBody extends StatelessWidget {
  const GoBottleneckBody({super.key, required this.map, this.onCell});

  final GoBottleneck map;
  final void Function(GoBottleneckRow row, String bucket)? onCell;

  @override
  Widget build(BuildContext context) {
    if (map.rows.every((r) => r.total == 0)) {
      return AppEmpty(icon: Icons.check_circle_outline_rounded, title: gs('ov_bn_title'), message: gs('ov_bn_clear'));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(gs('ov_bn_help'), style: AppType.body(context).copyWith(color: context.colors.textMedium)),
      _gap,
      for (final r in map.rows.where((r) => r.total > 0))
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: AppCard(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(r.name, style: AppType.section(context))),
                AppStatusBadge(label: countText(r.total, ar1: 'طلب واحد', ar2: 'طلبان', arFew: '{n} طلبات', arMany: '{n} طلبًا', en1: '1 request', en: '{n} requests'), tone: r.stuck > 0 ? AppTone.danger : AppTone.neutral),
              ]),
              _gap,
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                for (final (i, b) in map.buckets.indexed)
                  AppChip(
                    label: '${gs('ov_bucket_$i')}: ${r.cells[b] ?? 0}',
                    onTap: (r.cells[b] ?? 0) == 0 || onCell == null ? null : () => onCell!(r, b),
                  ),
              ]),
            ]),
          ),
        ),
    ]);
  }
}

class GoBottleneckPage extends StatelessWidget {
  const GoBottleneckPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('ov_bn_title'),
        child: GoLoader<GoBottleneck>(
          load: () => GoOvApi(orgId).bottlenecks(),
          builder: (context, m, reload) => ListView(padding: _pad, children: [
            GoBottleneckBody(map: m, onCell: (r, b) async {
              await goPush(context, GoStuckPage(orgId: orgId, deptId: r.deptId, bucket: b, title: r.name));
              await reload();
            }),
          ]),
        ),
      );
}

class GoStuckBody extends StatelessWidget {
  const GoStuckBody({super.key, required this.items, this.onOpen, this.onNudge});

  final List<GoStuckItem> items;
  final void Function(GoStuckItem)? onOpen;
  final void Function(GoStuckItem)? onNudge;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return AppEmpty(icon: Icons.inbox_outlined, title: gs('ov_bn_title'), message: gs('ov_bn_clear'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final i in items)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: AppCard(
            onTap: onOpen == null ? null : () => onOpen!(i),
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(goStuckTitle(i), style: AppType.body(context)),
              _gap,
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                AppStatusBadge(label: daysText(i.days), tone: i.overdue ? AppTone.danger : AppTone.warning),
                if (i.holder != null) AppStatusBadge(label: i.holder!, tone: AppTone.neutral, icon: Icons.person_outline_rounded),
                if (onNudge != null) AppButton(label: gs('ov_nudge'), variant: AppButtonVariant.link, onPressed: () => onNudge!(i)),
              ]),
            ]),
          ),
        ),
    ]);
  }
}

class GoStuckPage extends StatelessWidget {
  const GoStuckPage({super.key, required this.orgId, required this.deptId, required this.bucket, required this.title});

  final int orgId;
  final int deptId;
  final String bucket;
  final String title;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: title,
        child: GoLoader<List<GoStuckItem>>(
          load: () => GoOvApi(orgId).cell(deptId, bucket),
          builder: (context, items, _) => ListView(padding: _pad, children: [
            GoStuckBody(
              items: items,
              onOpen: (i) => goPush(context, GoRequestPage(orgId: orgId, requestId: i.id)),
              onNudge: (i) async {
                final note = await askText(context, title: gs('ov_nudge'), hint: gs('ov_nudge_hint'));
                if (note == null) return;
                await orgCall(() => GoOvApi(orgId).nudge(i.id, note), ok: gs('ov_nudge_sent'));
              },
            ),
          ]),
        ),
      );
}

// ═════ KPIs (every chapter's §9) ═════

class GoKpisBody extends StatelessWidget {
  const GoKpisBody({super.key, required this.chapters});

  final List<GoKpiChapter> chapters;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final ch in chapters)
        GoSection(
          title: gs('ov_ch_${ch.chapter.toLowerCase()}'),
          child: ch.pending || ch.kpis.isEmpty
              ? GoQuiet(gs('ov_kpi_pending'), icon: Icons.hourglass_empty_rounded)
              : Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
                  for (final k in ch.kpis)
                    AppCard(
                      variant: AppCardVariant.flat,
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(k.label, style: AppType.meta(context)),
                        Text(k.value == null ? '—' : '${k.value} ${k.unit}'.trim(), style: AppType.section(context)),
                      ]),
                    ),
                ]),
        ),
    ]);
  }
}

class GoKpisPage extends StatelessWidget {
  const GoKpisPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('ov_kpi_title'),
        child: GoLoader<List<GoKpiChapter>>(
          load: () => GoOvApi(orgId).kpis(),
          builder: (context, ch, _) => ListView(padding: _pad, children: [GoKpisBody(chapters: ch)]),
        ),
      );
}

// ═════ quality: the evidence shelf (A2 screen 17, E2E-15) ═════

class GoShelfBody extends StatelessWidget {
  const GoShelfBody({super.key, required this.shelf, this.onAdd, this.onImport, this.onCollect});

  final GoShelf shelf;
  final void Function(GoIndicator)? onAdd;
  final VoidCallback? onImport;
  final VoidCallback? onCollect;

  @override
  Widget build(BuildContext context) {
    if (shelf.standards.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppEmpty(icon: Icons.shelves, title: gs('ov_qa_title'), message: gs('ov_qa_empty')),
        if (onImport != null) AppButton(label: gs('ov_qa_import'), onPressed: onImport),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        AppStatusBadge(label: '${gs('ov_qa_year')} ${shelf.year}', tone: AppTone.neutral),
        AppStatusBadge(label: gs('ov_qa_complete').replaceAll('{n}', '${shelf.completeness}'), tone: AppTone.brand),
        if (shelf.missing > 0) AppStatusBadge(label: countText(shelf.missing, ar1: 'مؤشر واحد بلا أدلة', ar2: 'مؤشران بلا أدلة', arFew: '{n} مؤشرات بلا أدلة', arMany: '{n} مؤشرًا بلا أدلة', en1: '1 indicator missing evidence', en: '{n} indicators missing evidence'), tone: AppTone.warning),
        if (onCollect != null) AppButton(label: gs('ov_qa_collect'), variant: AppButtonVariant.link, onPressed: onCollect),
      ]),
      _gap,
      for (final s in shelf.standards)
        GoSection(
          title: '${s.code}. ${s.title}',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final i in s.indicators)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: AppCard(
                  variant: i.state == 'missing' ? AppCardVariant.tint : AppCardVariant.flat,
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('${i.code} ${i.title}', style: AppType.body(context)),
                    if (i.hint != null) Text(i.hint!, style: AppType.meta(context).copyWith(color: context.colors.textMedium)),
                    _gap,
                    Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      _chip(i.state),
                      if (i.evidence > 0) AppStatusBadge(label: countText(i.evidence, ar1: 'دليل واحد', ar2: 'دليلان', arFew: '{n} أدلة', arMany: '{n} دليلًا', en1: '1 item', en: '{n} items'), tone: AppTone.neutral),
                      if (onAdd != null) AppButton(label: gs('ov_qa_add'), variant: AppButtonVariant.link, onPressed: () => onAdd!(i)),
                    ]),
                  ]),
                ),
              ),
          ]),
        ),
    ]);
  }
}

class GoQualityPage extends StatelessWidget {
  const GoQualityPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoOvApi(orgId);
    return OrgPushedPage(
      title: gs('ov_qa_title'),
      child: GoLoader<GoShelf>(
        load: api.shelf,
        builder: (context, s, reload) => ListView(padding: _pad, children: [
          AppActionCard(icon: Icons.folder_copy_rounded, title: gs('ov_cf_title'), subtitle: gs('ov_cf_sub'), onTap: () => goPush(context, GoCourseFilesPage(orgId: orgId))),
          _gap,
          AppActionCard(icon: Icons.trending_up_rounded, title: gs('ov_board_title'), subtitle: gs('ov_board_sub'), onTap: () => goPush(context, GoQaBoardPage(orgId: orgId))),
          _gap,
          AppActionCard(icon: Icons.fact_check_rounded, title: gs('ov_au_title'), subtitle: gs('ov_au_sub'), onTap: () => goPush(context, GoAuditsPage(orgId: orgId, canEdit: s.canEdit))),
          _gap,
          AppActionCard(icon: Icons.poll_rounded, title: gs('ov_sv_title'), subtitle: gs('ov_sv_sub'), onTap: () => goPush(context, GoSurveysPage(orgId: orgId))),
          const SizedBox(height: AppSpace.md),
          GoShelfBody(
            shelf: s,
            onImport: s.canEdit ? () async => (await orgCall(api.importStarter, ok: gs('saved'))).ok ? reload() : null : null,
            onCollect: s.canEdit ? () async => (await orgCall(api.collect, ok: gs('ov_qa_collected'))).ok ? reload() : null : null,
            onAdd: s.canEdit
                ? (i) async {
                    final title = await askText(context, title: gs('ov_qa_ev_title'));
                    if (title == null || title.trim().isEmpty || !context.mounted) return;
                    final url = await askText(context, title: gs('ov_qa_ev_url'));
                    if (url == null || url.trim().isEmpty) return;
                    if ((await orgCall(() => api.addEvidence(i.id, title.trim(), url.trim()), ok: gs('saved'))).ok) await reload();
                  }
                : null,
          ),
        ]),
      ),
    );
  }
}

// ═════ the improvement board ═════

class GoQaBoardBody extends StatelessWidget {
  const GoQaBoardBody({super.key, required this.columns});

  final List<(String, List<GoQaAction>)> columns;

  @override
  Widget build(BuildContext context) {
    if (columns.every((c) => c.$2.isEmpty)) return AppEmpty(icon: Icons.trending_up_rounded, title: gs('ov_board_title'), message: gs('ov_board_empty'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (status, items) in columns)
        GoSection(
          title: goOvStatus(status),
          child: items.isEmpty
              ? GoQuiet(gs('ov_board_none'))
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final a in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.xs),
                      child: AppCard(
                        variant: AppCardVariant.flat,
                        padding: const EdgeInsets.all(AppSpace.md),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text(a.title, style: AppType.body(context)),
                          if (a.dept != null || a.owner != null)
                            Text([a.dept, a.owner].whereType<String>().join(' — '), style: AppType.meta(context).copyWith(color: context.colors.textMedium)),
                          if (a.late || a.dueOn != null) ...[
                            _gap,
                            AppStatusBadge(label: a.late ? gs('ov_overdue') : goDate(a.dueOn!), tone: a.late ? AppTone.danger : AppTone.neutral, icon: Icons.event_outlined),
                          ],
                        ]),
                      ),
                    ),
                ]),
        ),
    ]);
  }
}

class GoQaBoardPage extends StatelessWidget {
  const GoQaBoardPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('ov_board_title'),
        child: GoLoader<List<(String, List<GoQaAction>)>>(
          load: () => GoOvApi(orgId).board(),
          builder: (context, cols, _) => ListView(padding: _pad, children: [GoQaBoardBody(columns: cols)]),
        ),
      );
}

// ═════ audits and surveys ═════

class GoAuditsBody extends StatelessWidget {
  const GoAuditsBody({super.key, required this.audits, this.onFinish});

  final List<GoAudit> audits;
  final void Function(GoAudit)? onFinish;

  @override
  Widget build(BuildContext context) {
    if (audits.isEmpty) return AppEmpty(icon: Icons.fact_check_rounded, title: gs('ov_au_title'), message: gs('ov_au_empty'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final a in audits)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: AppCard(
            variant: AppCardVariant.flat,
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(a.title, style: AppType.body(context)),
              Text([gs(a.kind == 'external' ? 'ov_au_external' : 'ov_au_internal'), if (a.dept != null) a.dept!, if (a.visitOn != null) goDate(a.visitOn!)].join(' — '), style: AppType.meta(context).copyWith(color: context.colors.textMedium)),
              _gap,
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                _chip(a.status),
                if (a.findings > 0) AppStatusBadge(label: countText(a.findings, ar1: 'ملاحظة واحدة', ar2: 'ملاحظتان', arFew: 'ملاحظات', arMany: 'ملاحظة', en1: '1 finding', en: '${a.findings} findings'), tone: AppTone.neutral, icon: Icons.rule_rounded),
              ]),
              if (a.status != 'done' && onFinish != null) ...[
                _gap,
                Align(alignment: AlignmentDirectional.centerStart, child: AppButton(label: gs('ov_au_finish'), variant: AppButtonVariant.secondary, onPressed: () => onFinish!(a))),
              ],
            ]),
          ),
        ),
    ]);
  }
}

class GoAuditsPage extends StatelessWidget {
  const GoAuditsPage({super.key, required this.orgId, this.canEdit = false});

  final int orgId;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final api = GoOvApi(orgId);
    return OrgPushedPage(
      title: gs('ov_au_title'),
      child: GoLoader<List<GoAudit>>(
        load: api.audits,
        builder: (context, list, reload) => ListView(padding: _pad, children: [
          if (canEdit) ...[
            AppButton(
              label: gs('ov_au_add'),
              onPressed: () async {
                final title = await askText(context, title: gs('ov_au_ask_title'));
                if (title == null || title.trim().isEmpty || !context.mounted) return;
                final external = await appConfirm(context, message: gs('ov_au_ask_external'), confirmLabel: gs('ov_au_external'));
                if ((await orgCall(() => api.saveAudit({'title': title.trim(), 'kind': external ? 'external' : 'internal'}), ok: gs('saved'))).ok) await reload();
              },
            ),
            const SizedBox(height: AppSpace.md),
          ],
          GoAuditsBody(
            audits: list,
            onFinish: canEdit
                ? (a) async {
                    final url = a.reportUrl ?? await askText(context, title: gs('ov_au_ask_report'));
                    if (url == null || url.trim().isEmpty) return;
                    if ((await orgCall(() => api.saveAudit({'status': 'done', 'report_url': url.trim()}, id: a.id), ok: gs('saved'))).ok) await reload();
                  }
                : null,
          ),
        ]),
      ),
    );
  }
}

class GoSurveysBody extends StatelessWidget {
  const GoSurveysBody({super.key, required this.surveys});

  final List<GoSurvey> surveys;

  @override
  Widget build(BuildContext context) {
    if (surveys.isEmpty) return AppEmpty(icon: Icons.poll_rounded, title: gs('ov_sv_title'), message: gs('ov_sv_empty'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final x in surveys)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: AppCard(
            variant: AppCardVariant.flat,
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(x.title, style: AppType.body(context)),
              _gap,
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (x.status.isNotEmpty) _chip(x.status),
                AppStatusBadge(label: countText(x.responses, ar1: 'إجابة واحدة', ar2: 'إجابتان', arFew: 'إجابات', arMany: 'إجابة', en1: '1 response', en: '${x.responses} responses'), tone: AppTone.neutral, icon: Icons.how_to_vote_outlined),
                AppStatusBadge(label: gs(x.visible ? 'ov_sv_visible' : 'ov_sv_hidden'), tone: x.visible ? AppTone.success : AppTone.neutral, icon: x.visible ? Icons.visibility_outlined : Icons.lock_outline_rounded),
              ]),
            ]),
          ),
        ),
    ]);
  }
}

class GoSurveysPage extends StatelessWidget {
  const GoSurveysPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('ov_sv_title'),
        child: GoLoader<List<GoSurvey>>(
          load: () => GoOvApi(orgId).surveys(),
          builder: (context, list, _) => ListView(padding: _pad, children: [
            GoQuiet(gs('ov_sv_note')),
            _gap,
            GoSurveysBody(surveys: list),
          ]),
        ),
      );
}

// ═════ course files ═════

class GoCourseFilesBody extends StatelessWidget {
  const GoCourseFilesBody({super.key, required this.files, this.pct = 0, this.onAct});

  final List<GoCourseFile> files;
  final int pct;
  final void Function(GoCourseFile, String action)? onAct;

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) return AppEmpty(icon: Icons.folder_open_rounded, title: gs('ov_cf_title'), message: gs('ov_cf_empty'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppStatusBadge(label: gs('ov_qa_complete').replaceAll('{n}', '$pct'), tone: AppTone.brand),
      _gap,
      for (final f in files)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: AppCard(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(f.course, style: AppType.section(context)),
              if (f.dept != null || f.coordinator != null)
                Text([f.dept, f.coordinator].whereType<String>().join(' — '), style: AppType.meta(context).copyWith(color: context.colors.textMedium)),
              _gap,
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                _chip(f.status),
                if (f.qualityChecked) AppStatusBadge(label: gs('ov_cf_checked'), tone: AppTone.success),
                if (onAct != null && f.mine && f.submitAction != null)
                  AppButton(label: gs('ov_cf_${f.submitAction}'), variant: AppButtonVariant.link, onPressed: () => onAct!(f, f.submitAction!)),
                if (onAct != null && !f.mine && f.approveAction != null) ...[
                  AppButton(label: gs('ov_cf_approve'), variant: AppButtonVariant.link, onPressed: () => onAct!(f, f.approveAction!)),
                  AppButton(label: gs('ov_cf_refuse'), variant: AppButtonVariant.link, onPressed: () => onAct!(f, 'refuse')),
                ],
              ]),
            ]),
          ),
        ),
    ]);
  }
}

class GoCourseFilesPage extends StatelessWidget {
  const GoCourseFilesPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoOvApi(orgId);
    return OrgPushedPage(
      title: gs('ov_cf_title'),
      child: GoLoader<(List<GoCourseFile>, int, bool)>(
        load: api.courseFiles,
        builder: (context, d, reload) => ListView(padding: _pad, children: [
          GoCourseFilesBody(
            files: d.$1,
            pct: d.$2,
            onAct: (f, action) async {
              final key = action.startsWith('submit') ? 'url' : (action == 'refuse' ? 'reason' : 'council_ref');
              final v = await askText(context, title: gs('ov_cf_ask_$key'));
              if (v == null || v.trim().isEmpty) return;
              if ((await orgCall(() => api.courseFileAct(f.id, action, {key: v.trim()}), ok: gs('saved'))).ok) await reload();
            },
          ),
        ]),
      ),
    );
  }
}

// ═════ the legal register (A2 screen 16) ═════

class GoLegalBody extends StatelessWidget {
  const GoLegalBody({super.key, required this.cases, this.onOpen});

  final List<GoLegalCase> cases;
  final void Function(GoLegalCase)? onOpen;

  @override
  Widget build(BuildContext context) {
    if (cases.isEmpty) return AppEmpty(icon: Icons.balance_rounded, title: gs('ov_legal_title'), message: gs('ov_legal_empty'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final c in cases)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: AppCard(
            onTap: onOpen == null ? null : () => onOpen!(c),
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${c.number} — ${c.subject}', style: AppType.body(context)),
              _gap,
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                _chip(c.status),
                AppStatusBadge(label: gs('ov_lk_${c.kind}'), tone: AppTone.neutral),
                AppStatusBadge(label: gs('ov_secret'), tone: AppTone.danger, icon: Icons.lock_outline_rounded),
              ]),
            ]),
          ),
        ),
    ]);
  }
}

class GoLegalPage extends StatelessWidget {
  const GoLegalPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('ov_legal_title'),
        child: GoLoader<(List<GoLegalCase>, bool)>(
          load: () => GoOvApi(orgId).cases(),
          builder: (context, d, reload) => ListView(padding: _pad, children: [
            GoLegalBody(cases: d.$1, onOpen: (c) async {
              await goPush(context, GoCasePage(orgId: orgId, caseId: c.id));
              await reload();
            }),
          ]),
        ),
      );
}

/// One case, with the «سري للغاية» watermark line.
class GoCaseBody extends StatelessWidget {
  const GoCaseBody({super.key, required this.legalCase});

  final GoLegalCase legalCase;

  @override
  Widget build(BuildContext context) {
    final c = legalCase;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppStatusBadge(label: gs('ov_secret'), tone: AppTone.danger, icon: Icons.lock_outline_rounded),
      _gap,
      Text('${c.number} — ${c.subject}', style: AppType.section(context)),
      _gap,
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [_chip(c.status), AppStatusBadge(label: gs('ov_lk_${c.kind}'), tone: AppTone.neutral)]),
      if (c.persons.isNotEmpty) GoSection(title: gs('ov_legal_persons'), child: Text(c.persons.join('، '), style: AppType.body(context))),
      GoSection(
        title: gs('ov_legal_sessions'),
        child: c.sessions.isEmpty ? GoQuiet(gs('ov_legal_no_sessions')) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final s in c.sessions) Text(s, style: AppType.body(context))]),
      ),
      if (c.memo != null) GoSection(title: gs('ov_legal_memo'), child: Text(c.memo!, style: AppType.body(context))),
      if (c.decision != null) GoSection(title: gs('ov_legal_decision'), child: Text(gs('ov_ld_${c.decision}'), style: AppType.body(context))),
    ]);
  }
}

class GoCasePage extends StatelessWidget {
  const GoCasePage({super.key, required this.orgId, required this.caseId});

  final int orgId;
  final int caseId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('ov_legal_title'),
        child: GoLoader<GoLegalCase>(
          load: () => GoOvApi(orgId).legalCase(caseId),
          builder: (context, c, _) => ListView(padding: _pad, children: [GoCaseBody(legalCase: c)]),
        ),
      );
}

// ═════ the DPO console (A2 screen 18) ═════

class GoDpoBody extends StatelessWidget {
  const GoDpoBody({super.key, required this.console, this.onAdvance});

  final GoDpoConsole console;
  final void Function(GoBreach)? onAdvance;

  @override
  Widget build(BuildContext context) {
    final c = console;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppStatusBadge(label: countText(c.dsrTotal, ar1: 'طلب واحد من أصحاب البيانات', ar2: 'طلبان من أصحاب البيانات', arFew: '{n} طلبات من أصحاب البيانات', arMany: '{n} طلبًا من أصحاب البيانات', ar0: 'لا توجد طلبات من أصحاب البيانات', en1: '1 data-subject request', en: '{n} data-subject requests'), tone: AppTone.neutral),
        if (c.dsrOnTimePct != null) AppStatusBadge(label: gs('ov_dsr_on_time').replaceAll('{n}', '${c.dsrOnTimePct}'), tone: AppTone.brand),
        if (c.dsrLate > 0) AppStatusBadge(label: countText(c.dsrLate, ar1: 'طلب واحد متأخر', ar2: 'طلبان متأخران', arFew: '{n} طلبات متأخرة', arMany: '{n} طلبًا متأخرًا', en1: '1 late', en: '{n} late'), tone: AppTone.danger),
        AppStatusBadge(label: gs('ov_consents').replaceAll('{a}', '${c.consentsGiven}').replaceAll('{b}', '${c.consentsWithdrawn}'), tone: AppTone.neutral),
        if (c.dueForReview > 0) AppStatusBadge(label: countText(c.dueForReview, ar1: 'ملف واحد مستحق المراجعة', ar2: 'ملفان مستحقا المراجعة', arFew: '{n} ملفات مستحقة المراجعة', arMany: '{n} ملفًا مستحق المراجعة', en1: '1 file due for review', en: '{n} files due for review'), tone: AppTone.warning),
      ]),
      if (c.dueLetters.isNotEmpty) ...[
        _gap,
        for (final (number, subject) in c.dueLetters.take(5)) GoQuiet(goDueLetter(number, subject)),
      ],
      const SizedBox(height: AppSpace.md),
      GoSection(
        title: gs('ov_breaches'),
        child: c.breaches.isEmpty
            ? GoQuiet(gs('ov_breaches_empty'), icon: Icons.shield_outlined)
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final b in c.breaches)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xs),
                    child: AppCard(
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(b.title, style: AppType.body(context)),
                        _gap,
                        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          _chip(b.status),
                          if (b.hoursLeft != null)
                            AppStatusBadge(
                              label: b.overdue ? gs('ov_breach_overdue') : countText(b.hoursLeft!.round(), ar1: 'متبقٍّ ساعة واحدة لإخطار المركز', ar2: 'متبقٍّ ساعتان لإخطار المركز', arFew: 'متبقٍّ {n} ساعات لإخطار المركز', arMany: 'متبقٍّ {n} ساعة لإخطار المركز', en1: '1 hour left to notify the Centre', en: '{n} hours left to notify the Centre'),
                              tone: b.overdue || b.hoursLeft! < 12 ? AppTone.danger : AppTone.warning,
                              icon: Icons.timer_outlined,
                            ),
                          if (b.subjectsDue != null && b.status == 'authority_notified') AppStatusBadge(label: '${gs('ov_breach_subjects')} ${goDate(b.subjectsDue!)}', tone: AppTone.warning),
                          if (onAdvance != null && b.next != null) AppButton(label: goOvStatus(b.next!), variant: AppButtonVariant.link, onPressed: () => onAdvance!(b)),
                        ]),
                      ]),
                    ),
                  ),
              ]),
      ),
      GoSection(
        title: gs('ov_break_glass'),
        child: c.breakGlass.isEmpty
            ? GoQuiet(gs('ov_break_glass_empty'), icon: Icons.lock_open_outlined)
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (who, why, at) in c.breakGlass) Text('${goDate(at)} — $who: $why', style: AppType.body(context)),
              ]),
      ),
    ]);
  }
}

class GoDpoPage extends StatelessWidget {
  const GoDpoPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoOvApi(orgId);
    return OrgPushedPage(
      title: gs('ov_dpo_title'),
      child: GoLoader<GoDpoConsole>(
        load: api.console,
        builder: (context, c, reload) => ListView(padding: _pad, children: [
          GoDpoBody(
            console: c,
            onAdvance: (b) async {
              final next = b.next!;
              final field = switch (next) { 'assessed' => 'assessment', 'authority_notified' => 'authority_ref', _ => null };
              final body = <String, dynamic>{'to': next};
              if (field != null) {
                final v = await askText(context, title: gs('ov_breach_ask_$field'));
                if (v == null || v.trim().isEmpty) return;
                body[field] = v.trim();
              }
              if ((await orgCall(() => api.moveBreach(b.id, body), ok: gs('saved'))).ok) await reload();
            },
          ),
        ]),
      ),
    );
  }
}

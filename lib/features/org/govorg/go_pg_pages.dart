// lib/features/org/govorg/go_pg_pages.dart — gov-org Phase 10 screens (B7; D-2660 – D-2679).
// The sector home (four tiles, the deadline radar «رادار المواعيد», memos waiting), the postgraduate students table
// with the bulk «إعداد مذكرات المد», the student file with the thesis road «طريق الرسالة», the readiness checklist
// and the legal clock «الساعة القانونية», supervision seats «مقاعد الإشراف», publication rewards (the calculator,
// the claim and its money trail «رحلة الصرف»), the cultural relations board (scholars abroad, the next report)
// and the library desk (find a borrower, lend / return, clearance, the thesis shelf). The server decides who may
// do what; every page body takes plain values.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import '../../admin/admin_common.dart' show askText;
import '../governance/gov_ui.dart' show pickGovDate, pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_acad_pages.dart' show GoNoticeLine;
import 'go_common.dart';
import 'go_models.dart';
import 'go_pg_api.dart';
import 'go_pg_forms.dart';
import 'go_pg_models.dart';

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);
const _gap = SizedBox(height: AppSpace.sm);

Widget _card(BuildContext context, List<Widget> children, {VoidCallback? onTap}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );

Widget _section(String title, List<Widget> children) =>
    GoSection(title: title, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children));

Widget _chips(List<Widget> chips) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips);

/// A translated label with the raw key as the fallback.
String _l(String key, String raw) {
  final v = gs(key);
  return v == 'gov.$key' ? raw : v;
}

String pgState(String s) => _l('pg_st_$s', s);
String pgDegree(String s) => _l('pg_degree_$s', s);
String _ms(String key) => key.startsWith('report_') ? '${gs('pg_ms_report')} ${key.substring(7)}' : _l('pg_ms_$key', key);

GovStatusChip _chip(String label, String status) => GovStatusChip(label: label, category: goPgChip(status));

// ═════ the sector home ═════

class GoPgHomeBody extends StatelessWidget {
  const GoPgHomeBody({super.key, required this.home, this.onArea, this.onRadar, this.onProfiles, this.onSchemes, this.onPubs});

  final GoPgHome home;
  final ValueChanged<String>? onArea;
  final ValueChanged<GoPgRadarItem>? onRadar;
  final VoidCallback? onProfiles, onSchemes, onPubs;

  static const areas = {
    'postgraduate': Icons.school_rounded,
    'research': Icons.science_rounded,
    'cultural': Icons.flight_takeoff_rounded,
    'library': Icons.local_library_rounded,
  };

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        GovTileGrid(children: [
          for (final e in areas.entries)
            if (home.can[e.key] == true)
              GovTile(
                icon: e.value,
                title: gs('pg_area_${e.key}'),
                number: home.counts[e.key],
                numberLabel: gs('pg_area_${e.key}_n'),
                onTap: onArea == null ? null : () => onArea!(e.key),
              ),
        ]),
        if (home.can['postgraduate'] == true) ...[
          _gap,
          if (home.memosWaiting > 0) GoNoticeLine(message: gs('pg_memos_waiting').replaceAll('{n}', '${home.memosWaiting}'), icon: Icons.gavel_rounded),
          _gap,
          _section(gs('pg_radar'), [
            if (home.radar.isEmpty) AppEmpty(icon: Icons.radar_rounded, title: gs('pg_radar_none')),
            for (final r in home.radar) _RadarTile(item: r, onTap: onRadar == null ? null : () => onRadar!(r)),
          ]),
          if (onProfiles != null) AppActionCard(icon: Icons.menu_book_rounded, title: gs('pg_pf_title'), subtitle: gs('pg_pf_sub'), onTap: onProfiles),
        ],
        if (home.can['research'] == true && onPubs != null) ...[
          _gap,
          AppActionCard(icon: Icons.fact_check_rounded, title: gs('pg_pubs_title'), subtitle: gs('pg_pubs_sub'), onTap: onPubs),
        ],
        if (home.can['research'] == true && onSchemes != null) ...[
          _gap,
          AppActionCard(icon: Icons.workspace_premium_rounded, title: gs('pg_sc_title'), subtitle: gs('pg_sc_sub'), onTap: onSchemes),
        ],
      ]);
}

class _RadarTile extends StatelessWidget {
  const _RadarTile({required this.item, this.onTap});

  final GoPgRadarItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = item.daysLeft;
    final tone = d == null ? AppTone.neutral : (d < 0 ? AppTone.danger : (d <= 30 ? AppTone.warning : AppTone.info));
    return _card(context, [
      Text(item.name, style: AppType.bodyStrong(context)),
      _gap,
      _chips([
        AppStatusBadge(label: _ms(item.key), dense: true),
        AppStatusBadge(label: d == null ? item.due : (d < 0 ? gs('pg_days_late').replaceAll('{n}', '${-d}') : gs('pg_days_left').replaceAll('{n}', '$d')), tone: tone, dense: true),
        if (item.atRisk) AppStatusBadge(label: gs('pg_at_risk'), tone: AppTone.danger, dense: true),
      ]),
    ], onTap: onTap);
  }
}

class GoPgHomePage extends StatelessWidget {
  const GoPgHomePage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoPgApi(orgId);
    return OrgPushedPage(
      title: gs('pg_sector_title'),
      child: GoLoader<GoPgHome>(
        load: api.home,
        builder: (context, h, _) => GoPgHomeBody(
          home: h,
          onArea: (a) => goPush(context, switch (a) {
            'postgraduate' => GoPgStudentsPage(orgId: orgId),
            'research' => GoPgClaimsPage(orgId: orgId),
            'cultural' => GoPgMobilityPage(orgId: orgId),
            _ => GoPgDeskPage(orgId: orgId),
          }),
          onProfiles: () => goPush(context, GoPgProfilesPage(orgId: orgId)),
          onSchemes: () => goPush(context, GoPgSchemesPage(orgId: orgId)),
          onPubs: () => goPush(context, GoPgPubsPage(orgId: orgId)),
          onRadar: (r) {
            if (r.enrollmentId != null) goPush(context, GoPgFilePage(orgId: orgId, id: r.enrollmentId!));
          },
        ),
      ),
    );
  }
}

// ═════ postgraduate students ═════

class GoPgStudentsBody extends StatelessWidget {
  const GoPgStudentsBody({super.key, required this.rows, this.selected = const {}, this.onToggle, this.onOpen, this.onMemos, this.riskOnly = false, this.onRisk, this.onSeats});

  final List<GoPgRow> rows;
  final Set<int> selected;
  final ValueChanged<int>? onToggle, onOpen;
  final VoidCallback? onMemos, onSeats;
  final bool riskOnly;
  final ValueChanged<bool>? onRisk;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        _chips([
          FilterChip(label: Text(gs('pg_filter_risk')), selected: riskOnly, onSelected: onRisk),
          if (onSeats != null) ActionChip(avatar: const Icon(Icons.event_seat_rounded, size: 18), label: Text(gs('pg_seats_title')), onPressed: onSeats),
        ]),
        if (selected.isNotEmpty && onMemos != null) ...[
          _gap,
          AppButton(label: gs('pg_memos_bulk').replaceAll('{n}', '${selected.length}'), icon: Icons.post_add_rounded, onPressed: onMemos),
        ],
        _gap,
        if (rows.isEmpty) AppEmpty(icon: Icons.school_rounded, title: gs('pg_students_none'), message: gs('pg_students_none_sub')),
        for (final r in rows)
          _card(context, [
            Row(children: [
              if (onToggle != null)
                Checkbox(value: selected.contains(r.id), onChanged: (_) => onToggle!(r.id), semanticLabel: r.name),
              Expanded(child: Text(r.name, style: AppType.bodyStrong(context))),
            ]),
            _gap,
            _chips([
              AppStatusBadge(label: pgDegree(r.degree), dense: true),
              _chip(pgState(r.state), r.state),
              AppStatusBadge(label: gs('pg_semester_of').replaceAll('{n}', '${r.semester}').replaceAll('{t}', '${r.maxSemesters}'), dense: true),
              if (r.atRisk) AppStatusBadge(label: gs('pg_at_risk'), tone: AppTone.danger, dense: true),
              if (r.extended) AppStatusBadge(label: gs('pg_extended'), tone: AppTone.warning, dense: true),
            ]),
            if (r.supervisors.isNotEmpty) ...[
              _gap,
              Text(r.supervisors.map((s) => s.name).join('، '), style: AppType.meta(context)),
            ],
          ], onTap: onOpen == null ? null : () => onOpen!(r.id)),
      ]);
}

class GoPgStudentsPage extends StatefulWidget {
  const GoPgStudentsPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoPgStudentsPage> createState() => _GoPgStudentsPageState();
}

class _GoPgStudentsPageState extends State<GoPgStudentsPage> {
  final _key = GlobalKey<GoLoaderState<List<GoPgRow>>>();
  final _sel = <int>{};
  bool _risk = false;

  @override
  Widget build(BuildContext context) {
    final api = GoPgApi(widget.orgId);
    return OrgPushedPage(
      title: gs('pg_students_title'),
      child: GoLoader<List<GoPgRow>>(
        key: _key,
        load: () => api.students(risk: _risk),
        builder: (context, rows, reload) => GoPgStudentsBody(
          rows: rows,
          selected: _sel,
          riskOnly: _risk,
          onRisk: (v) {
            setState(() => _risk = v);
            reload();
          },
          onToggle: (id) => setState(() => _sel.contains(id) ? _sel.remove(id) : _sel.add(id)),
          onOpen: (id) => goPush(context, GoPgFilePage(orgId: widget.orgId, id: id)),
          onSeats: () => goPush(context, GoPgSeatsPage(orgId: widget.orgId)),
          onMemos: () async {
            final r = await orgCall(() => api.extensionMemos(_sel.toList()), ok: gs('pg_memos_done'));
            if (r.ok) setState(_sel.clear);
          },
        ),
      ),
    );
  }
}

// ═════ the student file ═════

/// طريق الرسالة: one station per step; a blocked station lists what is missing and its rule.
class GoPgRoad extends StatelessWidget {
  const GoPgRoad({super.key, required this.stations});

  final List<GoPgStation> stations;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < stations.length; i++) ...[
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(
              switch (stations[i].status) {
                'done' => Icons.check_circle_rounded,
                'blocked' => Icons.block_rounded,
                _ => Icons.radio_button_unchecked_rounded,
              },
              color: appToneColor(context, switch (stations[i].status) {
                'done' => AppTone.success,
                'blocked' => AppTone.danger,
                _ => AppTone.neutral,
              }),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${i + 1}. ${_l('pg_station_${stations[i].key}', stations[i].key)} · ${gs('pg_stn_${stations[i].status}')}', style: AppType.body(context)),
                for (final m in stations[i].missing) Text(m, style: AppType.meta(context)),
              ]),
            ),
          ]),
          if (i < stations.length - 1) const SizedBox(height: AppSpace.xs),
        ],
      ]);
}

class GoPgFileBody extends StatelessWidget {
  const GoPgFileBody({super.key, required this.file, this.onAction, this.onCommittee});

  final GoPgFile file;
  final ValueChanged<String>? onAction;
  final void Function(int id, String action)? onCommittee;

  List<String> get actions {
    if (!file.canManage) return const [];
    final s = file.row.state;
    return [
      if (s == 'enrolled') 'proposal',
      if (s == 'enrolled' || s == 'proposal_stage') 'supervisors',
      if (s == 'thesis_registered') 'readiness',
      if (s == 'ready_for_defense') 'committee',
      if (s == 'corrections') 'corrections_done',
      if (s == 'defended') 'award_memo',
      if (s == 'suspended') 'resume',
      if (s != 'suspended' && s != 'awarded' && s != 'cancelled') ...['extend', 'suspend'],
      if (file.onOldProfile) 'migrate',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final r = file.row;
    return ListView(padding: _pad, children: [
      Text(r.name, style: AppType.section(context)),
      if ((file.titleAr ?? '').isNotEmpty) Text(file.titleAr!, style: AppType.meta(context)),
      _gap,
      _chips([
        AppStatusBadge(label: pgDegree(r.degree), dense: true),
        _chip(pgState(r.state), r.state),
        if (r.maxDate != null) AppStatusBadge(label: gs('pg_max_date').replaceAll('{d}', r.maxDate!), dense: true),
        if (r.atRisk) AppStatusBadge(label: gs('pg_at_risk'), tone: AppTone.danger, dense: true),
        if (file.onOldProfile) AppStatusBadge(label: gs('pg_old_profile'), tone: AppTone.warning, dense: true),
      ]),
      _gap,
      _section(gs('pg_road'), [
        if (file.road.isEmpty) AppEmpty(icon: Icons.route_rounded, title: gs('pg_road_none')) else GoPgRoad(stations: file.road),
      ]),
      if (actions.isNotEmpty) ...[
        _gap,
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          for (final a in actions)
            AppButton(label: gs('pg_do_$a'), variant: a == actions.first ? AppButtonVariant.primary : AppButtonVariant.secondary, onPressed: onAction == null ? null : () => onAction!(a)),
        ]),
      ],
      _gap,
      _section(gs('pg_checklist'), [
        for (final c in file.checklist)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(c.ok ? Icons.check_circle_rounded : Icons.error_rounded, color: appToneColor(context, c.ok ? AppTone.success : AppTone.danger)),
            title: Text(_l('pg_check_${c.key}', c.key), style: AppType.body(context)),
            subtitle: c.ok ? null : Text('${c.missing ?? ''} (${c.rule})', style: AppType.meta(context)),
          ),
      ]),
      _gap,
      _section(gs('pg_clock'), [
        if (file.milestones.isEmpty) AppEmpty(icon: Icons.schedule_rounded, title: gs('pg_clock_none')),
        for (final m in file.milestones)
          _card(context, [
            Text(_ms(m.key), style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              AppStatusBadge(label: m.due, dense: true),
              _chip(_l('pg_ms_st_${m.status}', m.status), m.status),
              AppStatusBadge(label: m.rule, dense: true),
              if (m.overrideReason != null) AppStatusBadge(label: gs('pg_overridden'), tone: AppTone.warning, dense: true),
            ]),
            if (m.overrideReason != null) Text(m.overrideReason!, style: AppType.meta(context)),
          ]),
        for (final c in file.clock) Text(c, style: AppType.meta(context)),
      ]),
      if (file.committees.isNotEmpty) ...[
        _gap,
        _section(gs('pg_committees'), [
          for (final c in file.committees)
            _card(context, [
              _chips([
                _chip(_l('pg_cm_${c.status}', c.status), c.status),
                if (c.expiresOn != null) AppStatusBadge(label: gs('pg_expires').replaceAll('{d}', c.expiresOn!), dense: true),
                if (c.defenseOn != null) AppStatusBadge(label: gs('pg_defense_on').replaceAll('{d}', c.defenseOn!), dense: true),
              ]),
              _gap,
              Text(c.members.join('، '), style: AppType.body(context)),
              if (c.chair != null) Text(gs('pg_chair').replaceAll('{n}', c.chair!), style: AppType.meta(context)),
              if (c.entitlements != null) ...[
                _gap,
                Text(gs('pg_pay_title'), style: AppType.bodyStrong(context)),
                for (final l in c.entitlements!.lines) Text('${gs('pg_pay_${l.kind}')}: ${l.name}', style: AppType.meta(context)),
                if (c.entitlements!.sentTo.isNotEmpty) Text(gs('pg_pay_to_${c.entitlements!.sentTo}'), style: AppType.meta(context)),
              ],
              if (file.canManage && onCommittee != null && (c.status == 'proposed' || c.status == 'approved')) ...[
                _gap,
                Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
                  if (c.status == 'proposed') AppButton(label: gs('pg_cm_do_approve'), onPressed: () => onCommittee!(c.id, 'approve')),
                  if (c.status == 'approved') AppButton(label: gs('pg_cm_do_defense'), variant: AppButtonVariant.secondary, onPressed: () => onCommittee!(c.id, 'defense')),
                  if (c.status == 'approved' && c.defenseOn != null) AppButton(label: gs('pg_cm_do_outcome'), onPressed: () => onCommittee!(c.id, 'outcome')),
                ]),
              ],
            ]),
        ]),
      ],
    ]);
  }
}

class GoPgFilePage extends StatelessWidget {
  const GoPgFilePage({super.key, required this.orgId, required this.id});

  final int orgId, id;

  /// Approve (the Vice President's decision reference), set the defense date, record the outcome.
  Future<void> _committee(BuildContext context, GoPgApi api, int cid, String a, Future<void> Function() reload) async {
    Map<String, dynamic>? body;
    if (a == 'approve') {
      final ref = await askText(context, title: gs('pg_cm_approval_ref'));
      if (ref == null || ref.trim().isEmpty) return;
      body = {'approval_ref': ref.trim()};
    } else if (a == 'defense') {
      final d = await pickGovDate(context, initial: DateTime.now().add(const Duration(days: 15)), first: DateTime.now(), last: DateTime.now().add(const Duration(days: 400)));
      if (d == null || !context.mounted) return;
      final place = await askText(context, title: gs('pg_cm_place'));
      body = {'date': '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}', if ((place ?? '').trim().isNotEmpty) 'place': place!.trim()};
    } else {
      final out = await showAppSheet<String>(
        context,
        (ctx) => ListView(shrinkWrap: true, padding: _pad, children: [
          Text(gs('pg_cm_do_outcome'), style: AppType.section(ctx)),
          for (final o in const ['accepted', 'accepted_with_corrections', 'resubmit', 'rejected']) ListTile(title: Text(gs('pg_cm_out_$o')), onTap: () => Navigator.pop(ctx, o)),
        ]),
      );
      if (out == null || !context.mounted) return;
      body = {'outcome': out};
      if (out == 'resubmit') {
        final ref = await askText(context, title: gs('pg_cm_council_ref'));
        if (ref == null || ref.trim().isEmpty) return;
        body['faculty_council_ref'] = ref.trim();
      }
    }
    final r = await orgCall(() => api.committeeAction(cid, a, body!), ok: gs('pg_saved'));
    if (r.ok) await reload();
  }

  Future<void> _act(BuildContext context, GoPgApi api, String a, Future<void> Function() reload, String degree) async {
    Map<String, dynamic> body = const {};
    if (a == 'committee') {
      final sent = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => GoPgCommitteePage(orgId: orgId, enrollmentId: id, degree: degree)));
      if (sent == true) await reload();
      return;
    }
    if (a == 'supervisors') {
      final p = await pickGovPerson(context, orgId, title: gs('pg_do_supervisors'));
      if (p == null) return;
      body = {'user_id': p.id, 'role': 'main'};
    } else if (a == 'extend' || a == 'suspend') {
      if (!context.mounted) return;
      final ref = await askText(context, title: gs('pg_decision_ref'));
      if (ref == null || ref.trim().isEmpty) return;
      body = a == 'extend' ? {'semesters': 1, 'decision_ref': ref} : {'months': 6, 'decision_ref': ref};
    }
    final r = await orgCall(() => api.act(id, a, body), ok: gs('pg_saved'));
    if (r.ok) await reload();
  }

  @override
  Widget build(BuildContext context) {
    final api = GoPgApi(orgId);
    return OrgPushedPage(
      title: gs('pg_file_title'),
      child: GoLoader<GoPgFile>(
        load: () => api.file(id),
        builder: (context, f, reload) => GoPgFileBody(
          file: f,
          onAction: (a) => _act(context, api, a, reload, f.row.degree),
          onCommittee: (cid, a) => _committee(context, api, cid, a, reload),
        ),
      ),
    );
  }
}

// ═════ supervision seats ═════

class GoPgSeatsBody extends StatelessWidget {
  const GoPgSeatsBody({super.key, required this.seats});

  final List<GoPgSeat> seats;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (seats.isEmpty) AppEmpty(icon: Icons.event_seat_rounded, title: gs('pg_seats_none')),
        for (final s in seats)
          _card(context, [
            Text(s.name, style: AppType.bodyStrong(context)),
            if (s.rank.isNotEmpty) Text(_l('pg_rank_${s.rank}', s.rank), style: AppType.meta(context)),
            _gap,
            LinearProgressIndicator(
              value: s.cap == 0 ? null : (s.used / s.cap).clamp(0, 1).toDouble(),
              color: appToneColor(context, s.full ? AppTone.danger : AppTone.success),
              backgroundColor: context.colors.kit.track,
              semanticsLabel: gs('pg_seats_of').replaceAll('{n}', '${s.used}').replaceAll('{t}', '${s.cap}'),
            ),
            _gap,
            _chips([
              AppStatusBadge(label: gs('pg_seats_of').replaceAll('{n}', '${s.used}').replaceAll('{t}', '${s.cap}'), tone: s.full ? AppTone.danger : AppTone.neutral, dense: true),
            ]),
            if (s.students.isNotEmpty) Text(s.students.join('، '), style: AppType.meta(context)),
          ]),
      ]);
}

class GoPgSeatsPage extends StatelessWidget {
  const GoPgSeatsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('pg_seats_title'),
        child: GoLoader<List<GoPgSeat>>(load: GoPgApi(orgId).seats, builder: (context, s, _) => GoPgSeatsBody(seats: s)),
      );
}

// ═════ publication rewards ═════

String _money(double v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(2);

class GoPgClaimsBody extends StatelessWidget {
  const GoPgClaimsBody({super.key, required this.claims, this.onOpen, this.onNew});

  final List<GoPgClaim> claims;
  final ValueChanged<int>? onOpen;
  final VoidCallback? onNew;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (onNew != null) ...[AppButton(label: gs('pg_claim_new'), icon: Icons.calculate_rounded, onPressed: onNew), _gap],
        if (claims.isEmpty) AppEmpty(icon: Icons.workspace_premium_rounded, title: gs('pg_claims_none'), message: gs('pg_claims_none_sub')),
        for (final c in claims)
          _card(context, [
            Text(c.title, style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              _chip(_l('pg_claim_${c.status}', c.status), c.status == 'returned' ? 'returned_claim' : c.status),
              if (c.band != null) AppStatusBadge(label: c.band!, dense: true),
              if (c.amount != null) AppStatusBadge(label: gs('pg_amount').replaceAll('{n}', _money(c.amount!)), dense: true),
            ]),
          ], onTap: onOpen == null ? null : () => onOpen!(c.id)),
      ]);
}

/// The claim with its money trail «رحلة الصرف».
class GoPgClaimBody extends StatelessWidget {
  const GoPgClaimBody({super.key, required this.claim, this.onAction});

  final GoPgClaim claim;
  final ValueChanged<String>? onAction;

  @override
  Widget build(BuildContext context) {
    final c = claim;
    return ListView(padding: _pad, children: [
      Text(c.title, style: AppType.section(context)),
      _gap,
      _chips([
        _chip(_l('pg_claim_${c.status}', c.status), c.status == 'returned' ? 'returned_claim' : c.status),
        if (c.amount != null) AppStatusBadge(label: gs('pg_amount').replaceAll('{n}', _money(c.amount!)), dense: true),
        if (c.paymentRef != null) AppStatusBadge(label: gs('pg_payment_ref').replaceAll('{n}', c.paymentRef!), tone: AppTone.success, dense: true),
      ]),
      if (c.status == 'on_hold_no_funds' && c.fundsReason != null) ...[
        _gap,
        GoNoticeLine(message: gs('pg_no_funds').replaceAll('{r}', c.fundsReason!), tone: AppTone.warning),
      ],
      if (c.shares.isNotEmpty) ...[
        _gap,
        _section(gs('pg_shares'), [
          for (final s in c.shares) Text('${s.name}: ${_money(s.amount)}', style: AppType.body(context)),
        ]),
      ],
      _gap,
      _section(gs('pg_trail'), [
        for (final t in c.trail)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.payments_rounded, color: appToneColor(context, goPgChip(t.status).tone)),
            title: Text(_l('pg_claim_${t.status}', t.status), style: AppType.body(context)),
            subtitle: Text([t.at.length >= 10 ? t.at.substring(0, 10) : t.at, if (t.by != null) t.by!, if (t.note != null) t.note!].join(' · '), style: AppType.meta(context)),
          ),
      ]),
      if (c.actions.isNotEmpty && onAction != null) ...[
        _gap,
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          for (final a in c.actions)
            AppButton(label: gs('pg_claim_do_$a'), variant: a == c.actions.first ? AppButtonVariant.primary : AppButtonVariant.secondary, onPressed: () => onAction!(a)),
        ]),
      ],
    ]);
  }
}

/// حاسبة مكافأة النشر: the band, the amount, each author's share and the proofs before applying.
class GoPgCalcBody extends StatelessWidget {
  const GoPgCalcBody({super.key, required this.calc, this.onSubmit});

  final GoPgCalc calc;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _chips([
          AppStatusBadge(label: calc.band ?? gs('pg_no_band'), dense: true),
          AppStatusBadge(label: gs('pg_amount').replaceAll('{n}', _money(calc.amount)), tone: AppTone.success, dense: true),
        ]),
        _gap,
        for (final s in calc.shares) Text('${s.name}: ${_money(s.amount)}', style: AppType.body(context)),
        if (calc.proofs.isNotEmpty) ...[_gap, Text(gs('pg_proofs').replaceAll('{n}', calc.proofs.join('، ')), style: AppType.meta(context))],
        for (final e in calc.errors) GoNoticeLine(message: e, tone: AppTone.danger, icon: Icons.error_outline_rounded),
        if (onSubmit != null && calc.errors.isEmpty) ...[_gap, AppButton(label: gs('pg_claim_submit'), onPressed: onSubmit)],
      ]);
}

/// The papers: a self-declared one shows «بانتظار التحقق» and Research staff verify it.
class GoPgPubsBody extends StatelessWidget {
  const GoPgPubsBody({super.key, required this.pubs, this.onVerify});

  final List<GoPgPublication> pubs;
  final ValueChanged<GoPgPublication>? onVerify;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (pubs.isEmpty) AppEmpty(icon: Icons.article_rounded, title: gs('pg_pubs_none')),
        for (final p in pubs)
          _card(context, [
            Text(p.title, style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              if ((p.venue ?? '').isNotEmpty) AppStatusBadge(label: p.venue!, dense: true),
              if ((p.quartile ?? '').isNotEmpty) AppStatusBadge(label: p.quartile!, dense: true),
              AppStatusBadge(label: gs(p.verified ? 'pg_pub_verified' : 'pg_pub_waiting'), tone: p.verified ? AppTone.success : AppTone.warning, dense: true),
            ]),
            if (!p.verified && onVerify != null) ...[_gap, AppButton(label: gs('pg_pub_verify'), onPressed: () => onVerify!(p))],
          ]),
      ]);
}

class GoPgPubsPage extends StatelessWidget {
  const GoPgPubsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoPgApi(orgId);
    return OrgPushedPage(
      title: gs('pg_pubs_title'),
      child: GoLoader<List<GoPgPublication>>(
        load: () => api.publications(mine: false),
        builder: (context, ps, reload) => GoPgPubsBody(
          pubs: ps,
          onVerify: (p) async {
            final r = await orgCall(() => api.verifyPublication(p.id), ok: gs('pg_pub_verified_done'));
            if (r.ok) await reload();
          },
        ),
      ),
    );
  }
}

class GoPgClaimsPage extends StatelessWidget {
  const GoPgClaimsPage({super.key, required this.orgId, this.mine = false});

  final int orgId;
  final bool mine;

  Future<void> _new(BuildContext context, GoPgApi api, Future<void> Function() reload) async {
    final pubs = await api.publications();
    if (!context.mounted) return;
    final p = await showAppSheet<GoPgPublication>(
      context,
      (ctx) => ListView(shrinkWrap: true, padding: _pad, children: [
        Text(gs('pg_pick_pub'), style: AppType.section(ctx)),
        if (pubs.isEmpty) AppEmpty(icon: Icons.article_rounded, title: gs('pg_pubs_none')),
        for (final x in pubs) ListTile(title: Text(x.title), subtitle: Text([x.venue ?? '', x.quartile ?? '', if (!x.verified) gs('pg_pub_waiting')].join(' ')), onTap: () => Navigator.pop(ctx, x)),
      ]),
    );
    if (p == null || !context.mounted) return;
    final calc = await orgCall(() => api.calculate(p.id));
    if (!calc.ok || !context.mounted) return;
    final c = calc.data as GoPgCalc;
    await showAppSheet<void>(
      context,
      (ctx) => Padding(
        padding: _pad,
        child: GoPgCalcBody(
          calc: c,
          onSubmit: () async {
            final r = await orgCall(() => api.submitClaim(p.id, c.proofs), ok: gs('pg_claim_sent'));
            if (ctx.mounted) Navigator.pop(ctx);
            if (r.ok) await reload();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = GoPgApi(orgId);
    return OrgPushedPage(
      title: gs('pg_claims_title'),
      child: GoLoader<List<GoPgClaim>>(
        load: () => api.claims(mine: mine),
        builder: (context, cs, reload) => GoPgClaimsBody(
          claims: cs,
          onNew: () => _new(context, api, reload),
          onOpen: (id) => goPush(context, GoPgClaimPage(orgId: orgId, id: id)),
        ),
      ),
    );
  }
}

class GoPgClaimPage extends StatelessWidget {
  const GoPgClaimPage({super.key, required this.orgId, required this.id});

  final int orgId, id;

  @override
  Widget build(BuildContext context) {
    final api = GoPgApi(orgId);
    return OrgPushedPage(
      title: gs('pg_claim_title'),
      child: GoLoader<GoPgClaim>(
        load: () => api.claim(id),
        builder: (context, c, reload) => GoPgClaimBody(
          claim: c,
          onAction: (a) async {
            final body = <String, dynamic>{};
            if (a == 'return' || a == 'reject' || a == 'forfeit') {
              final t = await askText(context, title: gs('pg_reason'));
              if (t == null || t.trim().isEmpty) return;
              body['reason'] = t;
            } else if (a == 'paid') {
              final t = await askText(context, title: gs('pg_payment_ref_ask'));
              if (t == null || t.trim().isEmpty) return;
              body['payment_ref'] = t;
            } else if (a == 'funds' || a == 'recheck') {
              body['available'] = true;
            }
            final r = await orgCall(() => api.claimAction(id, a, body), ok: gs('pg_saved'));
            if (r.ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ cultural relations ═════

class GoPgMobilityBody extends StatelessWidget {
  const GoPgMobilityBody({super.key, required this.cases, this.onAction});

  final List<GoPgMobility> cases;
  final void Function(GoPgMobility m, String action)? onAction;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (cases.isEmpty) AppEmpty(icon: Icons.flight_takeoff_rounded, title: gs('pg_mob_none'), message: gs('pg_mob_none_sub')),
        for (final m in cases)
          _card(context, [
            Text(m.name, style: AppType.bodyStrong(context)),
            Text([_l('pg_mob_type_${m.type}', m.type), if (m.host != null) m.host!, '${m.from} – ${m.to}'].join(' · '), style: AppType.meta(context)),
            _gap,
            _chips([
              _chip(_l('pg_mob_${m.status}', m.status), m.status),
              if (m.nextReportDue != null) _chip(gs('pg_next_report').replaceAll('{d}', m.nextReportDue!), m.nextReportStatus ?? 'due'),
              if (m.held) AppStatusBadge(label: gs('pg_mob_held'), tone: AppTone.danger, dense: true),
              if (m.serviceUntil != null) AppStatusBadge(label: gs('pg_service_until').replaceAll('{d}', m.serviceUntil!), dense: true),
            ]),
            if (onAction != null && m.status == 'travelling') ...[
              _gap,
              Align(alignment: AlignmentDirectional.centerStart, child: AppButton(label: gs('pg_mob_return'), variant: AppButtonVariant.secondary, onPressed: () => onAction!(m, 'return'))),
            ],
          ]),
      ]);
}

class GoPgMobilityPage extends StatelessWidget {
  const GoPgMobilityPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoPgApi(orgId);
    return OrgPushedPage(
      title: gs('pg_mob_title'),
      child: GoLoader<List<GoPgMobility>>(
        load: api.mobility,
        builder: (context, ms, reload) => GoPgMobilityBody(
          cases: ms,
          onAction: (m, a) async {
            final r = await orgCall(() => api.mobilityAction(m.id, a), ok: gs('pg_saved'));
            if (r.ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ the library desk ═════

class GoPgDeskBody extends StatelessWidget {
  const GoPgDeskBody({super.key, required this.desk, this.onFind, this.onLend, this.onLoan, this.onDeposit});

  final GoPgDesk desk;
  final VoidCallback? onFind, onLend, onDeposit;
  final void Function(GoPgLoan loan, String action)? onLoan;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (desk.mode == 'external_catalogue') ...[GoNoticeLine(message: gs('pg_lib_external')), _gap],
        if (onFind != null) AppButton(label: gs('pg_lib_find'), icon: Icons.person_search_rounded, onPressed: onFind),
        if (desk.borrowerId != null) ...[
          _gap,
          _card(context, [
            Text(desk.borrowerName ?? '', style: AppType.bodyStrong(context)),
            _gap,
            if (desk.clearance != null) _chips([_chip(_l('pg_clear_${desk.clearance}', desk.clearance!), desk.clearance!)]),
            for (final d in desk.dues) Text(d, style: AppType.meta(context)),
            _gap,
            if (desk.loans.isEmpty) Text(gs('pg_lib_no_loans'), style: AppType.meta(context)),
            for (final l in desk.loans)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.title, style: AppType.body(context)),
                  Text('${_l('pg_loan_${l.status}', l.status)} · ${l.dueOn}', style: AppType.meta(context)),
                  if (onLoan != null && l.status != 'lost') TextButton(onPressed: () => onLoan!(l, 'return'), child: Text(gs('pg_lib_return'))),
                ]),
              ),
            if (desk.mode == 'platform_ledger')
              Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
                if (onLend != null) AppButton(label: gs('pg_lib_lend'), variant: AppButtonVariant.secondary, onPressed: onLend),
                if (onDeposit != null) AppButton(label: gs('pg_lib_deposit'), variant: AppButtonVariant.secondary, onPressed: onDeposit),
              ]),
          ]),
        ],
        _gap,
        _section(gs('pg_lib_overdue'), [
          if (desk.overdue.isEmpty) Text(gs('pg_lib_overdue_none'), style: AppType.meta(context)),
          for (final l in desk.overdue) Text('${l.name} · ${l.title} · ${l.dueOn}', style: AppType.body(context)),
        ]),
        _gap,
        _section(gs('pg_lib_shelf'), [
          if (desk.theses.isEmpty) AppEmpty(icon: Icons.menu_book_rounded, title: gs('pg_lib_shelf_none')),
          for (final t in desk.theses) Text(t, style: AppType.body(context)),
        ]),
      ]);
}

class GoPgDeskPage extends StatefulWidget {
  const GoPgDeskPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoPgDeskPage> createState() => _GoPgDeskPageState();
}

class _GoPgDeskPageState extends State<GoPgDeskPage> {
  int? _user;

  @override
  Widget build(BuildContext context) {
    final api = GoPgApi(widget.orgId);
    return OrgPushedPage(
      title: gs('pg_lib_title'),
      child: GoLoader<GoPgDesk>(
        key: ValueKey(_user),
        load: () => api.desk(userId: _user),
        builder: (context, d, reload) => GoPgDeskBody(
          desk: d,
          onFind: () async {
            final p = await pickGovPerson(context, widget.orgId, title: gs('pg_lib_find'));
            if (p != null) setState(() => _user = p.id);
          },
          onLend: () async {
            final t = await askText(context, title: gs('pg_lib_title_ask'));
            if (t == null || t.trim().isEmpty || _user == null) return;
            final r = await orgCall(() => api.lend(_user!, t, 'book'), ok: gs('pg_saved'));
            if (r.ok) await reload();
          },
          onDeposit: () async {
            final r = await orgCall(() => api.deposit(_user!), ok: gs('pg_saved'));
            if (r.ok) await reload();
          },
          onLoan: (l, a) async {
            final r = await orgCall(() => api.loanAction(l.id, a), ok: gs('pg_saved'));
            if (r.ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ entry points ═════

/// The cards a unit's Overview adds for the four B7 units.
List<Widget> goPgUnitCards(BuildContext context, int orgId, GoUnit u) {
  final keys = u.templateKeys;
  if (!keys.any((k) => const {'postgraduate_studies', 'scientific_research', 'cultural_relations', 'library'}.contains(k))) return const [];
  return [
    AppActionCard(icon: Icons.radar_rounded, title: gs('pg_sector_title'), subtitle: gs('pg_sector_sub'), onTap: () => goPush(context, GoPgHomePage(orgId: orgId))),
  ];
}

/// «ملفي في الدراسات العليا» for a postgraduate student and «مكافآت النشر» for staff.
class GoPgHomeCards extends StatelessWidget {
  const GoPgHomeCards({super.key, required this.orgId, required this.staff});

  final int orgId;
  final bool staff;

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: () async {
          try {
            return await GoPgApi(orgId).me();
          } catch (_) {
            return const <String, dynamic>{};
          }
        }(),
        builder: (context, s) {
          final d = s.data ?? const <String, dynamic>{};
          final es = d['enrollments'] is List ? d['enrollments'] as List : const [];
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final e in es)
              if (e is Map) ...[
                AppActionCard(
                  icon: Icons.school_rounded,
                  title: gs('pg_my_file'),
                  subtitle: pgState('${e['state']}'),
                  onTap: () => goPush(context, GoPgFilePage(orgId: orgId, id: (e['id'] as num).toInt())),
                ),
                _gap,
              ],
            if (staff) ...[
              AppActionCard(icon: Icons.workspace_premium_rounded, title: gs('pg_my_claims'), subtitle: gs('pg_my_claims_sub'), onTap: () => goPush(context, GoPgClaimsPage(orgId: orgId, mine: true))),
              _gap,
            ],
            if (d['sector'] == true) ...[
              AppActionCard(icon: Icons.radar_rounded, title: gs('pg_sector_title'), subtitle: gs('pg_sector_sub'), onTap: () => goPush(context, GoPgHomePage(orgId: orgId))),
              _gap,
            ],
          ]);
        },
      );
}

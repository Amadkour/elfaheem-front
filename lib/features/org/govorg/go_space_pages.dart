// lib/features/org/govorg/go_space_pages.dart — gov-org Phase 6 screens (B8; D-2590 – D-2599).
// «الأماكن» (the card wall by building, the room-door band free / busy / out of service), «أماكني» (the keeper's
// cards with the completeness ring and today's sessions), the Space page (overview, contents, faults, readiness,
// the door QR), find-a-room + booking, the bookings inbox, the door-QR fault report (public, phone-first, «وأنا
// أيضاً»), the maintenance board and the ticket page, the timetable builder («نقل إلى…», lock, «اقتراح»,
// «توزيع الباقي», undo, the conflict list), review & publish with the load table, and the plan road. The server
// decides who may do what; every page body takes plain values.
library;

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/core/share/app_links.dart';
import 'package:flutter_education_app/features/exams/exam_qr_png.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import '../../admin/admin_common.dart' show askText, t;
import '../governance/gov_ui.dart' show pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_acad_pages.dart' show GoNoticeLine;
import 'go_common.dart';
import 'go_models.dart';
import 'go_requests_pages.dart' show GoRequestPage;
import 'go_space_api.dart';
import 'go_space_models.dart';
import 'timetable/go_tt_page.dart' show GoTtPage;
import 'timetable/go_tt_build.dart' show goTtS;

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

Widget _chips(List<Widget> chips) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips);

/// A translated label with the raw key as the fallback.
String _l(String key, String raw) {
  final v = gs(key);
  return v == 'gov.$key' ? raw : v;
}

String spType(String t) => _l('sp_type_$t', t);
String spStatus(String s) => _l('sp_st_$s', s);
String spSector(String s) => _l('sp_sector_$s', s);
String spDay(String d) => _l('acad_day_$d', d);

AppTone _fitTone(GoFit f) => switch (f) {
      GoFit.hard => AppTone.danger,
      GoFit.amber => AppTone.warning,
      GoFit.ok => AppTone.success,
    };

AppTone _bandTone(String band) => switch (band) {
      'free' => AppTone.success,
      'busy' => AppTone.info,
      _ => AppTone.danger,
    };

/// The fit dot (FAC-R12) with its text, so the meaning never rests on colour alone.
class GoFitDot extends StatelessWidget {
  const GoFitDot({super.key, required this.fit, this.label = ''});

  final GoFit fit;
  final String label;

  @override
  Widget build(BuildContext context) => AppStatusBadge(
        label: label.isEmpty ? gs('sp_fit_${fit.name}') : '${gs('sp_fit_${fit.name}')} · $label',
        tone: _fitTone(fit),
        dense: true,
      );
}

// ═════ spaces ═════

/// One Space as a room door (باب القاعة): the band on the leading edge with its text label, the name, the type,
/// capacity, keeper and the completeness ring.
class GoSpaceCard extends StatelessWidget {
  const GoSpaceCard({super.key, required this.space, this.onTap, this.showToday = false});

  final GoSpace space;
  final VoidCallback? onTap;
  final bool showToday;

  @override
  Widget build(BuildContext context) {
    final s = space;
    final tone = _bandTone(s.band);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: AppSpace.xs, color: appToneColor(context, tone)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.md),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(s.code == null ? s.name : '${s.name} · ${s.code}', style: AppType.bodyStrong(context))),
                    SizedBox(
                      width: AppSpace.xl,
                      height: AppSpace.xl,
                      child: Semantics(
                        excludeSemantics: true,
                        child: CircularProgressIndicator(value: s.completeness, strokeWidth: 3, backgroundColor: context.colors.kit.track),
                      ),
                    ),
                  ]),
                  Text(gs('sp_complete_n').replaceAll('{n}', '${(s.completeness * 100).round()}'), style: AppType.meta(context)),
                  _gap,
                  _chips([
                    AppStatusBadge(label: gs('sp_band_${s.band}'), tone: tone, dense: true),
                    AppStatusBadge(label: spType(s.type), dense: true),
                    AppStatusBadge(label: gs('sp_cap_n').replaceAll('{n}', '${s.capacity}'), dense: true),
                    if (s.workingStations != null) AppStatusBadge(label: gs('sp_stations_n').replaceAll('{n}', '${s.workingStations}'), dense: true),
                    if (s.openTickets > 0) AppStatusBadge(label: gs('sp_faults_n').replaceAll('{n}', '${s.openTickets}'), tone: AppTone.warning, dense: true),
                  ]),
                  if (s.keeper != null) ...[
                    _gap,
                    Text('${s.keeperLabel}: ${s.keeper}', style: AppType.meta(context)),
                  ],
                  if (showToday && s.today.isNotEmpty) ...[
                    _gap,
                    for (final t in s.today) Text('${gs('sp_period')} ${t.period}: ${t.course}', style: AppType.meta(context)),
                  ],
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class GoSpacesBody extends StatelessWidget {
  const GoSpacesBody({super.key, required this.spaces, this.onOpen, this.onAdd, this.type, this.onType});

  final List<GoSpace> spaces;
  final void Function(GoSpace s)? onOpen;
  final VoidCallback? onAdd;
  final String? type;
  final ValueChanged<String?>? onType;

  @override
  Widget build(BuildContext context) {
    final byBuilding = <String, List<GoSpace>>{};
    for (final s in spaces) {
      byBuilding.putIfAbsent(s.building ?? gs('sp_no_building'), () => []).add(s);
    }
    return ListView(padding: _pad, children: [
      if (onType != null) ...[
        AppDropdown<String?>(
          value: type,
          hint: Text(gs('sp_filter_type')),
          items: [
            DropdownMenuItem<String?>(value: null, child: Text(gs('sp_all_types'))),
            for (final t in const ['lecture_hall', 'classroom', 'computer_lab', 'specialised_lab', 'meeting_room', 'office', 'store'])
              DropdownMenuItem<String?>(value: t, child: Text(spType(t))),
          ],
          onChanged: onType,
        ),
        _gap,
      ],
      if (onAdd != null) ...[
        AppButton(label: gs('sp_add'), icon: Icons.add_rounded, onPressed: onAdd),
        _gap,
      ],
      if (spaces.isEmpty) AppEmpty(icon: Icons.meeting_room_rounded, title: gs('sp_none'), message: gs('sp_none_sub')),
      for (final e in byBuilding.entries) ...[
        Semantics(header: true, child: Text(e.key, style: AppType.section(context))),
        _gap,
        for (final s in e.value) GoSpaceCard(space: s, onTap: onOpen == null ? null : () => onOpen!(s)),
      ],
    ]);
  }
}

Future<String?> _pick(BuildContext context, String title, List<(String, String)> options) => showAppDialog<String>(
      context,
      title: title,
      body: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (k, label) in options) ListTile(title: Text(label), onTap: () => Navigator.pop(context, k)),
      ]),
    );

class GoSpacesPage extends StatefulWidget {
  const GoSpacesPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoSpacesPage> createState() => _GoSpacesPageState();
}

class _GoSpacesPageState extends State<GoSpacesPage> {
  String? _type;
  final _key = GlobalKey<GoLoaderState<(List<GoSpace>, bool)>>();

  GoSpaceApi get _api => GoSpaceApi(widget.orgId);

  Future<void> _add() async {
    final name = await askText(context, title: gs('sp_add_name'));
    if (name == null || name.isEmpty || !mounted) return;
    final type = await _pick(context, gs('sp_add_type'), [
      for (final t in const ['lecture_hall', 'classroom', 'computer_lab', 'specialised_lab', 'meeting_room', 'office', 'store']) (t, spType(t)),
    ]);
    if (type == null || !mounted) return;
    final cap = int.tryParse(await askText(context, title: gs('sp_add_capacity')) ?? '') ?? 0;
    if ((await orgCall(() => _api.createSpace({'name': name, 'type': type, 'capacity_teaching': cap}), ok: gs('saved'))).ok) {
      await _key.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('sp_title'),
        child: GoLoader<(List<GoSpace>, bool)>(
          key: _key,
          load: () => _api.spaces(type: _type),
          builder: (context, d, reload) => GoSpacesBody(
            spaces: d.$1,
            type: _type,
            onType: (t) {
              setState(() => _type = t);
              reload();
            },
            onAdd: d.$2 ? _add : null,
            onOpen: (s) async {
              await goPush(context, GoSpacePage(orgId: widget.orgId, spaceId: s.id));
              await reload();
            },
          ),
        ),
      );
}

class GoMySpacesBody extends StatelessWidget {
  const GoMySpacesBody({super.key, required this.spaces, this.onOpen});

  final List<GoSpace> spaces;
  final void Function(GoSpace s)? onOpen;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (spaces.isEmpty) AppEmpty(icon: Icons.meeting_room_rounded, title: gs('sp_mine_none')),
        for (final s in spaces) GoSpaceCard(space: s, showToday: true, onTap: onOpen == null ? null : () => onOpen!(s)),
      ]);
}

class GoMySpacesPage extends StatelessWidget {
  const GoMySpacesPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('sp_mine_title'),
        child: GoLoader<List<GoSpace>>(
          load: GoSpaceApi(orgId).mine,
          builder: (context, ss, reload) => GoMySpacesBody(
            spaces: ss,
            onOpen: (s) async {
              await goPush(context, GoSpacePage(orgId: orgId, spaceId: s.id));
              await reload();
            },
          ),
        ),
      );
}

/// The Space page: overview, contents (Warehouses fields read-only), faults, readiness and the door QR.
class GoSpaceBody extends StatelessWidget {
  const GoSpaceBody({super.key, required this.space, this.onStatus, this.onCapacity, this.onReport, this.onBook, this.onItem, this.onSignReadiness, this.onTicket});

  final GoSpace space;
  final void Function(String status)? onStatus;
  final VoidCallback? onCapacity;
  final VoidCallback? onReport;
  final VoidCallback? onBook;
  final void Function(GoSpaceItem i)? onItem;
  final void Function(GoReadiness r)? onSignReadiness;
  final void Function(GoTicket t)? onTicket;

  @override
  Widget build(BuildContext context) {
    final s = space;
    return ListView(padding: _pad, children: [
      GoSpaceCard(space: s),
      if (s.normWarning != null) ...[GoNoticeLine(tone: AppTone.warning, icon: Icons.straighten_rounded, message: s.normWarning!), _gap],
      if (s.missing.isNotEmpty) ...[
        GoNoticeLine(tone: AppTone.info, icon: Icons.edit_note_rounded, message: '${gs('sp_missing')}: ${s.missing.map((m) => _l('sp_field_$m', m)).join('، ')}'),
        _gap,
      ],
      _chips([
        if (s.canManage && onStatus != null && s.status != 'active') AppButton(label: gs('sp_make_active'), icon: Icons.check_circle_outline_rounded, onPressed: () => onStatus!('active')),
        if (onBook != null && s.status == 'active') AppButton(label: gs('sp_book'), icon: Icons.event_available_rounded, variant: AppButtonVariant.secondary, onPressed: onBook),
        if (onReport != null) AppButton(label: gs('sp_report'), icon: Icons.report_problem_rounded, variant: AppButtonVariant.secondary, onPressed: onReport),
        if (s.canEdit && onCapacity != null) AppButton(label: gs('sp_edit_capacity'), icon: Icons.edit_rounded, variant: AppButtonVariant.ghost, onPressed: onCapacity),
        if (s.canManage && onStatus != null && s.status == 'active')
          AppButton(label: gs('sp_make_out'), variant: AppButtonVariant.ghost, onPressed: () => onStatus!('out_of_service')),
      ]),
      _gap,
      Semantics(header: true, child: Text(gs('sp_contents'), style: AppType.section(context))),
      _gap,
      if (s.items.isEmpty) Text(gs('sp_contents_none'), style: AppType.meta(context)),
      for (final i in s.items)
        _card(context, [
          Text('${i.tag} · ${i.name}', style: AppType.bodyStrong(context)),
          _gap,
          _chips([
            AppStatusBadge(label: _l('sp_cond_${i.condition}', i.condition), tone: i.condition == 'working' ? AppTone.success : AppTone.warning, dense: true),
            if (i.flag != null) AppStatusBadge(label: _l('sp_flag_${i.flag}', i.flag!), tone: AppTone.warning, dense: true),
          ]),
          _gap,
          Text('${gs('sp_from_warehouses')}${i.serial == null ? '' : ' · ${i.serial}'}${i.custodian == null ? '' : ' · ${i.custodian}'}', style: AppType.meta(context)),
        ], onTap: s.canEdit && onItem != null ? () => onItem!(i) : null),
      _gap,
      Semantics(header: true, child: Text(gs('sp_faults'), style: AppType.section(context))),
      _gap,
      if (s.tickets.isEmpty) Text(gs('sp_faults_none'), style: AppType.meta(context)),
      for (final t in s.tickets) GoTicketCard(ticket: t, onTap: onTicket == null ? null : () => onTicket!(t)),
      _gap,
      Semantics(header: true, child: Text(gs('sp_readiness'), style: AppType.section(context))),
      _gap,
      if (s.readiness.isEmpty) Text(gs('sp_readiness_none'), style: AppType.meta(context)),
      for (final r in s.readiness)
        _card(context, [
          _chips([
            GovStatusChip(label: _l('sp_rc_${r.status}', r.status), category: goSpaceChip(r.status)),
            if (r.dueOn != null) AppStatusBadge(label: '${gs('sp_due')} ${r.dueOn}', dense: true),
          ]),
          if (r.signers.isNotEmpty) ...[_gap, Text('${gs('sp_signed_by')}: ${r.signers.join('، ')}', style: AppType.meta(context))],
          if (r.status == 'due' && onSignReadiness != null) ...[
            _gap,
            AppButton(label: gs('sp_rc_open'), variant: AppButtonVariant.secondary, onPressed: () => onSignReadiness!(r)),
          ],
        ]),
      if (s.qrLink != null) ...[
        _gap,
        Semantics(header: true, child: Text(gs('sp_qr'), style: AppType.section(context))),
        _gap,
        GoDoorQr(url: '${AppLink.site}${s.qrLink}', name: s.code ?? s.name),
      ],
    ]);
  }
}

/// The door's QR: the code itself, the link to copy, and the picture to download and print.
class GoDoorQr extends StatelessWidget {
  const GoDoorQr({super.key, required this.url, required this.name});

  final String url;
  final String name;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
        // the quiet zone stays white in both themes: phone scanners need the contrast
        QrImageView(data: url, size: AppSpace.xxxl * 3, backgroundColor: Colors.white, semanticsLabel: gs('sp_qr')),
        _gap,
        SelectableText(url, textDirection: TextDirection.ltr, textAlign: TextAlign.center, style: AppType.meta(context)),
        _gap,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, alignment: WrapAlignment.center, children: [
          AppButton(
            label: t('نسخ الرابط', 'Copy link'),
            icon: Icons.copy_rounded,
            variant: AppButtonVariant.secondary,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              showAppNotice(t('تم نسخ الرابط', 'Link copied'));
            },
          ),
          AppButton(
            label: t('تنزيل الرمز للطباعة', 'Download to print'),
            icon: Icons.print_rounded,
            variant: AppButtonVariant.ghost,
            onPressed: () => FileSaver.instance.saveFile(
                name: 'door-qr-${name.replaceAll(RegExp(r'[^A-Za-z0-9\u0600-\u06FF-]+'), '-')}',
                bytes: qrPng(url, modulepx: 16),
                fileExtension: 'png',
                mimeType: MimeType.png),
          ),
        ]),
      ]);
}

class GoSpacePage extends StatelessWidget {
  const GoSpacePage({super.key, required this.orgId, required this.spaceId});

  final int orgId;
  final int spaceId;

  @override
  Widget build(BuildContext context) {
    final api = GoSpaceApi(orgId);
    return OrgPushedPage(
      title: gs('sp_page_title'),
      child: GoLoader<GoSpace>(
        load: () => api.space(spaceId),
        builder: (context, s, reload) => GoSpaceBody(
          space: s,
          onStatus: (st) async {
            if ((await orgCall(() => api.setStatus(s.id, st), ok: gs('saved'))).ok) await reload();
          },
          onCapacity: () async {
            final v = int.tryParse(await askText(context, title: gs('sp_edit_capacity')) ?? '');
            if (v == null) return;
            if ((await orgCall(() => api.updateSpace(s.id, {'capacity_teaching': v}), ok: gs('saved'))).ok) await reload();
          },
          onReport: () async {
            final sector = await _pick(context, gs('sp_report'), [for (final k in _sectors) (k, spSector(k))]);
            if (sector == null) return;
            if ((await orgCall(() => api.report(s.id, sector), ok: gs('sp_reported'))).ok) await reload();
          },
          onBook: () => goPush(context, GoFindRoomPage(orgId: orgId)),
          onItem: (i) async {
            final c = await _pick(context, i.name, [
              for (final k in const ['working', 'faulty', 'under_repair']) (k, _l('sp_cond_$k', k)),
              ('missing', gs('sp_flag_missing')),
            ]);
            if (c == null) return;
            final body = c == 'missing' ? {'flag': 'missing'} : {'condition': c};
            final r = await orgCall(() => api.updateItem(i.id, body), ok: gs('saved'));
            if (!r.ok) return;
            // a missing / unlisted flag opens a DRAFT request (loss report or asset correction): offer to open it
            final draft = int.tryParse('${r.map['draft_request_id'] ?? ''}');
            if (draft != null && context.mounted && await appConfirm(context, message: gs('sp_draft_made'), confirmLabel: gs('sp_draft_open'))) {
              await goPush(context, GoRequestPage(orgId: orgId, requestId: draft));
            }
            await reload();
          },
          onSignReadiness: (r) async {
            await goPush(context, GoReadinessPage(orgId: orgId, check: r));
            await reload();
          },
          onTicket: (t) => goPush(context, GoTicketPage(orgId: orgId, ticketId: t.id)),
        ),
      ),
    );
  }
}

const _sectors = ['ac', 'computers', 'electrical', 'plumbing', 'audio_visual', 'carpentry', 'safety', 'cleanliness'];

/// The readiness check: one row per line (سليم / غير سليم / لا ينطبق), then sign.
class GoReadinessBody extends StatelessWidget {
  const GoReadinessBody({super.key, required this.check, required this.states, this.onState, this.onSign});

  final GoReadiness check;
  final Map<String, String?> states;
  final void Function(String key, String state)? onState;
  final VoidCallback? onSign;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        for (final l in check.lines)
          _card(context, [
            Text(l.label, style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              for (final st in const ['ok', 'not_ok', 'na'])
                AppButton(
                  label: gs('sp_line_$st'),
                  size: AppButtonSize.sm,
                  variant: (states[l.key] ?? l.state) == st ? AppButtonVariant.primary : AppButtonVariant.ghost,
                  onPressed: onState == null ? null : () => onState!(l.key, st),
                ),
            ]),
          ]),
        if (onSign != null) AppButton(label: gs('sp_rc_sign'), icon: Icons.draw_rounded, onPressed: onSign),
      ]);
}

class GoReadinessPage extends StatefulWidget {
  const GoReadinessPage({super.key, required this.orgId, required this.check});

  final int orgId;
  final GoReadiness check;

  @override
  State<GoReadinessPage> createState() => _GoReadinessPageState();
}

class _GoReadinessPageState extends State<GoReadinessPage> {
  final Map<String, String?> _states = {};

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('sp_readiness'),
        child: GoReadinessBody(
          check: widget.check,
          states: _states,
          onState: (k, st) => setState(() => _states[k] = st),
          onSign: () async {
            final lines = [for (final l in widget.check.lines) {'key': l.key, 'state': _states[l.key] ?? l.state}];
            final r = await orgCall(() => GoSpaceApi(widget.orgId).saveReadiness(widget.check.id, lines, sign: true), ok: gs('sp_rc_signed'));
            if (r.ok && context.mounted) Navigator.of(context).pop();
          },
        ),
      );
}

// ═════ find-a-room + bookings ═════

class GoFindRoomBody extends StatelessWidget {
  const GoFindRoomBody({super.key, required this.rooms, this.onPick, this.searched = false});

  final List<GoRoomOption> rooms;
  final void Function(GoRoomOption r)? onPick;
  final bool searched;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (searched && rooms.isEmpty) AppEmpty(icon: Icons.event_busy_rounded, title: gs('sp_find_none'), message: gs('sp_find_none_sub')),
        for (final r in rooms)
          _card(context, [
            Text(r.name, style: AppType.bodyStrong(context)),
            _gap,
            _chips([GoFitDot(fit: r.fit, label: r.fitLabel), AppStatusBadge(label: gs('sp_cap_n').replaceAll('{n}', '${r.capacity}'), dense: true)]),
          ], onTap: onPick == null ? null : () => onPick!(r)),
      ]);
}

class GoFindRoomPage extends StatefulWidget {
  const GoFindRoomPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoFindRoomPage> createState() => _GoFindRoomPageState();
}

class _GoFindRoomPageState extends State<GoFindRoomPage> {
  final _date = TextEditingController();
  final _from = TextEditingController(text: '10:00');
  final _to = TextEditingController(text: '11:00');
  final _count = TextEditingController(text: '20');
  List<GoRoomOption> _rooms = const [];
  bool _searched = false;

  GoSpaceApi get _api => GoSpaceApi(widget.orgId);

  @override
  void dispose() {
    for (final c in [_date, _from, _to, _count]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _search() async {
    final r = await orgCall(() => _api.findRooms(_date.text.trim(), _from.text.trim(), _to.text.trim(), int.tryParse(_count.text) ?? 1));
    if (r.ok && mounted) {
      setState(() {
        _rooms = r.data as List<GoRoomOption>;
        _searched = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('sp_find_title'),
        child: ListView(padding: _pad, children: [
          AppField(controller: _date, label: gs('sp_find_date'), hint: '2026-12-20', ltr: true),
          _gap,
          Row(children: [
            Expanded(child: AppField(controller: _from, label: gs('sp_find_from'), ltr: true)),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: AppField(controller: _to, label: gs('sp_find_to'), ltr: true)),
          ]),
          _gap,
          AppField(controller: _count, label: gs('sp_find_count'), keyboard: TextInputType.number, ltr: true),
          _gap,
          AppButton(label: gs('sp_find_go'), icon: Icons.search_rounded, onPressed: _search),
          _gap,
          GoFindRoomBody(
            rooms: _rooms,
            searched: _searched,
            onPick: (room) async {
              final purpose = await askText(context, title: gs('sp_book_purpose'));
              if (purpose == null || purpose.isEmpty) return;
              final r = await orgCall(
                  () => _api.book(room.spaceId, purpose, int.tryParse(_count.text) ?? 0, _date.text.trim(), _from.text.trim(), _to.text.trim()),
                  ok: gs('sp_booked'));
              if (r.ok && context.mounted) Navigator.of(context).pop();
            },
          ),
        ]),
      );
}

class GoBookingsBody extends StatelessWidget {
  const GoBookingsBody({super.key, required this.bookings, this.onDecide});

  final List<GoBooking> bookings;
  final void Function(GoBooking b, String action)? onDecide;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (bookings.isEmpty) AppEmpty(icon: Icons.event_available_rounded, title: gs('sp_inbox_none')),
        for (final b in bookings)
          _card(context, [
            Text('${b.space} — ${b.purpose}', style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              GovStatusChip(label: _l('sp_bk_${b.status}', b.status), category: goSpaceChip(b.status)),
              if (b.number != null) AppStatusBadge(label: b.number!, dense: true),
              AppStatusBadge(label: gs('sp_attendees_n').replaceAll('{n}', '${b.attendees}'), dense: true),
            ]),
            _gap,
            Text('${b.requester} · ${b.slots.map((s) => '${s.date} ${s.from}–${s.to}').join('، ')}', style: AppType.meta(context)),
            if (onDecide != null && b.status == 'pending') ...[
              _gap,
              _chips([
                AppButton(label: gs('sp_bk_approve'), size: AppButtonSize.sm, onPressed: () => onDecide!(b, 'approve')),
                AppButton(label: gs('sp_bk_reject'), size: AppButtonSize.sm, variant: AppButtonVariant.ghost, onPressed: () => onDecide!(b, 'reject')),
              ]),
            ],
          ]),
      ]);
}

class GoBookingsPage extends StatelessWidget {
  const GoBookingsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoSpaceApi(orgId);
    return OrgPushedPage(
      title: gs('sp_inbox_title'),
      child: GoLoader<List<GoBooking>>(
        load: api.inbox,
        builder: (context, bs, reload) => GoBookingsBody(
          bookings: bs,
          onDecide: (b, a) async {
            String? reason;
            if (a == 'reject') {
              reason = await askText(context, title: gs('sp_reject_reason'));
              if (reason == null || reason.isEmpty) return;
            }
            if ((await orgCall(() => api.bookingAction(b.id, a, reason: reason), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ the door QR (public) ═════

/// Phone-first: the fault icons; with an open report on the same thing «وأنا أيضاً» replaces the form.
class GoQrReportBody extends StatelessWidget {
  const GoQrReportBody({super.key, required this.card, this.sector, this.onSector, this.onSend, this.onMeToo, this.done});

  final GoQrCard card;
  final String? sector;
  final ValueChanged<String>? onSector;
  final VoidCallback? onSend;
  final void Function(String sector)? onMeToo;
  final String? done;

  static IconData icon(String s) => switch (s) {
        'ac' => Icons.ac_unit_rounded,
        'computers' => Icons.computer_rounded,
        'electrical' => Icons.electrical_services_rounded,
        'plumbing' => Icons.plumbing_rounded,
        'audio_visual' => Icons.videocam_rounded,
        'carpentry' => Icons.chair_rounded,
        'safety' => Icons.health_and_safety_rounded,
        _ => Icons.cleaning_services_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final open = sector == null ? null : card.open.where((t) => t.sector == sector).firstOrNull;
    return ListView(padding: _pad, children: [
      Text(card.orgName, style: AppType.meta(context)),
      Semantics(header: true, child: Text(card.name, style: AppType.pageTitle(context))),
      _gap,
      _chips([GovStatusChip(label: spStatus(card.status), category: goSpaceChip(card.status))]),
      _gap,
      if (done != null) ...[
        GoNoticeLine(tone: AppTone.success, icon: Icons.check_circle_rounded, message: done!),
      ] else ...[
        Text(gs('sp_qr_choose'), style: AppType.body(context)),
        _gap,
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          for (final s in card.sectors)
            SizedBox(
              width: AppSpace.xxl * 3,
              child: AppCard(
                onTap: onSector == null ? null : () => onSector!(s),
                padding: const EdgeInsets.all(AppSpace.sm),
                child: Column(children: [
                  Icon(icon(s), color: s == sector ? appToneColor(context, AppTone.info) : null),
                  const SizedBox(height: AppSpace.xs),
                  Text(spSector(s), textAlign: TextAlign.center, style: s == sector ? AppType.bodyStrong(context) : AppType.body(context)),
                ]),
              ),
            ),
        ]),
        _gap,
        if (open != null) ...[
          GoNoticeLine(tone: AppTone.info, icon: Icons.groups_rounded, message: gs('sp_qr_exists').replaceAll('{n}', '${open.metoo + 1}')),
          _gap,
          if (onMeToo != null) AppButton(label: gs('sp_metoo'), icon: Icons.front_hand_rounded, onPressed: () => onMeToo!(sector!)),
        ] else if (sector != null && onSend != null)
          AppButton(label: gs('sp_qr_send'), icon: Icons.send_rounded, onPressed: onSend),
      ],
    ]);
  }
}

class GoQrReportPage extends StatefulWidget {
  const GoQrReportPage({super.key, required this.orgId, required this.token});

  final int orgId;
  final String token;

  @override
  State<GoQrReportPage> createState() => _GoQrReportPageState();
}

class _GoQrReportPageState extends State<GoQrReportPage> {
  String? _sector;
  String? _done;

  Future<void> _send(GoSpaceApi api) async {
    final name = await askText(context, title: gs('sp_qr_name'));
    if (name == null || name.isEmpty || !mounted) return;
    final phone = await askText(context, title: gs('sp_qr_phone'));
    if (phone == null || phone.isEmpty) return;
    final r = await orgCall(() => api.qrReport(widget.token, sector: _sector!, name: name, phone: phone));
    if (r.ok && mounted) {
      final m = r.data as Map<String, dynamic>;
      setState(() => _done = m['joined'] == true ? gs('sp_qr_joined') : gs('sp_qr_done').replaceAll('{n}', '${m['number'] ?? ''}'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = GoSpaceApi(widget.orgId);
    return OrgPushedPage(
      title: gs('sp_report'),
      child: GoLoader<GoQrCard>(
        load: () => api.qrCard(widget.token),
        builder: (context, card, _) => GoQrReportBody(
          card: card,
          sector: _sector,
          done: _done,
          onSector: (s) => setState(() => _sector = s),
          onSend: () => _send(api),
          onMeToo: (_) => _send(api),
        ),
      ),
    );
  }
}

/// `/gov/space/<org>/<token>` (also under `/app/`) → (org, token), or null.
(int, String)? goSpaceLinkFromRoute(String? name) {
  final u = Uri.tryParse(name ?? '');
  if (u == null) return null;
  var p = u.path;
  if (p.startsWith('/app/')) p = p.substring(4);
  final m = RegExp(r'^/gov/space/(\d+)/([A-Za-z0-9_-]{6,32})/?$').firstMatch(p);
  if (m == null) return null;
  return (int.parse(m.group(1)!), m.group(2)!);
}

// ═════ maintenance ═════

class GoTicketCard extends StatelessWidget {
  const GoTicketCard({super.key, required this.ticket, this.onTap});

  final GoTicket ticket;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    return _card(context, [
      Text('${spSector(t.sector)}${t.space == null ? '' : ' — ${t.space}'}', style: AppType.bodyStrong(context)),
      _gap,
      _chips([
        GovStatusChip(label: _l('sp_tk_${t.status}', t.status), category: goSpaceChip(t.status)),
        AppStatusBadge(label: _l('sp_prio_${t.priority}', t.priority), tone: t.priority == 'urgent' ? AppTone.danger : AppTone.neutral, dense: true),
        if (t.metoo > 0) AppStatusBadge(label: gs('sp_metoo_n').replaceAll('{n}', '${t.metoo}'), dense: true),
        if (t.blockConfirmed) AppStatusBadge(label: gs('sp_blocks'), tone: AppTone.danger, dense: true),
      ]),
      if (t.assignee != null) ...[_gap, Text('${gs('sp_assignee')}: ${t.assignee}', style: AppType.meta(context))],
    ], onTap: onTap);
  }
}

class GoBoardBody extends StatelessWidget {
  const GoBoardBody({super.key, required this.board, this.onOpen});

  final GoBoard board;
  final void Function(GoTicket t)? onOpen;

  @override
  Widget build(BuildContext context) {
    if (board.isEmpty) return ListView(padding: _pad, children: [AppEmpty(icon: Icons.build_circle_rounded, title: gs('sp_board_none'))]);
    final columns = [
      for (final col in GoBoard.boardColumns)
        if ((board.columns[col] ?? const []).isNotEmpty)
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(header: true, child: Text('${_l('sp_tk_$col', col)} (${board.columns[col]!.length})', style: AppType.section(context))),
            _gap,
            for (final k in board.columns[col]!) GoTicketCard(ticket: k, onTap: onOpen == null ? null : () => onOpen!(k)),
          ]),
    ];
    return LayoutBuilder(
      builder: (context, box) => ListView(padding: _pad, children: [
        if (box.maxWidth < AppWidth.reading.max)
          ...columns
        else
          // side by side, three to a row
          for (var i = 0; i < columns.length; i += 3)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var k = 0; k < 3; k++) ...[
                if (k > 0) const SizedBox(width: AppSpace.md),
                Expanded(child: i + k < columns.length ? columns[i + k] : const SizedBox.shrink()),
              ],
            ]),
      ]),
    );
  }
}

class GoBoardPage extends StatelessWidget {
  const GoBoardPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('sp_board_title'),
        child: GoLoader<GoBoard>(
          load: GoSpaceApi(orgId).board,
          builder: (context, b, reload) => GoBoardBody(
            board: b,
            onOpen: (t) async {
              await goPush(context, GoTicketPage(orgId: orgId, ticketId: t.id));
              await reload();
            },
          ),
        ),
      );
}

/// The ticket: its timeline facts and only the actions valid now.
class GoTicketBody extends StatelessWidget {
  const GoTicketBody({super.key, required this.ticket, this.onAction});

  final GoTicket ticket;
  final void Function(String action)? onAction;

  static const _actionOf = {
    'assigned': 'assign',
    'in_progress': 'start',
    'waiting': 'wait',
    'fixed': 'fix',
    'closed': 'confirm',
    'reopened': 'reopen',
    'cannot_repair': 'cannot_repair',
    'duplicate': 'duplicate',
    'rejected': 'reject',
  };

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    final actions = [
      for (final next in t.actions) ?_actionOf[next],
      if (t.blocksUse && !t.blockConfirmed) 'confirm_block',
    ];
    return ListView(padding: _pad, children: [
      GoTicketCard(ticket: t),
      if (t.number != null) Text('${gs('sp_number')}: ${t.number}', style: AppType.meta(context)),
      if (t.description != null) ...[_gap, Text(t.description!, style: AppType.body(context))],
      if (t.reporter != null) ...[_gap, Text('${gs('sp_reporter')}: ${t.reporter}', style: AppType.meta(context))],
      if (t.downtimeHours > 0) ...[_gap, Text(gs('sp_downtime_n').replaceAll('{n}', '${t.downtimeHours}'), style: AppType.meta(context))],
      if (t.workLog.isNotEmpty) ...[
        _gap,
        Semantics(header: true, child: Text(gs('sp_worklog'), style: AppType.section(context))),
        for (final l in t.workLog) Text('• $l', style: AppType.body(context)),
      ],
      if (onAction != null && actions.isNotEmpty) ...[
        _gap,
        _chips([
          for (final a in actions)
            AppButton(label: gs('sp_do_$a'), size: AppButtonSize.sm, variant: a == 'confirm_block' ? AppButtonVariant.danger : AppButtonVariant.secondary, onPressed: () => onAction!(a)),
        ]),
      ],
    ]);
  }
}

class GoTicketPage extends StatelessWidget {
  const GoTicketPage({super.key, required this.orgId, required this.ticketId});

  final int orgId;
  final int ticketId;

  @override
  Widget build(BuildContext context) {
    final api = GoSpaceApi(orgId);
    return OrgPushedPage(
      title: gs('sp_ticket_title'),
      child: GoLoader<GoTicket>(
        load: () => api.ticket(ticketId),
        builder: (context, t, reload) => GoTicketBody(
          ticket: t,
          onAction: (a) async {
            final body = <String, dynamic>{};
            if (a == 'assign') {
              final p = await pickGovPerson(context, orgId, title: gs('sp_do_assign'));
              if (p == null) return;
              body['user_id'] = p.id;
            } else if (a == 'wait') {
              final r = await _pick(context, gs('sp_do_wait'), [('parts', gs('sp_wait_parts')), ('outside', gs('sp_wait_outside'))]);
              if (r == null) return;
              body['reason'] = r;
            } else if (a == 'cannot_repair') {
              final r = await askText(context, title: gs('sp_report_ref'));
              if (r == null || r.isEmpty) return;
              body['report_ref'] = r;
            }
            if ((await orgCall(() => api.ticketAction(t.id, a, body), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ timetable ═════

class GoVersionsBody extends StatelessWidget {
  const GoVersionsBody({super.key, required this.versions, this.onOpen});

  final List<GoTtVersion> versions;
  final void Function(GoTtVersion v)? onOpen;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (versions.isEmpty) AppEmpty(icon: Icons.calendar_view_week_rounded, title: gs('tt_none'), message: gs('tt_none_sub')),
        for (final v in versions)
          _card(context, [
            Text(v.name, style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              GovStatusChip(label: _l('tt_st_${v.status}', v.status), category: goSpaceChip(v.status)),
              AppStatusBadge(label: gs('tt_revision_n').replaceAll('{n}', '${v.revision}'), dense: true),
            ]),
          ], onTap: onOpen == null ? null : () => onOpen!(v)),
      ]);
}

class GoVersionsPage extends StatelessWidget {
  const GoVersionsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('tt_title'),
        child: GoLoader<List<GoTtVersion>>(
          load: GoSpaceApi(orgId).versions,
          builder: (context, vs, reload) => GoVersionsBody(
            versions: vs,
            onOpen: (v) async {
              await goPush(context, GoTtPage(orgId: orgId, versionId: v.id, termName: v.name));
              await reload();
            },
          ),
        ),
      );
}

/// The faculty home's «جدول بانتظارك» card: shown only while a timetable version waits on the caller (a
/// department head's sign-off, the planner's hand-over, the leadership's approval or publish), so the person whose
/// turn it is finds it without a link and without the planning unit's pages (T11). Hidden on any error.
class GoTtTurnCard extends StatefulWidget {
  const GoTtTurnCard({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoTtTurnCard> createState() => _GoTtTurnCardState();
}

class _GoTtTurnCardState extends State<GoTtTurnCard> {
  GoTtVersion? _v;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final vs = await GoSpaceApi(widget.orgId).versions();
      final v = vs.where((x) => x.myTurn).firstOrNull;
      if (mounted) setState(() => _v = v);
    } on Object catch (_) {
      if (mounted) setState(() => _v = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _v;
    if (v == null) return const SizedBox.shrink();
    final sub = switch (v.status) {
      'department_review' => goTtS('gov_tt_turn_sign', 'جدول الفصل بانتظار توقيع قسمك أو إرساله للجنة', 'The term timetable waits for your department\'s sign-off or hand-over'),
      'committee_review' => goTtS('gov_tt_turn_approve', 'جدول الفصل بانتظار اعتمادك', 'The term timetable waits for your approval'),
      _ => goTtS('gov_tt_turn_publish', 'جدول الفصل معتمد وجاهز للنشر', 'The term timetable is approved and ready to publish'),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppActionCard(
        icon: Icons.pending_actions_rounded,
        title: v.name.isEmpty ? gs('tt_title') : v.name,
        subtitle: sub,
        onTap: () async {
          await goPush(context, GoTtPage(orgId: widget.orgId, versionId: v.id, termName: v.name));
          await _load();
        },
      ),
    );
  }
}

/// The builder: day sections × period rows (phones get a list, never a wide grid), the tray of unplaced
/// activities, the conflict list and the version's next step.
class GoBuilderBody extends StatelessWidget {
  const GoBuilderBody({super.key, required this.grid, this.onPlacement, this.onTray, this.onAutoplace, this.onUndo, this.onStep, this.onLoads});

  final GoTtGrid grid;
  final void Function(GoPlacement p)? onPlacement;
  final void Function(GoActivity a)? onTray;
  final VoidCallback? onAutoplace;
  final VoidCallback? onUndo;
  final void Function(String action)? onStep;
  final VoidCallback? onLoads;

  static String? next(String status) => switch (status) {
        'draft' => 'submit',
        'department_review' => 'to_committee',
        'committee_review' => 'approve',
        'approved' => 'publish',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final g = grid;
    final v = g.version;
    final step = next(v.status);
    return ListView(padding: _pad, children: [
      _chips([
        GovStatusChip(label: _l('tt_st_${v.status}', v.status), category: goSpaceChip(v.status)),
        AppStatusBadge(label: gs('tt_revision_n').replaceAll('{n}', '${v.revision}'), dense: true),
        AppStatusBadge(label: gs('tt_unplaced_n').replaceAll('{n}', '${g.tray.length}'), tone: g.tray.isEmpty ? AppTone.success : AppTone.warning, dense: true),
        AppStatusBadge(label: gs('tt_conflicts_n').replaceAll('{n}', '${g.conflicts.length}'), tone: g.conflicts.isEmpty ? AppTone.success : AppTone.danger, dense: true),
      ]),
      _gap,
      _chips([
        if (v.status == 'draft' && g.canEdit && onAutoplace != null) AppButton(label: gs('tt_autoplace'), icon: Icons.auto_fix_high_rounded, onPressed: onAutoplace),
        if (v.canUndo && onUndo != null) AppButton(label: gs('tt_undo'), icon: Icons.undo_rounded, variant: AppButtonVariant.ghost, onPressed: onUndo),
        if (step != null && onStep != null) AppButton(label: gs('tt_do_$step'), variant: AppButtonVariant.secondary, onPressed: () => onStep!(step)),
        if (onLoads != null) AppButton(label: gs('tt_loads'), icon: Icons.bar_chart_rounded, variant: AppButtonVariant.ghost, onPressed: onLoads),
      ]),
      for (final c in g.conflicts.take(5)) ...[_gap, GoNoticeLine(tone: AppTone.danger, icon: Icons.error_outline_rounded, message: c)],
      if (g.tray.isNotEmpty) ...[
        _gap,
        Semantics(header: true, child: Text(gs('tt_tray'), style: AppType.section(context))),
        _gap,
        for (final a in g.tray)
          _card(context, [
            Text(a.title, style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              AppStatusBadge(label: gs('tt_left_n').replaceAll('{n}', '${a.left}'), dense: true),
              AppStatusBadge(label: gs('sp_cap_n').replaceAll('{n}', '${a.groupSize}'), dense: true),
              if (a.instructors.isNotEmpty) AppStatusBadge(label: a.instructors.join('، '), dense: true),
            ]),
          ], onTap: onTray == null ? null : () => onTray!(a)),
      ],
      for (final day in g.days) ...[
        _gap,
        Semantics(header: true, child: Text(spDay(day), style: AppType.section(context))),
        for (final p in g.periods)
          for (final pl in g.cell(day, p.id))
            _card(context, [
              Row(children: [
                Expanded(child: Text('${p.label} (${p.from}–${p.to}) · ${pl.title}', style: AppType.bodyStrong(context))),
                if (pl.locked) Icon(Icons.lock_rounded, size: AppSpace.md, semanticLabel: gs('tt_locked')),
              ]),
              _gap,
              _chips([
                if (pl.room != null) AppStatusBadge(label: pl.room!, dense: true),
                GoFitDot(fit: pl.fit, label: pl.fitLabel),
              ]),
              for (final h in pl.hard) ...[_gap, Text(h, style: AppType.meta(context))],
            ], onTap: onPlacement == null ? null : () => onPlacement!(pl)),
      ],
    ]);
  }
}

class GoBuilderPage extends StatelessWidget {
  const GoBuilderPage({super.key, required this.orgId, required this.versionId});

  final int orgId;
  final int versionId;

  @override
  Widget build(BuildContext context) {
    final api = GoSpaceApi(orgId);
    return OrgPushedPage(
      title: gs('tt_builder_title'),
      child: GoLoader<GoTtGrid>(
        load: () => api.grid(versionId),
        builder: (context, g, reload) => GoBuilderBody(
          grid: g,
          onAutoplace: () async {
            final r = await orgCall(() => api.autoplace(versionId));
            if (!r.ok) return;
            final m = r.data as Map<String, dynamic>;
            final un = (m['unplaced'] as List?)?.length ?? 0;
            showAppNotice(gs('tt_autoplaced').replaceAll('{n}', '${m['placed']}').replaceAll('{u}', '$un'));
            await reload();
          },
          onUndo: () async {
            if ((await orgCall(() => api.undo(versionId), ok: gs('saved'))).ok) await reload();
          },
          onLoads: () => goPush(context, GoLoadsPage(orgId: orgId, versionId: versionId)),
          onStep: (a) async {
            final body = <String, dynamic>{};
            if (a == 'approve') {
              final ref = await askText(context, title: gs('tt_council_ref'));
              if (ref == null || ref.isEmpty || !context.mounted) return;
              final d = await askText(context, title: gs('tt_council_date'), hint: '2026-12-20');
              if (d == null || d.isEmpty) return;
              body.addAll({'council_ref': ref, 'council_date': d});
            }
            if ((await orgCall(() => api.versionAction(versionId, a, body), ok: gs('saved'))).ok) await reload();
          },
          onTray: (a) => _placeFlow(context, api, g, activityId: a.id, reload: reload),
          onPlacement: (p) async {
            final c = await _pick(context, p.title, [
              if (g.version.status == 'draft' && !p.locked) ('move', gs('tt_move')),
              if (g.version.status == 'draft') (p.locked ? 'unlock' : 'lock', gs(p.locked ? 'tt_unlock' : 'tt_lock')),
              if (g.version.status == 'draft' && !p.locked) ('remove', gs('tt_remove')),
            ]);
            if (c == null || !context.mounted) return;
            if (c == 'move') {
              await _placeFlow(context, api, g, slotId: p.slotId, activityId: p.activityId, reload: reload);
            } else if (c == 'remove') {
              if ((await orgCall(() => api.unplace(versionId, p.slotId), ok: gs('saved'))).ok) await reload();
            } else {
              if ((await orgCall(() => api.lock(versionId, p.slotId, c == 'lock'), ok: gs('saved'))).ok) await reload();
            }
          },
        ),
      ),
    );
  }

  /// «نقل إلى…»: the five suggestions first (with their reasons); a hard conflict is refused by the server with the
  /// sentence naming both activities.
  Future<void> _placeFlow(BuildContext context, GoSpaceApi api, GoTtGrid g, {required int activityId, int? slotId, required Future<void> Function() reload}) async {
    final r = await orgCall(() => api.suggest(versionId, activityId));
    if (!r.ok || !context.mounted) return;
    final sug = r.data as List<Map<String, dynamic>>;
    if (sug.isEmpty) {
      showAppNotice(gs('tt_no_suggestion'), error: true);
      return;
    }
    final i = await _pick(context, gs('tt_move'), [
      for (var k = 0; k < sug.length; k++)
        ('$k', '${spDay('${sug[k]['day']}')} · ${g.periods.where((p) => p.id == sug[k]['period_id']).map((p) => p.label).firstOrNull ?? ''} · ${sug[k]['room'] ?? gs('tt_no_room')}'),
    ]);
    if (i == null) return;
    final s = sug[int.parse(i)];
    final res = await orgCall(
        () => api.place(versionId, activityId: slotId == null ? activityId : null, slotId: slotId, day: '${s['day']}', periodId: s['period_id'] as int, roomId: s['room_id'] as int?),
        ok: gs('saved'));
    if (res.ok) await reload();
  }
}

/// «بيان الأعباء التدريسية والساعات الزائدة»: hours against the quota; excess and shortfall warn, never block.
class GoLoadsBody extends StatelessWidget {
  const GoLoadsBody({super.key, required this.rows});

  final List<GoLoadRow> rows;

  String _h(double v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (rows.isEmpty) AppEmpty(icon: Icons.bar_chart_rounded, title: gs('tt_loads_none')),
        for (final r in rows)
          _card(context, [
            Text(r.name, style: AppType.bodyStrong(context)),
            if (r.rankAr.isNotEmpty) Text(r.rankAr, style: AppType.meta(context)),
            _gap,
            LinearProgressIndicator(
              value: r.quota == null || r.quota == 0 ? null : (r.hours / r.quota!).clamp(0, 1).toDouble(),
              color: appToneColor(context, r.excess > 0 ? AppTone.warning : AppTone.success),
              backgroundColor: context.colors.kit.track,
              semanticsLabel: gs('tt_load_of').replaceAll('{h}', _h(r.hours)).replaceAll('{q}', '${r.quota ?? '—'}'),
            ),
            _gap,
            _chips([
              AppStatusBadge(label: gs('tt_load_of').replaceAll('{h}', _h(r.hours)).replaceAll('{q}', '${r.quota ?? '—'}'), dense: true),
              if (r.excess > 0) AppStatusBadge(label: gs('tt_excess_n').replaceAll('{n}', _h(r.excess)), tone: AppTone.warning, dense: true),
              if (r.shortfall > 0) AppStatusBadge(label: gs('tt_shortfall_n').replaceAll('{n}', _h(r.shortfall)), dense: true),
            ]),
          ]),
      ]);
}

class GoLoadsPage extends StatelessWidget {
  const GoLoadsPage({super.key, required this.orgId, required this.versionId});

  final int orgId;
  final int versionId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('tt_loads'),
        child: GoLoader<List<GoLoadRow>>(load: () => GoSpaceApi(orgId).loads(versionId), builder: (context, rs, _) => GoLoadsBody(rows: rs)),
      );
}

// ═════ plans ═════

/// «طريق الخطة»: goals are lanes, initiatives are milestones coloured by status, `late` computed.
class GoPlanRoadBody extends StatelessWidget {
  const GoPlanRoadBody({super.key, required this.plan});

  final GoPlan plan;

  @override
  Widget build(BuildContext context) {
    final p = plan;
    return ListView(padding: _pad, children: [
      _chips([
        GovStatusChip(label: _l('pl_st_${p.status}', p.status), category: goSpaceChip(p.status)),
        AppStatusBadge(label: gs('pl_done_n').replaceAll('{n}', '${p.done}').replaceAll('{t}', '${p.initiatives}'), dense: true),
        if (p.late > 0) AppStatusBadge(label: gs('pl_late_n').replaceAll('{n}', '${p.late}'), tone: AppTone.danger, dense: true),
      ]),
      if (p.lanes.isEmpty) ...[_gap, AppEmpty(icon: Icons.route_rounded, title: gs('pl_empty'))],
      for (final g in p.lanes) ...[
        _gap,
        Semantics(header: true, child: Text(g.title, style: AppType.section(context))),
        for (final o in g.children) ...[
          _gap,
          Text(o.title, style: AppType.bodyStrong(context)),
          _gap,
          _chips([
            for (final i in o.children.where((x) => x.kind == 'initiative'))
              GovStatusChip(label: '${i.title} · ${_l('pl_ini_${i.status}', i.status ?? '')}', category: goSpaceChip(i.status ?? '')),
          ]),
        ],
      ],
    ]);
  }
}

class GoPlansPage extends StatelessWidget {
  const GoPlansPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoSpaceApi(orgId);
    return OrgPushedPage(
      title: gs('pl_title'),
      child: GoLoader<List<GoPlan>>(
        load: api.plans,
        builder: (context, ps, _) => ListView(padding: _pad, children: [
          if (ps.isEmpty) AppEmpty(icon: Icons.route_rounded, title: gs('pl_none'), message: gs('pl_none_sub')),
          for (final p in ps)
            _card(context, [
              Text(p.title, style: AppType.bodyStrong(context)),
              _gap,
              _chips([
                AppStatusBadge(label: _l('pl_kind_${p.kind}', p.kind), dense: true),
                GovStatusChip(label: _l('pl_st_${p.status}', p.status), category: goSpaceChip(p.status)),
              ]),
            ], onTap: () => goPush(
                  context,
                  OrgPushedPage(title: p.title, child: GoLoader<GoPlan>(load: () => api.plan(p.id), builder: (context, x, _) => GoPlanRoadBody(plan: x))),
                )),
        ]),
      ),
    );
  }
}

// ═════ entry points ═════

/// The cards a unit's Overview adds for B8 units (Spaces & Labs, Maintenance, Planning & Timetabling).
List<Widget> goSpaceUnitCards(BuildContext context, int orgId, GoUnit u) => [
      if (u.templateKeys.contains('spaces_labs')) ...[
        AppActionCard(icon: Icons.meeting_room_rounded, title: gs('sp_title'), subtitle: gs('sp_sub'), onTap: () => goPush(context, GoSpacesPage(orgId: orgId))),
        _gap,
        AppActionCard(icon: Icons.event_available_rounded, title: gs('sp_inbox_title'), subtitle: gs('sp_inbox_sub'), onTap: () => goPush(context, GoBookingsPage(orgId: orgId))),
      ],
      if (u.templateKeys.contains('maintenance'))
        AppActionCard(icon: Icons.build_circle_rounded, title: gs('sp_board_title'), subtitle: gs('sp_board_sub'), onTap: () => goPush(context, GoBoardPage(orgId: orgId))),
      if (u.templateKeys.contains('planning_timetabling')) ...[
        AppActionCard(icon: Icons.calendar_view_week_rounded, title: gs('tt_title'), subtitle: gs('tt_sub'), onTap: () => goPush(context, GoVersionsPage(orgId: orgId))),
        _gap,
        AppActionCard(icon: Icons.route_rounded, title: gs('pl_title'), subtitle: gs('pl_sub'), onTap: () => goPush(context, GoPlansPage(orgId: orgId))),
      ],
    ];

/// «أماكني» on the home of a keeper (hidden when the user keeps no Space) and «حجز قاعة» for staff.
class GoSpaceHomeCards extends StatelessWidget {
  const GoSpaceHomeCards({super.key, required this.orgId, required this.staff});

  final int orgId;
  final bool staff;

  @override
  Widget build(BuildContext context) {
    if (!staff) return const SizedBox.shrink();
    return FutureBuilder<List<GoSpace>>(
      future: () async {
        try {
          return await GoSpaceApi(orgId).mine();
        } catch (_) {
          return const <GoSpace>[];
        }
      }(),
      builder: (context, s) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if ((s.data ?? const []).isNotEmpty) ...[
          AppActionCard(icon: Icons.meeting_room_rounded, title: gs('sp_mine_title'), subtitle: gs('sp_mine_sub'), onTap: () => goPush(context, GoMySpacesPage(orgId: orgId))),
          _gap,
        ],
        AppActionCard(icon: Icons.event_available_rounded, title: gs('sp_find_title'), subtitle: gs('sp_find_sub'), onTap: () => goPush(context, GoFindRoomPage(orgId: orgId))),
        _gap,
      ]),
    );
  }
}

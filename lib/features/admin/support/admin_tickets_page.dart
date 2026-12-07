// lib/features/admin/support/admin_tickets_page.dart
//
// Complaints and support for admins (AdmSupport tickets, admin 046): the tickets table beside the open ticket with its
// state, its path, the conversation and the answer. On a phone a row pushes the ticket.
//
//   GET  /api/v1/complaints  · /stats · /{id}      PUT /api/v1/complaints/{id} {status | assignee_id}
//   POST /api/v1/complaints/{id}/replies           (the reply and its files go through ComplaintProvider)
//
// Read when the server sends them (need_adm.md §5): `assignee` + `assignees`, `user_role`, `events`, the stats'
// `resolved_month`, `first_reply_minutes`, `open_urgent`.
// AdmTicketsTable / AdmTicketThread / AdmTicketPath are the plain-values parts.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/design/stu_home_tokens.dart' show StuHome;
import 'package:flutter_education_app/features/profile/compalints/complaint_attachement_widgets.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_model.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_page.dart' show openComplaintsHub;
import 'package:provider/provider.dart';

import '../adm_hub.dart' show admDuration;
import '../adm_kit.dart';

String ticketStatusLabel(ComplaintStatus s) => 'ad6_tk_${s.toJson()}'.tr;

AppTone _statusTone(ComplaintStatus s) => switch (s) {
      ComplaintStatus.open => AppTone.warning,
      ComplaintStatus.inProgress => AppTone.info,
      ComplaintStatus.resolved => AppTone.success,
      ComplaintStatus.closed => AppTone.neutral,
    };

String _priorityLabel(ComplaintPriority p) => 'ad6_pr_${p.name}'.tr;

AppTone _priorityTone(ComplaintPriority p) => switch (p) {
      ComplaintPriority.urgent => AppTone.danger,
      ComplaintPriority.high => AppTone.warning,
      ComplaintPriority.medium => AppTone.info,
      ComplaintPriority.low => AppTone.neutral,
    };

String _categoryLabel(ComplaintCategory c) => 'ad6_tc_${c.toJson()}'.tr;

/// A ticket with the keys [ComplaintModel] does not keep.
class AdmTicket {
  AdmTicket(this.raw) : model = ComplaintModel.fromJson(raw);

  final Map<String, dynamic> raw;
  final ComplaintModel model;

  int get id => model.id;

  String? get role {
    final r = raw['user_role'];
    if (r == null || '$r'.isEmpty) return null;
    final key = 'role_${'$r'.replaceAll('-', '_')}';
    return key.tr == key ? '$r' : key.tr;
  }

  /// The server knows who a ticket belongs to.
  bool get assignable => raw.containsKey('assignee');
  ({int id, String name})? get assignee => _person(raw['assignee']);
  List<({int id, String name})> get assignees => [for (final x in raw['assignees'] as List? ?? const []) ?_person(x)];

  static ({int id, String name})? _person(dynamic v) =>
      v is Map && v['id'] is num ? (id: (v['id'] as num).toInt(), name: '${v['name'] ?? ''}') : null;

  /// What happened to it, oldest first: the server's `events`, else what the dates and the replies tell.
  List<(String, DateTime?)> get path {
    final events = raw['events'];
    if (events is List && events.isNotEmpty) {
      return [for (final e in events) if (e is Map) ('${e['title'] ?? ''}', e['at'] == null ? null : complaintUtc(e['at']))];
    }
    final answer = model.replies.where((r) => r.isAdmin).firstOrNull;
    return [
      ('ad6_tk_opened'.tr, model.createdAt),
      if (answer != null) ('ad6_tk_first_reply'.tr, answer.createdAt),
      if (model.resolvedAt != null) ('ad6_tk_solved_at'.tr, model.resolvedAt),
    ];
  }

  /// Whose turn it is; null once it is over.
  String? get next {
    if (model.status == ComplaintStatus.resolved || model.status == ComplaintStatus.closed) return null;
    return (model.replies.isNotEmpty && model.replies.last.isAdmin ? 'ad6_tk_wait_user' : 'ad6_tk_wait_us').tr;
  }
}

/// The tickets.
class AdmTicketsTable extends StatelessWidget {
  const AdmTicketsTable({super.key, required this.rows, required this.onTap, this.selected, this.open = false});

  final List<AdmTicket> rows;
  final ValueChanged<AdmTicket> onTap;
  final int? selected;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < AppWidth.phoneMax;
    return AdmTable<AdmTicket>(
      rows: rows,
      rowId: (r) => r.id,
      open: open,
      selected: (r) => r.id == selected,
      onTap: onTap,
      columns: [
        AdmCol(
          label: 'ad6_tk_ticket'.tr,
          flex: 5,
          cell: (_, r) => AdmTwoLines(
            title: r.model.title,
            line: ['#${appDigits('${r.id}')}', if (phone || open) r.model.userName].join('، '),
          ),
        ),
        AdmCol(
          label: 'ad6_tk_from'.tr,
          flex: 3,
          whileOpen: false,
          phone: false,
          cell: (_, r) => AdmTwoLines(title: r.model.userName, line: r.role),
        ),
        AdmCol(
          label: 'priority_label'.tr,
          flex: 2,
          cell: (_, r) => AppStatusBadge(label: _priorityLabel(r.model.priority), tone: _priorityTone(r.model.priority), dense: true),
        ),
        AdmCol(
          label: 'ad6_tk_type'.tr,
          flex: 2,
          whileOpen: false,
          phone: false,
          cell: (_, r) => AppStatusBadge(label: _categoryLabel(r.model.category), dense: true),
        ),
        AdmCol(
          label: 'a2k_col_status'.tr,
          flex: 2,
          cell: (_, r) => AppStatusBadge(label: ticketStatusLabel(r.model.status), tone: _statusTone(r.model.status), dense: true),
        ),
        AdmCol(
          label: 'ad6_tk_updated'.tr,
          flex: 2,
          phone: false,
          cell: (context, r) => Text(mdAgo(r.model.updatedAt), maxLines: 2, style: AppType.meta(context)),
        ),
      ],
    );
  }
}

/// What happened to a ticket: filled dots, then what it waits for.
class AdmTicketPath extends StatelessWidget {
  const AdmTicketPath({super.key, required this.steps, this.next});

  final List<(String, DateTime?)> steps;
  final String? next;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mark = AppAreaScope.of(context).mark;
    final rows = [for (final s in steps) (s.$1, s.$2, true), if (next != null) (next!, null, false)];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < rows.length; i++)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: AppSpace.sm,
              child: Stack(alignment: Alignment.topCenter, children: [
                PositionedDirectional(
                  top: i == 0 ? AppSpace.sm : 0,
                  bottom: i == rows.length - 1 ? null : 0,
                  height: i == rows.length - 1 ? AppSpace.sm : null,
                  child: Container(width: AppBorder.strong, color: c.kit.line),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xs + AppSpace.hair),
                  child: Container(
                    width: AppSpace.sm,
                    height: AppSpace.sm,
                    decoration: BoxDecoration(
                      color: rows[i].$3 ? mark : c.cardBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: mark, width: AppBorder.strong),
                    ),
                  ),
                ),
              ]),
            ),
            AppSpace.gapSm,
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs + AppSpace.hair),
                child: Text.rich(TextSpan(text: rows[i].$1, style: AppType.row(context), children: [
                  if (rows[i].$2 != null) TextSpan(text: '، ${mdAgo(rows[i].$2)}', style: AppType.meta(context)),
                ])),
              ),
            ),
          ]),
        ),
    ]);
  }
}

/// The conversation: what the person wrote first, then every reply.
class AdmTicketThread extends StatelessWidget {
  const AdmTicketThread({super.key, required this.ticket});

  final ComplaintModel ticket;

  @override
  Widget build(BuildContext context) {
    final messages = [
      (false, ticket.description, ticket.userName, ticket.createdAt, ticket.attachments),
      for (final r in ticket.replies) (r.isAdmin, r.message, r.senderName, r.createdAt, r.attachments),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < messages.length; i++) ...[
        if (i > 0) const SizedBox(height: AppSpace.xs + AppSpace.hair),
        _bubble(context, messages[i]),
      ],
    ]);
  }

  Widget _bubble(BuildContext context, (bool, String, String, DateTime, List<ComplaintAttachment>) m) {
    final c = context.colors;
    final (ours, text, who, at, files) = m;
    final set = AppAreaScope.of(context);
    final ink = ours ? set.btnFg : c.textDark;
    const r = Radius.circular(AppRadius.tile), tail = Radius.circular(AppSpace.xxs);
    return Align(
      alignment: ours ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: .88,
        alignment: ours ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
        child: Align(
          alignment: ours ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: StuHome.cardInnerGap, vertical: AppSpace.sm),
            decoration: BoxDecoration(
              color: ours ? null : c.kit.well,
              gradient: ours ? set.button : null,
              border: ours ? null : Border.all(color: c.kit.line, width: AppBorder.hairline),
              borderRadius: BorderRadiusDirectional.only(
                topStart: ours ? r : tail,
                topEnd: ours ? tail : r,
                bottomStart: r,
                bottomEnd: r,
              ),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(text, style: AppType.row(context).copyWith(color: ink)),
              if (files.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xs),
                AttachmentGalleryGrid(attachments: files, tileSize: AppDashSize.avatarSm, showLabel: false),
              ],
              const SizedBox(height: AppSpace.xxs),
              Text('$who، ${mdAgo(at)}', style: AppType.meta(context).copyWith(color: ours ? ink.withValues(alpha: .8) : c.textMedium)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The open ticket.
class AdmTicketPane extends StatefulWidget {
  const AdmTicketPane({super.key, required this.id, this.onClose, this.onChanged});

  final int id;
  final VoidCallback? onClose;

  /// After a reply or a decision: the list behind it reads again.
  final VoidCallback? onChanged;

  @override
  State<AdmTicketPane> createState() => _AdmTicketPaneState();
}

class _AdmTicketPaneState extends State<AdmTicketPane> {
  final _text = TextEditingController();
  AdmTicket? _t;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String get _path => '/api/v1/complaints/${widget.id}';

  Future<void> _load() async {
    final p = context.read<ComplaintProvider>();
    try {
      final r = await ApiClient.instance.get(_path);
      if (!mounted || r is! Map) return;
      setState(() {
        _t = AdmTicket(Map<String, dynamic>.from(r));
        _error = null;
      });
      p.refreshCount(); // opening it marks it read on the server
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _put(Map<String, dynamic> body) async {
    setState(() => _busy = true);
    try {
      await ApiClient.instance.put(_path, body: body);
      await _load();
      widget.onChanged?.call();
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close() async {
    if (await appConfirm(context, message: 'ad6_tk_close_q'.tr, confirmLabel: 'ad6_tk_close'.tr, danger: true) && mounted) {
      await _put({'status': 'closed'});
    }
  }

  Future<void> _send() async {
    final p = context.read<ComplaintProvider>();
    final text = _text.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    final ok = await p.addReply(complaintId: widget.id, message: text) != null;
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      showAppNotice('ad6_tk_reply_failed'.tr, error: true);
      return;
    }
    _text.clear();
    await _load();
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    if (t == null) {
      return AdmPane(
        title: 'ad6_tk_ticket'.tr,
        onClose: widget.onClose,
        children: [
          if (_error != null)
            AppErrorState(message: ApiException.from(_error!).message, onRetry: _load)
          else
            const AppListSkeleton(items: 4, padding: EdgeInsets.zero),
        ],
      );
    }
    final c = context.colors;
    final m = t.model;
    final p = context.watch<ComplaintProvider>();
    final closed = m.status == ComplaintStatus.closed;
    final status = AppDropdown<ComplaintStatus>(
      key: const ValueKey('ticket.status'),
      value: m.status,
      decoration: InputDecoration(labelText: 'a2k_col_status'.tr),
      enabled: !_busy,
      items: [for (final s in ComplaintStatus.values) DropdownMenuItem(value: s, child: Text(ticketStatusLabel(s)))],
      onChanged: (s) {
        if (s == null || s == m.status) return;
        s == ComplaintStatus.closed ? _close() : _put({'status': s.toJson()});
      },
    );
    final people = {for (final a in [?t.assignee, ...t.assignees]) a.id: a.name};
    final target = m.courseTitle ?? m.targetLabel;
    final pending = p.pendingReplyAttachments;
    return AdmPane(
      title: m.title,
      subtitle: ['#${appDigits('${m.id}')}', m.userName, ?t.role].join('، '),
      onClose: widget.onClose,
      children: [
        if (!t.assignable)
          status
        else
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: status),
            AppSpace.gapXs,
            Expanded(
              child: AppDropdown<int>(
                key: const ValueKey('ticket.assignee'),
                value: t.assignee?.id ?? 0,
                decoration: InputDecoration(labelText: 'ad6_tk_assignee'.tr),
                enabled: !_busy && people.isNotEmpty,
                items: [
                  DropdownMenuItem(value: 0, child: Text('ad6_tk_nobody'.tr)),
                  for (final e in people.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (id) => _put({'assignee_id': id == 0 ? null : id}),
              ),
            ),
          ]),
        Wrap(spacing: AppSpace.xxs + AppSpace.hair, runSpacing: AppSpace.xxs, children: [
          AppStatusBadge(label: 'ad6_tk_priority'.tr.replaceAll('{x}', _priorityLabel(m.priority)), tone: _priorityTone(m.priority), dense: true),
          AppStatusBadge(label: _categoryLabel(m.category), dense: true),
          if (target != null && target.isNotEmpty) AppStatusBadge(label: target, tone: AppTone.info, dense: true),
        ]),
        AdmSecHeading(title: 'ad6_tk_path'.tr),
        AdmTicketPath(steps: t.path, next: t.next),
        AdmSecHeading(title: 'ad6_tk_replies'.tr),
        AdmTicketThread(ticket: m),
        if ((m.suggestedSolution ?? '').isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: StuHome.cardInnerGap, vertical: AppSpace.sm),
            decoration: BoxDecoration(
              color: c.kit.well,
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(color: c.kit.line, width: AppBorder.strong),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('ad6_tk_solution'.tr, style: AppType.bodyStrong(context)),
              Text(m.suggestedSolution!, style: AppType.row(context)),
            ]),
          ),
        if (!closed) ...[
          if (pending.isNotEmpty)
            Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
              for (var i = 0; i < pending.length; i++) AdmFilterTag(label: pending[i].file.name, onClear: () => p.removeReplyImage(i)),
            ]),
          Container(
            padding: const EdgeInsets.all(AppSpace.xs),
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: c.kit.line, width: AppBorder.strong),
            ),
            child: Row(children: [
              AdmSquare(icon: Icons.attach_file_rounded, label: 'ad6_tk_attach'.tr, onTap: _busy ? null : p.pickReplyFile),
              AppSpace.gapXs,
              Expanded(
                child: TextField(
                  key: const ValueKey('ticket.reply'),
                  controller: _text,
                  minLines: 1,
                  maxLines: 5,
                  style: AppType.row(context),
                  decoration: InputDecoration.collapsed(hintText: 'ad6_tk_write'.tr, hintStyle: AppType.row(context).copyWith(color: c.textLight)),
                ),
              ),
              AppSpace.gapXs,
              AppButton.primary(
                key: const ValueKey('ticket.send'),
                label: 'ad6_tk_send'.tr,
                icon: Icons.send_rounded,
                size: AppButtonSize.sm,
                busy: _busy,
                onPressed: _busy ? null : _send,
              ),
            ]),
          ),
          Row(children: [
            Expanded(
              child: AppButton.secondary(
                key: const ValueKey('ticket.resolve'),
                label: 'ad6_tk_resolve'.tr,
                icon: Icons.check_rounded,
                size: AppButtonSize.sm,
                expand: true,
                onPressed: _busy || m.status == ComplaintStatus.resolved ? null : () => _put({'status': 'resolved'}),
              ),
            ),
            AppSpace.gapXs,
            AppButton.danger(
              key: const ValueKey('ticket.close'),
              label: 'ad6_tk_close'.tr,
              size: AppButtonSize.sm,
              dangerOutline: true,
              onPressed: _busy ? null : _close,
            ),
          ]),
          Text('ad6_tk_close_note'.tr, style: AppType.meta(context)),
        ] else
          Text('ad6_tk_closed_note'.tr, style: AppType.meta(context)),
      ],
    );
  }
}

class AdminTicketsPage extends StatefulWidget {
  const AdminTicketsPage({super.key, this.openId});

  /// The ticket open at first (a notification).
  final int? openId;

  @override
  State<AdminTicketsPage> createState() => _AdminTicketsPageState();
}

class _AdminTicketsPageState extends State<AdminTicketsPage> {
  static const _segments = [ComplaintStatus.open, ComplaintStatus.resolved, ComplaintStatus.closed, null];
  static const _size = 20;

  List<AdmTicket>? _rows;
  Map _stats = const {};
  Object? _error;
  ComplaintStatus? _status = ComplaintStatus.open;
  ComplaintCategory? _category;
  ComplaintPriority? _priority;
  String _q = '';
  int _page = 1, _pages = 1, _total = 0, _gen = 0;
  late int? _open = widget.openId;

  /// The first ticket stands open beside the list until the person closes it.
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _all();
  }

  Future<void> _all() => Future.wait([_load(), _loadStats()]);

  Future<void> _load({int page = 1}) async {
    final gen = ++_gen;
    try {
      final r = await ApiClient.instance.get('/api/v1/complaints', queryParams: {
        'page': page,
        'per_page': _size,
        if (_status != null) 'status': _status!.toJson(),
        if (_category != null) 'category': _category!.toJson(),
        if (_priority != null) 'priority': _priority!.name,
        if (_q.isNotEmpty) 'search': _q,
      });
      if (!mounted || gen != _gen || r is! Map) return;
      setState(() {
        _rows = [for (final x in r['items'] as List? ?? const []) if (x is Map) AdmTicket(Map<String, dynamic>.from(x))];
        _total = (r['total'] as num?)?.toInt() ?? _rows!.length;
        _page = (r['page'] as num?)?.toInt() ?? page;
        _pages = (r['pages'] as num?)?.toInt() ?? 1;
        _error = null;
      });
    } catch (e) {
      if (mounted && gen == _gen) setState(() => _error = e);
    }
  }

  Future<void> _loadStats() async {
    try {
      final r = await ApiClient.instance.get('/api/v1/complaints/stats');
      if (mounted && r is Map) setState(() => _stats = r);
    } catch (_) {}
  }

  int? _stat(String k) => (_stats[k] as num?)?.toInt();

  void _filter(VoidCallback change) {
    setState(() {
      change();
      _rows = null;
    });
    _load();
  }

  void _tap(AdmTicket t, bool split) {
    if (split) {
      setState(() {
        _open = t.id;
        _closed = false;
      });
      return;
    }
    final p = context.read<ComplaintProvider>();
    admPushPane<void>(
      context,
      title: 'ad6_tk_ticket'.tr,
      builder: (_) => ChangeNotifierProvider.value(value: p, child: AdmTicketPane(id: t.id, onChanged: _all)),
    );
  }

  /// The choice behind a small chip ("Priority: all").
  Widget _choice<T>(String label, T? value, List<T> options, String Function(T) name, ValueChanged<T?> onPick) => PopupMenuButton<T?>(
        tooltip: label,
        onSelected: onPick,
        itemBuilder: (_) => [
          PopupMenuItem<T?>(onTap: () => onPick(null), child: Text('a2f_all'.tr)),
          for (final o in options) PopupMenuItem<T?>(value: o, child: Text(name(o))),
        ],
        child: IgnorePointer(
          child: AdmFiltersChip(label: '$label: ${value == null ? 'a2f_all'.tr : name(value)}', count: value == null ? 0 : 1, icon: Icons.expand_more_rounded, onTap: () {}),
        ),
      );

  Widget _card(BuildContext context, bool split, int? open) {
    final shown = _rows == null ? null : [for (final r in _rows!) if (_priority == null || r.model.priority == _priority) r];
    final fresh = _stat('unread_admin') ?? 0;
    final openCount = _stat('open');
    final Widget body;
    if (shown == null) {
      body = _error != null ? AppErrorState(message: ApiException.from(_error!).message, onRetry: _load) : const AppListSkeleton(items: 6);
    } else if (shown.isEmpty) {
      body = AppEmpty(icon: Icons.mark_chat_read_outlined, title: 'ad6_tk_empty'.tr);
    } else {
      body = AdmTicketsTable(rows: shown, selected: open, open: open != null, onTap: (t) => _tap(t, split));
    }
    return AdmListCard(children: [
      AdmToolbar(
        search: AppSearchField(
          hint: 'ad6_tk_search'.tr,
          onChanged: (v) {
            if (v.trim() != _q) _filter(() => _q = v.trim());
          },
        ),
        trailing: [
          AppTabs(
            hug: true,
            items: [
              AppTabItem(openCount == null || openCount == 0 ? 'ad6_tks_open'.tr : '${'ad6_tks_open'.tr} ${appNumber(openCount)}'),
              AppTabItem('ad6_tks_resolved'.tr),
              AppTabItem('ad6_tks_closed'.tr),
              AppTabItem('a2f_all'.tr),
            ],
            index: _status == ComplaintStatus.inProgress ? 3 : _segments.indexOf(_status),
            onChanged: (i) => _filter(() => _status = _segments[i]),
          ),
        ],
      ),
      Row(children: [
        Expanded(
          child: Wrap(spacing: AppSpace.xs, children: [
            _choice('priority_label'.tr, _priority, ComplaintPriority.values.reversed.toList(), _priorityLabel, (v) => _filter(() => _priority = v)),
            _choice('ad6_tk_type'.tr, _category, ComplaintCategory.values, _categoryLabel, (v) => _filter(() => _category = v)),
            if (_status == ComplaintStatus.inProgress)
              AdmFilterTag(label: ticketStatusLabel(ComplaintStatus.inProgress), onClear: () => _filter(() => _status = ComplaintStatus.open)),
          ]),
        ),
        if (fresh > 0)
          AppStatusBadge(
            label: countText(fresh, ar1: 'جديدة', ar2: 'جديدتان', arFew: '{n} جديدة', arMany: '{n} جديدة', en1: '1 new', en: '{n} new'),
            tone: AppTone.danger,
            dense: true,
          ),
      ]),
      body,
      if (_pages > 1) AdmPager(page: _page, pages: _pages, total: _total, size: _size, onPage: (p) => _load(page: p)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final open = _closed ? null : _open ?? _rows?.firstOrNull?.id;
    final openCount = _stat('open'), urgent = _stat('open_urgent') ?? 0;
    final month = _stat('resolved_month'), reply = _stats['first_reply_minutes'] as num?;
    final headline = openCount == null
        ? 'help_center'.tr
        : [
            countText(openCount,
                ar0: 'لا تذاكر مفتوحة',
                ar1: 'تذكرة واحدة مفتوحة',
                ar2: 'تذكرتان مفتوحتان',
                arFew: '{n} تذاكر مفتوحة',
                arMany: '{n} تذكرة مفتوحة',
                en0: 'No open tickets',
                en1: 'One open ticket',
                en: '{n} open tickets'),
            if (urgent > 0)
              countText(urgent, ar1: 'واحدة منها عاجلة', ar2: 'اثنتان منها عاجلتان', arFew: '{n} منها عاجلة', arMany: '{n} منها عاجلة', en1: 'one urgent', en: '{n} urgent'),
          ].join('، ');
    return AdmPage(
      kicker: 'help_center'.tr,
      title: 'help_center'.tr,
      width: AppWidth.full,
      ride: true,
      headline: headline,
      subtitle: 'ad6_tk_line'.tr,
      onRefresh: _all,
      stats: openCount == null
          ? const []
          : [
              AppHeroStat(value: appNumber(openCount), label: 'ad6_tks_open'.tr),
              AppHeroStat(
                value: appNumber(_stat('in_progress') ?? 0),
                label: 'ad6_tks_working'.tr,
                onTap: () => _filter(() => _status = ComplaintStatus.inProgress),
              ),
              AppHeroStat(value: appNumber(month ?? _stat('resolved') ?? 0), label: (month == null ? 'ad6_tks_resolved' : 'ad6_tks_resolved_month').tr),
              if (reply != null)
                AppHeroStat(value: admDuration(reply), label: 'ad6_tks_first_reply'.tr)
              else
                AppHeroStat(value: appNumber(_stat('closed') ?? 0), label: 'ad6_tks_closed'.tr),
            ],
      actions: [
        AdmTableMenu(onHero: true, items: [
          AdmMenuItem(icon: Icons.forum_outlined, label: 'ad6_tk_mine'.tr, onTap: () => openComplaintsHub(Navigator.of(context))),
        ]),
      ],
      body: AdmSplit(
        pane: open == null
            ? null
            : AdmTicketPane(
                key: ValueKey('ticket-$open'),
                id: open,
                onChanged: _all,
                onClose: () => setState(() {
                  _open = null;
                  _closed = true;
                }),
              ),
        children: (context, split) => [_card(context, split, split ? open : null)],
      ),
    );
  }
}

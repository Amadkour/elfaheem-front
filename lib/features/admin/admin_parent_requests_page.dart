// lib/features/admin/admin_parent_requests_page.dart
// Admin / super-admin: parent ⇄ student link requests — list, filters, detail with the answers and the
// attached documents, approve / reject (the decision, its author and the note are recorded server-side).
// Documents are private: each "open" asks the server for a 5-minute signed link.
// Needs: url_launcher (to open PDFs).
//
// Redesign A1 (AdmPeople links, reference row 029): the hero says how many wait; one card holds the search, the
// status as a segmented pill and the requests (the parent's initial, "wants to link with …", the status, when); on
// a wide window the chosen request opens in a side panel beside the list (the link band parent ⇄ student, the
// facts, the submitted data, the documents, the decision), on a phone it is pushed as its own page.
//
//   Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminParentRequestsPage()));
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/core/share/external_link.dart';

import '../../config/app_config.dart';
import '../parent/parent_link_providers.dart';
import '../parent/parent_widgets.dart' show plDateTime, plLabel, plList;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/core/entities/entity_ref.dart' show EntityKind;
import 'package:flutter_education_app/core/course_access.dart' show parseUtc;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'admin_common.dart' show adminEntityCell, t;
import 'admin_labels.dart';
import 'adm_kit.dart' show AdmPage, admRole;
import 'sup/sup_kit.dart' show SupPage;
import 'sup/sup_parts_e.dart' show SupCardHead;

AppTone _statusTone(String s) => switch (s) {
      'approved' => AppTone.success,
      'rejected' || 'failed' => AppTone.danger,
      'cancelled' => AppTone.neutral,
      _ => AppTone.warning,
    };

/// The status filter, in the pill's order ('' = all).
const _statuses = ['pending', 'approved', 'rejected', 'failed', 'cancelled', ''];

const _gapXxs = SizedBox(width: AppSpace.xxs, height: AppSpace.xxs);

class AdminParentRequestsPage extends StatelessWidget {
  const AdminParentRequestsPage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => AdminParentLinkProvider()
          ..loadRequests()
          ..loadCounts(),
        child: const _List(),
      );
}

class _List extends StatefulWidget {
  const _List();

  @override
  State<_List> createState() => _ListState();
}

class _ListState extends State<_List> {
  DateTime? _loadedAt;

  Future<void> _reload() async {
    final p = context.read<AdminParentLinkProvider>();
    await Future.wait([p.loadRequests(), p.loadCounts()]);
    if (mounted) setState(() => _loadedAt = DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminParentLinkProvider>();
    return AdmPage(
      kicker: 'pl_requests_title'.tr,
      width: AppWidth.wide,
      title: 'a1_links_title'.tr,
      // redesign A1 (AdmPeople links): how many wait, as the hero's headline
      headline: p.pendingTotal > 0 ? 'a1_links_waiting'.tr.replaceAll('{n}', '${p.pendingTotal}') : 'pl_requests_title'.tr,
      subtitle: 'a1_links_line'.tr,
      icon: Icons.family_restroom_rounded,
      onRefresh: p.isLoading ? null : _reload,
      updatedAt: _loadedAt,
      // the server keeps all-time totals per status (no per-month figures yet)
      stats: [
        AppHeroStat(value: '${p.pendingTotal}', label: 'a2k_links_waiting_stat'.tr),
        if (p.statusCounts['approved'] != null) AppHeroStat(value: '${p.statusCounts['approved']}', label: 'a2k_links_approved_stat'.tr),
        if (p.statusCounts['rejected'] != null) AppHeroStat(value: '${p.statusCounts['rejected']}', label: 'a2k_links_rejected_stat'.tr),
      ],
      body: const ParentRequestsBody(),
    );
  }
}

/// The requests card (search, status pill, load more) and, on a wide window, the chosen request in a side panel; on
/// a phone a row pushes the request's page. Has no page header, so it sits under [AdminParentRequestsPage]'s hero or
/// inside a tab of the Parent linking page. Reads the [AdminParentLinkProvider] above it.
class ParentRequestsBody extends StatefulWidget {
  const ParentRequestsBody({super.key});

  @override
  State<ParentRequestsBody> createState() => _ParentRequestsBodyState();
}

class _ParentRequestsBodyState extends State<ParentRequestsBody> {
  /// The request in the side panel; null = the first one; -1 = the panel closed.
  int? _selected;

  void _runSearch(String v) {
    final p = context.read<AdminParentLinkProvider>();
    if (p.search == v.trim()) return;
    p.search = v.trim();
    p.loadRequests();
  }

  void _open(AdminParentLinkProvider p, int id, bool side) {
    if (side) {
      setState(() => _selected = id);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(value: p, child: ParentRequestDetailPage(id: id)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminParentLinkProvider>();
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= Breakpoints.desktop;
    final table = width >= Breakpoints.mobile;
    final rows = p.items;
    int? idOf(Map<String, dynamic>? r) => (r?['id'] as num?)?.toInt();
    final sel = _selected == -1
        ? null
        : idOf(rows.where((r) => idOf(r) == _selected).firstOrNull) ?? idOf(rows.firstOrNull);

    final pill = AppTabs(
      items: [
        for (final s in _statuses)
          AppTabItem(s.isEmpty ? 'a2k_all'.tr : 'pl_status_$s'.tr,
              count: s == 'pending' && p.pendingTotal > 0 ? p.pendingTotal : null),
      ],
      index: _statuses.indexOf(p.status).clamp(0, _statuses.length - 1),
      onChanged: (i) => p.setFilter(status: _statuses[i]),
      hug: true,
    );
    final search = AppSearchField(hint: 'pl_search_hint'.tr, onChanged: _runSearch);
    final head = table
        ? Row(children: [Expanded(child: search), AppSpace.gapSm, Flexible(child: pill)])
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [search, AppSpace.gapSm, pill]);

    Widget list;
    if (p.isLoading && rows.isEmpty) {
      list = const AppListSkeleton(items: 4);
    } else if (p.hasError && rows.isEmpty) {
      list = AppErrorState(message: p.errorMessage, onRetry: p.loadRequests);
    } else if (rows.isEmpty) {
      list = AppEmpty(icon: Icons.family_restroom_rounded, title: 'pl_no_requests'.tr);
    } else {
      final headStyle = AppType.meta(context).copyWith(fontWeight: FontWeight.w700);
      list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (table)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            child: Row(children: [
              Expanded(flex: 5, child: Text('a2k_links_col_request'.tr, style: headStyle)),
              Expanded(flex: 2, child: Text('a2k_col_status'.tr, style: headStyle)),
              Expanded(flex: 2, child: Text('a2k_col_date'.tr, style: headStyle)),
            ]),
          ),
        for (final r in rows)
          _RequestRow(
            r: r,
            table: table,
            selected: side && sel != null && idOf(r) == sel,
            onTap: () => _open(p, idOf(r)!, side),
          ),
      ]);
    }
    final more = p.page < p.pages
        ? Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Center(
              child: p.loadingMore
                  ? const AppBusySpinner()
                  : TextButton(onPressed: p.loadMore, child: Text('a2k_show_more'.tr)),
            ),
          )
        : const SizedBox.shrink();
    final card = AppCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.xs), child: head),
        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs), child: list),
        more,
        AppSpace.gapSm,
      ]),
    );
    return ListView(padding: SupPage.bodyPadding(context), children: [
      if (side && sel != null)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 11, child: card),
          AppSpace.gapMd,
          Expanded(
            flex: 9,
            child: AppCard(
              padding: EdgeInsets.zero,
              child: _DetailView(key: ValueKey('link-$sel'), id: sel, onClose: () => setState(() => _selected = -1)),
            ),
          ),
        ])
      else
        card,
    ]);
  }
}

/// One request: the parent's initial, the name, "wants to link with …", the status and when.
class _RequestRow extends StatelessWidget {
  const _RequestRow({required this.r, required this.table, required this.selected, required this.onTap});

  final Map<String, dynamic> r;
  final bool table, selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final role = c.kit.role(admRole(context));
    final parent = '${r['parent_name'] ?? ''}';
    final status = '${r['status'] ?? ''}';
    final badge = AppStatusBadge(label: 'pl_status_$status'.tr, tone: _statusTone(status), dense: true);
    final when = Text(mdAgo(parseUtc(r['created_at'])), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context));
    Widget who({bool foot = false}) => Row(children: [
          AppAvatar(name: parent, size: AppTouch.min - AppSpace.xxs),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(parent.isEmpty ? '—' : parent, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
              Text('a2k_links_wants'.tr.replaceAll('{name}', '${r['student_name'] ?? ''}'),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              // a phone: the status and when under the names (no room for a column of their own)
              if (foot) ...[
                _gapXxs,
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [badge, when]),
              ],
            ]),
          ),
        ]);
    final body = table
        ? Row(children: [
            Expanded(flex: 5, child: who()),
            Expanded(flex: 2, child: Align(alignment: AlignmentDirectional.centerStart, child: badge)),
            Expanded(flex: 2, child: when),
          ])
        : who(foot: true);
    return Container(
      decoration: BoxDecoration(
        color: selected ? role.tint : null,
        border: BorderDirectional(
          top: BorderSide(color: c.divider, width: AppBorder.hairline),
          end: BorderSide(color: selected ? role.ink : c.divider.withValues(alpha: 0), width: AppBorder.focus),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min + AppSpace.md),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: body,
            ),
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
/// The request as its own page (a phone): the detail card under the top bar. Reads the [AdminParentLinkProvider]
/// above it.
class ParentRequestDetailPage extends StatelessWidget {
  const ParentRequestDetailPage({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final nav = Navigator.of(context);
    return AppAreaScope.role(
      role: admRole(context),
      child: BasePage(
        appBar: AppHeader(title: 'pl_request_details'.tr, onBack: () => nav.maybePop()),
        child: ListView(padding: SupPage.bodyPadding(context), children: [
          AppCard(padding: EdgeInsets.zero, child: _DetailView(id: id, onClose: () => nav.maybePop(), back: true)),
        ]),
      ),
    );
  }
}

/// A request's detail from the server: the head (title, status, close / back), the link band, the facts, the
/// submitted data, the documents, the verification and the decision, then Approve / Reject while it waits.
class _DetailView extends StatefulWidget {
  const _DetailView({super.key, required this.id, required this.onClose, this.back = false});

  final int id;
  final VoidCallback onClose;

  /// A pushed page: the head's button goes back instead of closing a panel.
  final bool back;

  @override
  State<_DetailView> createState() => _DetailViewState();
}

class _DetailViewState extends State<_DetailView> {
  Map<String, dynamic>? _d;
  bool _busy = false, _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final p = context.read<AdminParentLinkProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });
    final d = await p.detail(widget.id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _d = d;
      if (d == null) _error = p.errorMessage ?? 'ds_error_body'.tr;
    });
  }

  /// The note sheet of an approve / reject (its controller leaves with the sheet).
  Future<String?> _askNote(String title, String hint, {required bool required}) async {
    final ctrl = TextEditingController();
    bool tooShort = false;
    final res = await showAppSheet<String>(context, (ctx) => StatefulBuilder(builder: (ctx, set) {
          return AppSheetContent(title: title, children: [
            AppField(controller: ctrl, label: hint, maxLines: 3),
            if (tooShort)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: Text(t('اكتب السبب (3 أحرف على الأقل)', 'Write the reason (at least 3 characters)'),
                    style: AppType.meta(ctx).copyWith(color: ctx.colors.danger)),
              ),
            AppButton.primary(
              label: 'pl_confirm'.tr,
              expand: true,
              onPressed: () {
                if (required && ctrl.text.trim().length < 3) {
                  set(() => tooShort = true);
                  return;
                }
                Navigator.pop(ctx, ctrl.text.trim());
              },
            ),
          ]);
        }));
    disposeAfterRoute([ctrl]);
    return res;
  }

  Future<void> _decide(bool approve) async {
    final note = await _askNote(approve ? 'pl_approve'.tr : 'pl_reject'.tr, approve ? 'pl_note_optional'.tr : 'pl_reject_reason'.tr,
        required: !approve);
    if (note == null || !mounted) return;
    setState(() => _busy = true);
    final p = context.read<AdminParentLinkProvider>();
    final r = await p.decide(widget.id, approve: approve, note: note);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r != null) _d = r;
    });
    showAppNotice(r == null ? (p.errorMessage ?? 'ds_error_body'.tr) : 'pl_decision_saved'.tr, error: r == null);
  }

  Future<void> _openDoc(Map<String, dynamic> doc) async {
    final p = context.read<AdminParentLinkProvider>();
    final link = await p.documentLink((doc['id'] as num).toInt());
    if (link == null || !mounted) {
      showAppNotice(p.errorMessage ?? 'ds_error_body'.tr, error: true);
      return;
    }
    final url = p.absoluteUrl('${link['path']}');
    if (doc['file_type'] == 'pdf') {
      await openExternalLink(url);
      return;
    }
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(AppSpace.sm),
        child: Stack(children: [
          InteractiveViewer(
            child: Image.network(url, fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Padding(padding: const EdgeInsets.all(AppSpace.xl), child: Text('pl_file_load_failed'.tr))),
          ),
          PositionedDirectional(
              top: AppSpace.xxs,
              end: AppSpace.xxs,
              child: AppIconButton(icon: Icons.close_rounded, tooltip: t('إغلاق', 'Close'), onPressed: () => Navigator.pop(ctx))),
        ]),
      ),
    );
  }

  Widget _head() {
    final c = context.colors;
    final d = _d;
    final status = '${d?['status'] ?? ''}';
    final button = DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: c.divider, width: AppBorder.hairline),
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      child: widget.back
          ? AppIconButton(icon: Icons.arrow_back_rounded, tooltip: 'a2k_back'.tr, onPressed: widget.onClose)
          : AppIconButton(icon: Icons.close_rounded, tooltip: 'close'.tr, onPressed: widget.onClose),
    );
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.kit.well,
        border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)),
      ),
      child: Row(children: [
        if (widget.back) ...[button, AppSpace.gapSm],
        Expanded(child: Text('pl_request_details'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
        if (d != null) ...[AppSpace.gapXs, AppStatusBadge(label: 'pl_status_$status'.tr, tone: _statusTone(status), dense: true)],
        if (!widget.back) ...[AppSpace.gapSm, button],
      ]),
    );
  }

  Widget _content(Map<String, dynamic> d) {
    final parent = d['parent'] as Map? ?? {};
    final student = d['student'] as Map? ?? {};
    final answers = plList(d['answers']);
    final docs = plList(d['documents']);
    final ver = d['verification_result'];
    final pending = d['status'] == 'pending';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _LinkBand(parent: '${parent['name'] ?? d['parent_name'] ?? ''}', student: '${student['name'] ?? d['student_name'] ?? ''}'),
      AppSpace.gapMd,
      _grid([
        _Fact(label: 'a2k_links_parent_phone'.tr, value: '${parent['phone'] ?? ''}', ltr: true),
        _Fact(label: 'a2k_email'.tr, value: '${parent['email'] ?? ''}', ltr: true),
        _Fact(
          label: 'pl_student'.tr,
          value: '${student['name'] ?? ''}',
          child: student['id'] == null ? null : adminEntityCell(context, EntityKind.student, student),
        ),
        _Fact(label: 'a2k_links_method'.tr, value: 'pl_mode_${d['mode']}'.tr),
      ]),
      if (answers.isNotEmpty) ...[
        AppSpace.gapLg,
        SupCardHead('pl_answers'.tr),
        _grid([for (final a in answers) _Fact(label: plLabel(a), value: '${a['value'] ?? ''}')]),
      ],
      if (docs.isNotEmpty) ...[
        AppSpace.gapLg,
        SupCardHead('pl_documents'.tr,
            trailing: Text('a2k_links_temp_link'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
        _grid([for (final x in docs) _DocTile(doc: x, onOpen: () => _openDoc(x))]),
      ],
      if (ver is Map) ...[
        AppSpace.gapLg,
        SupCardHead('pl_verification'.tr),
        _grid([
          _Fact(label: 'pl_verified'.tr, value: ver['verified'] == true ? t('نعم', 'Yes') : t('لا', 'No')),
          _Fact(label: t('رمز استجابة الخادم', 'Server response code'), value: '${ver['http_status'] ?? '—'}'),
          if ('${ver['reason'] ?? ''}'.isNotEmpty) _Fact(label: 'pl_reason'.tr, value: '${ver['reason']}'),
        ]),
      ],
      if (!pending && d['reviewed_at'] != null) ...[
        AppSpace.gapLg,
        SupCardHead('pl_decision'.tr),
        _grid([
          _Fact(label: 'pl_by'.tr, value: '${d['reviewer_name'] ?? '—'}'),
          _Fact(label: 'pl_at'.tr, value: plDateTime(d['reviewed_at'])),
          if ('${d['decision_note'] ?? ''}'.isNotEmpty) _Fact(label: 'pl_admin_note'.tr, value: '${d['decision_note']}'),
        ]),
      ],
      AppSpace.gapMd,
      Text('${'a2k_links_sent'.tr} ${plDateTime(d['created_at'])}', style: AppType.meta(context)),
      if (pending) ...[
        AppSpace.gapLg,
        Row(children: [
          Expanded(
            child: AppButton.danger(
              label: 'pl_reject'.tr,
              icon: Icons.close_rounded,
              dangerOutline: true,
              expand: true,
              onPressed: _busy ? null : () => _decide(false),
            ),
          ),
          AppSpace.gapSm,
          Expanded(
            child: AppButton.primary(
              label: 'pl_approve'.tr,
              icon: Icons.check_rounded,
              busy: _busy,
              expand: true,
              onPressed: _busy ? null : () => _decide(true),
            ),
          ),
        ]),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _head(),
      Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: _loading
            ? const AppListSkeleton(items: 3)
            : d == null
                ? AppErrorState(message: _error, onRetry: _load)
                : _content(d),
      ),
    ]);
  }
}

/// Fact boxes two to a row (one on a narrow column), each row as tall as its tallest box.
Widget _grid(List<Widget> tiles) => LayoutBuilder(builder: (context, box) {
      final two = box.maxWidth >= AppWidth.chip * 2;
      final step = two ? 2 : 1;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < tiles.length; i += step) ...[
          if (i > 0) AppSpace.gapSm,
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: tiles[i]),
              if (two) ...[AppSpace.gapSm, Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox.shrink())],
            ]),
          ),
        ],
      ]);
    });

/// The parent and the student face to face, a dashed line between them (the request to link).
class _LinkBand extends StatelessWidget {
  const _LinkBand({required this.parent, required this.student});

  final String parent, student;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final role = c.kit.role(admRole(context));
    Widget who(String name, String label) => Flexible(
          flex: 4,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(name.isEmpty ? '—' : name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
            Text(label, maxLines: 1, style: AppType.meta(context)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: role.tint, borderRadius: BorderRadius.circular(AppRadius.cardWide)),
      child: Row(children: [
        _Initial(name: parent, fill: c.primaryFill),
        AppSpace.gapXs,
        who(parent, 'pl_parent'.tr),
        AppSpace.gapXs,
        Expanded(child: CustomPaint(size: const Size.fromHeight(AppBorder.focus), painter: _Dashes(role.ink))),
        AppSpace.gapXs,
        who(student, 'pl_student'.tr),
        AppSpace.gapXs,
        _Initial(name: student, fill: appKitTone(context, AppTone.warning).color),
      ]),
    );
  }
}

/// A person's initial in a filled circle.
class _Initial extends StatelessWidget {
  const _Initial({required this.name, required this.fill});

  final String name;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    final t = name.trim();
    return ExcludeSemantics(
      child: Container(
        width: AppTouch.min,
        height: AppTouch.min,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
        child: Text(t.isEmpty ? '?' : t.characters.first,
            style: AppType.section(context).copyWith(color: context.colors.onHero)),
      ),
    );
  }
}

class _Dashes extends CustomPainter {
  _Dashes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    const dash = AppSpace.xs, gap = AppSpace.xxs + AppSpace.xxs / 2;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(Offset(x, y), Offset((x + dash).clamp(0, size.width), y), paint);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}

/// A fact in a light box: the label over its value.
class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, this.ltr = false, this.child});

  final String label, value;
  final bool ltr;

  /// Drawn instead of the value (the student's chip that opens their page).
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        _gapXxs,
        child ??
            Text(value.isEmpty ? '—' : value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textDirection: ltr && value.isNotEmpty ? TextDirection.ltr : null,
                style: AppType.row(context).copyWith(color: c.textDark)),
      ]),
    );
  }
}

/// One attached document: its kind, the file's name and size, Open (a 5-minute signed link).
class _DocTile extends StatelessWidget {
  const _DocTile({required this.doc, required this.onOpen});

  final Map<String, dynamic> doc;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pdf = doc['file_type'] == 'pdf';
    return Material(
      color: c.kit.well,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        side: BorderSide(color: c.divider, width: AppBorder.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Icon(pdf ? Icons.picture_as_pdf_rounded : Icons.image_rounded, size: AppIconSize.lg, color: c.primary),
              const Spacer(),
              Icon(Icons.visibility_outlined, size: AppIconSize.md, color: c.textMedium),
              _gapXxs,
              Text('a2k_open'.tr, style: AppType.label(context).copyWith(color: c.textMedium)),
            ]),
            AppSpace.gapSm,
            Text(plLabel(doc), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
            Text('${doc['file_name'] ?? ''} · ${((doc['file_size'] as num?) ?? 0) ~/ 1024} KB',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
      ),
    );
  }
}

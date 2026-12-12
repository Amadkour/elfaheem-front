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
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/core/entities/entity_ref.dart' show EntityKind;
import 'package:flutter_education_app/core/course_access.dart' show parseUtc;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'admin_common.dart' show adminEntityCell, t;
import 'adm_hub.dart';
import 'adm_kit.dart';
import 'sup/sup_kit.dart' show SupPage;

AppTone _statusTone(String s) => switch (s) {
      'approved' => AppTone.success,
      'rejected' || 'failed' => AppTone.danger,
      'cancelled' => AppTone.neutral,
      _ => AppTone.warning,
    };

/// The status filter, in the pill's order ('' = all).
const _statuses = ['pending', 'approved', ''];

/// The states few requests have: under the toolbar's three dots.
const _rareStatuses = ['rejected', 'failed', 'cancelled'];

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

  /// The month's figures (optional, see adm_hub.dart).
  AdmHubData? _hub;

  @override
  void initState() {
    super.initState();
    _loadHub();
  }

  Future<void> _loadHub() async {
    final d = await AdmHubData.fetch('people');
    if (mounted && d != null) setState(() => _hub = d);
  }

  Future<void> _reload() async {
    final p = context.read<AdminParentLinkProvider>();
    await Future.wait([p.loadRequests(), p.loadCounts(), _loadHub()]);
    if (mounted) setState(() => _loadedAt = DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminParentLinkProvider>();
    final month = _hub?.figure('links_approved_month'), minutes = _hub?.figure('links_answer_minutes');
    return AdmPage(
      kicker: 'pl_requests_title'.tr,
      width: AppWidth.full,
      ride: true,
      title: 'a1_links_title'.tr,
      // redesign A1 (AdmPeople links): how many wait, as the hero's headline
      headline: p.pendingTotal > 0 ? 'a1_links_waiting'.tr.replaceAll('{n}', appNumber(p.pendingTotal)) : 'pl_requests_title'.tr,
      subtitle: 'a1_links_line'.tr,
      icon: Icons.family_restroom_rounded,
      onRefresh: p.isLoading ? null : _reload,
      updatedAt: _loadedAt,
      // the server keeps all-time totals per status; the month's and the answer time come with the hub's figures
      stats: [
        AppHeroStat(value: appNumber(p.pendingTotal), label: 'a2k_links_waiting_stat'.tr),
        if (month != null)
          AppHeroStat(value: appNumber(month), label: 'ad6_approved_month'.tr)
        else if (p.statusCounts['approved'] != null)
          AppHeroStat(value: appNumber(p.statusCounts['approved']!), label: 'a2k_links_approved_stat'.tr),
        if (p.statusCounts['rejected'] != null)
          AppHeroStat(value: appNumber(p.statusCounts['rejected']!), label: 'a2k_links_rejected_stat'.tr),
        if (minutes != null) AppHeroStat(value: admDuration(minutes), label: 'ad6_answer_time'.tr),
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
    final rows = p.items;
    int? idOf(Map<String, dynamic>? r) => (r?['id'] as num?)?.toInt();
    final sel = _selected == -1
        ? null
        : idOf(rows.where((r) => idOf(r) == _selected).firstOrNull) ?? idOf(rows.firstOrNull);

    Widget card(bool split) {
      final Widget list;
      if (p.isLoading && rows.isEmpty) {
        list = const AppListSkeleton(items: 4);
      } else if (p.hasError && rows.isEmpty) {
        list = AppErrorState(message: p.errorMessage, onRetry: p.loadRequests);
      } else if (rows.isEmpty) {
        list = AppEmpty(icon: Icons.family_restroom_rounded, title: 'pl_no_requests'.tr);
      } else {
        list = AdmTable<Map<String, dynamic>>(
          rows: rows,
          rowId: (r) => idOf(r) ?? 0,
          open: split && sel != null,
          selected: (r) => split && idOf(r) == sel,
          onTap: (r) => _open(p, idOf(r)!, split),
          columns: [
            AdmCol(
              label: 'a2k_links_col_request'.tr,
              flex: 5,
              cell: (_, r) => AdmPersonCell(
                name: '${r['parent_name'] ?? ''}'.isEmpty ? '—' : '${r['parent_name']}',
                line: 'a2k_links_wants'.tr.replaceAll('{name}', '${r['student_name'] ?? ''}'),
                seed: idOf(r) ?? 0,
                size: 36,
              ),
            ),
            AdmCol(
              label: 'a2k_col_status'.tr,
              cell: (_, r) => AppStatusBadge(label: 'pl_status_${r['status']}'.tr, tone: _statusTone('${r['status']}'), dense: true),
            ),
            AdmCol(
              label: 'a2k_links_method'.tr,
              whileOpen: false,
              cell: (_, r) => r['mode'] == null ? const SizedBox.shrink() : AppStatusBadge(label: 'pl_mode_${r['mode']}'.tr, dense: true),
            ),
            AdmCol(
              label: 'pl_documents'.tr,
              whileOpen: false,
              phone: false,
              cell: (c, r) => Text(
                (r['documents_count'] as num? ?? 0) == 0
                    ? '—'
                    : countText((r['documents_count'] as num).toInt(),
                        ar1: 'مستند واحد', ar2: 'مستندان', arFew: '{n} مستندات', arMany: '{n} مستندًا', en1: '1 document', en: '{n} documents'),
                style: AppType.row(c),
              ),
            ),
            AdmCol(
              label: 'a2k_col_date'.tr,
              cell: (c, r) => Text(mdAgo(parseUtc(r['created_at'])), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(c)),
            ),
          ],
        );
      }
      return AdmListCard(children: [
        AdmToolbar(
          search: AppSearchField(hint: 'pl_search_hint'.tr, onChanged: _runSearch),
          trailing: [
            AppTabs(
              items: [
                for (final s in _statuses)
                  AppTabItem(switch (s) {
                    '' => 'a2k_all'.tr,
                    'pending' => p.pendingTotal > 0 ? '${'ad6_waiting'.tr} ${appNumber(p.pendingTotal)}' : 'ad6_waiting'.tr,
                    _ => 'pl_status_$s'.tr,
                  }),
              ],
              index: _statuses.contains(p.status) ? _statuses.indexOf(p.status) : _statuses.length - 1,
              onChanged: (i) => p.setFilter(status: _statuses[i]),
              hug: true,
            ),
          ],
          menu: AdmTableMenu(items: [
              for (final s in _rareStatuses)
                AdmMenuItem(
                  icon: Icons.filter_alt_outlined,
                  label: 'pl_status_$s'.tr,
                  checked: p.status == s,
                  onTap: () => p.setFilter(status: p.status == s ? '' : s),
                ),
            ]),
        ),
        list,
        if (p.page < p.pages)
          Center(
            child: p.loadingMore ? const AppBusySpinner() : TextButton(onPressed: p.loadMore, child: Text('a2k_show_more'.tr)),
          ),
      ]);
    }

    return AdmSplit(
      children: (context, split) => [card(split)],
      pane: sel == null ? null : _DetailView(key: ValueKey('link-$sel'), id: sel, onClose: () => setState(() => _selected = -1)),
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
          _DetailView(id: id, onClose: () => nav.maybePop(), back: true),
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

  final _note = TextEditingController();

  /// The decision box asks for the reason of a refusal.
  bool _rejecting = false;
  bool _short = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _decide(bool approve) async {
    final note = _note.text.trim();
    if (!approve && note.length < 3) {
      setState(() => _short = true);
      return;
    }
    setState(() => _busy = true);
    final p = context.read<AdminParentLinkProvider>();
    final r = await p.decide(widget.id, approve: approve, note: note);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r != null) {
        _d = r;
        _rejecting = false;
      }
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

  List<Widget> _content(Map<String, dynamic> d) {
    final parent = d['parent'] as Map? ?? {};
    final student = d['student'] as Map? ?? {};
    final answers = plList(d['answers']);
    final docs = plList(d['documents']);
    final ver = d['verification_result'];
    final pending = d['status'] == 'pending';
    return [
      _LinkBand(parent: '${parent['name'] ?? d['parent_name'] ?? ''}', student: '${student['name'] ?? d['student_name'] ?? ''}'),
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
        AdmSecHeading(title: 'pl_answers'.tr),
        _grid([for (final a in answers) _Fact(label: plLabel(a), value: '${a['value'] ?? ''}')]),
      ],
      if (docs.isNotEmpty) ...[
        AdmSecHeading(title: 'pl_documents'.tr, note: 'a2k_links_temp_link'.tr),
        _grid([for (final x in docs) _DocTile(doc: x, onOpen: () => _openDoc(x))]),
      ],
      if (ver is Map) ...[
        AdmSecHeading(title: 'pl_verification'.tr),
        _grid([
          _Fact(label: 'pl_verified'.tr, value: ver['verified'] == true ? t('نعم', 'Yes') : t('لا', 'No')),
          _Fact(label: t('رمز استجابة الخادم', 'Server response code'), value: '${ver['http_status'] ?? '—'}'),
          if ('${ver['reason'] ?? ''}'.isNotEmpty) _Fact(label: 'pl_reason'.tr, value: '${ver['reason']}'),
        ]),
      ],
      if (!pending && d['reviewed_at'] != null) ...[
        AdmSecHeading(title: 'pl_decision'.tr),
        _grid([
          _Fact(label: 'pl_by'.tr, value: '${d['reviewer_name'] ?? '—'}'),
          _Fact(label: 'pl_at'.tr, value: plDateTime(d['reviewed_at'])),
          if ('${d['decision_note'] ?? ''}'.isNotEmpty) _Fact(label: 'pl_admin_note'.tr, value: '${d['decision_note']}'),
        ]),
      ],
      Text('${'a2k_links_sent'.tr} ${plDateTime(d['created_at'])}', style: AppType.meta(context)),
      if (pending)
        AdmDecision(children: [
          AppField(
            controller: _note,
            label: _rejecting ? 'ad6_reject_reason_parent'.tr : 'pl_note_optional'.tr,
            maxLines: _rejecting ? 3 : 1,
            errorText: _short ? 'ad6_reason_short'.tr : null,
            onChanged: (_) {
              if (_short) setState(() => _short = false);
            },
          ),
          if (_rejecting)
            Row(children: [
              Expanded(child: AppButton.hot(label: 'ad6_send_reject'.tr, expand: true, busy: _busy, onPressed: () => _decide(false))),
              AppSpace.gapXs,
              AppButton.secondary(label: 'ad6_undo'.tr, onPressed: _busy ? null : () => setState(() => _rejecting = _short = false)),
            ])
          else
            Row(children: [
              Expanded(
                child: AppButton.primary(
                  label: 'ad6_approve_link'.tr,
                  icon: Icons.check_rounded,
                  busy: _busy,
                  expand: true,
                  onPressed: _busy ? null : () => _decide(true),
                ),
              ),
              AppSpace.gapXs,
              AppButton.danger(
                label: 'pl_reject'.tr,
                icon: Icons.close_rounded,
                dangerOutline: true,
                onPressed: _busy ? null : () => setState(() => _rejecting = true),
              ),
            ]),
        ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final status = '${d?['status'] ?? ''}';
    return AdmPane(
      title: 'pl_request_details'.tr,
      tag: d == null ? null : AppStatusBadge(label: 'pl_status_$status'.tr, tone: _statusTone(status), dense: true),
      onClose: widget.back ? null : widget.onClose,
      children: [
        if (_loading)
          const AppListSkeleton(items: 3)
        else if (d == null)
          AppErrorState(message: _error, onRetry: _load)
        else
          ..._content(d),
      ],
    );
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
    Widget who(String name, String label, double room) => ConstrainedBox(
          constraints: BoxConstraints(maxWidth: room.clamp(0, AppWidth.chip * .7).toDouble()),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(name.isEmpty ? '—' : name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
            Text(label, maxLines: 1, style: AppType.meta(context)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
          colors: [role.tint, c.kit.accent(AppAccent.mint).tint],
        ),
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      child: LayoutBuilder(builder: (context, box) {
        final room = (box.maxWidth - AppTouch.min * 2 - AppSpace.xs * 4 - AppSpace.md) / 2;
        return Row(children: [
        _Initial(name: parent, fill: c.primaryFill),
        AppSpace.gapXs,
        who(parent, 'pl_parent'.tr, room),
        AppSpace.gapXs,
        Expanded(child: CustomPaint(size: const Size.fromHeight(AppBorder.focus), painter: _Dashes(role.ink))),
        AppSpace.gapXs,
        who(student, 'pl_student'.tr, room),
        AppSpace.gapXs,
        _Initial(name: student, fill: appKitTone(context, AppTone.warning).color),
      ]);
      }),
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
        child: Text(t.isEmpty ? '?' : t.withoutTitle.characters.first,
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
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        _gapXxs,
        child ??
            Text(value.isEmpty ? '—' : (ltr && value.contains('@') ? value : appDigits(value)),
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

// lib/features/admin/admin_parents_page.dart
// Admin / super admin: the parents directory (redesign AdmPeople, reference rows 027 the list, 028 one parent).
//
//   GET    /api/v1/admin/parents?search=&status=active|inactive|never&linked=&signed_in=7d|30d|90d|older&page=&size=
//          -> {items, total, page, size, pages, stats (page 1: total, active, inactive, never_signed_in,
//              linked_students, linked_parents, avg_children, pending_requests)}
//   GET    /api/v1/admin/parents/{id}   profile basics, children (stage / grade, courses, how linked), requests,
//                                       the link history, messages sent
//   POST   /api/v1/admin/parents/{id}/children {student_id}  links a student now (method `admin`, both notified)
//   DELETE /api/v1/admin/parents/{id}/children/{studentId}   ends one link
//   POST   /api/v1/admin/users {role: parent, …} · PUT /api/v1/admin/users/{id}   Add parent / Edit (the users form)
//   PUT    /api/v1/admin/users/{id} {is_active}               the danger zone (switch the account off / on)
//   GET    /api/v1/admin/users?role=student&search=           the Link a child search
//   GET    /api/v1/datacenter/parents/template · POST /api/v1/datacenter/parents/import (multipart xlsx)
//          the Excel template and the import (new accounts + links, recorded as the `import` link method)
//
// The hero says how many parents are linked to how many students, with Import Excel and Add parent; one card holds
// the search, Filters (status, linked or not, last sign-in), the Excel template, Import and the parents (the initial,
// the name and phone, the children as chips, how they were linked, the status, the last sign-in). On a wide window
// the chosen parent opens in a side panel beside the list, on a phone it is pushed as its own page; it carries
// Message, Edit and Link a child. v9: the headline counts the LINKED parents (with at least one child), the history
// carries the phone / e-mail changes (`kind: contact`, logged from the server's migration 0204 on) and the detail
// lists the messages with each teacher (`messages_by_teacher`, ParentTeacherMessages).
//
//   Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminParentsPage()));
library;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/base_provider.dart';
import 'package:flutter_education_app/core/course_access.dart' show parseUtc;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/features/messaging/chat/chat_page.dart' show openChatWith;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import '../org/org_common.dart' show openFileUrl;
import 'adm_kit.dart' show AdmPage, admRole;
import 'admin_common.dart' show showAdminSheet;
import 'admin_datacenter_page.dart' show showDataImportResult;
import 'admin_models.dart' show AdminUser;
import 'admin_parent_requests_page.dart' show AdminParentRequestsPage;
import 'admin_providers.dart' show AdminUsersProvider;
import 'admin_users_page.dart' show AdminUserFormSheet;
import 'sup/sup_kit.dart' show SupHeroButton, SupPage;
import 'sup/sup_parts_e.dart' show SupCardHead;
import 'sup/sup_parts_g.dart' show AdmAvatar, AdmPersonCell, AdmSheetHead;

List<Map<String, dynamic>> _maps(Object? v) =>
    v is List ? [for (final e in v) if (e is Map) Map<String, dynamic>.from(e)] : const [];

int _int(Object? v) => (v as num?)?.toInt() ?? 0;

/// The status filter, in the pill's order ('' = all).
const parentStatuses = ['', 'active', 'never', 'inactive'];

AppTone _statusTone(String s) => switch (s) {
      'active' => AppTone.success,
      'inactive' => AppTone.danger,
      _ => AppTone.neutral,
    };

String _statusLabel(String s) => 'a2l_par_status_$s'.tr;

/// How a link was made: easy · advanced · external · created · admin · import · direct.
String _methodLabel(String m) => 'a2l_par_method_$m'.tr;

/// The last sign-in filter, in the sheet's order ('' = any time).
const parentSignedIn = ['', '7d', '30d', '90d', 'older'];

/// The users form for a parent: Add parent / Edit post through it, and the parents directory reloads itself, so the
/// users list it would refresh is never asked for.
class _ParentFormProvider extends AdminUsersProvider {
  _ParentFormProvider() : super('parent');

  @override
  Future<void> refresh() async {}
}

/// Opens the users form for a parent: a new account ([existing] null) or the parent's edit. Resolves when it closes.
Future<void> openParentForm(BuildContext context, {Map<String, dynamic>? existing}) async {
  final p = _ParentFormProvider();
  final user = existing == null
      ? null
      : AdminUser({
          'id': existing['id'],
          'name': existing['name'],
          'gmail': existing['email'],
          'phone': existing['phone'],
          'username': existing['username'],
          'role': 'parent',
        });
  await showAdminSheet<void>(context, mode: AppSheetMode.side, (ctx) => AdminUserFormSheet(provider: p, existing: user));
  p.dispose();
}

// ═════════════════════════════════════════════════════════════════════════════
/// The directory's state: the page of parents, the filters and the hero's figures.
class AdminParentsProvider extends BaseProvider {
  AdminParentsProvider({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  static const base = '/api/v1/admin/parents';

  List<Map<String, dynamic>> items = [];
  Map<String, dynamic>? stats;
  String search = '';
  String status = '';

  /// Linked to a child (true), not linked (false), either (null).
  bool? linked;

  /// The last sign-in range (`7d` · `30d` · `90d` · `older`, '' = any time).
  String signedIn = '';
  int page = 1, pages = 1, total = 0;

  /// The filters on (the Filters button's count).
  int get filterCount => (status.isEmpty ? 0 : 1) + (linked == null ? 0 : 1) + (signedIn.isEmpty ? 0 : 1);
  bool loadingMore = false;

  Future<void> load({bool reset = true}) async {
    if (reset) page = 1;
    final r = await run(
      () => _api.get(base, queryParams: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (status.isNotEmpty) 'status': status,
        if (linked != null) 'linked': linked,
        if (signedIn.isNotEmpty) 'signed_in': signedIn,
        'page': page,
        'size': 20,
      }),
      makLoading: reset,
    );
    if (r is! Map) return;
    final list = _maps(r['items']);
    items = reset ? list : [...items, ...list];
    pages = _int(r['pages']).clamp(1, 1 << 20);
    total = _int(r['total']);
    // the figures come with page 1 only, and stay what they were while a filter is on
    final s = r['stats'];
    if (s is Map && (search.isEmpty && filterCount == 0 || stats == null)) stats = Map<String, dynamic>.from(s);
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (loadingMore || page >= pages) return;
    loadingMore = true;
    page++;
    notifyListeners();
    await load(reset: false);
    loadingMore = false;
    notifyListeners();
  }

  void setStatus(String s) {
    if (status == s) return;
    status = s;
    load();
  }

  /// The Filters sheet's answer: every filter at once, one reload.
  void setFilters({required String status, required bool? linked, required String signedIn}) {
    if (this.status == status && this.linked == linked && this.signedIn == signedIn) return;
    this.status = status;
    this.linked = linked;
    this.signedIn = signedIn;
    load();
  }

  /// Links a student to the parent now; null on success, else the error's text.
  Future<String?> linkChild(int parentId, int studentId) async {
    try {
      await _api.post('$base/$parentId/children', body: {'student_id': studentId});
      load();
      return null;
    } catch (e) {
      return ApiException.from(e).message;
    }
  }

  /// Students for the Link a child search (the admin users list), at most eight.
  Future<List<Map<String, dynamic>>> searchStudents(String text) async {
    final r = await _api.get('/api/v1/admin/users', queryParams: {'role': 'student', 'search': text.trim(), 'size': 8});
    return r is Map ? _maps(r['items']) : const [];
  }

  /// The Excel template's download link (the data center's parents template).
  Future<String?> templateUrl() async {
    final r = await _api.get('/api/v1/datacenter/parents/template');
    return r is Map && r['url'] != null ? '${r['url']}' : null;
  }

  /// Uploads a filled template: new parent accounts and their links. The server's answer (created, linked, errors,
  /// credentials).
  Future<Map<String, dynamic>?> importFile(PlatformFile f) async {
    final r = await _api.postMultipart('/api/v1/datacenter/parents/import',
        fields: const {}, fileField: 'file', fileName: f.name, filePath: kIsWeb ? null : f.path, fileBytes: kIsWeb ? await f.readAsBytes() : null);
    load();
    return r is Map ? Map<String, dynamic>.from(r) : null;
  }

  Future<Map<String, dynamic>?> detail(int id) async {
    try {
      final r = await _api.get('$base/$id');
      return r is Map ? Map<String, dynamic>.from(r) : null;
    } catch (e) {
      setError(ApiException.from(e).message);
      return null;
    }
  }

  /// Ends one link; null on success, else the error's text.
  Future<String?> unlink(int parentId, int studentId) async {
    try {
      await _api.delete('$base/$parentId/children/$studentId');
      load();
      return null;
    } catch (e) {
      return ApiException.from(e).message;
    }
  }

  /// Switches the account off / on; null on success, else the error's text.
  Future<String?> setActive(int parentId, bool active) async {
    try {
      await _api.put('/api/v1/admin/users/$parentId', body: {'is_active': active});
      load();
      return null;
    } catch (e) {
      return ApiException.from(e).message;
    }
  }
}

// ═════════════════════════════════════════════════════════════════════════════
class AdminParentsPage extends StatelessWidget {
  const AdminParentsPage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => AdminParentsProvider()..load(),
        child: const _Page(),
      );
}

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  DateTime? _loadedAt;
  bool _importing = false;

  Future<void> _add() async {
    await openParentForm(context);
    if (mounted) context.read<AdminParentsProvider>().load();
  }

  Future<void> _import() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      await importParentsExcel(context);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _reload() async {
    await context.read<AdminParentsProvider>().load();
    if (mounted) setState(() => _loadedAt = DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminParentsProvider>();
    final s = p.stats;
    // the reference's headline: the parents LINKED to a child (an older server without the figure: every parent)
    final parents = s?['linked_parents'] is num ? _int(s?['linked_parents']) : _int(s?['total']);
    final students = _int(s?['linked_students']), pending = _int(s?['pending_requests']);
    final avg = (s?['avg_children'] as num?)?.toDouble() ?? 0;
    final headline = s == null
        ? 'a2l_par_title'.tr
        : countText(parents,
                ar1: 'ولي أمر واحد',
                ar2: 'ولِيّا أمر',
                arFew: '{n} أولياء أمور',
                arMany: '{n} ولي أمر',
                en1: 'One parent',
                en: '{n} parents') +
            (students > 0
                ? ' ${'a2l_par_head_linked'.tr.replaceAll('{n}', countText(students, ar1: 'طالب واحد', ar2: 'طالبين', arFew: '{n} طلاب', arMany: '{n} طالب', en1: 'one student', en: '{n} students'))}'
                : '');
    return AdmPage(
      kicker: 'a2l_par_title'.tr,
      width: AppWidth.wide,
      title: 'a2l_par_title'.tr,
      headline: headline,
      subtitle: 'a2l_par_line'.tr,
      helpPageId: 'admin.parents',
      onRefresh: p.isLoading ? null : _reload,
      updatedAt: _loadedAt,
      actions: [
        SupHeroButton(
          label: pending > 0 ? '${'a2l_par_requests'.tr} · $pending' : 'a2l_par_requests'.tr,
          icon: Icons.link_rounded,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminParentRequestsPage())),
        ),
        // a phone has room for two hero buttons: Import stays in the card's toolbar there
        if (MediaQuery.sizeOf(context).width >= Breakpoints.mobile)
          SupHeroButton(
            label: 'a2l_par_import_excel'.tr,
            icon: Icons.upload_rounded,
            busy: _importing,
            onTap: _import,
          ),
        AppButton.hot(
          key: const ValueKey('parents_add'),
          label: 'a2l_par_add'.tr,
          icon: Icons.add_rounded,
          onPressed: _add,
        ),
      ],
      stats: s == null
          ? const []
          : [
              AppHeroStat(value: '${_int(s['active'])}', label: 'a2l_par_stat_active'.tr),
              AppHeroStat(value: '${_int(s['never_signed_in'])}', label: 'a2l_par_stat_never'.tr),
              AppHeroStat(value: avg.toStringAsFixed(1), label: 'a2l_par_stat_avg'.tr),
              AppHeroStat(value: '$pending', label: 'a2l_par_stat_requests'.tr),
            ],
      body: const AdminParentsBody(),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
/// The parents card (search, status pill, show more) and, on a wide window, the chosen parent in a side panel; on
/// a phone a row pushes the parent's page. Reads the [AdminParentsProvider] above it.
class AdminParentsBody extends StatefulWidget {
  const AdminParentsBody({super.key});

  @override
  State<AdminParentsBody> createState() => _AdminParentsBodyState();
}

class _AdminParentsBodyState extends State<AdminParentsBody> {
  /// The parent in the side panel; null = the panel closed (the list at full width, the reference's 027).
  int? _selected;

  void _runSearch(String v) {
    final p = context.read<AdminParentsProvider>();
    if (p.search == v.trim()) return;
    p.search = v.trim();
    p.load();
  }

  void _open(AdminParentsProvider p, int id, bool side) {
    if (side) {
      setState(() => _selected = id);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(value: p, child: AdminParentDetailPage(id: id)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminParentsProvider>();
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= Breakpoints.desktop;
    final table = width >= Breakpoints.mobile;
    final rows = p.items;
    int? idOf(Map<String, dynamic>? r) => (r?['id'] as num?)?.toInt();
    final sel = side ? idOf(rows.where((r) => idOf(r) == _selected).firstOrNull) : null;
    // the side panel leaves the list too narrow for the link and last sign-in columns
    final full = table && sel == null;

    final n = p.filterCount;
    final tools = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      AppButton.secondary(
        key: const ValueKey('parents_filters'),
        label: n > 0 ? '${'a2l_par_filters'.tr} ($n)' : 'a2l_par_filters'.tr,
        icon: Icons.filter_alt_outlined,
        size: AppButtonSize.sm,
        onPressed: () => showParentFilters(context, p),
      ),
      AppButton.secondary(
        key: const ValueKey('parents_template'),
        label: 'a2l_par_template'.tr,
        icon: Icons.description_outlined,
        size: AppButtonSize.sm,
        onPressed: () => downloadParentsTemplate(p),
      ),
      AppButton.secondary(
        key: const ValueKey('parents_import'),
        label: 'a2l_par_import'.tr,
        icon: Icons.upload_rounded,
        size: AppButtonSize.sm,
        onPressed: () => importParentsExcel(context),
      ),
    ]);
    final search = AppSearchField(hint: 'a2l_par_search'.tr, onChanged: _runSearch);
    final head = full
        ? Row(children: [Expanded(child: search), AppSpace.gapSm, tools])
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            search,
            AppSpace.gapSm,
            Align(alignment: AlignmentDirectional.centerStart, child: tools),
          ]);

    Widget list;
    if (p.isLoading && rows.isEmpty) {
      list = const AppListSkeleton(items: 5);
    } else if (p.hasError && rows.isEmpty) {
      list = AppErrorState(message: p.errorMessage, onRetry: p.load);
    } else if (rows.isEmpty) {
      list = AppEmpty(
        icon: Icons.family_restroom_rounded,
        title: p.search.isEmpty && p.filterCount == 0 ? 'a2l_par_empty'.tr : 'a2l_par_no_match'.tr,
      );
    } else {
      final headStyle = AppType.meta(context).copyWith(fontWeight: FontWeight.w700);
      list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (table)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            child: Row(children: [
              Expanded(flex: 4, child: Text('a2l_par_col_parent'.tr, style: headStyle)),
              Expanded(flex: 4, child: Text('a2l_par_col_children'.tr, style: headStyle)),
              if (full) Expanded(flex: 2, child: Text('a2l_par_col_link'.tr, style: headStyle)),
              Expanded(flex: 2, child: Text('a2k_col_status'.tr, style: headStyle)),
              if (full) Expanded(flex: 2, child: Text('a2l_par_col_login'.tr, style: headStyle)),
            ]),
          ),
        for (final r in rows)
          ParentRow(
            r: r,
            table: table,
            full: full,
            selected: side && sel != null && idOf(r) == sel,
            onTap: () => _open(p, idOf(r)!, side),
          ),
      ]);
    }
    final more = p.page < p.pages
        ? Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Center(
              child: p.loadingMore ? const AppBusySpinner() : TextButton(onPressed: p.loadMore, child: Text('a2k_show_more'.tr)),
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
              child: ParentDetailView(key: ValueKey('parent-$sel'), id: sel, onClose: () => setState(() => _selected = null)),
            ),
          ),
        ])
      else
        card,
    ]);
  }
}

/// A child's name as a soft pill (the list's children column).
class _KidChip extends StatelessWidget {
  const _KidChip(this.name, {this.onTint = false});

  final String name;

  /// The row is selected (drawn on the role tint): the chip takes the card's surface so it stays visible.
  final bool onTint;

  @override
  Widget build(BuildContext context) {
    final role = context.colors.kit.role(admRole(context));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(color: onTint ? context.colors.surface : role.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: role.ink, fontWeight: FontWeight.w600)),
    );
  }
}

/// One parent: the initial, the name and phone, the children as chips, how they were linked, the status, when they
/// last signed in. Plain values in, so the layout harness can draw it alone.
class ParentRow extends StatelessWidget {
  const ParentRow({super.key, required this.r, required this.table, this.full = true, this.selected = false, this.onTap});

  final Map<String, dynamic> r;
  final bool table, full, selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final role = c.kit.role(admRole(context));
    final name = '${r['name'] ?? ''}';
    final phone = '${r['phone'] ?? ''}';
    final email = '${r['email'] ?? ''}';
    final status = '${r['status'] ?? 'active'}';
    final kids = _maps(r['children']);
    final methods = [for (final m in (r['link_methods'] as List? ?? const [])) '$m'];
    final badge = AppStatusBadge(label: _statusLabel(status), tone: _statusTone(status), dense: true);
    final chips = kids.isEmpty
        ? Text('a2l_par_no_children'.tr, style: AppType.meta(context))
        : Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [for (final k in kids) _KidChip('${k['name'] ?? ''}', onTint: selected)]);
    final who = AdmPersonCell(
      name: name.isEmpty ? '—' : name,
      line: phone.isNotEmpty ? phone : email,
      url: r['image_url'] as String?,
      seed: _int(r['id']),
      lineLtr: true,
    );
    final method = methods.isEmpty
        ? Text('—', style: AppType.meta(context))
        : Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppStatusBadge(label: _methodLabel(methods.first), tone: AppTone.neutral, dense: true),
          );
    final login = parseUtc(r['last_login']);
    final body = table
        ? Row(children: [
            Expanded(flex: 4, child: who),
            AppSpace.gapXs,
            Expanded(flex: 4, child: chips),
            if (full) Expanded(flex: 2, child: method),
            Expanded(flex: 2, child: Align(alignment: AlignmentDirectional.centerStart, child: badge)),
            if (full)
              Expanded(
                flex: 2,
                child: Text(login == null ? '—' : mdAgo(login), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ),
          ])
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            who,
            AppSpace.gapXs,
            Padding(
              padding: const EdgeInsetsDirectional.only(start: AppDashSize.ringSm + AppSpace.sm),
              child: Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                for (final k in kids) _KidChip('${k['name'] ?? ''}'),
                if (kids.isEmpty) Text('a2l_par_no_children'.tr, style: AppType.meta(context)),
                badge,
              ]),
            ),
          ]);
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
            child: Padding(padding: const EdgeInsets.all(AppSpace.sm), child: body),
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
/// One parent as its own page (a phone): the detail card under the top bar. Reads the [AdminParentsProvider] above.
class AdminParentDetailPage extends StatelessWidget {
  const AdminParentDetailPage({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final nav = Navigator.of(context);
    return AppAreaScope.role(
      role: admRole(context),
      child: BasePage(
        appBar: AppHeader(title: 'a2l_par_one'.tr, onBack: () => nav.maybePop()),
        child: ListView(padding: SupPage.bodyPadding(context), children: [
          AppCard(padding: EdgeInsets.zero, child: ParentDetailView(id: id, onClose: () => nav.maybePop(), back: true)),
        ]),
      ),
    );
  }
}

/// A parent's detail from the server: the head, Message, the linked children (unlink), the facts, the link history
/// and the danger zone (switch the account off / on).
class ParentDetailView extends StatefulWidget {
  const ParentDetailView({super.key, required this.id, required this.onClose, this.back = false});

  final int id;
  final VoidCallback onClose;

  /// A pushed page: the head's button goes back instead of closing a panel.
  final bool back;

  @override
  State<ParentDetailView> createState() => _ParentDetailViewState();
}

class _ParentDetailViewState extends State<ParentDetailView> {
  Map<String, dynamic>? _d;
  bool _loading = true, _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final p = context.read<AdminParentsProvider>();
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

  Future<void> _unlink(Map<String, dynamic> kid) async {
    final ok = await appConfirm(context,
        message: 'a2l_par_unlink_q'.tr.replaceAll('{child}', '${kid['name'] ?? ''}').replaceAll('{parent}', '${_d?['name'] ?? ''}'),
        danger: true,
        confirmLabel: 'a2l_par_unlink'.tr);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final err = await context.read<AdminParentsProvider>().unlink(widget.id, _int(kid['id']));
    if (!mounted) return;
    setState(() => _busy = false);
    showAppNotice(err ?? 'a2l_par_unlinked'.tr, error: err != null);
    if (err == null) _load();
  }

  Future<void> _toggleActive(bool active) async {
    final ok = await appConfirm(context,
        message: (active ? 'a2l_par_on_q' : 'a2l_par_off_q').tr.replaceAll('{name}', '${_d?['name'] ?? ''}'),
        danger: !active,
        confirmLabel: (active ? 'a2l_par_on' : 'a2l_par_off').tr);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final err = await context.read<AdminParentsProvider>().setActive(widget.id, active);
    if (!mounted) return;
    setState(() => _busy = false);
    showAppNotice(err ?? 'a2_saved'.tr, error: err != null);
    if (err == null) _load();
  }

  Future<void> _edit() async {
    final d = _d;
    if (d == null) return;
    await openParentForm(context, existing: {...d, 'id': widget.id});
    if (!mounted) return;
    context.read<AdminParentsProvider>().load();
    _load();
  }

  Future<void> _linkChild() async {
    final p = context.read<AdminParentsProvider>();
    final linkedIds = {for (final k in _maps(_d?['children'])) _int(k['id'])};
    final kid = await showAdminSheet<Map<String, dynamic>>(
      context,
      mode: AppSheetMode.side,
      (ctx) => ChangeNotifierProvider.value(value: p, child: LinkChildSheet(parentName: '${_d?['name'] ?? ''}', linkedIds: linkedIds)),
    );
    if (kid == null || !mounted) return;
    setState(() => _busy = true);
    final err = await p.linkChild(widget.id, _int(kid['id']));
    if (!mounted) return;
    setState(() => _busy = false);
    showAppNotice(err ?? 'a2l_par_link_done'.tr.replaceAll('{child}', '${kid['name'] ?? ''}'), error: err != null);
    if (err == null) _load();
  }

  Widget _head() {
    final c = context.colors;
    final d = _d;
    final name = '${d?['name'] ?? ''}';
    final phone = '${d?['phone'] ?? ''}';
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
        if (d != null) ...[AdmAvatar(name: name, url: d['image_url'] as String?, seed: widget.id, size: widget.back ? AppDashSize.ringSm : AppDashSize.avatarSm), AppSpace.gapSm],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(d == null ? 'a2l_par_one'.tr : name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
            if (d != null)
              Row(children: [
                if (phone.isNotEmpty) ...[
                  Flexible(
                    child: Text(phone,
                        maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: AppType.meta(context)),
                  ),
                  Text(AppConfig.lang == 'ar' ? '، ' : ', ', style: AppType.meta(context)),
                ],
                Flexible(child: Text('a2l_par_role'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
              ]),
          ]),
        ),
        if (!widget.back) ...[AppSpace.gapSm, button],
      ]),
    );
  }

  String _kidLine(Map<String, dynamic> k) {
    final ar = AppConfig.lang == 'ar';
    final grade = '${(ar ? k['grade_ar'] : k['grade_en']) ?? (ar ? k['stage_ar'] : k['stage_en']) ?? ''}';
    final n = _int(k['courses_count']);
    return [
      if (grade.isNotEmpty) grade,
      countText(n, ar1: 'دورة واحدة', ar2: 'دورتين', arFew: '{n} دورات', arMany: '{n} دورة', en1: '1 course', en: '{n} courses'),
      _methodLabel('${k['method'] ?? 'direct'}'),
    ].join(ar ? '، ' : ', ');
  }

  String _historyLine(Map<String, dynamic> h) {
    final kind = '${h['kind'] ?? ''}';
    if (kind == 'contact') return parentContactLine('${h['field'] ?? ''}', '${h['change'] ?? ''}');
    final method = _methodLabel('${h['method'] ?? 'direct'}');
    return 'a2l_par_h_$kind'.tr.replaceAll('{child}', '${h['student_name'] ?? ''}').replaceAll('{method}', method);
  }

  Widget _content(Map<String, dynamic> d) {
    final c = context.colors;
    final kids = _maps(d['children']);
    final history = _maps(d['history']);
    final byTeacher = _maps(d['messages_by_teacher']);
    final active = d['is_active'] != false;
    final joined = parseUtc(d['created_at']);
    final login = parseUtc(d['last_login']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppButton.primary(
          label: 'a2l_par_message'.tr,
          icon: Icons.send_rounded,
          onPressed: () => openChatWith(context, peerId: widget.id),
        ),
        AppButton.secondary(
          key: const ValueKey('parent_edit'),
          label: 'a2l_par_edit'.tr,
          icon: Icons.edit_outlined,
          onPressed: _busy ? null : _edit,
        ),
        AppButton.secondary(
          key: const ValueKey('parent_link_child'),
          label: 'a2l_par_link_child'.tr,
          icon: Icons.add_rounded,
          onPressed: _busy || d['is_active'] == false ? null : _linkChild,
        ),
      ]),
      AppSpace.gapLg,
      SupCardHead('a2l_par_children'.tr,
          trailing: kids.isEmpty ? null : Text(countText(kids.length, ar1: 'ابن واحد', ar2: 'ابنين', arFew: '{n} أبناء', arMany: '{n} ابن', en1: '1 child', en: '{n} children'),
              style: AppType.meta(context))),
      if (kids.isEmpty)
        Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.sm), child: Text('a2l_par_no_children_long'.tr, style: AppType.meta(context)))
      else
        for (var i = 0; i < kids.length; i++) ...[
          if (i > 0) AppSpace.gapSm,
          ChildLinkTile(
            name: '${kids[i]['name'] ?? ''}',
            line: _kidLine(kids[i]),
            seed: _int(kids[i]['id']),
            url: kids[i]['image_url'] as String?,
            onUnlink: _busy ? null : () => _unlink(kids[i]),
          ),
        ],
      AppSpace.gapLg,
      _grid([
        _Fact(label: 'a2k_email'.tr, value: '${d['email'] ?? ''}', ltr: true),
        _Fact(label: 'a2l_par_joined'.tr, value: joined == null ? '' : AppTime.date(joined)),
        _Fact(label: 'a2l_par_col_login'.tr, value: login == null ? 'a2l_par_status_never'.tr : mdAgo(login)),
        // the reference's "messages with teachers" when the server counts them per teacher (v9), else the sent ones
        if (d['messages_by_teacher'] is List)
          _Fact(label: 'v9_par_msgs_teachers'.tr, value: '${byTeacher.fold<int>(0, (n, m) => n + _int(m['total']))}')
        else
          _Fact(label: 'a2l_par_messages'.tr, value: '${_int(d['messages_sent'])}'),
      ]),
      if (byTeacher.isNotEmpty) ...[
        AppSpace.gapLg,
        SupCardHead('v9_par_msgs_teachers'.tr),
        ParentTeacherMessages(items: [
          for (final m in byTeacher)
            (
              id: _int(m['teacher_id']),
              name: '${m['name'] ?? ''}',
              url: m['image_url'] as String?,
              total: _int(m['total']),
              sent: _int(m['sent']),
              lastAt: parseUtc(m['last_at']),
            ),
        ]),
      ],
      if (history.isNotEmpty) ...[
        AppSpace.gapLg,
        SupCardHead('a2l_par_history'.tr),
        for (var i = 0; i < history.length; i++)
          _HistoryLine(
            text: _historyLine(history[i]),
            at: parseUtc(history[i]['at']),
            icon: '${history[i]['kind']}' == 'contact' ? Icons.contact_phone_outlined : Icons.link_rounded,
            tone: switch ('${history[i]['kind']}') {
              'contact' => AppTone.info,
              'rejected' => AppTone.danger,
              'requested' => AppTone.warning,
              _ => AppTone.success,
            },
            first: i == 0,
          ),
      ],
      AppSpace.gapLg,
      Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          color: appKitTone(context, AppTone.danger).tint,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.danger.withValues(alpha: .35), width: AppBorder.hairline),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('a2l_par_danger'.tr, style: AppType.row(context).copyWith(color: c.danger, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.xxs),
          Text(active ? 'a2l_par_off_line'.tr : 'a2l_par_on_line'.tr, style: AppType.meta(context)),
          AppSpace.gapSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: active
                ? AppButton.danger(
                    label: 'a2l_par_off'.tr,
                    icon: Icons.block_rounded,
                    dangerOutline: true,
                    onPressed: _busy ? null : () => _toggleActive(false),
                  )
                : AppButton.secondary(
                    label: 'a2l_par_on'.tr,
                    icon: Icons.check_circle_outline_rounded,
                    onPressed: _busy ? null : () => _toggleActive(true),
                  ),
          ),
        ]),
      ),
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

/// A linked child: the initial, the name, "grade, N courses, how linked", the Linked badge and × (unlink).
class ChildLinkTile extends StatelessWidget {
  const ChildLinkTile({super.key, required this.name, required this.line, this.seed = 0, this.url, this.onUnlink});

  final String name, line;
  final int seed;
  final String? url;
  final VoidCallback? onUnlink;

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
      child: Row(children: [
        Expanded(child: AdmPersonCell(name: name.isEmpty ? '—' : name, line: line, url: url, seed: seed)),
        AppSpace.gapXs,
        AppStatusBadge(label: 'a2l_par_linked'.tr, tone: AppTone.success, dense: true),
        AppSpace.gapXs,
        DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(color: c.divider, width: AppBorder.hairline),
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: AppIconButton(icon: Icons.close_rounded, tooltip: 'a2l_par_unlink'.tr, onPressed: onUnlink),
        ),
      ]),
    );
  }
}

/// One line of the link history: a tinted link glyph, the sentence, the date; a dashed rule between lines.
class _HistoryLine extends StatelessWidget {
  const _HistoryLine({required this.text, required this.at, required this.tone, required this.first, this.icon = Icons.link_rounded});

  final String text;
  final DateTime? at;
  final AppTone tone;
  final bool first;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = appKitTone(context, tone);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      decoration: BoxDecoration(
        border: first ? null : Border(top: BorderSide(color: c.divider, width: AppBorder.hairline)),
      ),
      child: Row(children: [
        Container(
          width: AppTouch.min - AppSpace.xxs,
          height: AppTouch.min - AppSpace.xxs,
          decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
          child: Icon(icon, size: AppIconSize.md, color: t.color),
        ),
        AppSpace.gapSm,
        Expanded(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w500))),
        AppSpace.gapSm,
        Text(at == null ? '' : AppTime.date(at!, pattern: 'd MMM'), style: AppType.meta(context)),
      ]),
    );
  }
}

/// A phone / e-mail change in the history (v9): "Changed the phone number", "Added an e-mail", …
String parentContactLine(String field, String change) {
  final f = field == 'email' ? 'email' : 'phone';
  final c = const {'added', 'removed'}.contains(change) ? change : 'changed';
  return 'v9_par_h_${f}_$c'.tr;
}

/// One teacher the parent talks to (v9 `messages_by_teacher`).
typedef ParentTeacherMessage = ({int id, String name, String? url, int total, int sent, DateTime? lastAt});

/// The parent's messages per teacher: the teacher, when they last wrote, and how many messages (both ways).
class ParentTeacherMessages extends StatelessWidget {
  const ParentTeacherMessages({super.key, required this.items});

  final List<ParentTeacherMessage> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < items.length; i++)
        Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          decoration: BoxDecoration(
            border: i == 0 ? null : Border(top: BorderSide(color: c.divider, width: AppBorder.hairline)),
          ),
          child: Row(children: [
            Expanded(
              child: AdmPersonCell(
                name: items[i].name,
                url: items[i].url,
                seed: items[i].id,
                line: items[i].lastAt == null ? null : '${'v9_par_last_msg'.tr} ${mdAgo(items[i].lastAt!)}',
              ),
            ),
            AppSpace.gapSm,
            Text(
              countText(items[i].total,
                  ar1: 'رسالة واحدة', ar2: 'رسالتين', arFew: '{n} رسائل', arMany: '{n} رسالة', en1: '1 message', en: '{n} messages'),
              style: AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600),
            ),
          ]),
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

/// A fact in a light box: the label over its value.
class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, this.ltr = false});

  final String label, value;
  final bool ltr;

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
        const SizedBox(height: AppSpace.xxs),
        Text(value.isEmpty ? '—' : value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textDirection: ltr && value.isNotEmpty ? TextDirection.ltr : null,
            style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Excel: the template and the import (the data center's parents pipeline)
// ═════════════════════════════════════════════════════════════════════════════

/// Opens the Excel template (one row per parent and child: parent_name, parent_email, parent_phone, student_email).
Future<void> downloadParentsTemplate(AdminParentsProvider p) async {
  try {
    final url = await p.templateUrl();
    if (url != null) await openFileUrl(url);
  } catch (e) {
    showAppNotice(ApiException.from(e).message, error: true);
  }
}

/// Picks a filled template, uploads it and shows what was created and linked (with the new accounts' passwords,
/// once). Reads the [AdminParentsProvider] above [context].
Future<void> importParentsExcel(BuildContext context) async {
  final p = context.read<AdminParentsProvider>();
  final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['xlsx']);
  if (f == null || !context.mounted) return;
  try {
    final r = await p.importFile(f);
    if (r != null && context.mounted) await showDataImportResult(context, r);
  } catch (e) {
    showAppNotice(ApiException.from(e).message, error: true);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Filters
// ═════════════════════════════════════════════════════════════════════════════

/// The Filters sheet: status, linked or not, last sign-in; Apply reloads once.
Future<void> showParentFilters(BuildContext context, AdminParentsProvider p) => showAdminSheet<void>(
      context,
      mode: AppSheetMode.side,
      (ctx) => ParentFiltersSheet(
        status: p.status,
        linked: p.linked,
        signedIn: p.signedIn,
        onApply: (status, linked, signedIn) => p.setFilters(status: status, linked: linked, signedIn: signedIn),
      ),
    );

/// The sheet's body from plain values (the layout harness pumps it).
class ParentFiltersSheet extends StatefulWidget {
  const ParentFiltersSheet({super.key, required this.status, required this.linked, required this.signedIn, required this.onApply});

  final String status, signedIn;
  final bool? linked;
  final void Function(String status, bool? linked, String signedIn) onApply;

  @override
  State<ParentFiltersSheet> createState() => _ParentFiltersSheetState();
}

class _ParentFiltersSheetState extends State<ParentFiltersSheet> {
  late String _status = widget.status, _signedIn = widget.signedIn;
  late bool? _linked = widget.linked;

  Widget _group(String title, List<Widget> chips) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
          AppSpace.gapXs,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: chips),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdmSheetHead(icon: Icons.filter_alt_outlined, title: 'a2l_par_filters'.tr),
      Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            _group('a2k_col_status'.tr, [
              for (final s in parentStatuses)
                AppChip(
                  label: s.isEmpty ? 'a2k_all'.tr : _statusLabel(s),
                  selected: _status == s,
                  onTap: () => setState(() => _status = s),
                ),
            ]),
            _group('a2l_par_f_link'.tr, [
              for (final (v, k) in const [(null, 'a2k_all'), (true, 'a2l_par_f_linked'), (false, 'a2l_par_f_unlinked')])
                AppChip(label: k.tr, selected: _linked == v, onTap: () => setState(() => _linked = v)),
            ]),
            _group('a2l_par_col_login'.tr, [
              for (final s in parentSignedIn)
                AppChip(
                  label: 'a2l_par_f_login_${s.isEmpty ? 'any' : s}'.tr,
                  selected: _signedIn == s,
                  onTap: () => setState(() => _signedIn = s),
                ),
            ]),
          ]),
        ),
      ),
      DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Row(children: [
            Expanded(
              child: AppButton.primary(
                key: const ValueKey('parents_filters_apply'),
                label: 'a2l_par_f_apply'.tr,
                expand: true,
                onPressed: () {
                  widget.onApply(_status, _linked, _signedIn);
                  Navigator.of(context).maybePop();
                },
              ),
            ),
            AppSpace.gapSm,
            AppButton.secondary(
              label: 'a2l_par_f_clear'.tr,
              onPressed: () => setState(() {
                _status = '';
                _linked = null;
                _signedIn = '';
              }),
            ),
          ]),
        ),
      ),
    ]);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Link a child
// ═════════════════════════════════════════════════════════════════════════════

/// Search a student and pick one: the sheet pops with the student's row after "Link". Reads the
/// [AdminParentsProvider] above it.
class LinkChildSheet extends StatefulWidget {
  const LinkChildSheet({super.key, required this.parentName, this.linkedIds = const {}});

  final String parentName;

  /// Students already linked to this parent (shown, not pickable).
  final Set<int> linkedIds;

  @override
  State<LinkChildSheet> createState() => _LinkChildSheetState();
}

class _LinkChildSheetState extends State<LinkChildSheet> {
  List<Map<String, dynamic>> _rows = const [];
  bool _loading = false;
  String _text = '';
  String? _error;
  int _gen = 0;

  Future<void> _search(String v) async {
    final text = v.trim();
    final gen = ++_gen;
    setState(() {
      _text = text;
      _error = null;
      _loading = text.isNotEmpty;
      if (text.isEmpty) _rows = const [];
    });
    if (text.isEmpty) return;
    try {
      final rows = await context.read<AdminParentsProvider>().searchStudents(text);
      if (!mounted || gen != _gen) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      setState(() {
        _loading = false;
        _error = ApiException.from(e).message;
      });
    }
  }

  Future<void> _pick(Map<String, dynamic> r) async {
    final ok = await appConfirm(context,
        message: 'a2l_par_link_q'.tr.replaceAll('{child}', '${r['name'] ?? ''}').replaceAll('{parent}', widget.parentName),
        confirmLabel: 'a2l_par_link_child'.tr);
    if (ok && mounted) Navigator.of(context).pop(r);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget body;
    if (_text.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
        child: Text('a2l_par_link_hint'.tr, style: AppType.meta(context)),
      );
    } else if (_loading) {
      body = const AppListSkeleton(items: 3);
    } else if (_error != null) {
      body = AppErrorState(message: _error, onRetry: () => _search(_text));
    } else if (_rows.isEmpty) {
      body = AppEmpty(icon: Icons.person_search_rounded, title: 'a2l_par_link_none'.tr);
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final r in _rows) LinkChildRow(r: r, linked: widget.linkedIds.contains(_int(r['id'])), onTap: () => _pick(r)),
      ]);
    }
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdmSheetHead(icon: Icons.link_rounded, title: 'a2l_par_link_child'.tr),
      Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text('a2l_par_link_line'.tr.replaceAll('{parent}', widget.parentName), style: AppType.meta(context)),
            AppSpace.gapSm,
            AppSearchField(hint: 'a2l_par_link_search'.tr, autofocus: true, onChanged: _search),
            AppSpace.gapSm,
            body,
          ]),
        ),
      ),
    ]);
  }
}

/// One student in the Link a child search: the initial, the name and e-mail, "Linked" when it already is.
class LinkChildRow extends StatelessWidget {
  const LinkChildRow({super.key, required this.r, this.linked = false, this.onTap});

  final Map<String, dynamic> r;
  final bool linked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = '${r['name'] ?? ''}';
    final mail = '${r['gmail'] ?? r['email'] ?? ''}';
    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: linked ? null : onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min + AppSpace.sm),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xs),
              child: Row(children: [
                Expanded(
                  child: AdmPersonCell(
                    name: name.isEmpty ? '—' : name,
                    line: mail,
                    url: r['image_url'] as String?,
                    seed: _int(r['id']),
                    lineLtr: true,
                  ),
                ),
                AppSpace.gapXs,
                if (linked)
                  AppStatusBadge(label: 'a2l_par_linked'.tr, tone: AppTone.success, dense: true)
                else
                  Icon(Icons.add_link_rounded, size: AppIconSize.md, color: c.textMedium),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

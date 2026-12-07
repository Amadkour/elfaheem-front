// lib/features/admin/admin_admins_page.dart
//
// Super-admin only: list / search / add / edit / delete admins.
// Same look & feel as admin_users_page.dart.
//
// Uses the EXISTING admin_panel.py endpoints (super-admin rules are enforced there):
//   GET    /api/v1/admin/users?role=admin&search=&page=1&size=20  -> {items, total, page, size, pages}
//   POST   /api/v1/admin/users        {role:"admin", name, gmail, password, phone?, country?}
//   PUT    /api/v1/admin/users/{id}   {name, gmail, phone, country, is_active, password?, username? (null = remove)}
//   DELETE /api/v1/admin/users/{id}
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:provider/provider.dart';

import '../../utils/widget/phone_field.dart';
import 'admin_common.dart';
import 'admin_filter_models.dart';
import 'admin_filters.dart';
import 'admin_list.dart' show AdminAvatar;
import 'admin_models.dart' show AdminUser;
import 'admin_page.dart';
import 'admin_view_as_page.dart' show confirmViewAs;
import 'admin_mfa_page.dart' show confirmResetUserMfa, mfaResetLabel;
import '../auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/design/app_inputs.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_badges.dart';
import 'package:flutter_education_app/design/app_buttons.dart';
import 'package:flutter_education_app/design/app_data_table.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppBanner, AppConfirmDialog, AppEmpty, AppHeroStat, AppWidth, showAppSheet;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/app_username.dart';
import '../auth/username.dart' show UsernameError;
import '../auth/username_field.dart' show UsernameStatus;
import 'admin_username_field.dart';
import 'package:flutter_education_app/design/app_side_sheet.dart' show AppSheetMode;
import 'sup/sup_kit.dart';
import 'sup/sup_parts_d.dart' show SupSwitchRow;
import 'sup/sup_parts_e.dart' show SupConfirmView, SupConseq, SupNote;
import 'sup/sup_parts_e_ads.dart' show SupOption;
import 'sup/sup_parts_i.dart' show SupSheetFrame;
import 'package:flutter_education_app/design/app_notice.dart' show showAppNotice;

class _AdminsApi {
  static const list = '/api/v1/admin/users';
  static String one(int id) => '/api/v1/admin/users/$id';
}

// ── premium filters ─────────────────────────────────────────────────────────

const _adminSort = SortSpec({
  'newest': 'admin_sort_newest',
  'oldest': 'admin_sort_oldest',
  'name_asc': 'admin_sort_name_asc',
  'name_desc': 'admin_sort_name_desc',
  'last_login': 'admin_sort_last_login',
  'most_logins': 'admin_sort_most_logins',
});

const _adminSpecs = <FilterSpec>[
  FilterSpec.choice('admin_role', 'admin_filter_admin_role', {
    'admin': 'admin_filter_role_admin',
    'super_admin': 'admin_filter_role_super',
  }),
  FilterSpec.choice('status', 'admin_filter_status', {
    'active': 'exam_status_active',
    'inactive': 'admin_inactive',
  }),
  FilterSpec.tri('verified', 'admin_filter_verified'),
  FilterSpec.tri('has_phone', 'admin_filter_has_phone'),
  FilterSpec.dateRange('created_from', 'created_to', 'admin_filter_created'),
  FilterSpec.choice('last_login', 'admin_filter_last_login', {
    'today': 'admin_filter_today',
    '7d': 'admin_filter_last_7_days',
    '30d': 'admin_filter_last_30_days',
    '90d': 'admin_filter_last_90_days',
    'inactive_30d': 'admin_filter_inactive_30d',
    'never': 'admin_filter_never_logged_in',
  }),
];

// ═════════════════════════════════════════════════════════════════════════════
//  Provider
// ═════════════════════════════════════════════════════════════════════════════

class AdminAdminsProvider extends ChangeNotifier implements AdminQueryHost {
  static const pageSize = 20;

  final _api = ApiClient();

  List<Map<String, dynamic>> items = [];
  bool loading = false;
  bool loadingMore = false;
  bool failed = false;
  bool hasMore = true;
  int _total = 0;
  int get total => _total;
  @override
  String search = '';
  @override
  final Map<String, Object?> adv = {};
  @override
  String? sort;
  Timer? _debounce;
  bool _disposed = false;
  int _gen = 0; // drops stale responses when the search changes mid-flight

  @override
  bool get hasActiveQuery => search.isNotEmpty || adv.isNotEmpty || sort != null;

  @override
  int? get resultCount => (loading && items.isEmpty) || failed ? null : total;

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    super.dispose();
  }

  Map<String, dynamic> get _query => {
    'role': 'admin',
    ...encodeFilters(adv),
    if (search.isNotEmpty) 'search': search,
    if (sort != null) 'sort': sort,
  };

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Debounced: typing fires one request, not one per letter.
  @override
  Future<void> setSearch(String v) async {
    final t = v.trim();
    if (t == search) return;
    search = t;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!_disposed) refresh();
    });
  }

  @override
  Future<void> applyAdv(Map<String, Object?> values, {String? sortKey}) {
    adv
      ..clear()
      ..addAll({
        for (final e in values.entries)
          if (e.value != null) e.key: e.value,
      });
    sort = sortKey;
    return refresh();
  }

  @override
  Future<void> removeAdv(Iterable<String> keys) {
    keys.forEach(adv.remove);
    return refresh();
  }

  @override
  Future<void> setSort(String? v) {
    sort = v;
    return refresh();
  }

  @override
  Future<void> clearAll() {
    _debounce?.cancel();
    search = '';
    adv.clear();
    sort = null;
    return refresh();
  }

  List<Map<String, dynamic>> _rows(dynamic data) {
    if (data is List) return asMapList(data);
    if (data is Map) {
      if (data['items'] is List) return asMapList(data['items']);
    }
    return [];
  }

  /// The server's message of the last failed load (null while the list is good).
  String? errorMessage;

  /// Reloads page 1. A FAILED reload keeps the rows already on screen (the page shows [errorMessage] with Retry);
  /// only a successful one replaces them.
  Future<void> refresh() async {
    _debounce?.cancel();
    final gen = ++_gen;
    loading = true;
    failed = false;
    errorMessage = null;
    loadingMore = false; // a load-more of the previous query is dropped below: it must not leave this flag set
    _notify();
    try {
      final data = await _api.get(_AdminsApi.list, queryParams: {
        ..._query,
        'page': 1,
        'size': pageSize,
      });
      if (gen != _gen) return;
      items = _rows(data);
      _total = asInt(asMap(data)['total'], items.length);
      hasMore = items.length < _total;
    } catch (e) {
      if (gen != _gen) return;
      failed = true;
      errorMessage = ApiException.from(e).message;
    }
    loading = false;
    _notify();
  }

  Future<void> loadMore() async {
    if (loading || loadingMore || !hasMore) return;
    final gen = _gen;
    loadingMore = true;
    _notify();
    try {
      final data = await _api.get(_AdminsApi.list, queryParams: {
        ..._query,
        'page': items.length ~/ pageSize + 1,
        'size': pageSize,
      });
      if (gen != _gen) return; // a search / filter replaced the list meanwhile (refresh() reset loadingMore)
      final next = _rows(data);
      final known = items.map((e) => asInt(e['id'])).toSet();
      items = [...items, ...next.where((e) => !known.contains(asInt(e['id'])))];
      _total = asInt(asMap(data)['total'], items.length);
      hasMore = next.isNotEmpty && items.length < _total;
    } catch (e) {
      if (gen == _gen) toast(ApiException.from(e).message, error: true);
    }
    if (gen != _gen) return;
    loadingMore = false;
    _notify();
  }

  Future<bool> create(Map<String, dynamic> body) async {
    try {
      await _api.post(_AdminsApi.list, body: body);
      toast('admin_admin_saved'.tr);
      await refresh();
      return true;
    } catch (e) {
      toast(ApiException.from(e).message, error: true);
      return false;
    }
  }

  /// [onError] also gets the server's error (a USERNAME_* code lands on the form's username field).
  Future<bool> update(int id, Map<String, dynamic> body, {ValueChanged<ApiException>? onError}) async {
    try {
      await _api.put(_AdminsApi.one(id), body: body);
      toast('admin_admin_saved'.tr);
      await refresh();
      return true;
    } catch (e) {
      final err = ApiException.from(e);
      onError?.call(err);
      toast(err.message, error: true);
      return false;
    }
  }

  Future<bool> remove(int id) async {
    try {
      await _api.delete(_AdminsApi.one(id));
      items = items.where((e) => asInt(e['id']) != id).toList();
      toast('admin_admin_deleted'.tr);
      _notify();
      return true;
    } catch (e) {
      toast(ApiException.from(e).message, error: true);
      return false;
    }
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Page
// ═════════════════════════════════════════════════════════════════════════════

class AdminAdminsPage extends StatelessWidget {
  const AdminAdminsPage({super.key, this.embedded = false});

  /// true when shown as a tab inside the dashboard shell (no Back).
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    // Defence in depth: the server enforces super-admin on every call anyway.
    if (!isSuperNow(context)) {
      return SupPage(
        kicker: 'a2_people_kicker'.tr, headline: 'a2_admins_head'.tr,
        title: 'admin_admins'.tr,
        showBack: !embedded,
        body: Center(child: EmptyState('admin_super_admin_only'.tr, icon: Icons.lock_rounded)),
      );
    }
    return ChangeNotifierProvider(
      create: (_) => AdminAdminsProvider()..refresh(),
      child: _AdminsView(embedded: embedded),
    );
  }
}

class _AdminsView extends StatefulWidget {
  const _AdminsView({required this.embedded});

  final bool embedded;

  @override
  State<_AdminsView> createState() => _AdminsViewState();
}

class _AdminsViewState extends State<_AdminsView> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the shell's Refresh reloads in place: filters, search text and scroll stay
    AdminRefreshScope.register(context, context.read<AdminAdminsProvider>().refresh);
  }

  String? _sortKey(String? s) {
    if (s == null) return null;
    if (s.startsWith('name')) return 'name';
    if (s == 'newest' || s == 'oldest') return 'joined';
    if (s == 'last_login') return 'last_login';
    return null;
  }

  /// The figures of the loaded rows (the whole list while it fits in one page, which a team of admins does).
  List<AppHeroStat> _stats(AdminAdminsProvider p) {
    if (p.items.isEmpty || p.hasActiveQuery) return const [];
    final rows = [for (final r in p.items) AdminUser(r)];
    final supers = rows.where((u) => u.role == 'super-admin').length;
    final never = rows.where((u) => u.lastLogin == null).toList();
    final off = rows.where((u) => !asBool(u.j['is_active'], true)).length;
    // two-step and custom roles are optional server fields (need_finance.md): the design's tiles show while the list
    // carries them, the older pair (never signed in / inactive) otherwise
    final hasMfa = rows.any((u) => u.j.containsKey('mfa_enabled'));
    final withoutMfa = rows.where((u) => u.j.containsKey('mfa_enabled') && !asBool(u.j['mfa_enabled'])).toList();
    final custom = rows.where((u) => asStrOrNull(u.j['custom_role_name']) != null).length;
    return [
      AppHeroStat(value: appNumber(supers), label: 'admin_role_super_admin'.tr),
      AppHeroStat(value: appNumber(rows.length - supers), label: 'admin_role_admin'.tr),
      if (hasMfa) ...[
        AppHeroStat(value: appNumber(custom), label: 'a2f_custom_roles'.tr),
        AppHeroStat(
            value: appNumber(withoutMfa.length),
            label: 'a2f_without_two_step'.tr,
            delta: withoutMfa.length == 1 ? withoutMfa.first.name : null),
      ] else ...[
        AppHeroStat(value: appNumber(never.length), label: 'a2i_adm_stat_never'.tr),
        AppHeroStat(value: appNumber(off), label: 'admin_inactive'.tr),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminAdminsProvider>();
    final me = context.read<MyAuthProvider>().currentUser?.id;
    final rows = [for (final r in p.items) AdminUser(r)];

    // a failed reload keeps the rows (a banner with Retry sits above them); only a first load can fail empty
    final state = p.failed && p.items.isEmpty
        ? AppTableState.error
        : (p.loading && p.items.isEmpty ? AppTableState.loading : AppTableState.ready);

    final table = AppDataTable<AdminUser>(
      state: state,
      errorText: p.errorMessage,
      onRetry: p.refresh,
      rows: rows,
      rowId: (u) => u.id,
      searchHint: 'admin_search_name_email_or_phone'.tr,
      onSearch: p.setSearch,
      toolbarTrailing: Row(mainAxisSize: MainAxisSize.min, children: [
        AdminFilterButton(host: p, specs: _adminSpecs, sort: _adminSort),
      ]),
      filters: [
        AppTableFilter(
          label: 'a2i_adm_role'.tr,
          options: [('super_admin', 'admin_role_super_admin'.tr), ('admin', 'admin_role_admin'.tr)],
          value: p.adv['admin_role'] as String?,
          onChanged: (v) => v == null ? p.removeAdv(['admin_role']) : p.applyAdv({...p.adv, 'admin_role': v}, sortKey: p.sort),
        ),
      ],
      columns: [
        AppTableColumn<AdminUser>(
          key: 'name',
          label: 'a2i_adm_col_person'.tr,
          primary: true,
          sortable: true,
          flex: 4,
          cell: (ctx, u) {
            final uname = usernameFrom(u.j);
            final contact = [if (u.gmail.isNotEmpty) u.gmail, if (uname != null) '@$uname'].join(' · ');
            return Row(children: [
              AdminAvatar(name: u.name, url: u.imageUrl, size: AppDashSize.glyph),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Flexible(child: Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(ctx))),
                    if (u.id == me) ...[
                      const SizedBox(width: AppSpace.xs),
                      AppStatusBadge(label: 'a2i_adm_you'.tr, tone: AppTone.neutral, dense: true),
                    ],
                  ]),
                  if (contact.isNotEmpty)
                    Text(contact,
                        maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: AppType.meta(ctx)),
                ]),
              ),
            ]);
          },
        ),
        AppTableColumn<AdminUser>(
          key: 'role',
          label: 'a2i_adm_role'.tr,
          flex: 2,
          cell: (ctx, u) => Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppStatusBadge(
              label: u.role == 'super-admin' ? 'admin_role_super_admin'.tr : 'admin_role_admin'.tr,
              tone: u.role == 'super-admin' ? AppTone.brand : AppTone.info,
              dense: true,
            ),
          ),
        ),
        AppTableColumn<AdminUser>(
          key: 'permissions',
          label: 'a2f_permissions'.tr,
          flex: 3,
          cell: (ctx, u) => Text(
              u.role == 'super-admin' ? 'a2f_whole_platform'.tr : (asStrOrNull(u.j['permissions_label']) ?? 'a2f_by_role'.tr),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.row(ctx)),
        ),
        if (rows.any((u) => u.j.containsKey('mfa_enabled')))
          AppTableColumn<AdminUser>(
            key: 'mfa',
            label: 'a2f_two_step'.tr,
            flex: 2,
            cell: (ctx, u) => Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppStatusBadge(
                label: asBool(u.j['mfa_enabled']) ? 'a2f_on'.tr : 'a2f_off'.tr,
                tone: asBool(u.j['mfa_enabled']) ? AppTone.success : AppTone.danger,
                dense: true,
              ),
            ),
          ),
        AppTableColumn<AdminUser>(
          key: 'joined',
          label: 'admin_joined'.tr,
          sortable: true,
          flex: 2,
          showOnPhone: false,
          hideBelow: AppWidth.content.max,
          cell: (ctx, u) => Text(shortDate(u.createdAt), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(ctx)),
        ),
        AppTableColumn<AdminUser>(
          key: 'last_login',
          label: 'admin_last_login'.tr,
          sortable: true,
          flex: 3,
          cell: (ctx, u) => Text(u.lastLogin == null ? 'a2i_adm_never'.tr : shortDateTime(u.lastLogin),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(ctx)),
        ),
        AppTableColumn<AdminUser>(
          key: 'status',
          label: 'status'.tr,
          flex: 2,
          cell: (ctx, u) {
            final active = asBool(u.j['is_active'], true);
            final invited = u.lastLogin == null;
            return Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppStatusBadge(
                label: !active ? 'admin_inactive'.tr : (invited ? 'a2i_adm_not_in'.tr : 'exam_status_active'.tr),
                tone: !active ? AppTone.warning : (invited ? AppTone.info : AppTone.success),
                dense: true,
              ),
            );
          },
        ),
      ],
      sortKey: _sortKey(p.sort),
      sortAscending: p.sort == 'name_asc' || p.sort == 'oldest',
      onSort: (k, asc) => p.setSort(switch (k) {
        'name' => asc ? 'name_asc' : 'name_desc',
        'joined' => asc ? 'oldest' : 'newest',
        _ => 'last_login',
      }),
      onRowTap: (u) => _openAdminForm(context, p, existing: u.j),
      rowActions: (u) {
        final isSuperRow = u.role == 'super-admin';
        return [
          // Super-admin: open this admin's dashboard (read-only). Never another super-admin.
          if (!isSuperRow)
            AppRowAction<AdminUser>(
              icon: Icons.visibility_rounded,
              label: 'view_as_user'.tr,
              onTap: () => confirmViewAs(context, id: u.id, name: u.name, role: 'admin'),
            ),
          AppRowAction<AdminUser>(
            icon: Icons.edit_rounded,
            label: 'btn_edit'.tr,
            onTap: () => _openAdminForm(context, p, existing: u.j),
          ),
          // Lost phone AND recovery codes: remove their two-step verification (not your own: turn it off instead)
          if (me != u.id)
            AppRowAction<AdminUser>(
              icon: Icons.phonelink_erase_rounded,
              label: mfaResetLabel(),
              onTap: () => confirmResetUserMfa(context, userId: u.id, name: u.name),
            ),
          // A super-admin row can't be deleted from here (server also refuses).
          if (!isSuperRow)
            AppRowAction<AdminUser>(
              icon: Icons.delete_outline_rounded,
              label: 'delete'.tr,
              danger: true,
              onTap: () async {
                if (await confirmDeleteAdmin(context, u.name)) await p.remove(u.id);
              },
            ),
        ];
      },
      empty: p.hasActiveQuery
          ? AppEmpty(
              icon: Icons.search_off_rounded,
              title: 'admin_filter_no_results'.tr,
              actionLabel: 'ds_clear_filters'.tr,
              onAction: p.clearAll,
            )
          : AppEmpty(icon: Icons.shield_outlined, title: 'admin_no_admins_found'.tr),
      onClearFilters: p.clearAll,
      onLoadMore: p.loadMore,
      hasMore: p.hasMore,
      loadingMore: p.loadingMore,
    );

    return SupPage(
        kicker: 'a2_people_kicker'.tr, headline: p.failed || p.loading ? 'a2_admins_head'.tr : countText(p.total, ar1: 'شخص واحد يقدر يدخل لوحة التحكم', ar2: 'شخصان يقدرون يدخلون لوحة التحكم', arFew: '{n} أشخاص يقدرون يدخلون لوحة التحكم', arMany: '{n} شخصًا يقدرون يدخلون لوحة التحكم', en1: 'One person can open the dashboard', en: '{n} people can open the dashboard'), line: 'a2_admins_line'.tr,
        title: 'admin_admins'.tr,
        showBack: !widget.embedded,
        onRefresh: p.refresh,
        stats: _stats(p),
        body: Padding(
        padding: AdminPage.bodyPadding(context),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (p.failed && p.items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: AppBanner(
                icon: Icons.error_outline_rounded,
                text: p.errorMessage ?? 'admin_could_not_load_data'.tr,
                color: context.colors.danger,
                action: AppButton.ghost(label: 'retry'.tr, size: AppButtonSize.sm, onPressed: p.refresh),
              ),
            ),
          AdminActiveFilterChips(host: p, specs: _adminSpecs, sort: _adminSort),
          Expanded(child: table),
        ]),
      ),
        actions: [AppButton.hot(
        key: const ValueKey('admins_add'),
        label: 'a2f_invite_admin'.tr,
        icon: Icons.add_rounded,
        onPressed: () => _openAdminForm(context, p),
      )],
      );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Create / edit form
// ═════════════════════════════════════════════════════════════════════════════

/// The reference's delete sheet: what a delete means, and the admin's name typed to confirm.
Future<bool> confirmDeleteAdmin(BuildContext context, String name) async {
  final typed = TextEditingController();
  final ok = await showAppSheet<bool>(
    context,
    (ctx) => SingleChildScrollView(child: AdminDeleteView(name: name, typed: typed, onCancel: () => Navigator.of(ctx).pop(), onConfirm: () {
      if (typed.text.trim() != name.trim()) {
        showAppNotice('a2k_adm_del_mismatch'.tr, error: true);
        return;
      }
      Navigator.of(ctx).pop(true);
    })),
    width: AppConfirmDialog.maxWidth + AppSpace.xxl,
  );
  typed.dispose();
  return ok == true;
}

/// [confirmDeleteAdmin]'s body from plain values (the goldens and the layout harness pump it).
class AdminDeleteView extends StatelessWidget {
  const AdminDeleteView({super.key, required this.name, required this.typed, required this.onConfirm, required this.onCancel});

  final String name;
  final TextEditingController typed;
  final VoidCallback onConfirm, onCancel;

  @override
  Widget build(BuildContext context) => SupConfirmView(
        icon: Icons.delete_outline_rounded,
        danger: true,
        title: 'a2k_adm_del_title'.tr.replaceAll('{name}', name),
        message: 'a2k_adm_del_line'.tr,
        consequences: [
          SupConseq('a2k_adm_del_c1'.tr, tone: AppTone.danger),
          SupConseq('a2k_adm_del_c2'.tr, tone: AppTone.info),
        ],
        extra: AppField(key: const ValueKey('admin_delete.name'), controller: typed, label: 'a2k_adm_del_type'.tr, hint: name),
        confirmLabel: 'a2k_adm_del_ok'.tr,
        onConfirm: onConfirm,
        onCancel: onCancel,
      );
}

Future<void> _openAdminForm(
    BuildContext context,
    AdminAdminsProvider p, {
      Map<String, dynamic>? existing,
    }) {
  return showAdminSheet(
    context, mode: AppSheetMode.side,
        (ctx) => AdminForm(provider: p, existing: existing),
  );
}

/// Add (the reference's invite sheet) or edit an admin.
class AdminForm extends StatefulWidget {
  const AdminForm({super.key, required this.provider, this.existing});

  final AdminAdminsProvider provider;
  final Map<String, dynamic>? existing;

  @override
  State<AdminForm> createState() => _AdminFormState();
}

class _AdminFormState extends State<AdminForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: asStr(widget.existing?['name']));
  late final _email = TextEditingController(text: asStr(widget.existing?['gmail']));
  late final _phone = TextEditingController(text: asStr(widget.existing?['phone']));
  final _password = TextEditingController();
  late bool _active = asBool(widget.existing?['is_active'], true);
  // the row's @username: a super-admin may set, change or remove it (D-071, admin edit)
  late final String? _currentUsername = usernameFrom(widget.existing);
  late final _username = TextEditingController(text: _currentUsername ?? '');
  UsernameError? _usernameError;
  UsernameStatus _usernameStatus = UsernameStatus.current;
  bool busy = false;

  bool get editing => widget.existing != null;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _username]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final uname = editing
        ? adminUsernameBody(current: _currentUsername, text: _username.text, enabled: adminUsernameOn)
        : const <String, Object?>{};
    final hold = adminUsernameHold(uname, _usernameStatus);
    if (hold != null) {
      toast(hold, error: _usernameStatus != UsernameStatus.checking);
      return;
    }
    setState(() => busy = true);
    final phone = _phone.text.trim();
    final bool ok;
    if (editing) {
      ok = await widget.provider.update(asInt(widget.existing!['id']), {
        'name': _name.text.trim(),
        'gmail': _email.text.trim(),
        'phone': phone.isEmpty ? null : phone,
        // no known dial code (or no phone): leave the stored country alone instead of throwing
        if (kPhoneCountries.where((e) => _phone.text.contains(e.dial)).firstOrNull case final pc?) 'country': pc.flag,
        'is_active': _active,
        if (_password.text.isNotEmpty) 'password': _password.text,
        ...uname,
      }, onError: (e) {
        final err = UsernameError.from(e, submitted: _username.text);
        if (err != null && mounted) setState(() => _usernameError = err);
      });
    } else {
      ok = await widget.provider.create({
        'name': _name.text.trim(),
        'gmail': _email.text.trim(),
        'password': _password.text,
        'role': 'admin',
        'phone': phone.isEmpty ? null : phone,
        // no known dial code (or no phone): leave the stored country alone instead of throwing
        if (kPhoneCountries.where((e) => _phone.text.contains(e.dial)).firstOrNull case final pc?) 'country': pc.flag,
      });
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final name = Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppFieldLabel('name_label'.tr, required: true),
        TextFormField(
          key: const ValueKey('admin_form.name'),
          controller: _name,
          style: appFieldTextStyle(context),
          decoration: appFieldDecoration(context, icon: Icons.person_outline_rounded),
          textInputAction: TextInputAction.next,
          validator: (v) => (v == null || v.trim().length < 2) ? 'admin_name_is_required'.tr : null,
        ),
      ]),
    );
    final email = AppEmailField(controller: _email, label: 'admin_email'.tr);
    return SupSheetFrame(
      title: editing ? 'admin_edit_admin'.tr : 'a2k_adm_inv_title'.tr,
      subtitle: editing ? 'a2k_adm_edit_sub'.tr : 'a2k_adm_inv_sub'.tr,
      body: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          LayoutBuilder(builder: (context, box) {
            if (box.maxWidth >= AppWidth.control) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: name),
                AppSpace.gapSm,
                Expanded(child: email),
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [name, email]);
          }),
          PhoneInputField(controller: _phone, label: 'admin_phone'.tr),
          if (editing)
            AdminUsernameField(
              controller: _username,
              currentUsername: _currentUsername,
              error: _usernameError,
              onStatusChanged: (s) => setState(() => _usernameStatus = s),
            ),
          AppPasswordField(
              controller: _password, label: editing ? 'admin_new_password_optional'.tr : 'password'.tr, required: !editing),
          if (!editing) ...[
            AppSpace.gapMd,
            AppFieldLabel('a2k_adm_role'.tr),
            SupOption(
              title: 'admin_role_admin'.tr,
              subtitle: 'a2k_adm_role_sub'.tr,
              icon: Icons.admin_panel_settings_outlined,
              selected: true,
              onTap: null,
            ),
            AppSpace.gapSm,
            SupNote(text: 'a2k_adm_role_note'.tr, icon: Icons.info_outline_rounded, dense: true),
          ],
          if (editing) ...[
            AppSpace.gapSm,
            SupSwitchRow(
              title: 'exam_status_active'.tr,
              subtitle: 'a2k_adm_active_sub'.tr,
              value: _active,
              last: true,
              onChanged: (v) => setState(() => _active = v),
            ),
          ],
        ]),
      ),
      actions: [
        Expanded(
          flex: 3,
          child: AppButton.primary(
            key: const ValueKey('admin_form.save'),
            label: editing ? 'save'.tr : 'admin_add_admin'.tr,
            icon: editing ? Icons.check_rounded : Icons.person_add_alt_1_rounded,
            busy: busy,
            expand: true,
            onPressed: busy ? null : _submit,
          ),
        ),
        Expanded(flex: 2, child: AppButton.secondary(label: 'cancel'.tr, expand: true, onPressed: () => Navigator.of(context).maybePop())),
      ],
    );
  }
}

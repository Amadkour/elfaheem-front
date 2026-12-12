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
import 'admin_models.dart' show AdminUser;
import 'admin_page.dart' show AdminRefreshScope;
import 'admin_view_as_page.dart' show confirmViewAs;
import 'admin_mfa_page.dart' show confirmResetUserMfa, mfaResetLabel;
import '../auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/design/app_inputs.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_username.dart';
import '../auth/username.dart' show UsernameError;
import '../auth/username_field.dart' show UsernameStatus;
import 'admin_username_field.dart';
import 'sup/sup_kit.dart';
import 'sup/sup_parts_d.dart' show SupOptionCard, supDialogMode;
import 'sup/sup_parts_e.dart' show SupConfirmView, SupConseq, SupNote;
import 'sup/sup_parts_fin.dart';
import 'sup/sup_parts_g.dart' show AdmFiltersChip;
import 'governance/audit_log_page.dart' show AdminAuditLogPage, auditActionLabel;
import 'governance/gov_api.dart' show AdminRoleModel, AuditFilter, AuditRow, GovApi, RolesOverview;
import 'governance/role_reach.dart';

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
    'developer': 'admin_filter_role_developer',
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
  /// The design's role chip: '' (all), super_admin, admin (both asked of the server), developer, custom (filtered here:
  /// the server's list has no such filter, so the whole team is loaded at once).
  String group = '';
  bool get _local => group == 'developer' || group == 'custom';
  int get _size => _local ? 100 : pageSize;

  /// Everyone, as last counted without a filter.
  int? everyone;

  /// Two-step, the custom role and the permissions line of every admin, by id (GET /admin/admins); the roles and the
  /// team's latest actions. Each is optional: the list works without them.
  Map<int, Map<String, dynamic>> extra = {};
  RolesOverview? roles;
  List<AuditRow> activity = const [];

  Future<void> loadSide() async {
    Future<void> quiet(Future<void> Function() f) async {
      try {
        await f();
      } catch (_) {}
    }

    await Future.wait([
      quiet(() async {
        final r = await _api.get('/api/v1/admin/admins', queryParams: {'limit': 100});
        extra = {for (final m in _rows(r)) asInt(m['id']): m};
      }),
      quiet(() async => roles = await GovApi().roles()),
      quiet(() async => activity = (await GovApi().audit(const AuditFilter(), size: 5)).items.take(5).toList()),
    ]);
    _notify();
  }

  /// The rows on screen, with what [loadSide] knows about them.
  List<AdminUser> get shown {
    final all = [for (final r in items) AdminUser({...?extra[asInt(r['id'])], ...r})];
    return switch (group) {
      'developer' => all.where((u) => u.role == 'developer').toList(),
      'custom' => all.where((u) => asStrOrNull(u.j['custom_role_name']) != null).toList(),
      _ => all,
    };
  }

  Future<void> setGroup(String g) {
    group = g;
    adv.remove('admin_role');
    if (g == 'super_admin' || g == 'admin') adv['admin_role'] = g;
    return refresh();
  }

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
    _syncGroup();
    return refresh();
  }

  /// The role filter of the filter sheet is the same thing as the role chips.
  void _syncGroup() {
    if (!_local || adv['admin_role'] != null) group = asStr(adv['admin_role']);
  }

  @override
  Future<void> removeAdv(Iterable<String> keys) {
    keys.forEach(adv.remove);
    _syncGroup();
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
    group = '';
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
        'size': _size,
      });
      if (gen != _gen) return;
      items = _rows(data);
      _total = asInt(asMap(data)['total'], items.length);
      hasMore = items.length < _total;
      if (!hasActiveQuery) everyone = _total;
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
        'page': items.length ~/ _size + 1,
        'size': _size,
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

  /// [roleId]: the custom role to give the new account (null = the built-in one).
  Future<bool> create(Map<String, dynamic> body, {int? roleId}) async {
    try {
      final made = asMap(await _api.post(_AdminsApi.list, body: body));
      if (roleId != null && asInt(made['id']) > 0) await GovApi().assign(asInt(made['id']), roleId);
      toast(body['invite'] == true ? t('أُرسلت الدعوة', 'The invitation is sent') : 'admin_admin_saved'.tr);
      await refresh();
      unawaited(loadSide());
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
      create: (_) => AdminAdminsProvider()
        ..refresh()
        ..loadSide(),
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

  /// The figures of the loaded rows (the whole list while it fits in one page, which a team of admins does).
  List<AppHeroStat> _stats(AdminAdminsProvider p) {
    if (p.items.isEmpty || p.hasActiveQuery || p.group.isNotEmpty) return _lastStats;
    final rows = p.shown;
    final supers = rows.where((u) => u.role == 'super-admin').length;
    final never = rows.where((u) => u.lastLogin == null).length;
    final off = rows.where((u) => !asBool(u.j['is_active'], true)).length;
    // two-step and custom roles come from a second call: the older pair (never signed in / inactive) until they do
    final hasMfa = rows.any((u) => u.j.containsKey('mfa_enabled'));
    final withoutMfa = _withoutTwoStep(rows);
    final custom = rows.where((u) => asStrOrNull(u.j['custom_role_name']) != null).length;
    final plain = rows.where((u) => u.role == 'admin' && asStrOrNull(u.j['custom_role_name']) == null).length;
    return _lastStats = [
      AppHeroStat(value: appNumber(supers), label: 'admin_role_super_admin'.tr),
      AppHeroStat(value: appNumber(plain), label: 'admin_role_admin'.tr),
      if (hasMfa) ...[
        AppHeroStat(value: appNumber(custom), label: 'a2f_custom_roles'.tr),
        AppHeroStat(value: appNumber(withoutMfa.length), label: 'a2f_without_two_step'.tr, delta: withoutMfa.length == 1 ? withoutMfa.first.name : null),
      ] else ...[
        AppHeroStat(value: appNumber(never), label: 'a2i_adm_stat_never'.tr),
        AppHeroStat(value: appNumber(off), label: 'admin_inactive'.tr),
      ],
    ];
  }

  List<AppHeroStat> _lastStats = const [];

  /// Who has signed in without two-step verification (someone who never came in has nothing to switch on yet).
  static List<AdminUser> _withoutTwoStep(List<AdminUser> rows) =>
      rows.where((u) => u.j.containsKey('mfa_enabled') && !asBool(u.j['mfa_enabled']) && u.lastLogin != null).toList();

  static ({String role, String label}) _roleOf(AdminUser u) {
    final custom = asStrOrNull(u.j['custom_role_name']);
    if (u.role == 'super-admin') return (role: 'super-admin', label: 'admin_role_super_admin'.tr);
    if (custom != null) return (role: 'custom', label: custom);
    if (u.role == 'developer') return (role: 'developer', label: t('مطوّر', 'Developer'));
    return (role: 'admin', label: 'admin_role_admin'.tr);
  }

  Widget _toolbar(BuildContext context, AdminAdminsProvider p) {
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    // the provider waits for the typing itself
    final search = AppSearchField(
        key: const ValueKey('admins_search'), hint: t('الاسم أو البريد أو الجوال', 'Name, email or phone'), onChanged: p.setSearch, debounce: Duration.zero);
    Widget chip(String key, String label) =>
        AppChoiceChip(key: ValueKey('admins_chip.$key'), label: label, selected: p.group == key, onTap: () => p.setGroup(p.group == key ? '' : key));
    final all = AppChoiceChip(
      key: const ValueKey('admins_chip.all'),
      label: '${t('الكل', 'All')}${p.everyone == null ? '' : ' ${appNumber(p.everyone!)}'}',
      selected: p.group.isEmpty,
      onTap: () => p.setGroup(''),
    );
    final customRoles = p.roles?.roles.any((r) => !r.builtin) ?? false;
    final developers =
        p.group == 'developer' || p.items.any((r) => asStr(r['role']) == 'developer') || (p.roles?.grantable.contains('developer') ?? false);
    final rest = [
      chip('super_admin', 'admin_role_super_admin'.tr),
      chip('admin', 'admin_role_admin'.tr),
      if (developers) chip('developer', t('مطوّر', 'Developer')),
      if (customRoles || p.group == 'custom') chip('custom', 'a2f_custom_roles'.tr),
      AdmFiltersChip(
        label: t('فلاتر', 'Filters'),
        count: activeFilterCount(p, _adminSpecs, const {'admin_role'}),
        onTap: () => showAdminFilterSheet(context, host: p, specs: _adminSpecs, sort: _adminSort),
      ),
    ];
    if (phone) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [Expanded(child: search), AppSpace.gapXs, all]),
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: rest),
      ]);
    }
    return LayoutBuilder(builder: (context, box) {
      final chips = Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [all, ...rest]);
      if (box.maxWidth < AppWidth.strip * 2) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [search, AppSpace.gapXs, chips]);
      }
      return Row(children: [Expanded(child: search), AppSpace.gapSm, ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * .6), child: chips)]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminAdminsProvider>();
    final me = context.read<MyAuthProvider>().currentUser?.id;
    final rows = p.shown;
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    final hasMfa = rows.any((u) => u.j.containsKey('mfa_enabled'));

    Widget list;
    if (p.loading && p.items.isEmpty) {
      list = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (p.failed && p.items.isEmpty) {
      // a failed reload keeps the rows (a banner with Retry sits above them); only a first load can fail empty
      list = AppErrorState(message: p.errorMessage, onRetry: p.refresh);
    } else if (rows.isEmpty) {
      list = p.hasActiveQuery || p.group.isNotEmpty
          ? AppEmpty(icon: Icons.search_off_rounded, title: 'admin_filter_no_results'.tr, actionLabel: 'ds_clear_filters'.tr, onAction: p.clearAll)
          : AppEmpty(icon: Icons.shield_outlined, title: 'admin_no_admins_found'.tr);
    } else {
      list = FinTable(
        minWidth: AppWidth.strip * 1.8,
        columns: [
          FinCol('a2i_adm_col_person'.tr, flex: 26, primary: true),
          FinCol('a2i_adm_role'.tr, flex: 14),
          FinCol('a2f_permissions'.tr, flex: 22),
          if (hasMfa) FinCol('a2f_two_step'.tr, flex: 14),
          FinCol('admin_last_login'.tr, flex: 15),
          FinCol('status'.tr, flex: 13),
        ],
        rows: rows.length,
        onTap: (r) => _openAdminForm(context, p, existing: rows[r].j, mine: me == rows[r].id),
        actionSlots: 3,
        actions: (context, r) {
          final u = rows[r];
          if (u.id == me) return const []; // your own row opens on a tap
          final top = u.role == 'super-admin';
          return [
            // open this admin's dashboard, read only; never another super admin's (the server refuses)
            if (!top)
              FinSquare(icon: Icons.visibility_outlined, tooltip: 'view_as_user'.tr, onTap: () => confirmViewAs(context, id: u.id, name: u.name, role: 'admin')),
            FinSquare(icon: Icons.edit_outlined, tooltip: 'btn_edit'.tr, onTap: () => _openAdminForm(context, p, existing: u.j)),
            // a super admin can't be deleted from here (the server refuses)
            if (!top)
              FinSquare(
                icon: Icons.delete_outline_rounded,
                tooltip: 'delete'.tr,
                tone: AppTone.danger,
                onTap: () async {
                  if (await confirmDeleteAdmin(context, u.name)) await p.remove(u.id);
                },
              ),
          ];
        },
        cell: (context, r, col) {
          final u = rows[r];
          switch (!hasMfa && col >= 3 ? col + 1 : col) {
            case 0:
              final uname = usernameFrom(u.j);
              return FinPerson(
                name: u.name,
                url: u.imageUrl,
                line: u.gmail.isNotEmpty ? u.gmail : (uname == null ? null : '@$uname'),
                ltr: true,
                badge: u.id == me ? AppStatusBadge(label: 'a2i_adm_you'.tr, tone: AppTone.neutral, dense: true) : null,
              );
            case 1:
              final role = _roleOf(u);
              return FinRoleTag(role: role.role, label: role.label);
            case 2:
              return Text(u.role == 'super-admin' ? 'a2f_whole_platform'.tr : (asStrOrNull(u.j['permissions_label']) ?? 'a2f_by_role'.tr));
            case 3:
              final on = asBool(u.j['mfa_enabled']);
              if (!on && u.lastLogin == null) return const AppStatusBadge(label: '—', tone: AppTone.neutral, dense: true);
              return AppStatusBadge(label: on ? 'a2f_on'.tr : 'a2f_off'.tr, tone: on ? AppTone.success : AppTone.danger, dense: true);
            case 4:
              return Text(finAgo(u.lastLogin, empty: 'a2i_adm_never'.tr));
            default:
              final active = asBool(u.j['is_active'], true);
              final invited = active && u.lastLogin == null;
              return AppStatusBadge(
                label: !active ? 'admin_inactive'.tr : (invited ? t('بانتظار الدخول', 'Not in yet') : 'exam_status_active'.tr),
                tone: !active ? AppTone.neutral : (invited ? AppTone.warning : AppTone.success),
                dense: true,
              );
          }
        },
      );
    }

    final weak = _withoutTwoStep(rows).where((u) => u.id != me).toList();
    final note = weak.isEmpty
        ? null
        : SupNote(
            icon: Icons.lock_outline_rounded,
            lead: weak.length == 1
                ? t('${weak.first.name}: التحقق بخطوتين غير مفعّل.', '${weak.first.name}: two-step verification is off.')
                : countText(weak.length,
                    ar1: 'مشرف لم يفعّل التحقق بخطوتين.',
                    ar2: 'مشرفان لم يفعّلا التحقق بخطوتين.',
                    arFew: '{n} مشرفين لم يفعّلوا التحقق بخطوتين.',
                    arMany: '{n} مشرفًا لم يفعّلوا التحقق بخطوتين.',
                    en1: 'One admin has not turned on two-step verification.',
                    en: '{n} admins have not turned on two-step verification.'),
            text: t('يُطلب عند الدخول القادم إن كان الدور يتطلبه.', 'It is asked for at the next sign-in when the role requires it.'),
            action: weak.length == 1
                ? AppButton.secondary(
                    label: t('إعادة ضبط', 'Reset'),
                    size: AppButtonSize.sm,
                    onPressed: () async {
                      if (await confirmResetUserMfa(context, userId: weak.first.id, name: weak.first.name)) await p.loadSide();
                    })
                : null,
          );
    final activity = p.activity.isEmpty
        ? null
        : AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Expanded(child: Text(t('آخر نشاط المشرفين', 'Latest admin activity'), style: AppType.section(context))),
                TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminAuditLogPage())),
                  child: Text(t('السجل الكامل', 'Full log'), style: AppType.label(context).copyWith(color: supRoleInk(context), fontWeight: FontWeight.w700)),
                ),
              ]),
              FinTimeline(items: [
                for (final a in p.activity)
                  (
                    when: finAgo(a.at?.toUtc().toIso8601String()),
                    title: [auditActionLabel(a.action), ?a.targetName].join(t('، ', ', ')),
                    line: a.actorName,
                    tone: !a.ok ? AppTone.danger : switch (a.method) { 'DELETE' => AppTone.warning, 'POST' => AppTone.success, _ => AppTone.info },
                  ),
              ]),
            ]),
          );

    return SupPage(
      kicker: 'a2_people_kicker'.tr,
      headline: p.everyone == null
          ? 'a2_admins_head'.tr
          : countText(p.everyone!,
              ar1: 'شخص واحد يستطيع دخول لوحة التحكم',
              ar2: 'شخصان يستطيعان دخول لوحة التحكم',
              arFew: '{n} أشخاص يستطيعون دخول لوحة التحكم',
              arMany: '{n} شخصًا يستطيعون دخول لوحة التحكم',
              en1: 'One person can open the dashboard',
              en: '{n} people can open the dashboard'),
      line: 'a2_admins_line'.tr,
      title: 'admin_admins'.tr,
      showBack: !widget.embedded,
      onRefresh: () async => Future.wait([p.refresh(), p.loadSide()]),
      stats: _stats(p),
      actions: [
        AppButton.hot(key: const ValueKey('admins_add'), label: 'a2f_invite_admin'.tr, icon: Icons.add_rounded, onPressed: () => _openAdminForm(context, p)),
      ],
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis == Axis.vertical && n.metrics.pixels >= n.metrics.maxScrollExtent - 300 && n.metrics.pixels > 0) p.loadMore();
          return false;
        },
        child: AppRefresh(
          onRefresh: p.refresh,
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: SupPage.bodyPadding(context), children: [
            AppCard(
              padding: EdgeInsets.all(phone ? AppSpace.sm + AppSpace.hair : AppSpace.lg - AppSpace.xxs),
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
                _toolbar(context, p),
                AdminActiveFilterChips(host: p, specs: _adminSpecs, sort: _adminSort, quickKeys: const {'admin_role'}),
                AppSpace.gapSm,
                list,
                if (p.hasMore && p.items.isNotEmpty && !p.loading)
                  Center(child: AppButton.ghost(label: t('عرض المزيد', 'Show more'), busy: p.loadingMore, onPressed: p.loadingMore ? null : p.loadMore)),
              ]),
            ),
            if (note != null || activity != null) ...[
              AppSpace.gapMd,
              if (phone || note == null || activity == null)
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [?note, if (note != null && activity != null) AppSpace.gapMd, ?activity])
              else
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 3, child: note), AppSpace.gapMd, Expanded(flex: 2, child: activity)]),
            ],
          ]),
        ),
      ),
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
    mode: supDialogMode(context),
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
          SupConseq(t('يبقى سجل نشاطه محفوظًا', 'Their activity log is kept'), tone: AppTone.success),
          SupConseq('a2k_adm_del_c2'.tr, tone: AppTone.success),
        ],
        extra: FinTypeName(fieldKey: const ValueKey('admin_delete.name'), controller: typed, label: 'a2k_adm_del_type'.tr, word: name),
        confirmLabel: 'a2k_adm_del_ok'.tr,
        onConfirm: onConfirm,
        onCancel: onCancel,
      );
}

Future<void> _openAdminForm(BuildContext context, AdminAdminsProvider p, {Map<String, dynamic>? existing, bool mine = false}) =>
    showFinSheet<void>(context, (ctx) => AdminForm(provider: p, existing: existing, mine: mine));

/// Add (the reference's invite sheet) or edit an admin.
class AdminForm extends StatefulWidget {
  const AdminForm({super.key, required this.provider, this.existing, this.mine = false});

  final AdminAdminsProvider provider;
  final Map<String, dynamic>? existing;

  /// The signed-in person's own account (no two-step reset: they turn it off themselves).
  final bool mine;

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

  /// A new account's role: a built-in key (super_admin, admin, developer) or a custom role's id.
  Object _role = 'admin';
  bool _mustTwoStep = true;
  int _days = 7;

  bool get editing => widget.existing != null;
  RolesOverview? get _roles => widget.provider.roles;

  /// The server sends an invitation (no password is typed here).
  bool get _invites => !editing && (_roles?.invites ?? false);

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
        if (_invites) ...{'invite': true, 'require_mfa': _mustTwoStep, 'invite_days': _days} else 'password': _password.text,
        'role': switch (_role) { 'super_admin' => 'super_admin', 'developer' => 'developer', _ => 'admin' },
        'phone': phone.isEmpty ? null : phone,
        // no known dial code (or no phone): leave the stored country alone instead of throwing
        if (kPhoneCountries.where((e) => _phone.text.contains(e.dial)).firstOrNull case final pc?) 'country': pc.flag,
      }, roleId: _role is int ? _role as int : null);
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) Navigator.pop(context);
  }

  /// The roles a new account may take: the built-in ones this server grants, then the custom roles.
  List<({Object id, String key, String label, String line})> _choices() {
    final r = _roles;
    String areas(AdminRoleModel m) {
      final held = [for (final g in r!.catalog) if (reachOf(m.permissions, g) != RoleReach.none) g.title];
      return held.isEmpty ? t('بلا صلاحيات', 'No permissions') : held.join(t('، ', ', '));
    }

    return [
      for (final k in const ['super_admin', 'admin', 'developer'])
        if (k == 'admin' || (r?.grantable.contains(k) ?? false))
          (
            id: k,
            key: k,
            label: switch (k) { 'super_admin' => 'admin_role_super_admin'.tr, 'developer' => t('مطوّر', 'Developer'), _ => 'admin_role_admin'.tr },
            line: switch (k) {
              'super_admin' => t('كل شيء، بما في ذلك المالية والإصدارات والمشرفون', 'Everything, with money, releases and admins'),
              'developer' => t('النماذج والمساعد الذكي، دون المالية', 'Models and the assistant, no money'),
              _ => t('المحتوى والمستخدمون والموافقات والدعم', 'Content, users, approvals and support'),
            }
          ),
      for (final m in r?.roles ?? const <AdminRoleModel>[])
        if (!m.builtin) (id: m.id, key: 'custom', label: m.name, line: '${t('دور مخصص', 'Custom role')}: ${m.description ?? areas(m)}'),
    ];
  }

  Widget _roleCards() {
    final all = _choices();
    final cards = [
      for (final o in all)
        SupOptionCard(
          key: ValueKey('admin_form.role.${o.id}'),
          title: o.label,
          tag: FinRoleTag(role: o.key, label: o.label),
          subtitle: o.line,
          selected: _role == o.id,
          onTap: () => setState(() => _role = o.id),
        ),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < cards.length; i += 2) ...[
        if (i > 0) AppSpace.gapSm,
        if (MediaQuery.sizeOf(context).width < Breakpoints.mobile) ...[
          cards[i],
          if (i + 1 < cards.length) ...[AppSpace.gapSm, cards[i + 1]],
        ] else
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: cards[i]),
              AppSpace.gapSm,
              Expanded(child: i + 1 < cards.length ? cards[i + 1] : const SizedBox.shrink()),
            ]),
          ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppFieldLabel('name_label'.tr, required: true),
      TextFormField(
        key: const ValueKey('admin_form.name'),
        controller: _name,
        style: appFieldTextStyle(context),
        decoration: appFieldDecoration(context),
        textInputAction: TextInputAction.next,
        validator: (v) => (v == null || v.trim().length < 2) ? 'admin_name_is_required'.tr : null,
      ),
    ]);
    final email = AppEmailField(controller: _email, label: 'admin_email'.tr);
    final phone = PhoneInputField(controller: _phone, label: 'admin_phone'.tr);
    final password = AppPasswordField(
        controller: _password, label: editing ? 'admin_new_password_optional'.tr : 'password'.tr, required: !editing);
    final perms = _role is int
        ? _roles?.roles.where((r) => r.id == _role).firstOrNull?.permissions
        : _roles?.roles.where((r) => r.key == _role).firstOrNull?.permissions;
    Widget boxed(Widget child) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - AppSpace.hair),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.cardWide), border: Border.all(color: c.kit.line, width: AppBorder.hairline)),
          child: child,
        );
    return FinSheet(
      title: editing ? 'admin_edit_admin'.tr : (_invites ? t('دعوة مشرف جديد', 'Invite a new admin') : 'a2k_adm_inv_title'.tr),
      subtitle: editing ? 'a2k_adm_edit_sub'.tr : (_invites ? t('تصله رسالة على بريده يفعّل منها حسابه', 'They get an email to activate their account') : 'a2k_adm_inv_sub'.tr),
      body: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          FinPair(name, email),
          if (editing) ...[
            AppSpace.gapMd,
            phone,
            AppSpace.gapMd,
            AdminUsernameField(
              controller: _username,
              currentUsername: _currentUsername,
              error: _usernameError,
              onStatusChanged: (s) => setState(() => _usernameStatus = s),
            ),
            AppSpace.gapMd,
            password,
            AppSpace.gapMd,
            boxed(FinSwitchRow(
              title: 'exam_status_active'.tr,
              subtitle: 'a2k_adm_active_sub'.tr,
              value: _active,
              last: true,
              onChanged: (v) => setState(() => _active = v),
            )),
            // lost phone AND recovery codes: remove their two-step verification
            if (!widget.mine) ...[
              AppSpace.gapMd,
              AppButton.secondary(
                label: mfaResetLabel(),
                icon: Icons.phonelink_erase_rounded,
                expand: true,
                onPressed: () async {
                  if (await confirmResetUserMfa(context, userId: asInt(widget.existing!['id']), name: _name.text.trim())) await widget.provider.loadSide();
                },
              ),
            ],
          ] else ...[
            if (!_invites) ...[AppSpace.gapMd, password],
            AppSpace.gapMd,
            AppFieldLabel('a2k_adm_role'.tr),
            _roleCards(),
            if (perms != null && _roles!.catalog.isNotEmpty) ...[
              AppSpace.gapMd,
              RoleReachList(title: t('ما الذي يستطيع فعله', 'What they can do'), catalog: _roles!.catalog, permissions: perms),
            ],
            if (_invites) ...[
              AppSpace.gapMd,
              boxed(FinSwitchRow(
                title: t('إلزام التحقق بخطوتين من أول دخول', 'Require two-step verification from the first sign-in'),
                subtitle: t('مستحسن لكل المشرفين', 'Recommended for every admin'),
                value: _mustTwoStep,
                last: true,
                onChanged: (v) => setState(() => _mustTwoStep = v),
              )),
              AppSpace.gapMd,
              AppFieldLabel(t('مدة صلاحية الدعوة', 'The invitation lasts')),
              AppDropdown<int>(
                value: _days,
                decoration: appFieldDecoration(context),
                items: [
                  for (final d in const [1, 3, 7, 14])
                    DropdownMenuItem(
                        value: d,
                        child: Text(countText(d, ar1: 'يوم واحد', ar2: 'يومان', arFew: '{n} أيام', arMany: '{n} يومًا', en1: 'One day', en: '{n} days'))),
                ],
                onChanged: (v) => setState(() => _days = v ?? 7),
              ),
            ],
            AppSpace.gapMd,
            phone,
          ],
        ]),
      ),
      actions: [
        AppButton.primary(
          key: const ValueKey('admin_form.save'),
          label: editing ? 'save'.tr : (_invites ? t('إرسال الدعوة', 'Send the invitation') : 'admin_add_admin'.tr),
          icon: editing ? Icons.check_rounded : (_invites ? Icons.send_rounded : Icons.person_add_alt_1_rounded),
          busy: busy,
          onPressed: busy ? null : _submit,
        ),
        AppButton.secondary(label: 'cancel'.tr, onPressed: () => Navigator.of(context).maybePop()),
      ],
    );
  }
}

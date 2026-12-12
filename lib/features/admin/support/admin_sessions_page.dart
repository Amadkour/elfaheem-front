// lib/features/admin/support/admin_sessions_page.dart
//
// Sessions and devices (AdmSupport sessions, admin 047): who is signed in, from which device and where, the open
// security alerts, and the devices policy. One session or every session of a person can be ended.
//
//   GET    /api/v1/admin/sessions?role=&search=&page=&size=
//   GET    /api/v1/admin/sessions/alerts
//   DELETE /api/v1/admin/sessions/{id}
//   POST   /api/v1/admin/sessions/end   {user_id}
//
// A server without these routes (404) leaves the list out and the page keeps the policy (need_adm.md §5).
// AdmSessionsCard / AdmDevicePolicyCard are the plain-values parts.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_icons.dart' show DirIcons;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/design/stu_home_tokens.dart' show StuHome;

import '../adm_hub.dart' show AdmAlertRow;
import '../adm_kit.dart';
import '../admin_devices_page.dart';
import '../governance/admin_perms.dart';

int? _n(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

DateTime? _utc(dynamic v) {
  final d = v == null ? null : DateTime.tryParse('$v');
  return d == null || d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second);
}

String? _s(dynamic v) => v == null || '$v'.trim().isEmpty ? null : '$v'.trim();

/// One signed-in device.
class AdmSession {
  const AdmSession({
    required this.id,
    required this.name,
    this.userId,
    this.role = '',
    this.detail,
    this.image,
    this.device,
    this.kind,
    this.city,
    this.ip,
    this.startedAt,
    this.usedAt,
    this.active = false,
    this.mine = false,
  });

  factory AdmSession.fromJson(Map j) {
    final user = j['user'] is Map ? j['user'] as Map : const {};
    final device = j['device'] is Map ? j['device'] as Map : const {};
    return AdmSession(
      id: _n(j['id']) ?? 0,
      userId: _n(user['id']),
      name: _s(user['name']) ?? '#${user['id'] ?? ''}',
      role: _s(user['role']) ?? '',
      detail: _s(user['detail']),
      image: _s(user['image_url']),
      device: _s(device['name']),
      kind: _s(device['kind']),
      city: _s(j['city']),
      ip: _s(j['ip']),
      startedAt: _utc(j['started_at']),
      usedAt: _utc(j['last_used_at']),
      active: j['active'] == true,
      mine: j['current'] == true,
    );
  }

  final int id;
  final int? userId;
  final String name, role;

  /// What the person is ("Grade 11"), beside the role.
  final String? detail;
  final String? image, device, city;

  /// web | desktop | phone | tablet
  final String? kind;

  /// Already masked by the server.
  final String? ip;
  final DateTime? startedAt, usedAt;
  final bool active;

  /// The session this admin is using now: it can't be ended here.
  final bool mine;
}

/// Something that looks wrong (one account in two cities, many failed sign-ins …).
class AdmSessionAlert {
  const AdmSessionAlert({required this.id, required this.title, this.line, this.userId, this.name, this.at});

  factory AdmSessionAlert.fromJson(Map j) {
    final user = j['user'] is Map ? j['user'] as Map : const {};
    return AdmSessionAlert(
      id: _n(j['id']) ?? 0,
      title: _s(j['title']) ?? '',
      line: _s(j['line']),
      userId: _n(user['id']),
      name: _s(user['name']),
      at: _utc(j['at']),
    );
  }

  final int id;
  final String title;
  final String? line, name;
  final int? userId;
  final DateTime? at;
}

String _roleLabel(String r) {
  final key = 'role_${r.replaceAll('-', '_')}';
  final t = key.tr;
  return t == key ? r : t;
}

IconData _deviceIcon(String? kind) => switch (kind) {
      'phone' => Icons.smartphone_rounded,
      'tablet' => Icons.tablet_mac_rounded,
      'web' => Icons.language_rounded,
      _ => Icons.laptop_rounded,
    };

/// The table of sessions.
class AdmSessionsTable extends StatelessWidget {
  const AdmSessionsTable({super.key, required this.rows, required this.onEnd, this.busy = const {}});

  final List<AdmSession> rows;
  final ValueChanged<AdmSession> onEnd;
  final Set<int> busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ok = c.kit.ok;
    return AdmTable<AdmSession>(
      rows: rows,
      rowId: (s) => s.id,
      columns: [
        AdmCol(
          label: 'ad6_ss_user'.tr,
          flex: 4,
          cell: (_, s) => AdmPersonCell(
            name: s.name,
            line: [if (s.role.isNotEmpty) _roleLabel(s.role), if (s.detail != null) appDigits(s.detail!)].join('، '),
            url: s.image,
            seed: s.userId ?? s.id,
          ),
        ),
        AdmCol(
          label: 'ad6_ss_device'.tr,
          flex: 4,
          cell: (context, s) => Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(_deviceIcon(s.kind), size: AppIconSize.sm, color: AppAreaScope.of(context).mark),
            AppSpace.gapXs,
            Flexible(child: Text(s.device ?? 'ad6_unknown_device'.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context))),
          ]),
        ),
        AdmCol(
          label: 'ad6_ss_place'.tr,
          flex: 3,
          phone: false,
          cell: (context, s) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(s.city ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
            if (s.ip != null) Text(s.ip!, maxLines: 1, textDirection: TextDirection.ltr, style: AppType.meta(context)),
          ]),
        ),
        AdmCol(
          label: 'ad6_ss_started'.tr,
          flex: 3,
          phone: false,
          cell: (context, s) => Text(s.startedAt == null ? '—' : appDigits(AppTime.dateTime(s.startedAt!)),
              maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ),
        AdmCol(
          label: 'ad6_ss_activity'.tr,
          flex: 2,
          cell: (context, s) => s.active
              ? Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: AppSpace.xs,
                    height: AppSpace.xs,
                    decoration: BoxDecoration(color: ok.color, shape: BoxShape.circle),
                  ),
                  AppSpace.gapXs,
                  Flexible(child: Text('ad6_ss_now'.tr, maxLines: 1, style: AppType.label(context).copyWith(color: ok.ink))),
                ])
              : Text(s.usedAt == null ? '—' : mdAgo(s.usedAt), maxLines: 2, style: AppType.meta(context)),
        ),
        AdmCol(
          label: '',
          width: AppTouch.min + AppSpace.xs,
          beside: true,
          cell: (_, s) => s.mine
              ? const SizedBox.shrink()
              : AdmSquare(
                  key: ValueKey('session.end.${s.id}'),
                  icon: DirIcons.logout,
                  label: 'ad6_ss_end'.tr,
                  onTap: busy.contains(s.id) ? null : () => onEnd(s),
                ),
        ),
      ],
    );
  }
}

/// The devices policy: three light figures; the pencil for who may change them.
class AdmDevicePolicyCard extends StatelessWidget {
  const AdmDevicePolicyCard({super.key, this.devices, this.days, this.views, this.onEdit});

  final int? devices, days, views;

  /// Null: only the super admin edits it.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget figure(String value, String label) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: StuHome.cardInnerGap),
          decoration: BoxDecoration(
            color: c.kit.well,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: c.kit.line, width: AppBorder.hairline),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(value, style: AppType.section(context)),
            Text(label, maxLines: 2, style: AppType.meta(context)),
          ]),
        );
    final tiles = [
      if (devices != null) figure(appNumber(devices!), 'ad6_ss_per_student'.tr),
      if (days != null)
        figure(countText(days!, ar1: 'يوم', ar2: 'يومان', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days'), 'ad6_ss_between'.tr),
      if (views != null && views! > 0) figure(appNumber(views!), 'ad6_ss_views'.tr),
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();
    return AppCard(
      title: 'ad6_ss_policy'.tr,
      action: Align(
        alignment: AlignmentDirectional.centerEnd,
        heightFactor: 1,
        child: onEdit != null
            ? AdmLink(label: 'btn_edit'.tr, onTap: onEdit!)
            : AppStatusBadge(label: 'ad6_ss_policy_who'.tr, icon: Icons.lock_outline_rounded, dense: true),
      ),
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth < AppWidth.control
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < tiles.length; i++) ...[if (i > 0) AppSpace.gapXs, tiles[i]],
              ])
            : IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = 0; i < tiles.length; i++) ...[if (i > 0) AppSpace.gapSm, Expanded(child: tiles[i])],
                ]),
              ),
      ),
    );
  }
}

class AdminSessionsPage extends StatefulWidget {
  const AdminSessionsPage({super.key});

  @override
  State<AdminSessionsPage> createState() => _AdminSessionsPageState();
}

class _AdminSessionsPageState extends State<AdminSessionsPage> {
  static const _roles = ['', 'student', 'teacher', 'admin'];
  static const _size = 20;

  final _api = ApiClient.instance;
  List<AdmSession>? _rows;
  List<AdmSessionAlert> _alerts = const [];
  Map _totals = const {}, _policy = const {};
  String _role = '', _q = '';
  int _page = 1, _pages = 1, _total = 0, _gen = 0;

  /// The server has no sessions list.
  bool _missing = false;
  Object? _error;
  final _busy = <int>{};

  @override
  void initState() {
    super.initState();
    _all();
  }

  Future<void> _all() => Future.wait([_load(), _loadAlerts(), _loadPolicy()]);

  Future<void> _load({int page = 1}) async {
    final gen = ++_gen;
    try {
      final r = await _api.get('/api/v1/admin/sessions', queryParams: {
        'page': page,
        'size': _size,
        if (_role.isNotEmpty) 'role': _role,
        if (_q.isNotEmpty) 'search': _q,
      });
      if (!mounted || gen != _gen || r is! Map) return;
      setState(() {
        _rows = [for (final x in r['items'] as List? ?? const []) if (x is Map) AdmSession.fromJson(x)];
        _total = _n(r['total']) ?? _rows!.length;
        _page = _n(r['page']) ?? page;
        _pages = _n(r['pages']) ?? 1;
        if (r['totals'] is Map) _totals = r['totals'] as Map;
        _missing = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      final status = ApiException.from(e).statusCode;
      setState(() => status == 404 ? _missing = true : _error = e);
    }
  }

  Future<void> _loadAlerts() async {
    try {
      final r = await _api.get('/api/v1/admin/sessions/alerts');
      if (mounted && r is Map) {
        setState(() => _alerts = [for (final x in r['items'] as List? ?? const []) if (x is Map) AdmSessionAlert.fromJson(x)]);
      }
    } catch (_) {}
  }

  Future<void> _loadPolicy() async {
    try {
      final r = await _api.get('/api/v1/admin/settings');
      if (mounted && r is Map) setState(() => _policy = r['settings'] is Map ? r['settings'] as Map : r);
    } catch (_) {}
  }

  Future<void> _end(AdmSession s) async {
    final ok = await appConfirm(
      context,
      message: 'ad6_ss_end_q'.tr.replaceAll('{name}', s.name),
      confirmLabel: 'ad6_ss_end_do'.tr,
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy.add(s.id));
    try {
      await _api.delete('/api/v1/admin/sessions/${s.id}');
      showAppNotice('ad6_ss_ended'.tr);
      if (mounted) await _load(page: _page);
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(s.id));
    }
  }

  Future<void> _endAll(AdmSessionAlert a) async {
    final id = a.userId;
    if (id == null) return;
    final ok = await appConfirm(
      context,
      message: 'ad6_ss_end_all_q'.tr.replaceAll('{name}', a.name ?? ''),
      confirmLabel: 'ad6_ss_end_all'.tr,
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await _api.post('/api/v1/admin/sessions/end', body: {'user_id': id});
      showAppNotice('ad6_ss_ended_all'.tr);
      if (!mounted) return;
      setState(() => _alerts = [for (final x in _alerts) if (x.id != a.id) x]);
      await _load();
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  Widget _list() {
    final rows = _rows;
    final Widget body;
    if (rows == null) {
      body = _error != null ? AppErrorState(message: ApiException.from(_error!).message, onRetry: _load) : const AppListSkeleton(items: 5);
    } else if (rows.isEmpty) {
      body = AppEmpty(icon: Icons.devices_rounded, title: 'ad6_ss_empty'.tr);
    } else {
      body = AdmSessionsTable(rows: rows, busy: _busy, onEnd: _end);
    }
    return AdmListCard(children: [
      AdmToolbar(
        search: AppSearchField(
          hint: 'ad6_ss_search'.tr,
          onChanged: (v) {
            if (v.trim() == _q) return;
            _q = v.trim();
            _load();
          },
        ),
        trailing: [
          AppTabs(
            hug: true,
            items: [
              AppTabItem('a2f_all'.tr),
              AppTabItem('ad6_ss_students'.tr),
              AppTabItem('ad6_ss_teachers'.tr),
              AppTabItem('ad6_ss_admins'.tr),
            ],
            index: _roles.indexOf(_role),
            onChanged: (i) {
              setState(() => _role = _roles[i]);
              _load();
            },
          ),
        ],
      ),
      body,
      if (_pages > 1) AdmPager(page: _page, pages: _pages, total: _total, size: _size, onPage: (p) => _load(page: p)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final active = _n(_totals['active']);
    AppHeroStat? stat(String key, String label) {
      final v = _n(_totals[key]);
      return v == null ? null : AppHeroStat(value: appNumber(v), label: label.tr);
    }

    final edit = AdminPerms.instance.allows('devices.manage');
    return AdmPage(
      kicker: 'ad6_sessions'.tr,
      title: 'ad6_sessions'.tr,
      width: AppWidth.full,
      ride: true,
      headline: active == null
          ? 'ad6_sessions'.tr
          : countText(active,
              ar0: 'لا جلسات نشطة الآن',
              ar1: 'جلسة واحدة نشطة الآن',
              ar2: 'جلستان نشطتان الآن',
              arFew: '{n} جلسات نشطة الآن',
              arMany: '{n} جلسة نشطة الآن',
              en0: 'No active sessions now',
              en1: 'One active session now',
              en: '{n} active sessions now'),
      subtitle: 'ad6_ss_line'.tr,
      onRefresh: _all,
      stats: [
        ?stat('active', 'ad6_ss_stat_active'),
        ?stat('students', 'ad6_ss_stat_students'),
        ?stat('teachers', 'ad6_ss_stat_teachers'),
        ?stat('alerts', 'ad6_ss_stat_alerts'),
      ],
      body: AdmSplit(
        children: (context, split) => [
          for (final a in _alerts)
            AdmAlertRow(
              title: a.title,
              line: [?a.line, if (a.at != null) mdAgo(a.at)].join('، '),
              action: a.userId == null
                  ? null
                  : AppButton.danger(label: 'ad6_ss_end_all'.tr, size: AppButtonSize.sm, dangerOutline: true, onPressed: () => _endAll(a)),
            ),
          if (_missing)
            AppCard(child: AppEmpty(icon: Icons.devices_rounded, title: 'ad6_ss_missing'.tr, message: 'ad6_ss_missing_d'.tr))
          else
            _list(),
          AdmDevicePolicyCard(
            devices: _n(_policy['max_devices']),
            days: _n(_policy['device_switch_days']),
            views: _n(_policy['max_monthly_view']),
            onEdit: edit ? () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminDevicesPage())).then((_) => _loadPolicy()) : null,
          ),
        ],
      ),
    );
  }
}

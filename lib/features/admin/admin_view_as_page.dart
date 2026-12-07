// features/admin/admin_view_as_page.dart  (SUPER-ADMIN only)
//
// Pick a student / teacher / admin → the app switches to that user's own dashboard, read-only.
// The server enforces everything (see services/view_as.py); this page only starts the mode.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../utils/widget/view_as_state.dart';
import 'admin_common.dart';
import 'admin_page.dart' show AdminRefreshScope;
import 'governance/gov_api.dart' show AuditFilter, AuditRow, GovApi;
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_states.dart' show appErrorMessage;
import 'sup/sup_kit.dart';
import 'sup/sup_parts_fin.dart';
import 'sup/sup_parts_e.dart' show SupConseq, showSupConfirm;

/// Starts view-as for [id] and lands on that user's own home. ONE place for every entry point
/// (this page, the student/teacher lists, the user detail sheet).
void startViewAs(
  NavigatorState nav, {
  required int id,
  required String name,
  required String role,
}) {
  ViewAsState.instance.start(id: id, name: name, role: role);
  // Same landing routes the real users get (AuthProvider.homeRoute).
  nav.pushNamedAndRemoveUntil(switch (role) {
    'teacher' => '/teacher_dashboard',
    'admin' => '/admin_dashboard',
    _ => '/dashboard',
  }, (r) => false);
}

/// Asks first (the reference's View-as confirm: read only, private data), then [startViewAs].
Future<void> confirmViewAs(BuildContext context, {required int id, required String name, required String role}) async {
  final nav = Navigator.of(context, rootNavigator: true);
  final first = name.trim().split(RegExp(r'\s+')).first;
  final ok = await showSupConfirm(
    context,
    icon: Icons.visibility_outlined,
    tone: AppTone.warning,
    title: 'a2k_va_title'.tr.replaceAll('{name}', name),
    message: 'a2k_va_line'.tr,
    consequences: [
      SupConseq('a2k_va_c1'.tr, tone: AppTone.success),
      SupConseq(t('تُحفظ الجلسة في سجل المشرفين باسمك', 'The session is kept in the admin log under your name'), tone: AppTone.success),
      SupConseq('a2k_va_c2'.tr),
    ],
    confirmLabel: 'a2k_va_ok'.tr.replaceAll('{name}', first.isEmpty ? name : first),
  );
  if (ok != null) startViewAs(nav, id: id, name: name, role: role);
}

class AdminViewAsPage extends StatefulWidget {
  const AdminViewAsPage({super.key});

  @override
  State<AdminViewAsPage> createState() => _AdminViewAsPageState();
}

class _AdminViewAsPageState extends State<AdminViewAsPage> {
  static const _pageSize = 20;

  /// '' = everyone: the first few of each role (the server lists one role at a time).
  static const _roles = ['', 'student', 'teacher', 'admin'];
  static const _perRole = 4;

  final _api = ApiClient();

  String _role = '';
  String _search = '';
  List<Map<String, dynamic>> _items = [];
  int _page = 0; // last page received
  int _received = 0; // rows received from the server (incl. rows hidden client-side)
  int _total = 0; // server total for the current filter
  bool _loading = false; // first page
  bool _loadingMore = false; // next pages
  String? _error;
  int _req = 0; // ignores out-of-order responses (older reply must not overwrite a newer one)

  /// The latest view-as sessions of the admin log (empty on a server that does not write them there).
  List<AuditRow> _sessions = const [];

  bool get _hasMore => _role.isNotEmpty && _received < _total;

  @override
  void initState() {
    super.initState();
    _load();
    _loadSessions();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AdminRefreshScope.register(context, _load);
  }

  Future<void> _loadSessions() async {
    try {
      final r = await GovApi().audit(const AuditFilter(action: 'view_as'), size: 50);
      if (mounted) setState(() => _sessions = [for (final s in r.items) if (s.action == 'view_as') s]);
    } catch (_) {} // optional
  }

  Future<({List<Map<String, dynamic>> rows, int received, int total})> _fetch(String role, int page, {int size = _pageSize}) async {
    final r = await _api.get(
      '/api/v1/admin/users',
      queryParams: {
        'role': role,
        'page': page,
        'size': size,
        if (_search.isNotEmpty) 'search': _search,
      },
    );
    final map = r is Map ? r : const {};
    final all = ((map['items'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    // role=admin also returns super-admins, and the server refuses to view those.
    final rows = [for (final u in all) if ('${u['role']}' != 'super-admin') {...u, 'role': role}];
    final total = (map['total'] as num?)?.toInt() ?? all.length;
    return (rows: rows, received: all.length, total: total);
  }

  Future<({List<Map<String, dynamic>> rows, int received, int total})> _first() async {
    if (_role.isNotEmpty) return _fetch(_role, 1);
    final parts = await Future.wait([for (final r in _roles.skip(1)) _fetch(r, 1, size: r == 'admin' ? _pageSize : _perRole)]);
    return (rows: [for (final p in parts) ...p.rows.take(_perRole)], received: 0, total: 0);
  }

  Future<void> _load({bool reset = false}) async {
    final req = ++_req;
    setState(() {
      if (reset) _items = []; // another role / search: never show the previous one's rows while loading
      _loading = true;
      _loadingMore = false;
      _error = null;
    });
    try {
      final r = await _first();
      if (!mounted || req != _req) return;
      setState(() {
        _items = r.rows;
        _page = 1;
        _received = r.received;
        _total = r.total;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || req != _req) return;
      setState(() {
        // a failed reload keeps the rows already shown; only a first load can end in the error state
        _error = appErrorMessage(e);
        _loading = false;
      });
      if (_items.isNotEmpty) toast(_error!, error: true);
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore || _error != null) return;
    final req = _req;
    setState(() => _loadingMore = true);
    try {
      final r = await _fetch(_role, _page + 1);
      if (!mounted || req != _req) return;
      final known = _items.map((e) => e['id']).toSet();
      setState(() {
        _items = [..._items, ...r.rows.where((u) => !known.contains(u['id']))];
        _page += 1;
        _received += r.received;
        _total = r.total;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || req != _req) return;
      setState(() => _loadingMore = false);
      toast(appErrorMessage(e), error: true);
    }
  }

  void _open(Map<String, dynamic> u) => confirmViewAs(
        context,
        id: (u['id'] as num).toInt(),
        name: '${u['name']}',
        role: '${u['role']}',
      );

  static String _roleName(String role) =>
      switch (role) { 'teacher' => t('معلم', 'Teacher'), 'admin' => 'admin_role_admin'.tr, 'parent' => t('ولي أمر', 'Parent'), _ => t('طالب', 'Student') };

  Widget _row(BuildContext context, Map<String, dynamic> u) {
    final role = '${u['role']}';
    final off = u['is_active'] == false;
    final tight = finTight(context);
    final tag = FinRoleTag(role: role, label: _roleName(role));
    final offTag = off ? AppStatusBadge(label: 'admin_inactive'.tr, tone: AppTone.warning, dense: true) : null;
    final view = AppButton.secondary(
      key: ValueKey('viewas.open.${u['id']}'),
      label: 'a2i_va_open'.tr,
      icon: Icons.visibility_outlined,
      size: AppButtonSize.sm,
      onPressed: () => _open(u),
    );
    return InkWell(
      borderRadius: AppRadius.controlAll,
      onTap: () => _open(u),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Row(children: [
          Expanded(
            child: FinPerson(
              name: '${u['name'] ?? ''}'.trim(),
              url: '${u['image_url'] ?? ''}',
              line: '${u['gmail'] ?? ''}',
              ltr: true,
              badge: tight ? Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [tag, ?offTag]) : offTag,
            ),
          ),
          if (!tight) ...[AppSpace.gapXs, tag],
          AppSpace.gapSm,
          view,
        ]),
      ),
    );
  }

  Widget _whom(BuildContext context) {
    Widget list;
    if (_error != null && _items.isEmpty) {
      list = AppErrorState(message: _error, onRetry: _load);
    } else if (_loading && _items.isEmpty) {
      list = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (_items.isEmpty) {
      list = _search.isNotEmpty
          ? AppEmpty(icon: Icons.search_off_rounded, title: 'ds_no_results'.tr)
          : AppEmpty(icon: Icons.inbox_outlined, title: 'admin_nothing_here_yet'.tr);
    } else {
      list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < _items.length; i++) ...[if (i > 0) const FinDashLine(), _row(context, _items[i])],
        if (_hasMore)
          Center(child: AppButton.ghost(label: t('عرض المزيد', 'Show more'), busy: _loadingMore, onPressed: _loadingMore ? null : _loadMore)),
      ]);
    }
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(t('من تريد أن ترى؟', 'Whose app do you want to see?'), style: AppType.section(context)),
        AppSpace.gapMd,
        AppSearchField(
          key: const ValueKey('viewas.search'),
          hint: t('الاسم أو البريد الإلكتروني', 'Name or email'),
          onChanged: (v) {
            final q = v.trim();
            if (q == _search) return;
            _search = q;
            _load(reset: true);
          },
        ),
        AppSpace.gapSm,
        AppTabs(
          hug: true,
          items: [AppTabItem(t('الكل', 'All')), AppTabItem('a2i_va_students'.tr), AppTabItem('a2i_va_teachers'.tr), AppTabItem('a2i_va_admins'.tr)],
          index: _roles.indexOf(_role),
          onChanged: (i) {
            if (_roles[i] == _role) return;
            _role = _roles[i];
            _load(reset: true);
          },
        ),
        AppSpace.gapSm,
        list,
      ]),
    );
  }

  Widget _latest(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(t('آخر جلسات العرض', 'Latest sessions'), style: AppType.section(context)),
          AppSpace.gapXs,
          FinTimeline(items: [
            for (final s in _sessions.take(5))
              (
                when: finAgo(s.at?.toUtc().toIso8601String()),
                title: s.actorName,
                line: [
                  t('شاهد التطبيق بحساب ${s.targetName ?? '#${s.targetId}'}', 'Saw the app as ${s.targetName ?? '#${s.targetId}'}'),
                  if (s.minutes != null) _minutes(s.minutes!),
                ].join(t('، ', ', ')),
                tone: null,
              ),
          ]),
        ]),
      );

  static String _minutes(int n) =>
      countText(n, ar1: 'دقيقة واحدة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: 'One minute', en: '{n} minutes');

  @override
  Widget build(BuildContext context) {
    if (!isSuperNow(context)) {
      return SupPage(
        kicker: 'a2_people_kicker'.tr, headline: 'a2_viewas_head'.tr,
        title: 'view_as_user'.tr,
        body: Center(child: EmptyState('admin_super_admin_only'.tr, icon: Icons.lock_rounded)),
      );
    }
    final today = AppTime.toZone(AppTime.now());
    bool isToday(DateTime? d) {
      if (d == null) return false;
      final z = AppTime.toZone(d);
      return z.year == today.year && z.month == today.month && z.day == today.day;
    }

    final timed = [for (final s in _sessions) ?s.minutes];
    final preview = _items.where((u) => '${u['role']}' != 'admin').firstOrNull ?? _items.firstOrNull;
    return SupPage(
      kicker: 'view_as_user'.tr,
      headline: 'a2_viewas_head'.tr,
      line: 'a2_viewas_line'.tr,
      title: 'view_as_user'.tr,
      onRefresh: () async => Future.wait([_load(), _loadSessions()]),
      stats: [
        if (_sessions.isNotEmpty) AppHeroStat(value: appNumber(_sessions.where((s) => isToday(s.at)).length), label: t('جلسات العرض اليوم', 'Sessions today')),
        if (timed.isNotEmpty)
          AppHeroStat(value: t('${appNumber((timed.reduce((a, b) => a + b) / timed.length).round())} د', '${(timed.reduce((a, b) => a + b) / timed.length).round()} min'), label: t('متوسط الجلسة', 'Average session')),
        AppHeroStat(value: 'a2i_va_read'.tr, label: 'a2i_va_read_line'.tr),
        AppHeroStat(value: 'a2i_va_logged'.tr, label: 'a2i_va_logged_line'.tr),
      ],
      body: AppRefresh(
        onRefresh: _load,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: SupPage.bodyPadding(context), children: [
          FinSide(
            main: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              _whom(context),
              if (_sessions.isNotEmpty) ...[AppSpace.gapMd, _latest(context)],
            ]),
            side: ViewAsPreviewCard(name: preview == null ? '' : '${preview['name'] ?? ''}'),
          ),
        ]),
      ),
    );
  }
}

/// "This is how it looks": a small phone with the view-only strip of [ViewAsBanner] over a home page in outline.
class ViewAsPreviewCard extends StatelessWidget {
  const ViewAsPreviewCard({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final hero = [k.field.first, k.heroEnd];
    final first = finBareName(name).split(RegExp(r'\s+')).first;
    Widget block(double h) => Container(
          height: h,
          margin: const EdgeInsets.only(bottom: AppSpace.xs),
          decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.control), boxShadow: AppElevation.of(context, 1)),
        );
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(t('هكذا سيبدو', 'This is how it looks'), style: AppType.section(context)),
        AppSpace.gapMd,
        ExcludeSemantics(
          child: Center(
            child: Container(
              width: AppWidth.chip * 1.4,
              padding: const EdgeInsets.all(AppSpace.xs + AppSpace.hair),
              decoration: BoxDecoration(color: k.role(AppRoleAccent.superAdmin).heroEnd, borderRadius: BorderRadius.circular(AppRadius.hero + AppSpace.xs)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.hero),
                child: ColoredBox(
                  color: c.background,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpace.sm - AppSpace.hair),
                      decoration: BoxDecoration(gradient: LinearGradient(colors: [k.hotA, k.hotB])),
                      child: Row(children: [
                        Icon(Icons.visibility_outlined, size: AppIconSize.xs, color: k.hotFg),
                        const SizedBox(width: AppSpace.xxs + AppSpace.hair),
                        Expanded(
                          child: Text(['admin_view_only'.tr, if (name.isNotEmpty) name].join(t('، ', ', ')),
                              maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.overline(context).copyWith(color: k.hotFg, letterSpacing: 0, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: AppSpace.xxs),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
                            decoration: BoxDecoration(color: hero.last, borderRadius: BorderRadius.circular(AppRadius.chip)),
                            child: Text('admin_back_to_admin'.tr,
                                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.overline(context).copyWith(color: c.onHero, letterSpacing: 0)),
                          ),
                        ),
                      ]),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.md, AppSpace.sm, AppSpace.xl + AppSpace.xs),
                      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: hero)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(first.isEmpty ? t('صباح الخير', 'Good morning') : t('صباح الخير يا $first', 'Good morning, $first'),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: k.warmOnDark)),
                        const SizedBox(height: AppSpace.xxs),
                        Text(t('لديك حصتان اليوم', 'You have two lessons today'),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -AppSpace.lg),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm - AppSpace.hair),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          block(AppSpace.xxxl + AppSpace.md),
                          block(AppSpace.xxxl * 2),
                          block(AppSpace.xxxl + AppSpace.xl),
                          block(AppSpace.xxl),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
        AppSpace.gapSm,
        Text(t('شريط ثابت فوق كل الشاشات، وزر يعيدك إلى لوحة التحكم.', 'A strip stays above every screen, with a button back to the dashboard.'),
            textAlign: TextAlign.center, style: AppType.meta(context)),
      ]),
    );
  }
}

/// Banner shown over EVERY screen while view-as is on. Wrap the app in main.dart's `builder`.
class ViewAsBanner extends StatelessWidget {
  const ViewAsBanner({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Logging out while in view-as left the mode ON (every later request kept sending X-View-As).
    final signedIn = context.select<MyAuthProvider, bool>(
      (a) => a.isAuthenticated,
    );
    if (!signedIn && ViewAsState.active) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => ViewAsState.instance.stop(),
      );
    }
    return _banner(context);
  }

  Widget _banner(BuildContext context) => ListenableBuilder(
    listenable: ViewAsState.instance,
    builder: (_, _) {
      final active = ViewAsState.active;
      final s = ViewAsState.instance;
      return Column(
        children: [
          if (active)
            Directionality(
              textDirection: pageDirection,
              child: Material(
                color: context.colors.warning,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.sm,
                      vertical: AppSpace.xs,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.visibility_rounded,
                          color: context.colors.onHero,
                          size: 18,
                        ),
                        const SizedBox(width: AppSpace.xs),
                        Expanded(
                          child: Text(
                            '${'admin_view_only'.tr}: ${s.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.label(context).copyWith(color: context.colors.onHero, fontWeight: FontWeight.w600, decoration: TextDecoration.none),
                          ),
                        ),
                        const SizedBox(width: AppSpace.xs),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: context.colors.onHero,
                            foregroundColor: context.colors.warning,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                          ),
                          icon: const Icon(
                            Icons.admin_panel_settings_rounded,
                            size: 18,
                          ),
                          label: Text(
                            'admin_back_to_admin'.tr,
                            style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600),
                          ),
                          onPressed: exit,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          // Keyed: the app (Navigator) keeps its state when the banner is added / removed.
          // The banner already covers the status bar — the page below must not add that padding again.
          Expanded(
            key: const ValueKey('app_content'),
            child: MediaQuery.removePadding(
              context: context,
              removeTop: active,
              child: child,
            ),
          ),
        ],
      );
    },
  );

  /// Optional override (main.dart can still set it). Without it, [exit] finds the app's root
  /// Navigator itself, so "Back to admin" works with no extra wiring.
  static VoidCallback? onExit;

  /// Leaves view-as mode and returns to the admin dashboard.
  static void exit() {
    ViewAsState.instance.stop();
    (onExit ?? _goToAdmin)();
  }

  static void _goToAdmin() {
    NavigatorState? nav;
    void visit(Element e) {
      if (nav != null) return;
      if (e is StatefulElement && e.state is NavigatorState) {
        nav = e.state as NavigatorState;
        return;
      }
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    nav?.pushNamedAndRemoveUntil('/admin_dashboard', (r) => false);
  }
}

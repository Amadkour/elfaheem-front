// lib/features/profile/compalints/complaints_hub_page.dart
//
// THE Complaints page of the profile / settings tab for every role except the super admin, who keeps the admin
// console (D-086). One page:
//   • "New complaint" — to the app team (NewComplaintScreen, form only) or, for a member of organizations, to one
//     of them (the organization's composer, a department inbox)
//   • My complaints — platform + organization complaints I filed, unread replies first, tap → its thread
//   • To resolve — non-students / non-parents (and anyone who has rows there): the complaints I handle, most urgent
//     first, with quick Start / Resolve; Reply and a tap open the staff thread
// Data: ComplaintsHubController (complaints_hub_data.dart); the look: ComplaintsHubView (complaints_hub_widgets.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/parent/pa_complaints_view.dart';
import 'package:flutter_education_app/features/parent/pa_kit.dart' show paRole;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_side_sheet.dart' show AppSheetMode, showAppSideSheet;
import 'package:provider/provider.dart';

import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/org/org_member_space.dart' show OrgMyComplaintThread, showComplaintComposer;
import 'package:flutter_education_app/features/org/org_services_pages.dart' show OrgComplaintThreadScreen;
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_data.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_model.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_widgets.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_screen.dart' show ComplaintDetailScreen;
import 'package:flutter_education_app/features/profile/compalints/new_complaint_screen.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/admin/adm_kit.dart' show admRole;
import 'package:flutter_education_app/features/admin/sup/sup_kit.dart' show SupHeroButton, SupPage;

/// Opens the page (profile tile, parent "More", the `support` deep link without an id).
Future<void> openComplaintsHub(NavigatorState nav) => nav.push(MaterialPageRoute(
    settings: const RouteSettings(name: '/help-center'), builder: (_) => const ComplaintsHubPage()));

class ComplaintsHubPage extends StatefulWidget {
  const ComplaintsHubPage({super.key, this.initialSegment = HubSegment.mine});
  final HubSegment initialSegment;

  @override
  State<ComplaintsHubPage> createState() => _ComplaintsHubPageState();
}

class _ComplaintsHubPageState extends State<ComplaintsHubPage> {
  late final ComplaintsHubController _ctl;
  final _search = TextEditingController();
  late HubSegment _segment = widget.initialSegment;
  late HubFilter _filter = defaultFilter(widget.initialSegment);
  final Set<String> _busy = {};

  /// The platform complaint open beside the list on a wide student page.
  HubRow? _open;

  /// The person's organizations (id · name · logo), from the mode switcher's overview.
  List<(int, HubName, String?)> get _orgs {
    if (!AppConfig.orgsEnabled) return const [];
    final out = <(int, HubName, String?)>[];
    for (final e in AppModeController.instance.liveEntries) {
      final o = e['organization'];
      if (o is! Map) continue;
      final id = int.tryParse('${o['id'] ?? ''}');
      final name = HubName.of(o);
      if (id != null && name != null) out.add((id, name, o['logo_url']?.toString()));
    }
    return out;
  }

  @override
  void initState() {
    super.initState();
    final auth = context.read<MyAuthProvider>();
    if (const {'admin', 'super-admin', 'developer'}.contains(auth.currentUser?.role) && widget.initialSegment == HubSegment.mine) {
      _segment = HubSegment.toResolve;
      _filter = defaultFilter(HubSegment.toResolve);
    }
    _ctl = ComplaintsHubController(
      myId: auth.currentUser?.id ?? 0,
      orgNames: {for (final (id, name, _) in _orgs) id: name},
    )..addListener(_changed);
    _search.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ctl.refresh();
    });
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctl
      ..removeListener(_changed)
      ..dispose();
    _search.dispose();
    super.dispose();
  }

  bool get _showToResolve =>
      offersToResolve(role: context.read<MyAuthProvider>().currentUser?.role, hasRows: _ctl.toResolve.isNotEmpty);

  void _setSegment(HubSegment s) => setState(() {
        if (s == _segment) return;
        _segment = s;
        _filter = defaultFilter(s);
      });

  Future<void> _new() async {
    final orgs = _orgs;
    if (orgs.isEmpty) return _newPlatform();
    await showAppSheet<void>(
      context,
      (ctx) => HubDestinationSheet(
        orgs: orgs,
        onApp: () {
          Navigator.pop(ctx);
          _newPlatform();
        },
        onOrg: (id) {
          Navigator.pop(ctx);
          _newOrg(orgs.firstWhere((o) => o.$1 == id));
        },
      ),
    );
  }

  Future<void> _newPlatform() async {
    // a teacher writes it in a sheet (Tea2Account newcomplaint), everyone else on a page; switched off, the page says so
    final sheet = context.read<MyAuthProvider>().currentUser?.role == 'teacher' && !AppConfig.disableList.contains('new_complaint');
    Widget form(BuildContext _) => ChangeNotifierProvider<ComplaintProvider>(
          create: (_) => ComplaintProvider(),
          child: NewComplaintScreen(formOnly: true, sheet: sheet),
        );

    final sent = sheet
        ? await showAppSideSheet<Object?>(context, mode: AppSheetMode.side, builder: form)
        : await Navigator.of(context).push<Object?>(MaterialPageRoute(builder: form));
    if (!mounted || sent == null) return;
    _setSegment(HubSegment.mine);
    await _ctl.refresh(quiet: true, toResolveToo: false);
  }

  Future<void> _newOrg((int, HubName, String?) org) async {
    final sent = await showComplaintComposer(context, {'id': org.$1, 'name_ar': org.$2.ar, 'name_en': org.$2.en});
    if (!mounted || !sent) return;
    _setSegment(HubSegment.mine);
    await _ctl.refresh(quiet: true, toResolveToo: false);
  }

  Future<void> _openRow(HubRow r) async {
    _ctl.markRead(r);
    if (r.source == HubSource.platform && _splitWanted) {
      setState(() => _open = r);
      return;
    }
    final Widget page;
    if (r.source == HubSource.platform) {
      page = ChangeNotifierProvider<ComplaintProvider>(
        create: (_) => ComplaintProvider(),
        child: ComplaintDetailScreen(complaintId: r.id),
      );
    } else if (r.mine) {
      page = OrgMyComplaintThread(id: r.id);
    } else {
      page = OrgComplaintThreadScreen(id: r.id, orgId: r.orgId, canAct: r.canAct);
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) await _ctl.refresh(quiet: true);
  }

  bool get _splitWanted =>
      const {'student', 'teacher'}.contains(context.read<MyAuthProvider>().currentUser?.role) && MediaQuery.sizeOf(context).width >= 900;

  Future<void> _action(HubRow r, HubAction a) async {
    final to = statusAfter(a);
    if (to == null) return _openRow(r);
    setState(() => _busy.add(r.key));
    final ok = await _ctl.setStatus(r, to);
    if (!mounted) return;
    setState(() => _busy.remove(r.key));
    showAppNotice(
      ok ? (to == HubStatus.resolved ? 'chub_resolved_toast' : 'chub_started_toast').tr : 'chub_action_failed'.tr,
      error: !ok,
    );
  }

  /// The admin's page: the support hero (open tickets, the urgent ones, what is in progress, resolved) over the same
  /// list, which keeps its segments, filters, search, New and the row actions.
  Widget _adminPage(HubSegment seg, bool show) {
    final rows = show ? _ctl.toResolve : _ctl.mine;
    bool active(HubRow r) => r.status == HubStatus.open || r.status == HubStatus.inProgress || r.status == HubStatus.waiting;
    final open = rows.where((r) => r.status == HubStatus.open).length;
    final working = rows.where((r) => r.status == HubStatus.inProgress || r.status == HubStatus.waiting).length;
    final urgent = rows.where((r) => active(r) && (r.priority == 'urgent' || r.priority == 'high')).length;
    final resolved = rows.where((r) => r.status == HubStatus.resolved || r.status == HubStatus.closed).length;
    final openText = countText(open + working,
        ar1: 'تذكرة مفتوحة', ar2: 'تذكرتان مفتوحتان', arFew: '{n} تذاكر مفتوحة', arMany: '{n} تذكرة مفتوحة', ar0: 'لا تذاكر مفتوحة',
        en1: '1 open ticket', en: '{n} open tickets', en0: 'No open tickets');
    final urgentText = urgent == 0
        ? ''
        : '، ${countText(urgent, ar1: 'وحدة عاجلة', ar2: 'ثنتين عاجلة', arFew: '{n} عاجلة', arMany: '{n} عاجلة', en1: 'one urgent', en: '{n} urgent')}';
    return SupPage(
      pageKey: const ValueKey('complaints'),
      role: admRole(context),
      title: 'chub_title'.tr,
      kicker: 'a2f_sup_kicker'.tr,
      headline: '$openText$urgentText',
      line: 'a2f_sup_line'.tr,
      onRefresh: _ctl.refresh,
      width: AppWidth.wide,
      actions: [SupHeroButton(key: const ValueKey('chub.new'), label: 'chub_new'.tr, icon: Icons.add_rounded, onTap: _new)],
      stats: [
        AppHeroStat(value: '$open', label: 'a2f_sup_open'.tr),
        AppHeroStat(value: '$working', label: 'a2f_sup_working'.tr),
        AppHeroStat(value: '$urgent', label: 'a2f_sup_urgent'.tr),
        AppHeroStat(value: '$resolved', label: 'a2f_sup_resolved'.tr),
      ],
      body: ComplaintsHubView(
        admin: true,
        segment: seg,
        showToResolve: show,
        mine: _ctl.mine,
        toResolve: _ctl.toResolve,
        filter: _filter,
        query: _search.text,
        now: DateTime.now().toUtc(),
        searchController: _search,
        loading: seg == HubSegment.mine ? _ctl.loadingMine : _ctl.loadingToResolve,
        failed: seg == HubSegment.mine ? _ctl.mineFailed : _ctl.toResolveFailed,
        busy: _busy,
        onSegment: _setSegment,
        onFilter: (f) => setState(() => _filter = f),
        onNew: _new,
        onOpen: _openRow,
        onAction: _action,
        onRefresh: _ctl.refresh,
        onClearFilters: () => setState(() {
          _search.clear();
          _filter = defaultFilter(seg);
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LangProvider>(); // re-translate when the language changes
    final show = _showToResolve;
    final seg = show ? _segment : HubSegment.mine;
    // a student's help center wears the chat area and the kit's top bar (redesign S-C, Stu1Comm?screen=complaints)
    final student = context.read<MyAuthProvider>().currentUser?.role == 'student';
    // a teacher's page wears the teacher hero (redesign T2b, Tea2Account complaints)
    final teacher = context.read<MyAuthProvider>().currentUser?.role == 'teacher';
    // a platform admin's page wears the admin frame (redesign A2x/f, AdmSupport?screen=tickets)
    final role = context.read<MyAuthProvider>().currentUser?.role;
    if (role == 'admin' || role == 'super-admin' || role == 'developer') return _adminPage(seg, show);
    // a parent writes the complaint in place, beside the list (Pa2Shared?screen=complaints)
    if (role == 'parent' && !show) {
      return paRole(Builder(
        builder: (context) => BasePage(
          key: const ValueKey('complaints'),
          appBar: ScreenAppBar(title: 'chub_title'.tr, actions: [AppRefreshAction(onRefresh: _ctl.refresh)]),
          child: PaComplaintsView(
            rows: _ctl.mine,
            loading: _ctl.loadingMine,
            failed: _ctl.mineFailed,
            onOpen: _openRow,
            onSent: () => _ctl.refresh(quiet: true, toResolveToo: false),
            onRefresh: _ctl.refresh,
            onFullForm: _newPlatform,
            onOrganization: _orgs.isEmpty ? null : _new,
          ),
        ),
      ));
    }
    // a teacher's wide page opens on its first complaint (Tea2Account complaints: the thread is never empty)
    final open = _open ?? (teacher && seg == HubSegment.mine && _splitWanted ? visibleRows(_ctl.mine, seg, _filter, _search.text, DateTime.now().toUtc()).where((r) => r.source == HubSource.platform).firstOrNull : null);
    final page = BasePage(
      key: const ValueKey('complaints'),
      useWebCard: !student && !teacher,
      width: AppWidth.content,
      appBar: student || teacher
          ? AppHeader(title: 'chub_title'.tr, actions: [AppRefreshAction(onRefresh: _ctl.refresh)])
          : ScreenAppBar(title: 'chub_title'.tr, actions: [AppRefreshAction(onRefresh: _ctl.refresh)]),
      child: SafeArea(
        child: Column(children: [
          Expanded(
            child: ComplaintsHubView(
              segment: seg,
              showToResolve: show,
              mine: _ctl.mine,
              toResolve: _ctl.toResolve,
              filter: _filter,
              query: _search.text,
              now: DateTime.now().toUtc(),
              searchController: _search,
              loading: seg == HubSegment.mine ? _ctl.loadingMine : _ctl.loadingToResolve,
              failed: seg == HubSegment.mine ? _ctl.mineFailed : _ctl.toResolveFailed,
              busy: _busy,
              onSegment: _setSegment,
              onFilter: (f) => setState(() => _filter = f),
              onNew: _new,
              onOpen: _openRow,
              onAction: _action,
              onRefresh: _ctl.refresh,
              teacher: teacher,
              student: student,
              openKey: open?.key,
              detail: (student || teacher) && open != null
                  ? ChangeNotifierProvider<ComplaintProvider>(
                      key: ValueKey('chub.detail.${open.id}'),
                      create: (_) => ComplaintProvider(),
                      child: ComplaintDetailScreen(complaintId: open.id, embedded: true),
                    )
                  : null,
              onClearFilters: () => setState(() {
                _search.clear();
                _filter = defaultFilter(seg);
              }),
            ),
          ),
        ]),
      ),
    );
    if (teacher) return T2Scope(child: page);
    return student ? AppAreaScope(area: AppArea.chat, child: page) : page;
  }
}

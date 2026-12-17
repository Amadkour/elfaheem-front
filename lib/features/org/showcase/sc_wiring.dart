// lib/features/org/showcase/sc_wiring.dart — where the Projects Showcase plugs into the rest of the app (D-2745):
// the org dashboard's Academic section, the member dashboard's quick actions and the deep links AppNavigator opens
// (module `showcase` from a push / notification / inbox action, `org_showcase` from an org task row). Every page
// is built by a `deferredSc*` factory (deferred_screens.dart), so this file stays light. Kill switch `org.showcase`
// (org-manageable): hidden features disappear.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart'
    show deferredScCuration, deferredScMine, deferredScProject, deferredScVitrine;
import 'package:provider/provider.dart';

import '../../admin/admin_common.dart' show asInt, t;
import '../org_providers.dart' show OrgSession;

/// The module's kill switch (`org.showcase`, feature_catalog.py).
bool scEnabled() => !AppConfig.disableList.contains('org.showcase');

/// Opens the board: anyone the server's board accepts, an org-wide or a department grant of `showcase: view` (the
/// board filters by department). What a view-only staff member may not do is hidden by [scCanApprove] /
/// [scCanUpdate].
bool scCanCurate(OrgSession s) => s.isOrgAdmin || s.canAny('showcase', 'view');

/// Decide, feature, recommend (`showcase: approve` somewhere; the server re-checks the project's department).
bool scCanApprove(OrgSession s) => s.isOrgAdmin || s.canAny('showcase', 'approve');

/// Edit the data, archive, restore (`showcase: update` somewhere).
bool scCanUpdate(OrgSession s) => s.isOrgAdmin || s.canAny('showcase', 'update');

/// The faculty-wide curator who may change the settings (`PUT …/showcase/settings`, the server re-checks).
bool scCanSettings(OrgSession s) => s.isOrgAdmin || s.can('showcase', 'approve');

/// The org dashboard's «الأكاديمي» entries: (key, label, icon, page). `showcase` is the review board (the inbox
/// row / attention item `{tab: academics, sub: showcase}` opens it); `showcase_front` is the main page.
List<(String, String, IconData, Widget)> scAcademicSubs(OrgSession s) {
  final oid = s.currentId;
  if (!scEnabled() || oid == null) return const [];
  final logo = '${s.current?['logo_url'] ?? ''}';
  return [
    ('showcase_front', t('معرض المشاريع', 'Projects showcase'), Icons.emoji_objects_rounded,
        deferredScVitrine(orgId: oid, orgName: s.name, logoUrl: logo.isEmpty ? null : logo, canSettings: scCanSettings(s), showBack: false)),
    if (scCanCurate(s))
      ('showcase', t('تنظيم المعرض', 'Organize the showcase'), Icons.fact_check_rounded,
          deferredScCuration(orgId: oid, canSettings: scCanSettings(s), canApprove: scCanApprove(s), canUpdate: scCanUpdate(s), embedded: true)),
  ];
}

/// The member dashboard's quick action «معرض المشاريع» (every member of [org]).
List<Widget> scMemberPills(BuildContext context, Map<String, dynamic> org,
    Widget Function({required IconData icon, required String label, required VoidCallback onTap}) pill) {
  final oid = asInt(org['id']);
  if (!scEnabled() || oid <= 0) return const [];
  return [
    pill(
      icon: Icons.emoji_objects_rounded,
      label: t('معرض المشاريع', 'Projects showcase'),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/showcase'),
          builder: (_) => deferredScVitrine(orgId: oid, orgName: _nameOf(org), logoUrl: _logoOf(org)))),
    ),
  ];
}

/// The faculty-wide settings right when [orgId] is the organization open in the dashboard (else false: the
/// settings stay on the dashboard's own entry).
bool _canSettingsFor(BuildContext ctx, int orgId) {
  try {
    final s = ctx.read<OrgSession>();
    return s.currentId == orgId && scCanSettings(s);
  } catch (_) {
    return false;
  }
}

/// The board's approve / update rights when [orgId] is the organization open in the dashboard; another organization
/// (a push for it) keeps every action and the server answers for it.
(bool, bool) _boardRightsFor(BuildContext ctx, int orgId) {
  try {
    final s = ctx.read<OrgSession>();
    if (s.currentId == orgId) return (scCanApprove(s), scCanUpdate(s));
  } catch (_) {}
  return (true, true);
}

/// A deep link: `showcase` / `org_showcase` with the project id. `focus: consent | endorse` (an inbox to-do) opens
/// «مشاريعي», where the consent card and the endorsement are; `focus: review` the board; anything else the project.
/// Without a project id: the main page. False when the module is off (the caller falls back).
Future<bool> scOpenLink(NavigatorState nav, BuildContext ctx, {required int orgId, int? projectId, String focus = ''}) async {
  if (!scEnabled() || orgId <= 0) return false;
  final Widget page;
  if (focus == 'consent' || focus == 'endorse') {
    page = deferredScMine(orgId: orgId);
  } else if (focus == 'review') {
    final (approve, update) = _boardRightsFor(ctx, orgId);
    page = deferredScCuration(orgId: orgId, canSettings: _canSettingsFor(ctx, orgId), canApprove: approve, canUpdate: update);
  } else if (projectId != null && projectId > 0) {
    page = deferredScProject(orgId: orgId, projectId: projectId);
  } else {
    page = deferredScVitrine(orgId: orgId);
  }
  await nav.push(MaterialPageRoute<void>(settings: const RouteSettings(name: '/showcase'), builder: (_) => page));
  return true;
}

String _nameOf(Map<String, dynamic> org) {
  final n = OrgSession.nameOf(org);
  return n.isNotEmpty ? n : '${org['name'] ?? ''}';
}

String? _logoOf(Map<String, dynamic> org) {
  final l = '${org['logo_url'] ?? ''}'.trim();
  return l.isEmpty ? null : l;
}

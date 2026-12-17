// lib/features/org/showcase/sc_routes.dart — the Projects Showcase pages built from plain values (D-2745), so
// `deferred_screens.dart` can load the whole module as ONE deferred part (`deferredSc*` factories) and an eager file
// (the org dashboards, `sc_wiring.dart`) never imports a showcase page.
//
//   scVitrineRoute    «معرض المشاريع» with every callback wired: «أضف مشروعك» → the wizard, Edit → the wizard on the
//                     project, «مشاريعي», «تنظيم المعرض» (curators), reload on `showcase_updated`
//   scProjectRoute    one project page (a shared link, a task row, a notification)
//   scMineRoute       «مشاريعي» (consents and projects to endorse arrive here from the inbox)
//   scCurationRoute   «تنظيم المعرض»: pushed (OrgPushedPage) or embedded in the dashboard's Academic section
//
// Every page reloads on the live event `showcase_updated {org_id, project_id}` of ITS organization (ScLiveReload):
// no timers.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:provider/provider.dart';

import '../../admin/admin_common.dart' show asInt;
import 'sc_api.dart';
import 'sc_curation_page.dart';
import 'sc_mine_page.dart';
import 'sc_models.dart';
import 'sc_project_page.dart';
import 'sc_submit_wizard.dart';
import 'sc_vitrine_page.dart';

/// Ticks when the server says a showcase project of [orgId] changed (an event without `org_id` ticks too).
class ScLiveReload extends ChangeNotifier {
  ScLiveReload(this.orgId) {
    _sub = LiveEvents.instance.listen({LiveEvents.showcaseUpdated}, (e) {
      final o = e.data['org_id'];
      if (o == null || asInt(o) == orgId) notifyListeners();
    });
  }

  final int orgId;
  StreamSubscription<LiveEvent>? _sub;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// Holds one [ScLiveReload] for the life of the page under it.
class ScLiveHost extends StatefulWidget {
  const ScLiveHost({super.key, required this.orgId, required this.builder});

  final int orgId;
  final Widget Function(BuildContext context, Listenable reload) builder;

  @override
  State<ScLiveHost> createState() => _ScLiveHostState();
}

class _ScLiveHostState extends State<ScLiveHost> {
  late final ScLiveReload _reload = ScLiveReload(widget.orgId);

  @override
  void dispose() {
    _reload.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _reload);
}

/// The signed-in user (left out of the wizard's people picker); null in a bare test.
int? _me(BuildContext context) {
  try {
    return context.read<MyAuthProvider>().currentUser?.id;
  } catch (_) {
    return null;
  }
}

Future<void> _push(BuildContext context, Widget page, {String? name}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(settings: RouteSettings(name: name), builder: (_) => page));

Future<void> _openWizard(BuildContext context, ScApi api, {ScProject? initial}) =>
    _push(context, ScSubmitWizardPage(api: api, initial: initial, userId: _me(context)), name: '/showcase/submit');

Future<void> _openMine(BuildContext context, ScApi api, int orgId) => _push(
      context,
      ScLiveHost(
        orgId: orgId,
        builder: (ctx, reload) => ScMinePage(
          api: api,
          userId: _me(ctx),
          reload: reload,
          onOpen: (c) => _push(ctx, _project(ctx, api, orgId, c.id, initial: c), name: '/showcase/project/${c.id}'),
        ),
      ),
      name: '/showcase/mine',
    );

Widget _project(BuildContext context, ScApi api, int orgId, int projectId, {ScCard? initial}) => ScProjectPage(
      api: api,
      projectId: projectId,
      orgId: orgId,
      initial: initial,
      onEdit: (p) => _openWizard(context, api, initial: p),
    );

/// «معرض المشاريع». [showBack] null = a back button when the page was pushed; false inside the dashboard.
Widget scVitrineRoute({required int orgId, String orgName = '', String? logoUrl, bool canSettings = false, bool? showBack}) {
  final api = RemoteScApi(orgId);
  return ScLiveHost(
    orgId: orgId,
    builder: (context, reload) => ScVitrinePage(
      api: api,
      orgId: orgId,
      orgName: orgName,
      logoUrl: logoUrl,
      reload: reload,
      showBack: showBack,
      onAdd: () => _openWizard(context, api),
      onEdit: (p) => _openWizard(context, api, initial: p),
      onMine: () => _openMine(context, api, orgId),
      onCurate: () => _push(context, scCurationRoute(orgId: orgId, canSettings: canSettings), name: '/showcase/curation'),
    ),
  );
}

/// One project's page.
Widget scProjectRoute({required int orgId, required int projectId}) =>
    Builder(builder: (context) => _project(context, RemoteScApi(orgId), orgId, projectId));

/// «مشاريعي».
Widget scMineRoute({required int orgId}) {
  final api = RemoteScApi(orgId);
  return ScLiveHost(
    orgId: orgId,
    builder: (ctx, reload) => ScMinePage(
      api: api,
      userId: _me(ctx),
      reload: reload,
      onOpen: (c) => _push(ctx, _project(ctx, api, orgId, c.id, initial: c), name: '/showcase/project/${c.id}'),
    ),
  );
}

/// «تنظيم المعرض». [embedded] = the board alone, for the dashboard's Academic section (its own header is there).
Widget scCurationRoute({required int orgId, bool canSettings = false, bool canApprove = true, bool canUpdate = true, bool embedded = false}) => ScLiveHost(
      orgId: orgId,
      builder: (context, reload) => embedded
          ? ScCurationView(api: RemoteScApi(orgId), canSettings: canSettings, canApprove: canApprove, canUpdate: canUpdate, reload: reload)
          : ScCurationPage(orgId: orgId, canSettings: canSettings, canApprove: canApprove, canUpdate: canUpdate, reload: reload),
    );

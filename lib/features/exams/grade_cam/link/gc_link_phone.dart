// Grade Cam phone link (D-2866): the phone's side, and the page the app link opens.
//
//   GcLinkIncoming    runs from start-up on a phone (main.dart): a computer of the same account asked for the camera
//                     (`grade_cam_link` {device: web, state: waiting}) → «افتح الكاميرا لرصد الدرجات» above whatever is
//                     open. The visible push of the same request is opened by AppNavigator (module grade_cam_link).
//   GcLinkPhonePage   that session's camera: the session is read from the server, kept on the phone like any other
//                     (a killed app loses nothing), every accepted cover goes out through the outbox, a fix made on
//                     the computer comes back; a line under the counter says linked · sending · offline.
//   GcLinkRouteEntry  the `exams.grade_cam.link` page: the camera on a phone app, the live sheet on a computer, and
//                     "get the app" in a phone's browser (the reading needs the app).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/live/live_events_client.dart';
import 'package:flutter_education_app/core/offline/app_connectivity.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/get_app/get_app_sheet.dart' show showGetAppSheet;
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';

import '../grade_cam_deps.dart';
import '../grade_cam_entry.dart' show kGradeCamFeatureKey, gradeCamAllowedFor;
import '../grade_cam_screens.dart' show GcCameraScreen;
import '../grade_cam_session.dart';
import 'gc_link_api.dart';
import 'gc_link_controller.dart';
import 'gc_link_outbox.dart';
import 'gc_link_phone_view.dart';
import 'gc_link_web_page.dart';
import 'gc_link_web_view.dart' show GcLinkBlock, GcLinkBlockedView;

/// The route name of the phone's linked camera (one at a time).
const kGcLinkPhoneRoute = '/grade-cam/link/phone';

bool get gcLinkSwitchedOff => AppConfig.disableList.contains(kGradeCamFeatureKey) || AppConfig.disableList.contains(kGcPhoneLinkFeatureKey);

/// Opens [clientId]'s camera on this phone (a push tap, the prompt, the home's card).
Future<void> openGcLinkPhone(NavigatorState nav, String clientId) async {
  if (GcLinkPhonePage.openId == clientId) return;
  await nav.push<void>(MaterialPageRoute<void>(settings: const RouteSettings(name: kGcLinkPhoneRoute), builder: (_) => GcLinkPhonePage(clientId: clientId)));
}

class GcLinkIncoming {
  GcLinkIncoming._();
  static final GcLinkIncoming instance = GcLinkIncoming._();

  bool _started = false;
  String? _showing;

  void start() {
    if (_started || kIsWeb) return;
    _started = true;
    LiveEventsClient.instance.bind();
    LiveEvents.instance.listen({LiveEvents.gradeCamLink}, _onEvent);
  }

  void _onEvent(LiveEvent e) {
    if (gcLinkDeviceOf(e.data['device']) != GcLinkDevice.web || gcLinkStateOf(e.data['state']) != GcLinkState.waiting) return;
    final id = '${e.data['client_id'] ?? ''}';
    if (id.isNotEmpty) unawaited(prompt(id));
  }

  /// Shows the prompt for [clientId] unless it is already open here or switched off.
  Future<void> prompt(String clientId, {String? title}) async {
    if (gcLinkSwitchedOff || _showing == clientId || GcLinkPhonePage.openId == clientId) return;
    final nav = navigatorKey.currentState;
    final ctx = navigatorKey.currentContext;
    if (nav == null || ctx == null) return;
    try {
      final auth = ctx.read<MyAuthProvider>();
      if (!auth.isAuthenticated || !gradeCamAllowedFor(auth.currentUser?.role)) return;
    } catch (_) {
      return;
    }
    _showing = clientId;
    var t = title ?? '';
    if (t.isEmpty) {
      try {
        t = (await GcHttpLinkApi().fetch(clientId)).title;
      } catch (_) {}
    }
    try {
      await nav.push<void>(PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 180),
        settings: const RouteSettings(name: '/grade-cam/link/prompt'),
        pageBuilder: (context, _, _) => BasePage(
          enableFooterWidget: false,
          child: GcLinkPromptBody(
            title: t,
            onOpen: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
                settings: const RouteSettings(name: kGcLinkPhoneRoute), builder: (_) => GcLinkPhonePage(clientId: clientId))),
            onLater: () => Navigator.of(context).pop(),
          ),
        ),
      ));
    } finally {
      _showing = null;
    }
  }
}

// ------------------------------------------------------------------------------------------------ the camera

class GcLinkPhonePage extends StatefulWidget {
  const GcLinkPhonePage({super.key, required this.clientId, this.deps, this.api, this.kv});
  final String clientId;
  final GradeCamDeps? deps;
  final GcLinkApi? api;
  final GcLinkKv? kv;

  /// The session whose camera is open on this phone now.
  static String? openId;

  @override
  State<GcLinkPhonePage> createState() => _GcLinkPhonePageState();
}

/// Syncs whose page closed with changes still unsent: they keep trying until the server has everything.
final Set<GcLinkSync> _draining = {};

class _GcLinkPhonePageState extends State<GcLinkPhonePage> {
  late final GradeCamDeps _deps = widget.deps ?? GradeCamDeps();
  late final GcLinkApi _api = widget.api ?? GcHttpLinkApi();
  GcSession? _session;
  GcLinkSync? _sync;
  GcLinkPresence? _presence;
  GcLinkHub? _hub;
  GcLinkFailure? _failure;
  bool _endedShown = false;

  @override
  void initState() {
    super.initState();
    GcLinkPhonePage.openId = widget.clientId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  Future<void> _open() async {
    setState(() => _failure = null);
    try {
      final remote = await _api.fetch(widget.clientId);
      if (remote.setup == null) throw const GcLinkError(GcLinkFailure.notFound);
      if (!mounted) return;
      final user = _deps.user(context);
      final repo = await _deps.repo();
      var s = await repo.open(widget.clientId);
      if (s == null) {
        final covers = [for (final w in remote.covers) if (!w.deleted) w.cover];
        var next = 1;
        for (final c in covers) {
          if (c.seq >= next) next = c.seq + 1;
        }
        final now = DateTime.now().toUtc();
        s = GcSession(
          id: widget.clientId,
          mode: remote.mode,
          setup: remote.setup!,
          title: remote.title,
          createdBy: user,
          createdAt: now,
          store: repo.store,
          covers: covers,
          nextSeq: next,
        );
        await repo.store.saveSession(s.id, Uint8List.fromList(utf8.encode(jsonEncode(s.toJson()))));
      }
      s.actor = user;
      s.linked = true;
      final sync = GcLinkSync(session: s, api: _api, kv: widget.kv ?? PrefsGcLinkKv());
      await sync.start(remote: remote);
      final presence = GcLinkPresence(api: _api, clientId: widget.clientId, device: GcLinkDevice.phone);
      final hub = GcLinkHub(sync: sync, presence: presence, online: AppConnectivity.instance.online)..start();
      if (!mounted) {
        hub.dispose();
        presence.dispose();
        sync.dispose();
        return;
      }
      sync.addListener(_changed);
      presence.addListener(_changed);
      AppConnectivity.instance.online.addListener(_changed);
      setState(() {
        _session = s;
        _sync = sync;
        _presence = presence;
        _hub = hub;
      });
      unawaited(presence.set(GcLinkState.open));
    } catch (e) {
      if (mounted) setState(() => _failure = gcLinkFailureOf(e));
    }
  }

  void _changed() {
    if (!mounted) return;
    final p = _presence;
    if (p != null && p.otherEnded && !_endedShown) {
      _endedShown = true;
      showAppNotice('gc_link_phone_ended'.tr);
    }
    setState(() {});
  }

  @override
  void dispose() {
    if (GcLinkPhonePage.openId == widget.clientId) GcLinkPhonePage.openId = null;
    final p = _presence, s = _sync;
    if (_hub != null) AppConnectivity.instance.online.removeListener(_changed);
    _hub?.dispose();
    s?.removeListener(_changed);
    p?.removeListener(_changed);
    if (p != null) unawaited(p.set(GcLinkState.closed).whenComplete(p.dispose));
    if (s != null) {
      if (s.outbox.pending == 0 || s.failure != null) {
        s.dispose();
      } else {
        _drain(s);
      }
    }
    super.dispose();
  }

  void _drain(GcLinkSync s) {
    _draining.add(s);
    final online = AppConnectivity.instance.online;
    void back() {
      if (online.value) s.outbox.retryNow();
    }

    void done() {
      if (s.outbox.pending > 0 && s.failure == null) return;
      online.removeListener(back);
      s.removeListener(done);
      _draining.remove(s);
      s.dispose();
    }

    online.addListener(back);
    s.addListener(done);
  }

  void _onRunning(bool running) {
    final p = _presence;
    if (p == null || p.otherEnded) return;
    unawaited(p.set(running ? GcLinkState.scanning : GcLinkState.open));
  }

  GcLinkPhoneState get _bannerState {
    final p = _presence, s = _sync;
    if (p != null && p.otherEnded) return GcLinkPhoneState.ended;
    if (s == null) return GcLinkPhoneState.linked;
    if (s.outbox.waitingForNetwork || !(_hub?.online ?? true)) return GcLinkPhoneState.offline;
    return s.outbox.pending > 0 ? GcLinkPhoneState.sending : GcLinkPhoneState.linked;
  }

  @override
  Widget build(BuildContext context) {
    final f = _failure ?? _sync?.failure ?? _presence?.failure;
    final s = _session;
    if (f != null && f != GcLinkFailure.offline) {
      return BasePage(
        enableFooterWidget: false,
        appBar: AppHeader(title: 'gc_link_use_your_phone_camera'.tr),
        child: GcLinkBlockedView(
          block: switch (f) {
            GcLinkFailure.featureOff || GcLinkFailure.denied => GcLinkBlock.featureOff,
            GcLinkFailure.routeMissing => GcLinkBlock.notReady,
            _ => GcLinkBlock.gone,
          },
          onAction: () => Navigator.of(context).maybePop(),
        ),
      );
    }
    if (f == GcLinkFailure.offline && s == null) {
      return BasePage(
        enableFooterWidget: false,
        appBar: AppHeader(title: 'gc_link_use_your_phone_camera'.tr),
        child: AppEmpty(
          key: const ValueKey('gc.link.phone.nonet'),
          icon: Icons.cloud_off_rounded,
          title: 'gc_link_phone_no_network'.tr,
          message: 'gc_link_phone_no_network_line'.tr,
          actionLabel: 'gc_screens_try_again'.tr,
          onAction: _open,
        ),
      );
    }
    if (s == null) {
      return BasePage(enableFooterWidget: false, appBar: AppHeader(title: 'gc_link_use_your_phone_camera'.tr), child: const AppListSkeleton());
    }
    return GcCameraScreen(
      session: s,
      deps: _deps,
      onRunning: _onRunning,
      banner: GcLinkPhoneBanner(state: _bannerState, unsent: _sync?.outbox.pending ?? 0),
    );
  }
}

// ------------------------------------------------------------------------------------------------ the route

class GcLinkRouteEntry extends StatelessWidget {
  const GcLinkRouteEntry({super.key, required this.clientId});
  final String clientId;

  static bool get _phoneBrowser => kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Widget build(BuildContext context) {
    if (_phoneBrowser) {
      return BasePage(
        enableFooterWidget: false,
        appBar: AppHeader(title: 'gc_link_use_your_phone_camera'.tr),
        child: GcLinkGetAppView(onGetApp: () => showGetAppSheet(context)),
      );
    }
    if (kIsWeb) return GcLinkWebPage(clientId: clientId);
    return GcLinkPhonePage(clientId: clientId);
  }
}

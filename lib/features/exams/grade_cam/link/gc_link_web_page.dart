// Grade Cam phone link (D-2866): the computer's side. The teacher sets the session up here (entry mode: the subject,
// the questions, the maxima), the server gets it with `setup.linked = true`, the phone of the same account is asked
// for its camera (a visible push + a live event), and this page becomes the live sheet: every cover the phone accepts
// fills its row within a second, a fix made here goes back to the phone, Finish and export stay here (the existing
// covers / cover / finish pages, over a mirror of the session that lives in this tab and on the server).
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/live/event_wait.dart' show LiveStreamHandle;
import 'package:flutter_education_app/core/offline/app_connectivity.dart';
import 'package:flutter_education_app/core/share/app_links.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart' show HelpInfoButton;
import 'package:flutter_education_app/utils/widget/base_page.dart';

import '../grade_cam_controller.dart';
import '../grade_cam_deps.dart';
import '../grade_cam_entry.dart' show kGradeCamFeatureKey;
import '../grade_cam_rules.dart';
import '../grade_cam_screens.dart' show GcCoverPage, GcFinishPage, gcBuildController;
import '../grade_cam_session.dart';
import '../ui/gc_setup.dart';
import 'gc_link_api.dart';
import 'gc_link_controller.dart';
import 'gc_link_outbox.dart';
import 'gc_link_web_view.dart';

/// The link the phone opens for [clientId] (the QR, and the push's target): `/s/page/exams.grade_cam.link?clientId=`,
/// a path the phone apps claim (D-307), on the site this web app is served from.
String gcLinkUrl(String clientId) {
  final link = AppLink.page('exams.grade_cam.link', {'clientId': clientId});
  final base = kIsWeb ? Uri.base : null;
  if (base != null && base.scheme == 'https' && base.host.isNotEmpty) return link.url(base.origin);
  return link.url();
}

/// How long a cover the phone just sent stays highlighted.
const Duration kGcLinkFlash = Duration(seconds: 2);

class GcLinkWebPage extends StatefulWidget {
  /// [clientId] null: set a new session up first; given: back to that session's live sheet (a reload, the home).
  const GcLinkWebPage({super.key, this.clientId, this.deps, this.api, this.kv, this.online, this.stream});
  final String? clientId;
  final GradeCamDeps? deps;
  final GcLinkApi? api;
  final GcLinkKv? kv;
  final ValueListenable<bool>? online;

  /// The live stream's handle (tests); the app's by default.
  final LiveStreamHandle? stream;

  @override
  State<GcLinkWebPage> createState() => _GcLinkWebPageState();
}

class _GcLinkWebPageState extends State<GcLinkWebPage> {
  late final GradeCamDeps _deps = widget.deps ?? GradeCamDeps();
  late final GcLinkApi _api = widget.api ?? GcHttpLinkApi();
  late final ValueListenable<bool> _online = widget.online ?? AppConnectivity.instance.online;

  GcSession? _session;
  GcLinkSync? _sync;
  GcLinkPresence? _presence;
  GcLinkHub? _hub;
  GcController? _ctrl;
  GcLinkFailure? _failure;
  bool _busy = false, _loading = false;
  Timer? _unflash;

  @override
  void initState() {
    super.initState();
    _online.addListener(_changed);
    if (widget.clientId != null) {
      _loading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _resume(widget.clientId!));
    }
  }

  @override
  void dispose() {
    _online.removeListener(_changed);
    _session?.removeListener(_onSession);
    _unflash?.cancel();
    _hub?.dispose();
    _sync?.removeListener(_onSync);
    _presence?.removeListener(_changed);
    final p = _presence;
    if (p != null) unawaited(p.set(GcLinkState.closed).whenComplete(p.dispose));
    _sync?.dispose();
    _ctrl?.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _onSync() {
    if (!mounted) return;
    _presence?.touch();
    final s = _sync;
    if (s != null && s.changedByOther.isNotEmpty) {
      _unflash?.cancel();
      _unflash = Timer(kGcLinkFlash, _changed);
    }
    setState(() {});
  }

  /// Setup done: the session is made here, saved on the server as linked, and the phone is asked.
  Future<void> _create(GcSetup setup) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final user = _deps.user(context);
      final repo = await _deps.repo();
      final s = await repo.create(GcMode.entry, setup, user);
      s.actor = user;
      await _api.start(s);
      await _attach(s, null);
    } catch (e) {
      final f = gcLinkFailureOf(e);
      if (!mounted) return;
      if (f == GcLinkFailure.offline) {
        showAppNotice('gc_link_could_not_start'.tr, error: true);
      } else {
        setState(() => _failure = f);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Back to a linked session: the server's copy becomes this tab's mirror.
  Future<void> _resume(String id) async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final remote = await _api.fetch(id);
      if (remote.setup == null) throw const GcLinkError(GcLinkFailure.notFound);
      if (!mounted) return;
      final user = _deps.user(context);
      final repo = await _deps.repo();
      var s = await repo.open(id);
      s ??= GcSession(
        id: id,
        mode: remote.mode,
        setup: remote.setup!,
        title: remote.title,
        createdBy: user,
        createdAt: DateTime.now().toUtc(),
        store: repo.store,
      );
      s.actor = user;
      await _attach(s, remote);
    } catch (e) {
      if (mounted) setState(() => _failure = gcLinkFailureOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _attach(GcSession s, GcRemoteSession? remote) async {
    s.linked = true;
    final sync = GcLinkSync(session: s, api: _api, kv: widget.kv ?? PrefsGcLinkKv());
    await sync.start(remote: remote);
    final presence = GcLinkPresence(api: _api, clientId: s.id, device: GcLinkDevice.web);
    final hub = GcLinkHub(sync: sync, presence: presence, online: _online, stream: widget.stream)..start();
    if (!mounted) {
      hub.dispose();
      presence.dispose();
      sync.dispose();
      return;
    }
    final ctrl = await gcBuildController(_deps, context, s);
    if (!mounted) {
      ctrl.dispose();
      hub.dispose();
      presence.dispose();
      sync.dispose();
      return;
    }
    sync.addListener(_onSync);
    presence.addListener(_changed);
    s.addListener(_onSession);
    setState(() {
      _session = s;
      _sync = sync;
      _presence = presence;
      _hub = hub;
      _ctrl = ctrl;
    });
    unawaited(presence.set(GcLinkState.waiting));
  }

  void _onSession() {
    final s = _session;
    if (s != null && s.finished && _presence?.mine != GcLinkState.closed) {
      unawaited(_presence?.set(GcLinkState.closed));
      unawaited(_sync?.forget());
    }
  }

  void _ask() {
    final p = _presence;
    if (p == null) return;
    p.takenOver = false;
    p.idleEnded = false;
    p.touch();
    unawaited(p.set(GcLinkState.waiting, again: true));
  }

  void _openCover(String id) {
    final c = _ctrl;
    if (c == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GcCoverPage(controller: c, coverId: id)));
  }

  void _finish() {
    final c = _ctrl;
    if (c == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GcFinishPage(controller: c, deps: _deps)));
  }

  GcLinkBlock? get _block {
    final f = _failure ?? _sync?.failure ?? _presence?.failure;
    if (AppConfig.disableList.contains(kGcPhoneLinkFeatureKey)) return GcLinkBlock.featureOff;
    if (f != null && f != GcLinkFailure.offline) {
      return switch (f) {
        GcLinkFailure.featureOff || GcLinkFailure.denied => GcLinkBlock.featureOff,
        GcLinkFailure.routeMissing => GcLinkBlock.notReady,
        _ => GcLinkBlock.gone,
      };
    }
    final p = _presence;
    if (p != null && p.takenOver) return GcLinkBlock.otherTab;
    if (p != null && p.idleEnded) return GcLinkBlock.idle;
    return null;
  }

  GcLinkRow _row(GcCover c, DateTime now) {
    final at = _sync?.changedByOther[c.id];
    return GcLinkRow(
      id: c.id,
      seq: c.seq,
      seat: c.seat,
      written: c.values?.written,
      coursework: c.values?.coursework,
      total: c.values?.total,
      status: c.status,
      flash: at != null && now.difference(at) < kGcLinkFlash,
    );
  }

  @override
  Widget build(BuildContext context) {
    final block = _block;
    final s = _session;
    Widget body;
    if (block != null) {
      body = GcLinkBlockedView(
        block: block,
        onAction: () {
          if (block == GcLinkBlock.otherTab || block == GcLinkBlock.idle) {
            _ask();
          } else {
            Navigator.of(context).maybePop();
          }
        },
      );
    } else if (s == null && (_loading || widget.clientId != null)) {
      body = _failure == GcLinkFailure.offline
          ? AppEmpty(
              icon: Icons.cloud_off_rounded,
              title: 'gc_link_this_computer_is_offline'.tr,
              message: 'gc_link_could_not_start'.tr,
              actionLabel: 'gc_screens_try_again'.tr,
              onAction: () => _resume(widget.clientId!),
            )
          : const AppListSkeleton();
    } else if (s == null) {
      body = AbsorbPointer(
        absorbing: _busy,
        child: GcSetupForm(mode: GcMode.entry, onContinue: _create),
      );
    } else {
      final now = DateTime.now().toUtc();
      final rows = [for (final c in s.covers.reversed) _row(c, now)];
      final lastId = _sync?.lastFromOther;
      final last = lastId == null ? null : s.coverById(lastId);
      body = GcLinkWebView(
        title: s.title,
        phase: _presence?.phase ?? GcLinkPhase.starting,
        qrUrl: gcLinkUrl(s.id),
        qrPrimary: _presence?.qrPrimary ?? false,
        offline: !_online.value || (_sync?.readFailed ?? false),
        unsent: _sync?.outbox.pending ?? 0,
        rows: rows,
        lastRow: last == null ? null : _row(last, now),
        clean: s.clean + s.corrected,
        review: s.needingAttention,
        onOpenCover: _openCover,
        onFinish: _finish,
        onAskAgain: _ask,
      );
    }
    return BasePage(
      key: const ValueKey(kGradeCamFeatureKey),
      enableFooterWidget: false,
      appBar: AppHeader(title: s == null ? 'gc_link_use_your_phone_camera'.tr : s.title, actions: const [HelpInfoButton(pageId: 'exams.grade_cam')]),
      child: AppWidthBox(width: AppWidth.wide, child: body),
    );
  }
}

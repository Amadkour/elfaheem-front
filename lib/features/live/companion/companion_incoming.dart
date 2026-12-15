// lib/features/live/companion/companion_incoming.dart — how a request reaches the phone (D-520).
//
// `CompanionIncoming.instance` runs from start-up on a phone. It asks the server for a pending request on every event
// (`live_companion_request`), push, app resume and sign-in, and whatever is pending is shown at once as the call-style
// prompt, above whatever page is open. The server's row is the only truth, so a late or duplicated push cannot
// ring twice and an expired request cannot ring at all.
library;

import 'dart:async';
import 'dart:developer' show log;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/live/live_events_client.dart';
import 'package:flutter_education_app/core/share/app_links.dart';
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart' show AppNavigator;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/live/live_room_host.dart' show LiveRoomHost;
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_education_app/features/live/companion/companion_link.dart' show companionErrorText;
import 'package:flutter_education_app/features/live/companion/companion_parts.dart';
import 'package:flutter_education_app/features/live/companion/companion_platform.dart' as platform;
import 'package:flutter_education_app/features/live/companion/companion_screen.dart';

class CompanionIncoming with WidgetsBindingObserver {
  CompanionIncoming._();
  static final CompanionIncoming instance = CompanionIncoming._();

  final CompanionApi _api = CompanionApi();
  bool _started = false;
  bool _checking = false;
  int? _showingId;
  VoidCallback? _authListener;

  bool get _off => AppConfig.disableList.contains(kCompanionFeatureKey);

  void start() {
    if (_started || !platform.companionRunsOnPhone()) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    LiveEventsClient.instance.bind();
    LiveEvents.instance.listen({LiveEvents.liveCompanionRequest}, (_) => check());
    WidgetsBinding.instance.addPostFrameCallback((_) => _watchAuth());
    Future<void>.delayed(const Duration(seconds: 2), check);
  }

  void _watchAuth() {
    final ctx = navigatorKey.currentContext;
    if (ctx == null) {
      Future<void>.delayed(const Duration(seconds: 1), _watchAuth);
      return;
    }
    final auth = ctx.read<MyAuthProvider>();
    var was = auth.isAuthenticated;
    _authListener = () {
      if (auth.isAuthenticated && !was) unawaited(check());
      was = auth.isAuthenticated;
    };
    auth.addListener(_authListener!);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(check());
  }

  /// The one question: is something pending for me right now? Runs on an event, a push, resume.
  Future<void> check() async {
    if (_checking || _off) return;
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;
    if (!ctx.read<MyAuthProvider>().isAuthenticated) return;
    _checking = true;
    try {
      final r = await _api.pending();
      if (r != null) _show(r);
    } catch (e) {
      log('[LIVE] companion check: $e');
    } finally {
      _checking = false;
    }
  }

  /// A request arrived through its QR link.
  Future<void> openFromLink(String secret) async => showRequest(await lookup(secret));

  /// The request behind a QR link's secret (C4). Throws 403 `not_your_request` when it is someone else's: then the
  /// phone joins as a guest instead (CompanionGuestPage, number matching).
  Future<CompanionRequest> lookup(String secret) => _api.bySecret(secret);

  /// Rings [r] when it still waits; else says why it cannot (another phone scanned it, it ended).
  void showRequest(CompanionRequest r) {
    if (r.pending) {
      _show(r);
    } else if (r.scanned) {
      showAppNotice(t('مسح جهاز آخر هذا الرمز، أنشئ رمزًا جديدًا.', 'Another device scanned this code, make a new one.'), error: true);
    } else {
      showAppNotice(t('انتهى هذا الطلب.', 'This request has ended.'), error: true);
    }
  }

  void _show(CompanionRequest r) {
    if (_showingId == r.id || !r.pending || LiveRoomHost.isOpen) return;
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    _showingId = r.id;
    unawaited(nav
        .push<void>(PageRouteBuilder<void>(
          opaque: true,
          transitionDuration: const Duration(milliseconds: 180),
          settings: const RouteSettings(name: '/live/companion/incoming'),
          pageBuilder: (context, _, _) => _IncomingPage(request: r),
        ))
        .whenComplete(() => _showingId = null));
  }
}

class _IncomingPage extends StatefulWidget {
  const _IncomingPage({required this.request});
  final CompanionRequest request;

  @override
  State<_IncomingPage> createState() => _IncomingPageState();
}

class _IncomingPageState extends State<_IncomingPage> {
  final CompanionApi _api = CompanionApi();
  late int _left = widget.request.expiresIn;
  Timer? _timer;
  StreamSubscription<LiveEvent>? _sub;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_left <= 1) {
        _close(notice: t('انتهت مهلة الطلب.', 'The request expired.'));
      } else {
        setState(() => _left--);
      }
    });
    _sub = LiveEvents.instance.listen({LiveEvents.liveCompanionState}, (e) {
      if ('${e.data['id']}' != '${widget.request.id}' || !mounted) return;
      final status = CompanionStatus.parse(e.data['status']);
      if (status != CompanionStatus.pending && status != CompanionStatus.active && status != CompanionStatus.none) {
        _close();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  void _close({String? notice}) {
    if (!mounted) return;
    _timer?.cancel();
    if (notice != null) showAppNotice(notice);
    Navigator.of(context).pop();
  }

  /// The camera and microphone prompts come with the sentence that explains them; a denial drops that source.
  Future<Set<CompanionSource>> _permissions() async {
    final wanted = {...widget.request.sources};
    if (kIsWeb) return wanted; // the browser asks when the track starts
    final asks = <Permission>[
      if (wanted.contains(CompanionSource.camera)) Permission.camera,
      if (wanted.contains(CompanionSource.microphone)) Permission.microphone,
    ];
    if (asks.isEmpty) return wanted;
    final results = await asks.request();
    if (results[Permission.camera]?.isGranted == false) wanted.remove(CompanionSource.camera);
    if (results[Permission.microphone]?.isGranted == false) wanted.remove(CompanionSource.microphone);
    return wanted;
  }

  Future<void> _accept() async {
    setState(() => _busy = true);
    try {
      final allowed = await _permissions();
      if (allowed.isEmpty) {
        showAppNotice(t('تحتاج السماح بالكاميرا أو الميكروفون لاستخدام هذا الهاتف.',
            'Allow the camera or microphone to use this phone.'), error: true);
        unawaited(_api.decline(widget.request.id).then((_) {}, onError: (_) {}));
        _close();
        return;
      }
      if (allowed.length != widget.request.sources.length) {
        await _api.setSources(widget.request.id, allowed);
      }
      // v2: a handoff row answers with where to go and no LiveKit token (CONTRACT C5): the target opens itself
      final raw = await ApiClient().post('/api/v1/me/live-companion/${widget.request.id}/accept');
      if (!mounted) return;
      _timer?.cancel();
      if (raw is Map && raw['handoff'] is Map) return _openHandoff(raw['handoff'] as Map);
      final join = CompanionJoin.fromJson(raw is Map ? raw : const {});
      await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/live/companion'),
        builder: (_) => CompanionPage(join: join),
      ));
    } on ApiException catch (e) {
      _close(notice: (e.code != null ? companionErrorText(e.code!) : null) ?? e.message);
    } catch (e) {
      log('[LIVE] companion accept: $e');
      _close(notice: t('تعذّر الاتصال. حاول مرة أخرى.', 'Could not connect. Try again.'));
    }
  }

  /// "Open it on my phone" (choice A): the exam's start flow or the room's page, on this signed-in phone.
  void _openHandoff(Map h) {
    int? id(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
    final where = '${h['context'] ?? 'live'}';
    Navigator.of(context).pop();
    if (where == 'exam') {
      final examId = id(h['exam_id']) ?? id(h['ref_id']);
      unawaited(AppNavigator.openModule('exam', targetId: examId, data: {'exam_id': ?examId, 'kind': 'exam_open'}));
      return;
    }
    final ref = id(h['ref_id']);
    if (ref == null) return;
    final link = '${h['kind']}' == 'meeting' ? AppLink.meeting(ref) : AppLink.session(ref);
    unawaited(navigatorKey.currentState?.pushNamed(link.route));
  }

  Future<void> _decline() async {
    setState(() => _busy = true);
    try {
      await _api.decline(widget.request.id);
    } catch (e) {
      log('[LIVE] companion decline: $e');
    }
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final uses = {
      if (r.sources.contains(CompanionSource.camera) || r.sources.contains(CompanionSource.microphone)) 1,
    };
    return Scaffold(
      body: CompanionIncomingLayout(
        sources: r.sources,
        secondsLeft: _left,
        originLabel: r.originLabel,
        roomTitle: r.title,
        busy: _busy,
        note: uses.isEmpty || kIsWeb
            ? null
            : t('سيطلب الهاتف إذنك لاستخدام الكاميرا أو الميكروفون.', 'Your phone will ask to use its camera or microphone.'),
        onAccept: _accept,
        onDecline: _decline,
      ),
    );
  }
}

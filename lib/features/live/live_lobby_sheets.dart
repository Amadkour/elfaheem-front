// lib/features/live/live_lobby_sheets.dart
//
// The UI of live-room share links and the admission lobby (spec: docs/backend/live-rooms-spec.md §6). The pure
// models and the API are in live_room.dart. Every presentational widget here takes plain values + callbacks so the
// layout harness can pump it (test/ui/live_lobby_layout_test.dart):
//
//   LiveLobbyController     ChangeNotifier the host's room / lobby sheet drive: polls GET …/lobby every 15 s (4 s
//                           while the LobbySheet is open, × 4 while the live stream is connected, nothing in the
//                           background), refreshes at once on the live event `lobby_updated{kind,id}`, on the
//                           silent push (LiveLobbyEvents, then one follow-up 4 s later) and on resume, plays a short
//                           system sound + haptic on a new request and keeps it as [latestNew] for the banner.
//   LobbySheet / LobbyBody  the waiting list (avatar / initials, Admit · Reject · Admit all) and the two switches
//                           "Everyone needs my approval" / "Guests join automatically". showLobbySheet(context, ref).
//   QuickGuestLinkCard      the lobby's top card (spec §10): one tap creates the share link / turns it DIRECT
//                           (`PUT …/link {direct: true, can_publish: true}`) — guests then walk straight in — with
//                           Copy / Share / QR and a switch that turns direct entry off again.
//   ShareLinkSheet / ShareLinkBody   the room's share link for meetings (can-publish, max guests, PIN, copy / share /
//                           QR / settings / revoke) — mirrors the session guest-link sheet. showShareLinkSheet(…).
//   WaitingForHostPage / WaitingForHostScreen   the joiner's "Waiting for the host…" (animated, cancel) with the
//                           rejected / expired end states; the page fetches the request once on the live event
//                           `join_decided{request_id}` and polls it (every 3 s, 15 s while the stream is connected).
//   LobbyBanner             the in-room strip "X wants to join" with Admit / Reject inline.
//
// Strings: t(ar, en) from admin_common.dart (no translation.json edits). Switches: AppSwitchTile only.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/guest/guest_live_api.dart' show guestPinValid;
import 'package:flutter_education_app/features/live/room/widgets/live_avatar.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_palette.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_room_frame.dart' show liveAvatarLetter;
import 'package:flutter_education_app/features/live/live_room.dart';
import 'package:flutter_education_app/features/live/room/prejoin_layout.dart' show kPreJoinWideBreakpoint;
import 'package:flutter_education_app/features/live/room/prejoin_student.dart' show LiveWaitRings, StudentPreJoinSurface, kStudentPreJoinPanel;
import 'package:flutter_education_app/design/app_display.dart' show syncMotionLoop;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppBump, AppEase, AppPopIn;

// ─────────────────────────────────────────────────────────────────────────────
// Controller
// ─────────────────────────────────────────────────────────────────────────────

/// Keeps one room's lobby fresh. The room creates it for the host, starts it, hands `waitingCount` to the control
/// bar and `latestNew` to the banner; the lobby sheet shares the same instance when opened from the room.
///
/// The poll schedule — every interval is a constructor parameter so a test can run it on a fake clock:
///   · lobby sheet open   → every [pollWhileOpen] (4 s), and at once when it opens ([sheetOpened]);
///   · sheet closed       → every [pollIdle] (15 s);
///   · both × [liveStretch] (4) while the live stream (LiveEventsClient) is connected: the poll is then only the
///     fallback, the event `lobby_updated{kind, id}` refreshes at once;
///   · the silent push `live_join_request` ([LiveLobbyEvents]) → at once, then one follow-up after
///     [pushFollowUp] (4 s) — a second request often arrives right behind the first;
///   · back in the foreground → at once; in the background nothing is polled (WidgetsBindingObserver).
/// Every refresh, whatever triggered it, schedules the next poll from the moment it finishes.
class LiveLobbyController extends ChangeNotifier with WidgetsBindingObserver {
  LiveLobbyController(
    this.ref, {
    LiveRoomApi? api,
    this.sound = true,
    this.pollWhileOpen = kLobbyPollEvery,
    this.pollIdle = kLobbyPollIdle,
    this.pushFollowUp = kLobbyPollEvery,
    LiveEvents? bus,
    LiveStreamHandle? stream,
  })  : api = api ?? LiveRoomApi(ref),
        _bus = bus ?? LiveEvents.instance,
        _stream = stream ?? LiveStreamHandle.app;

  final LiveRoomRef ref;
  final LiveRoomApi api;
  final LiveEvents _bus;
  final LiveStreamHandle _stream;

  /// How much slower the poll runs while the live stream carries the lobby's events.
  static const liveStretch = 4;

  /// Play the system alert + a haptic on a new request.
  final bool sound;

  /// Poll interval while a [LobbySheet] shows this controller's list.
  final Duration pollWhileOpen;

  /// Poll interval while no sheet is open (the room alone).
  final Duration pollIdle;

  /// The one quick poll after a push-triggered refresh.
  final Duration pushFollowUp;

  List<LobbyRequest> waiting = const [];
  List<LobbyRequest> admittedRecent = const [];
  LiveAdmission admission = LiveAdmission.open;
  LiveGuestAdmission guestAdmission = LiveGuestAdmission.approve;
  bool loading = false;
  bool loaded = false;
  String? error;

  /// Request ids a decision is in flight for (their buttons show busy).
  final Set<String> busy = {};

  /// The newest request the host has not acted on or dismissed — the room's banner.
  LobbyRequest? latestNew;

  Timer? _timer;
  StreamSubscription<LiveEvent>? _events;
  bool _started = false;
  bool _disposed = false;
  bool _fetching = false;
  int _sheetsOpen = 0;
  bool _background = false;
  bool _followUpDue = false;

  int get waitingCount => waiting.length;

  /// True while the live stream is connected (the poll is the slow fallback then).
  bool get live => _stream.connected.value;

  /// True while a [LobbySheet] shows this controller's list (the [pollWhileOpen] cadence).
  bool get sheetOpen => _sheetsOpen > 0;

  /// True while the app is in the background: nothing is polled until it resumes.
  bool get inBackground => _background;

  /// True while a poll is scheduled.
  bool get polling => _timer != null;

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  /// Refreshes once, starts the poll schedule, the push listener and the lifecycle observer; idempotent.
  void start() {
    if (_started || _disposed) return;
    _started = true;
    LiveLobbyEvents.latest.addListener(_onPush);
    _stream.bind();
    _stream.connected.addListener(_onStreamChanged);
    _events = _bus.listen({LiveEvents.lobbyUpdated}, _onLobbyEvent);
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _background = _isBackground(binding.lifecycleState);
    if (_background) return; // the resume refreshes and starts the schedule
    unawaited(refresh()); // schedules the next poll when it completes
  }

  void stop() {
    if (!_started) return;
    _started = false;
    _timer?.cancel();
    _timer = null;
    _followUpDue = false;
    LiveLobbyEvents.latest.removeListener(_onPush);
    _events?.cancel();
    _events = null;
    _stream.connected.removeListener(_onStreamChanged);
    _stream.release();
    WidgetsBinding.instance.removeObserver(this);
  }

  /// A [LobbySheet] started showing the list: refresh now and poll every [pollWhileOpen] until [sheetClosed].
  void sheetOpened() {
    _sheetsOpen++;
    if (_sheetsOpen != 1 || !_started || _background) return;
    if (_fetching) {
      _scheduleNext(); // the running refresh is fresh enough; only the cadence changes
    } else {
      unawaited(refresh());
    }
  }

  /// The sheet left the screen: back to the [pollIdle] cadence.
  void sheetClosed() {
    if (_sheetsOpen == 0) return;
    _sheetsOpen--;
    if (_sheetsOpen == 0 && !_fetching) _scheduleNext();
  }

  void _onPush() {
    final data = LiveLobbyEvents.latest.value;
    if (data == null) return;
    final r = LiveLobbyEvents.refOf(data);
    if (r != null && r != ref) return;
    _followUpDue = true; // the refresh after this one comes after pushFollowUp, not the cadence
    if (_background) return; // picked up by the resume refresh
    unawaited(refresh());
  }

  /// `lobby_updated{kind, id}` on the live bus: every new request and every decision — refresh at once, no follow-up.
  void _onLobbyEvent(LiveEvent e) {
    if (!_started || _disposed) return;
    final r = LiveRoomRef.parse(e.kind, e.id);
    if (r != null && r != ref) return;
    if (_background) return;
    unawaited(refresh());
  }

  /// The stream came or went: the booked poll takes the new cadence from now.
  void _onStreamChanged() {
    if (_timer == null || _fetching) return;
    _scheduleNext();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bg = _isBackground(state);
    if (bg == _background || !_started) return;
    _background = bg;
    if (bg) {
      _timer?.cancel();
      _timer = null;
    } else {
      unawaited(refresh());
    }
  }

  /// `inactive` is still on screen (a system dialog, the notification shade); only these stop the polling.
  static bool _isBackground(AppLifecycleState? s) =>
      s == AppLifecycleState.paused || s == AppLifecycleState.hidden || s == AppLifecycleState.detached;

  /// Books the next poll from now: the follow-up after a push, else the open / idle cadence.
  void _scheduleNext() {
    _timer?.cancel();
    _timer = null;
    if (!_started || _disposed || _background) return;
    final Duration after;
    if (_followUpDue) {
      _followUpDue = false;
      after = pushFollowUp;
    } else {
      final base = sheetOpen ? pollWhileOpen : pollIdle;
      after = live ? base * liveStretch : base;
    }
    _timer = Timer(after, () {
      _timer = null;
      unawaited(refresh());
    });
  }

  @override
  void dispose() {
    _disposed = true;
    stop();
    super.dispose();
  }

  // ── Data ──────────────────────────────────────────────────────────────────

  Future<void> refresh() async {
    if (_disposed || _fetching) return;
    _fetching = true;
    if (!loaded) {
      loading = true;
      notifyListeners();
    }
    try {
      final s = await api.lobby();
      if (_disposed) return;
      final fresh = newLobbyRequests(waiting, s.waiting);
      waiting = s.waiting;
      admittedRecent = s.admittedRecent;
      admission = s.admission;
      guestAdmission = s.guestAdmission;
      error = null;
      loaded = true;
      if (fresh.isNotEmpty && loaded) {
        latestNew = fresh.last;
        _alert();
      } else if (latestNew != null && !waiting.any((w) => w.id == latestNew!.id)) {
        latestNew = null; // decided elsewhere (another device, admit-all)
      }
    } catch (e) {
      if (_disposed) return;
      error = liveRoomErrorText(e);
    } finally {
      _fetching = false;
      if (!_disposed) {
        loading = false;
        notifyListeners();
        _scheduleNext();
      }
    }
  }

  void _alert() {
    if (!sound) return;
    try {
      unawaited(SystemSound.play(SystemSoundType.alert));
      unawaited(HapticFeedback.mediumImpact());
    } catch (_) {}
  }

  void dismissBanner() {
    if (latestNew == null) return;
    latestNew = null;
    notifyListeners();
  }

  Future<bool> _decide(String id, Future<void> Function() fn) async {
    if (busy.contains(id)) return false;
    busy.add(id);
    notifyListeners();
    try {
      await fn();
      waiting = [for (final w in waiting) if (w.id != id) w];
      if (latestNew?.id == id) latestNew = null;
      error = null;
      return true;
    } catch (e) {
      error = liveRoomErrorText(e);
      appToast(error!, error: true);
      return false;
    } finally {
      busy.remove(id);
      if (!_disposed) notifyListeners();
      unawaited(refresh());
    }
  }

  Future<bool> admit(String id) => _decide(id, () => api.admit(id));

  Future<bool> reject(String id) => _decide(id, () => api.reject(id));

  Future<bool> admitAll() async {
    if (busy.contains('*')) return false;
    busy.add('*');
    notifyListeners();
    try {
      await api.admitAll();
      waiting = const [];
      latestNew = null;
      error = null;
      return true;
    } catch (e) {
      error = liveRoomErrorText(e);
      appToast(error!, error: true);
      return false;
    } finally {
      busy.remove('*');
      if (!_disposed) notifyListeners();
      unawaited(refresh());
    }
  }

  Future<void> setAdmission(LiveAdmission a) async {
    final prev = admission;
    admission = a;
    notifyListeners();
    try {
      final p = await api.setPolicy(admission: a);
      admission = p.admission;
      guestAdmission = p.guestAdmission;
    } catch (e) {
      admission = prev;
      appToast(liveRoomErrorText(e), error: true);
    }
    if (!_disposed) notifyListeners();
    unawaited(refresh());
  }

  Future<void> setGuestAdmission(LiveGuestAdmission a) async {
    final prev = guestAdmission;
    guestAdmission = a;
    notifyListeners();
    try {
      final p = await api.setPolicy(guestAdmission: a);
      admission = p.admission;
      guestAdmission = p.guestAdmission;
    } catch (e) {
      guestAdmission = prev;
      appToast(liveRoomErrorText(e), error: true);
    }
    if (!_disposed) notifyListeners();
    unawaited(refresh());
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Lobby sheet
// ─────────────────────────────────────────────────────────────────────────────

/// Opens the lobby of [ref]. Pass the room's [controller] to share its state; otherwise one is created for the sheet.
Future<void> showLobbySheet(BuildContext context, LiveRoomRef ref, {LiveLobbyController? controller, String? title}) =>
    controller != null && MediaQuery.sizeOf(context).width >= Breakpoints.mobile
        ? showLobbyCard(context, (_) => LobbySheet(ref: ref, controller: controller, title: title))
        : showAppSheet<void>(context, (_) => LobbySheet(ref: ref, controller: controller, title: title));

/// Over the room on a wide window (`.lv-lob`): a paper card standing at the end side, between the top row and the bar.
Future<void> showLobbyCard(BuildContext context, WidgetBuilder builder) => showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: t('إغلاق', 'Close'),
      barrierColor: Colors.transparent,
      transitionDuration: AppMotion.of(context).base,
      pageBuilder: (ctx, _, _) => LobbyCardFrame(child: builder(ctx)),
      transitionBuilder: (ctx, a, _, child) {
        final side = Directionality.of(ctx) == TextDirection.rtl ? -1.0 : 1.0;
        final curve = CurvedAnimation(parent: a, curve: AppMotion.curve);
        return FadeTransition(
          opacity: curve,
          child: SlideTransition(position: Tween(begin: Offset(.06 * side, 0), end: Offset.zero).animate(curve), child: child),
        );
      },
    );

/// The design's own sizes of the lobby card and its rows.
const double _kCardWidth = 380;
const double _kCardTop = 70;
const double _kCardBottom = 90;
const double _kClose = 40;
const double _kReject = 36;
const double _kEdge = 1.5;

class LobbyCardFrame extends StatelessWidget {
  const LobbyCardFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.ml, _kCardTop, AppSpace.ml, _kCardBottom),
            child: SizedBox(
              width: _kCardWidth,
              height: double.infinity,
              child: Material(
                color: context.colors.cardBg,
                elevation: AppSpace.md,
                borderRadius: BorderRadius.circular(AppRadius.block),
                clipBehavior: Clip.antiAlias,
                child: child,
              ),
            ),
          ),
        ),
      );
}

/// Copies a share link and says so.
Future<void> copyLiveLink(String url) async {
  await Clipboard.setData(ClipboardData(text: url));
  appToast(t('نُسخ الرابط', 'Link copied'));
}

/// The system share sheet with [title] above the link; desktop browsers without one copy instead.
Future<void> shareLiveLink(String url, {String? title}) async {
  final name = (title ?? '').trim();
  try {
    await SharePlus.instance.share(ShareParams(text: name.isEmpty ? url : '$name\n$url', subject: name.isEmpty ? null : name));
  } catch (_) {
    await copyLiveLink(url);
  }
}

class LobbySheet extends StatefulWidget {
  const LobbySheet({super.key, required this.ref, this.controller, this.title});

  final LiveRoomRef ref;
  final LiveLobbyController? controller;

  /// The room's title, put above the link when sharing.
  final String? title;

  @override
  State<LobbySheet> createState() => _LobbySheetState();
}

class _LobbySheetState extends State<LobbySheet> {
  late final LiveLobbyController _c = widget.controller ?? LiveLobbyController(widget.ref);
  late final bool _own = widget.controller == null;

  // ── Quick guest link (spec §10) ───────────────────────────────────────────
  bool get _quickLinkOn => !AppConfig.disableList.contains(kLiveShareLinkFeatureKey);
  bool _linkLoading = true;
  bool _linkBusy = false;
  String? _linkError;
  LiveLink? _link;
  bool _showQr = false;

  @override
  void initState() {
    super.initState();
    _c.start(); // the room's controller already runs; this is a no-op then
    _c.sheetOpened(); // refresh now, then the 4 s cadence while the list is on screen
    // A banner for the request being shown in the list is redundant.
    WidgetsBinding.instance.addPostFrameCallback((_) => _c.dismissBanner());
    if (_quickLinkOn) unawaited(_loadLink());
  }

  Future<void> _loadLink() async {
    setState(() {
      _linkLoading = true;
      _linkError = null;
    });
    try {
      final l = await _c.api.link();
      if (mounted) setState(() => _link = l);
    } catch (e) {
      if (mounted) setState(() => _linkError = liveRoomErrorText(e));
    } finally {
      if (mounted) setState(() => _linkLoading = false);
    }
  }

  /// One tap: creates the link when there is none (mic and camera allowed) or turns the existing one direct;
  /// `false` turns direct entry off again.
  Future<void> _setDirect(bool on) async {
    if (_linkBusy) return;
    setState(() => _linkBusy = true);
    final had = _link;
    try {
      LiveLink l;
      try {
        l = await _c.api.updateLink(direct: on, canPublish: had == null ? true : null);
      } on ApiException catch (e) {
        // An older server without `PUT …/link`: create the link the old way (no direct entry there).
        if (had != null || !on || (e.statusCode != 404 && e.statusCode != 405)) rethrow;
        l = await _c.api.createLink(canPublish: true);
      }
      if (!mounted) return;
      setState(() {
        _link = l;
        _linkError = null;
      });
      appToast(on
          ? t('الزوار يدخلون الآن مباشرة عبر الرابط', 'Guests with the link now come straight in')
          : t('أُوقف الدخول المباشر — الزوار ينتظرون موافقتك', 'Direct entry is off — guests wait for you'));
    } catch (e) {
      appToast(liveRoomErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _linkBusy = false);
    }
  }

  Widget _quickLinkCard() => QuickGuestLinkCard(
        loading: _linkLoading,
        busy: _linkBusy,
        error: _linkError,
        link: _link,
        showQr: _showQr,
        onRetry: _loadLink,
        onMakeDirect: () => _setDirect(true),
        onDirectChanged: (v) => _setDirect(v),
        onCopy: () {
          final u = _link?.url;
          if (u != null) unawaited(copyLiveLink(u));
        },
        onShare: () {
          final u = _link?.url;
          if (u != null) unawaited(shareLiveLink(u, title: widget.title));
        },
        onToggleQr: () => setState(() => _showQr = !_showQr),
      );

  @override
  void dispose() {
    _c.sheetClosed();
    if (_own) _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _c,
        builder: (_, _) => LobbyBody(
          loading: _c.loading && !_c.loaded,
          error: _c.error,
          waiting: _c.waiting,
          busyIds: _c.busy,
          everyoneNeedsApproval: _c.admission == LiveAdmission.approve,
          guestsJoinAutomatically: _c.guestAdmission == LiveGuestAdmission.auto,
          onAdmit: (id) => _c.admit(id),
          onReject: (id) => _c.reject(id),
          onAdmitAll: _c.admitAll,
          onRefresh: _c.refresh,
          onEveryoneNeedsApproval: (v) => _c.setAdmission(v ? LiveAdmission.approve : LiveAdmission.open),
          onGuestsJoinAutomatically: (v) => _c.setGuestAdmission(v ? LiveGuestAdmission.auto : LiveGuestAdmission.approve),
          quickLink: _quickLinkOn ? _quickLinkCard() : null,
          courseClass: widget.ref.kind == LiveRoomKind.session,
        ),
      );
}

/// The lobby's layout (plain values).
class LobbyBody extends StatelessWidget {
  const LobbyBody({
    super.key,
    required this.loading,
    required this.error,
    required this.waiting,
    required this.everyoneNeedsApproval,
    required this.guestsJoinAutomatically,
    required this.onAdmit,
    required this.onReject,
    required this.onAdmitAll,
    required this.onRefresh,
    required this.onEveryoneNeedsApproval,
    required this.onGuestsJoinAutomatically,
    this.busyIds = const {},
    this.quickLink,
    this.courseClass = false,
  });

  /// The card at the end of the entry rules (QuickGuestLinkCard), null → none (share links switched off, tests).
  final Widget? quickLink;

  /// A course class: the first rule reads «طلاب الدورة يدخلون مباشرة» (the same switch, read the other way round).
  final bool courseClass;

  final bool loading;
  final String? error;
  final List<LobbyRequest> waiting;

  /// Ids with a decision in flight ('*' = admit all).
  final Set<String> busyIds;
  final bool everyoneNeedsApproval;
  final bool guestsJoinAutomatically;
  final ValueChanged<String> onAdmit;
  final ValueChanged<String> onReject;
  final VoidCallback onAdmitAll;
  final VoidCallback onRefresh;
  final ValueChanged<bool>? onEveryoneNeedsApproval;
  final ValueChanged<bool>? onGuestsJoinAutomatically;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final allBusy = busyIds.contains('*');
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _LobbyHeader(count: waiting.length),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpace.ml, AppSpace.sm, AppSpace.ml, AppSpace.ml),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // ── Waiting ──────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSpace.xs, bottom: AppSpace.xs),
              child: Row(children: [
                Expanded(
                  child: AppBump(
                    trigger: waiting.length,
                    child: Text(
                      't1_lv_lobby_asked'.tr,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.meta(context).copyWith(color: c.textMedium),
                    ),
                  ),
                ),
                if (waiting.length > 1) ...[
                  const SizedBox(width: AppSpace.sm),
                  AppButton.primary(
                    key: const ValueKey('lobby.admit_all'),
                    icon: Icons.check_rounded,
                    label: t('قبول الكل', 'Admit all'),
                    size: AppButtonSize.sm,
                    onPressed: allBusy || loading ? null : onAdmitAll,
                  ),
                ] else
                  // the list keeps itself fresh; by hand only while there is nothing to admit together
                  IconButton(
                    key: const ValueKey('lobby.refresh'),
                    tooltip: t('تحديث', 'Refresh'),
                    onPressed: loading ? null : onRefresh,
                    icon: Icon(Icons.refresh_rounded, color: c.textMedium),
                  ),
              ]),
            ),
            if (loading)
              const SizedBox(
                height: AppSpace.xxxl * 3,
                child: AppListSkeleton(items: 3, withAvatar: true, padding: EdgeInsets.zero),
              )
            else if (error != null && waiting.isEmpty)
              AppBanner(
                key: const ValueKey('lobby.error'),
                icon: Icons.wifi_off_rounded,
                text: error!,
                color: c.danger,
                action: IconButton(tooltip: t('إعادة المحاولة', 'Retry'), onPressed: onRefresh, icon: Icon(Icons.refresh_rounded, color: c.danger)),
              )
            else if (waiting.isEmpty)
              AppEmpty(
                key: const ValueKey('lobby.empty'),
                icon: Icons.meeting_room_outlined,
                title: t('لا أحد ينتظر', 'Nobody is waiting'),
                message: t('من يطلب الانضمام يظهر هنا فوراً.', 'Anyone who asks to join shows up here right away.'),
              )
            else
              for (var i = 0; i < waiting.length; i++) ...[
                LobbyRequestRow(
                  key: ValueKey('lobby.row.${waiting[i].id}'),
                  request: waiting[i],
                  busy: allBusy || busyIds.contains(waiting[i].id),
                  onAdmit: () => onAdmit(waiting[i].id),
                  onReject: () => onReject(waiting[i].id),
                  student: courseClass,
                ),
                CustomPaint(size: const Size(double.infinity, AppBorder.hairline), painter: _DashedLine(c.kit.line)),
              ],
            if (error != null && waiting.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xs),
              AppBanner(icon: Icons.wifi_off_rounded, text: error!, color: c.textMedium),
            ],

            // ── Entry rules ──────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.md, bottom: AppSpace.xs),
              child: Text(courseClass ? 't1_lv_lobby_entry'.tr : t('من يدخل مباشرة؟', 'Who gets in without asking?'),
                  style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xxs),
              decoration: BoxDecoration(
                border: Border.all(color: c.kit.line, width: _kEdge),
                borderRadius: BorderRadius.circular(AppRadius.nav),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (courseClass)
                  AppSwitchTile(
                    key: const ValueKey('lobby.everyone_approval'),
                    title: 't1_lv_lobby_students_direct'.tr,
                    subtitle: 't1_lv_lobby_students_direct_sub'.tr,
                    value: !everyoneNeedsApproval,
                    onChanged: onEveryoneNeedsApproval == null ? null : (v) => onEveryoneNeedsApproval!(!v),
                  )
                else
                  AppSwitchTile(
                    key: const ValueKey('lobby.everyone_approval'),
                    title: t('الجميع يحتاج موافقتي', 'Everyone needs my approval'),
                    subtitle: t('حتى الطلاب والمدعوون ينتظرون حتى تقبلهم.', 'Even students and invitees wait until you admit them.'),
                    value: everyoneNeedsApproval,
                    onChanged: onEveryoneNeedsApproval,
                  ),
                if (quickLink != null) ...[
                  Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.kit.line),
                  quickLink!,
                ],
                Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.kit.line),
                AppSwitchTile(
                  key: const ValueKey('lobby.guests_auto'),
                  title: t('الضيوف يدخلون تلقائيًا', 'Guests join automatically'),
                  subtitle: t('من يأتي عبر رابط المشاركة يدخل دون انتظار.', 'Visitors from the share link come straight in.'),
                  value: guestsJoinAutomatically,
                  onChanged: onGuestsJoinAutomatically,
                ),
              ]),
            ),
          ]),
        ),
      ),
    ]);
  }
}

/// "غرفة الانتظار (٣)" and the round close button, a hairline under them.
class _LobbyHeader extends StatelessWidget {
  const _LobbyHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = t('غرفة الانتظار', 'Lobby');
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.ml, AppSpace.sm, AppSpace.md, AppSpace.sm),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
      child: Row(children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(count == 0 ? name : '$name (${appDigits('$count')})',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
          ),
        ),
        IconButton(
          key: const ValueKey('lobby.close'),
          tooltip: t('إغلاق', 'Close'),
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Container(
            width: _kClose,
            height: _kClose,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.kit.line, width: _kEdge)),
            child: Icon(Icons.close_rounded, size: AppIconSize.md, color: c.textDark),
          ),
        ),
      ]),
    );
  }
}

class _DashedLine extends CustomPainter {
  const _DashedLine(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = size.height;
    for (var x = 0.0; x < size.width; x += AppSpace.xs) {
      canvas.drawLine(Offset(x, size.height / 2), Offset(math.min(x + AppSpace.xxs, size.width), size.height / 2), p);
    }
  }

  @override
  bool shouldRepaint(_DashedLine old) => old.color != color;
}

/// One waiting person: avatar / initials, name, member / guest, since when, Reject · Admit (Admit is the row's
/// primary: the solid emerald square).
class LobbyRequestRow extends StatelessWidget {
  const LobbyRequestRow({super.key, required this.request, required this.onAdmit, required this.onReject, this.busy = false, this.student = false});

  final LobbyRequest request;

  /// A course class: whoever is not a guest is one of its students.
  final bool student;
  final bool busy;
  final VoidCallback onAdmit;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = request;
    final late = r.lateMinutes ?? 0;
    final role = r.isGuest ? 't1_lv_lobby_guest'.tr : (student ? t('طالب', 'Student') : 't1_lv_lobby_member'.tr);
    final when = late > 0
        ? t('وصل متأخرًا ${appDigits('$late')} د', '$late min late')
        : (r.requestedAt == null || r.isGuest ? '' : AppTime.time(r.requestedAt!));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        LiveAvatar(
          name: r.displayName,
          initials: liveAvatarLetter(r.displayName),
          imageUrl: r.imageUrl,
          size: _kReject,
          ring: false,
          shadow: false,
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
            Text(
              when.isEmpty ? role : '$role${t('،', ',')} $when',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(color: c.textMedium),
            ),
          ]),
        ),
        const SizedBox(width: AppSpace.xs),
        if (busy)
          const Padding(
            padding: EdgeInsets.all(AppSpace.sm),
            child: SizedBox.square(dimension: AppIconSize.sm, child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else ...[
          IconButton(
            key: ValueKey('lobby.reject.${r.id}'),
            tooltip: t('رفض', 'Reject'),
            onPressed: onReject,
            icon: Container(
              width: _kReject,
              height: _kReject,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.chip),
                border: Border.all(color: c.kit.line, width: _kEdge),
              ),
              child: Icon(Icons.close_rounded, size: AppIconSize.sm, color: c.danger),
            ),
          ),
          AppButton.primary(
            key: ValueKey('lobby.admit.${r.id}'),
            label: t('قبول', 'Admit'),
            size: AppButtonSize.sm,
            onPressed: onAdmit,
          ),
        ],
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Quick guest link (the lobby's top card, spec §10)
// ─────────────────────────────────────────────────────────────────────────────

/// "رابط ضيوف سريع" (plain values), a row of the lobby's entry card: what the link asks for and Copy; the chevron opens
/// the address with Share · QR and the switch that turns direct entry off. No link, or one that still asks → one
/// button (create it / let guests in directly).
class QuickGuestLinkCard extends StatefulWidget {
  const QuickGuestLinkCard({
    super.key,
    required this.loading,
    required this.busy,
    required this.error,
    required this.link,
    required this.onRetry,
    required this.onMakeDirect,
    required this.onDirectChanged,
    required this.onCopy,
    required this.onShare,
    required this.onToggleQr,
    this.showQr = false,
  });

  final bool loading;
  final bool busy;
  final String? error;
  final LiveLink? link;
  final bool showQr;
  final VoidCallback onRetry;
  final VoidCallback onMakeDirect;
  final ValueChanged<bool> onDirectChanged;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback onToggleQr;

  @override
  State<QuickGuestLinkCard> createState() => _QuickGuestLinkCardState();
}

class _QuickGuestLinkCardState extends State<QuickGuestLinkCard> {
  late bool _open = widget.showQr;

  String _line(LiveLink? l) {
    if (l == null) return t('يدخل به الضيوف مباشرة دون انتظار موافقتك', 'Guests come straight in, without waiting for you');
    final max = l.maxGuests;
    final parts = [
      if (l.hasPin) t('برمز دخول', 'With a PIN'),
      if (max != null && max > 0) t('حد أقصى ${appDigits('$max')} ضيوف', 'up to $max guests'),
    ];
    if (parts.isNotEmpty) return parts.join(t('، ', ', '));
    return l.direct
        ? t('من يفتح الرابط يدخل مباشرة', 'Anyone who opens it comes straight in')
        : t('من يفتح الرابط ينتظر موافقتك', 'Anyone who opens it waits for you');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = widget.link;
    final direct = l != null && l.direct;
    final busy = widget.busy;
    return Padding(
      key: const ValueKey('lobby.quick_link'),
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('رابط ضيوف سريع', 'Quick guest link'), style: AppType.row(context)),
              Text(_line(l), style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ),
          if (l != null) ...[
            IconButton(
              key: const ValueKey('lobby.quick_link.more'),
              tooltip: _open ? t('إخفاء التفاصيل', 'Hide the details') : t('المزيد', 'More'),
              onPressed: () => setState(() => _open = !_open),
              icon: Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: c.textMedium),
            ),
            if (!_open)
              IconButton(
                key: const ValueKey('lobby.quick_link.copy'),
                tooltip: t('نسخ', 'Copy'),
                onPressed: widget.onCopy,
                icon: Container(
                  width: _kReject,
                  height: _kReject,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                    border: Border.all(color: c.kit.line, width: _kEdge),
                  ),
                  child: Icon(Icons.copy_rounded, size: AppIconSize.sm, color: c.textDark),
                ),
              ),
          ],
        ]),
        if (widget.loading)
          const SizedBox(
            height: AppSpace.xxxl,
            child: AppListSkeleton(items: 1, withAvatar: false, padding: EdgeInsets.zero),
          )
        else if (widget.error != null && l == null)
          AppBanner(
            key: const ValueKey('lobby.quick_link.error'),
            icon: Icons.error_outline_rounded,
            text: widget.error!,
            color: c.danger,
            action: IconButton(
              tooltip: t('إعادة المحاولة', 'Retry'),
              onPressed: widget.onRetry,
              icon: Icon(Icons.refresh_rounded, color: c.danger),
            ),
          )
        else ...[
          if (!direct) ...[
            const SizedBox(height: AppSpace.xs),
            AppButton.secondary(
              key: const ValueKey('lobby.quick_link.create'),
              label: l == null ? t('إنشاء رابط سريع', 'Create quick link') : t('اسمح بالدخول المباشر', 'Let guests in directly'),
              icon: Icons.bolt_rounded,
              size: AppButtonSize.sm,
              busy: busy,
              expand: true,
              onPressed: busy ? null : widget.onMakeDirect,
            ),
          ],
          if (l != null && _open) ...[
            const SizedBox(height: AppSpace.sm),
            LiveLinkWell(
              child: Text(
                l.url,
                key: const ValueKey('lobby.quick_link.url'),
                textDirection: TextDirection.ltr,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.row(context),
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            LiveLinkActions(
              busy: busy,
              showQr: widget.showQr,
              onCopy: widget.onCopy,
              onShare: widget.onShare,
              onToggleQr: widget.onToggleQr,
              keyPrefix: 'lobby.quick_link',
            ),
            if (widget.showQr) ...[
              const SizedBox(height: AppSpace.md),
              LiveQrPlate(key: const ValueKey('lobby.quick_link.qr_image'), data: l.url, size: AppSpace.xxxl * 2 + AppSpace.xl + AppSpace.xs),
            ],
            if (direct)
              AppSwitchTile(
                key: const ValueKey('lobby.quick_link.direct'),
                title: t('الدخول المباشر', 'Direct entry'),
                subtitle: t('أوقفه ليعود الضيوف إلى الانتظار حتى تقبلهم.', 'Turn it off and guests wait again until you admit them.'),
                value: true,
                onChanged: busy ? null : widget.onDirectChanged,
              ),
          ],
        ],
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Share link sheet (meetings and any room through the generic routes)
// ─────────────────────────────────────────────────────────────────────────────

Future<void> showShareLinkSheet(BuildContext context, LiveRoomRef ref, {String? title}) =>
    showAppSheet<void>(context, (_) => ShareLinkSheet(ref: ref, title: title));

class ShareLinkSheet extends StatefulWidget {
  const ShareLinkSheet({super.key, required this.ref, this.title, this.api});

  final LiveRoomRef ref;

  /// The meeting / session title, put next to the URL when sharing.
  final String? title;
  final LiveRoomApi? api;

  @override
  State<ShareLinkSheet> createState() => _ShareLinkSheetState();
}

class _ShareLinkSheetState extends State<ShareLinkSheet> {
  late final LiveRoomApi _api = widget.api ?? LiveRoomApi(widget.ref);
  bool _loading = true;
  bool _busy = false;
  String? _error;
  LiveLink? _link;
  bool _canPublish = false;
  final _maxCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  bool _editing = false;
  bool _showQr = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _maxCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  void _syncDraft(LiveLink? l) {
    _canPublish = l?.canPublish ?? false;
    _maxCtrl.text = l?.maxGuests?.toString() ?? '';
    _pinCtrl.clear();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final l = await _api.link();
      if (!mounted) return;
      _syncDraft(l);
      setState(() => _link = l);
    } catch (e) {
      if (mounted) setState(() => _error = liveRoomErrorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int? get _draftMax {
    final v = int.tryParse(_maxCtrl.text.trim());
    return (v == null || v <= 0) ? null : v;
  }

  Future<void> _save() async {
    if (_busy) return;
    final pin = _pinCtrl.text.trim();
    if (pin.isNotEmpty && !guestPinValid(pin)) {
      appToast(t('رمز الدخول من 4 إلى 8 أرقام.', 'The PIN is 4–8 digits.'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final l = await _api.createLink(canPublish: _canPublish, maxGuests: _draftMax, pin: pin.isEmpty ? null : pin);
      if (!mounted) return;
      _syncDraft(l);
      setState(() {
        _link = l;
        _editing = false;
      });
      appToast(t('تم حفظ الرابط', 'Link saved'));
    } catch (e) {
      appToast(liveRoomErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revoke() async {
    if (!await appConfirm(context,
        message: t('إلغاء الرابط؟ لن يعمل بعد الآن لمن يملكه.', 'Revoke the link? It stops working for everyone who has it.'),
        danger: true,
        confirmLabel: t('إلغاء الرابط', 'Revoke'))) {
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _api.deleteLink();
      if (!mounted) return;
      _syncDraft(null);
      setState(() {
        _link = null;
        _editing = false;
        _showQr = false;
      });
      appToast(t('أُلغي الرابط', 'Link revoked'));
    } catch (e) {
      appToast(liveRoomErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    final url = _link?.url;
    if (url == null) return;
    await copyLiveLink(url);
  }

  Future<void> _share() async {
    final url = _link?.url;
    if (url == null) return;
    await shareLiveLink(url, title: widget.title); // desktop browsers without a share sheet copy instead
  }

  @override
  Widget build(BuildContext context) => ShareLinkBody(
        loading: _loading,
        busy: _busy,
        error: _error,
        link: _link,
        canPublish: _canPublish,
        maxGuestsController: _maxCtrl,
        pinController: _pinCtrl,
        editing: _editing,
        showQr: _showQr,
        onRetry: _load,
        onCanPublishChanged: (v) => setState(() => _canPublish = v),
        onCreate: _save,
        onCopy: _copy,
        onShare: _share,
        onToggleQr: () => setState(() => _showQr = !_showQr),
        onToggleSettings: () => setState(() {
          _editing = !_editing;
          if (!_editing) _syncDraft(_link);
        }),
        onSaveSettings: _save,
        onRevoke: _revoke,
      );
}

/// The share-link layout (plain values).
class ShareLinkBody extends StatelessWidget {
  const ShareLinkBody({
    super.key,
    required this.loading,
    required this.busy,
    required this.error,
    required this.link,
    required this.canPublish,
    required this.maxGuestsController,
    required this.pinController,
    required this.editing,
    required this.showQr,
    required this.onRetry,
    required this.onCanPublishChanged,
    required this.onCreate,
    required this.onCopy,
    required this.onShare,
    required this.onToggleQr,
    required this.onToggleSettings,
    required this.onSaveSettings,
    required this.onRevoke,
  });

  final bool loading;
  final bool busy;
  final String? error;
  final LiveLink? link;
  final bool canPublish;
  final TextEditingController maxGuestsController;
  final TextEditingController pinController;
  final bool editing;
  final bool showQr;
  final VoidCallback onRetry;
  final ValueChanged<bool> onCanPublishChanged;
  final VoidCallback onCreate;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback onToggleQr;
  final VoidCallback onToggleSettings;
  final VoidCallback onSaveSettings;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      AppSheetHeader(tone: AppTone.brand, icon: Icons.share_rounded, t('رابط المشاركة', 'Share link')),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.xxs, AppSpace.lg, AppSpace.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
              t('من يملك الرابط يطلب الانضمام باسمه — دون حساب. يدخل بعد موافقتك، أو تلقائياً إن سمحت بذلك من غرفة الانتظار.',
                  'Anyone with the link asks to join by name — no account needed. They come in after your approval, or automatically when the lobby allows it.'),
              style: AppType.body(context).copyWith(height: 1.55),
            ),
            const SizedBox(height: AppSpace.md),
            if (loading)
              const SizedBox(
                height: AppSpace.xxxl * 3,
                child: AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.zero),
              )
            else if (error != null)
              AppBanner(
                key: const ValueKey('share_link.error'),
                icon: Icons.error_outline_rounded,
                text: error!,
                color: c.danger,
                action: IconButton(tooltip: t('إعادة المحاولة', 'Retry'), onPressed: onRetry, icon: Icon(Icons.refresh_rounded, color: c.danger)),
              )
            else if (link == null)
              _createForm(context)
            else
              _present(context, link!),
          ]),
        ),
      ),
    ]);
  }

  Widget _options(BuildContext context, {bool hasPin = false}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppSwitchTile(
        key: const ValueKey('share_link.can_publish'),
        title: t('يمكنهم تشغيل الميكروفون والكاميرا', 'They can use mic and camera'),
        subtitle: t('وإلا يشاهدون ويستمعون فقط.', 'Otherwise they only watch and listen.'),
        icon: Icons.mic_rounded,
        value: canPublish,
        onChanged: busy ? null : onCanPublishChanged,
      ),
      const SizedBox(height: AppSpace.xs),
      AppNumberField(
        controller: maxGuestsController,
        label: t('الحد الأقصى للزوار', 'Max guests'),
        hint: t('اتركه فارغاً بلا حد', 'Leave empty for no limit'),
        min: 1,
      ),
      AppField(
        key: const ValueKey('share_link.pin'),
        controller: pinController,
        label: hasPin ? t('رمز دخول جديد', 'New PIN') : t('رمز الدخول (اختياري)', 'PIN (optional)'),
        hint: t('4 إلى 8 أرقام', '4–8 digits'),
        keyboard: TextInputType.number,
        ltr: true,
        onChanged: (v) {
          var d = v.replaceAll(RegExp(r'[^0-9]'), '');
          if (d.length > 8) d = d.substring(0, 8);
          if (d == v) return;
          pinController.value = TextEditingValue(text: d, selection: TextSelection.collapsed(offset: d.length));
        },
      ),
      Text(
        hasPin
            ? t('الرمز الحالي محفوظ؛ اتركه فارغاً للإبقاء عليه.', 'The current PIN stays unless you type a new one.')
            : t('من يفتح الرابط يُسأل عن الرمز قبل طلب الانضمام.', 'Visitors are asked for the PIN before they can ask to join.'),
        style: AppType.meta(context).copyWith(height: 1.45),
      ),
    ]);
  }

  Widget _createForm(BuildContext context) => Column(
        key: const ValueKey('share_link.create'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _options(context),
          const SizedBox(height: AppSpace.md),
          AppButton.primary(
            key: const ValueKey('share_link.create_button'),
            label: t('إنشاء الرابط', 'Create link'),
            icon: Icons.add_link_rounded,
            busy: busy,
            expand: true,
            onPressed: onCreate,
          ),
        ],
      );

  /// The link itself is the sheet's one block (sky: something to pass on), its facts and actions under it.
  Widget _present(BuildContext context, LiveLink l) {
    final c = context.colors;
    final bc = AppBlockColors.of(context, AppBlockTone.sky);
    final cap = l.maxGuests == null ? '∞' : '${l.maxGuests}';
    return Column(key: const ValueKey('share_link.present'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppBlock(
        tone: AppBlockTone.sky,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LiveLinkWell(
            child: SelectableText(
              l.url,
              key: const ValueKey('share_link.url'),
              textDirection: TextDirection.ltr,
              minLines: 1,
              maxLines: 3,
              style: AppType.row(context),
            ),
          ),
          if (liveLinkUsesText(l.uses, l.lastUsedAt) case final String used) ...[
            const SizedBox(height: AppSpace.sm),
            Text(used, key: const ValueKey('share_link.uses'), style: AppType.label(context).copyWith(color: bc.ink)),
          ],
          if (l.seriesId != null) ...[
            const SizedBox(height: AppSpace.sm),
            Row(key: const ValueKey('share_link.series'), crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.event_repeat_rounded, size: AppIconSize.sm, color: bc.ink),
              const SizedBox(width: AppSpace.xxs),
              Flexible(child: Text('series_link_same'.tr, style: AppType.label(context).copyWith(color: bc.ink))),
            ]),
          ],
          if (l.hasPin) ...[
            const SizedBox(height: AppSpace.sm),
            Row(children: [
              Icon(Icons.lock_rounded, size: AppIconSize.sm, color: bc.accentInk(c.warning)),
              const SizedBox(width: AppSpace.xxs),
              Flexible(
                child: Text(
                  t('محمي برمز دخول', 'PIN protected'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label(context).copyWith(color: bc.ink),
                ),
              ),
            ]),
          ],
          const SizedBox(height: AppSpace.sm),
          LiveLinkActions(
            busy: busy,
            showQr: showQr,
            onCopy: onCopy,
            onShare: onShare,
            onToggleQr: onToggleQr,
            keyPrefix: 'share_link',
          ),
          if (showQr) ...[
            const SizedBox(height: AppSpace.md),
            LiveQrPlate(key: const ValueKey('share_link.qr_image'), data: l.url, size: AppSpace.xxxl * 3),
          ],
        ]),
      ),
      const SizedBox(height: AppSpace.md),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppStatusBadge(label: '${t('الحد الأقصى', 'Max guests')}: $cap', icon: Icons.people_alt_rounded),
        AppStatusBadge(
          label: l.canPublish ? t('ميكروفون وكاميرا', 'Mic and camera') : t('مشاهدة واستماع فقط', 'Watch and listen only'),
          icon: l.canPublish ? Icons.mic_rounded : Icons.hearing_rounded,
          tone: l.canPublish ? AppTone.success : AppTone.neutral,
        ),
        if (l.createdAt != null)
          AppStatusBadge(label: '${t('أُنشئ', 'Created')}: ${AppTime.dateTime(l.createdAt!)}', icon: Icons.schedule_rounded),
      ]),
      const SizedBox(height: AppSpace.md),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        if (editing)
          AppButton.tonal(
            key: const ValueKey('share_link.settings'),
            icon: Icons.tune_rounded,
            label: t('الإعدادات', 'Settings'),
            size: AppButtonSize.sm,
            onPressed: busy ? null : onToggleSettings,
          )
        else
          AppButton.secondary(
            key: const ValueKey('share_link.settings'),
            icon: Icons.tune_rounded,
            label: t('الإعدادات', 'Settings'),
            size: AppButtonSize.sm,
            onPressed: busy ? null : onToggleSettings,
          ),
        AppButton.danger(
          key: const ValueKey('share_link.revoke'),
          icon: Icons.link_off_rounded,
          label: t('إلغاء الرابط', 'Revoke'),
          size: AppButtonSize.sm,
          dangerOutline: true,
          onPressed: busy ? null : onRevoke,
        ),
      ]),
      if (editing) ...[
        const SizedBox(height: AppSpace.md),
        AppCard(
          child: Column(key: const ValueKey('share_link.settings_panel'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('الإعدادات', 'Settings'), style: AppType.section(context)),
            const SizedBox(height: AppSpace.xs),
            _options(context, hasPin: l.hasPin),
            const SizedBox(height: AppSpace.md),
            AppButton.primary(
              label: t('حفظ', 'Save'),
              icon: Icons.check_rounded,
              busy: busy,
              expand: true,
              onPressed: onSaveSettings,
            ),
          ]),
        ),
      ],
    ]);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// The link's parts, shared by the quick link card and the share link sheet
// ─────────────────────────────────────────────────────────────────────────────

/// A link shown on a paper well (inside a tinted block): a link glyph and the URL, left to right in both languages.
class LiveLinkWell extends StatelessWidget {
  const LiveLinkWell({super.key, required this.child});

  /// The URL's text (a Text or a SelectableText, keyed by the caller).
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: AppRadius.controlAll,
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Row(children: [
        Icon(Icons.link_rounded, size: AppIconSize.sm, color: appInk(context, c.primary)),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: child),
      ]),
    );
  }
}

/// Copy · Share · QR for a link, as small secondary buttons (QR turns tonal while its code shows). The keys are
/// `<keyPrefix>.copy`, `.share` and `.qr`.
class LiveLinkActions extends StatelessWidget {
  const LiveLinkActions({
    super.key,
    required this.busy,
    required this.showQr,
    required this.onCopy,
    required this.onShare,
    required this.onToggleQr,
    required this.keyPrefix,
  });

  final bool busy;
  final bool showQr;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback onToggleQr;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final qrLabel = t('رمز QR', 'QR code');
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      AppButton.secondary(
        key: ValueKey('$keyPrefix.copy'),
        icon: Icons.copy_rounded,
        label: t('نسخ', 'Copy'),
        size: AppButtonSize.sm,
        onPressed: busy ? null : onCopy,
      ),
      AppButton.secondary(
        key: ValueKey('$keyPrefix.share'),
        icon: Icons.ios_share_rounded,
        label: t('مشاركة', 'Share'),
        size: AppButtonSize.sm,
        onPressed: busy ? null : onShare,
      ),
      if (showQr)
        AppButton.tonal(
          key: ValueKey('$keyPrefix.qr'),
          icon: Icons.qr_code_2_rounded,
          label: qrLabel,
          size: AppButtonSize.sm,
          onPressed: busy ? null : onToggleQr,
        )
      else
        AppButton.secondary(
          key: ValueKey('$keyPrefix.qr'),
          icon: Icons.qr_code_2_rounded,
          label: qrLabel,
          size: AppButtonSize.sm,
          onPressed: busy ? null : onToggleQr,
        ),
    ]);
  }
}

/// A link's QR code on its own white plate, which opens with a short settle when it is asked for.
class LiveQrPlate extends StatelessWidget {
  const LiveQrPlate({super.key, required this.data, required this.size});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AppPopIn(
        child: Container(
          padding: const EdgeInsets.all(AppSpace.sm),
          // Pure white in both themes: phone scanners need the contrast.
          decoration: BoxDecoration(color: Colors.white, borderRadius: AppRadius.cardAll),
          child: QrImageView(data: data, version: QrVersions.auto, size: size, backgroundColor: Colors.white),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Waiting for the host (joiner)
// ─────────────────────────────────────────────────────────────────────────────

enum WaitingState { waiting, rejected, expired }

/// Polls a waiting request until the host decides. Pops with the admitted [JoinOutcome], or with null when the
/// person cancels or the request was refused / expired (the end state is shown first; Back pops).
///
///   `final admitted = await Navigator.push<JoinOutcome>(context, MaterialPageRoute(`
///   `    builder: (_) => WaitingForHostPage(waiting: outcome, title: name)));`
class WaitingForHostPage extends StatefulWidget {
  const WaitingForHostPage({super.key, required this.waiting, this.title, this.hostName, this.poll, this.builder});

  /// Draws the page in place of [WaitingForHostScreen] (the student's pre-join page in its waiting state): the
  /// state and the cancel / back action; the polling stays here.
  final Widget Function(BuildContext context, WaitingState state, VoidCallback onCancel)? builder;

  /// The `waiting` outcome of the join call (request id, secret, poll interval).
  final JoinOutcome waiting;
  final String? title;
  final String? hostName;

  /// Defaults to [LiveRoomApi.poll] (public when the outcome carries a secret, else the member poll).
  final Future<JoinOutcome> Function(JoinOutcome waiting)? poll;

  @override
  State<WaitingForHostPage> createState() => _WaitingForHostPageState();
}

/// The poll while the live stream is connected (the event `join_decided` fetches at once; this is the fallback).
const kWaitingPollLive = Duration(seconds: 15);

class _WaitingForHostPageState extends State<WaitingForHostPage> {
  WaitingState _state = WaitingState.waiting;
  Timer? _timer;
  Timer? _lifetime;
  JobWatch? _watch;
  bool _polling = false;
  bool _done = false;
  int _failures = 0;

  @override
  void initState() {
    super.initState();
    final rid = widget.waiting.requestId;
    if (rid != null && rid.isNotEmpty) {
      _watch = JobWatch(
          names: const {LiveEvents.joinDecided},
          match: (e) => '${e.data['request_id'] ?? ''}' == rid,
          onEvent: (_) => _poll());
    }
    _schedule(widget.waiting.pollAfter);
    _lifetime = Timer(kLobbyRequestLifetime, () {
      if (mounted && !_done) setState(() => _state = WaitingState.expired);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifetime?.cancel();
    _watch?.dispose();
    super.dispose();
  }

  void _schedule(Duration d) {
    _timer?.cancel();
    _timer = Timer(_watch?.pace(d, fallbackEvery: kWaitingPollLive) ?? d, _poll);
  }

  Future<void> _poll() async {
    if (_polling || _done || !mounted || _state != WaitingState.waiting) return;
    _polling = true;
    try {
      final r = await (widget.poll ?? LiveRoomApi.poll)(widget.waiting);
      if (!mounted || _done) return;
      _failures = 0;
      if (r.isAdmitted) {
        _done = true;
        Navigator.of(context).pop(r);
        return;
      }
      if (r.status == JoinStatus.rejected) {
        setState(() => _state = WaitingState.rejected);
        return;
      }
      if (r.status == JoinStatus.expired) {
        setState(() => _state = WaitingState.expired);
        return;
      }
      _schedule(r.pollAfter);
    } catch (e) {
      if (!mounted || _done) return;
      final code = liveRoomCodeText(_codeOf(e));
      if (_codeOf(e) == 'request_rejected' || _codeOf(e) == 'join_rejected') {
        setState(() => _state = WaitingState.rejected);
        return;
      }
      if (_codeOf(e) == 'request_expired' || _codeOf(e) == 'request_not_found' || _codeOf(e) == 'join_expired') {
        setState(() => _state = WaitingState.expired);
        return;
      }
      _failures++;
      if (_failures >= 20) {
        // Twenty misses in a row: the server is gone for good, say so instead of spinning forever.
        if (code != null) appToast(code, error: true);
        setState(() => _state = WaitingState.expired);
        return;
      }
      _schedule(Duration(seconds: math.min(15, 3 * _failures)));
    } finally {
      _polling = false;
    }
  }

  static String? _codeOf(Object e) => ApiException.from(e).code;

  void _leave() {
    if (_done) return;
    _done = true;
    Navigator.of(context).pop(null);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (did, _) {
          if (!did) _leave();
        },
        child: Scaffold(
          backgroundColor: context.colors.kit.deep,
          body: widget.builder?.call(context, _state, _leave) ??
              WaitingForHostScreen(
                state: _state,
                title: widget.title,
                hostName: widget.hostName,
                onCancel: _leave,
              ),
        ),
      );
}

/// The joiner's screen (plain values): an animated "Waiting for the host…" with Cancel, or the rejected / expired
/// end state with Back.
class WaitingForHostScreen extends StatefulWidget {
  const WaitingForHostScreen({super.key, required this.state, required this.onCancel, this.title, this.hostName});

  final WaitingState state;
  final String? title;
  final String? hostName;

  /// Cancel while waiting; Back on an end state.
  final VoidCallback onCancel;

  @override
  State<WaitingForHostScreen> createState() => _WaitingForHostScreenState();
}

class _WaitingForHostScreenState extends State<WaitingForHostScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The rings say "still waiting"; under Reduce motion they rest.
    syncMotionLoop(context, _pulse, rest: 0.5);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = AppMotion.of(context);
    final waiting = widget.state == WaitingState.waiting;
    final rejected = widget.state == WaitingState.rejected;
    final title = (widget.title ?? '').trim();
    final host = (widget.hostName ?? '').trim();
    final headline = waiting
        ? (host.isEmpty
            ? t('ننتظر أن يُدخلك المضيف', 'Waiting for the host to let you in')
            : t('ننتظر أن يُدخلك $host', 'Waiting for $host to let you in'))
        : rejected
            ? t('لم يُسمح لك بالدخول', 'You were not let in')
            : t('انتهت مهلة الطلب', 'The request expired');
    final body = waiting
        ? t('ابقَ هنا، وستدخل فور الموافقة', 'Stay here; you join as soon as you are accepted')
        : rejected
            ? t('لم يقبل المضيف طلب الانضمام هذه المرة.', 'The host did not admit you this time.')
            : t('لم يرد المضيف خلال عشر دقائق. يمكنك طلب الانضمام مرة أخرى.', 'The host did not answer within ten minutes. You can ask to join again.');
    final phone = MediaQuery.sizeOf(context).width < kPreJoinWideBreakpoint;
    final avatar = phone ? AppDashSize.avatar + AppSpace.xxs : AppDashSize.avatar + AppSpace.lg;
    final box = phone ? AppDashSize.courseTile * 0.55 : AppDashSize.ring * 2;
    final tone = rejected ? c.kit.error : c.kit.warn;
    // Stu1Learn wait=1 (.l1-pjc on .l1-pj): the deep plum page, a glass card, the host inside spreading rings; a
    // refusal or an expiry settles into a tinted plate with its icon.
    final mark = waiting
        ? AnimatedBuilder(
            animation: _pulse,
            builder: (_, _) => LiveWaitRings(
              name: host.isEmpty ? title : host,
              avatar: avatar,
              box: box,
              progress: motion.off ? null : _pulse.value,
            ),
          )
        : SizedBox.square(
            dimension: box,
            child: Center(
              child: Container(
                width: avatar,
                height: avatar,
                decoration: BoxDecoration(shape: BoxShape.circle, color: tone.color.withValues(alpha: 0.22)),
                child: Icon(rejected ? Icons.block_rounded : Icons.timer_off_rounded, size: AppIconSize.hero, color: tone.color),
              ),
            ),
          );
    return AppAreaScope(
      area: AppArea.learn,
      child: StudentPreJoinSurface(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: kStudentPreJoinPanel + AppSpace.xl),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpace.md),
                child: Container(
                  padding: phone
                      ? const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.ml)
                      : const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.xl - AppSpace.xxs),
                  decoration: BoxDecoration(
                    color: c.onHero.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(AppRadius.block + AppBorder.focus),
                    border: Border.all(color: c.onHero.withValues(alpha: 0.14), width: AppBorder.hairline),
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    AnimatedSwitcher(
                      duration: motion.base,
                      switchInCurve: AppEase.out,
                      switchOutCurve: AppEase.out,
                      child: KeyedSubtree(key: ValueKey('waiting_host.${widget.state.name}'), child: Center(child: mark)),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(headline,
                        textAlign: TextAlign.center,
                        style: AppType.headline(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                    if (title.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.xxs),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.bodyStrong(context).copyWith(color: c.kit.warmOnDark),
                      ),
                    ],
                    const SizedBox(height: AppSpace.xs),
                    Text(body, textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.onHeroMuted, height: 1.6)),
                    const SizedBox(height: AppSpace.md),
                    if (waiting)
                      OutlinedButton(
                        key: const ValueKey('waiting_host.leave'),
                        onPressed: widget.onCancel,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.onHero,
                          minimumSize: const Size(0, AppTouch.primary),
                          shape: const StadiumBorder(),
                          side: BorderSide(color: c.onHero.withValues(alpha: 0.3), width: AppBorder.strong),
                        ),
                        child: Text(t('إلغاء', 'Cancel'),
                            style: AppType.section(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                      )
                    else
                      AppButton.hot(
                        key: const ValueKey('waiting_host.leave'),
                        label: t('رجوع', 'Back'),
                        expand: true,
                        onPressed: widget.onCancel,
                      ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// In-room banner (host)
// ─────────────────────────────────────────────────────────────────────────────

/// "X wants to join" — Admit / Reject inline, tap the text to open the lobby. Dark glass to sit over the room.
class LobbyBanner extends StatelessWidget {
  const LobbyBanner({
    super.key,
    required this.request,
    required this.onAdmit,
    required this.onReject,
    this.onOpen,
    this.onDismiss,
    this.othersWaiting = 0,
    this.busy = false,
  });

  final LobbyRequest request;
  final VoidCallback onAdmit;
  final VoidCallback onReject;
  final VoidCallback? onOpen;
  final VoidCallback? onDismiss;

  /// How many more are waiting besides [request] ("+2 more").
  final int othersWaiting;
  final bool busy;

  // Drawn over the live room (always dark): the room palette, not the app surface colours.
  static const _text = LivePalette.textHigh;
  static const _muted = LivePalette.textMid;
  static Color get _glass => LivePalette.surface.withValues(alpha: 0.92);
  static const _border = LivePalette.glassBorder;

  /// The widest the strip gets over a large room.
  static const double maxWidth = 520;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = request;
    final who = r.isGuest ? t('زائر عبر الرابط', 'Guest from the link') : t('عضو', 'Member');
    final more = othersWaiting > 0 ? ' · +$othersWaiting ${t('آخرون ينتظرون', 'more waiting')}' : '';
    return Material(
      key: const ValueKey('lobby.banner'),
      type: MaterialType.transparency,
      child: Container(
        constraints: const BoxConstraints(maxWidth: maxWidth),
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xs, AppSpace.xs, AppSpace.xs),
        decoration: BoxDecoration(
          color: _glass,
          borderRadius: BorderRadius.circular(AppRadius.block),
          border: Border.all(color: _border, width: AppBorder.hairline),
          boxShadow: [BoxShadow(color: LivePalette.shade(0.4), blurRadius: AppSpace.lg, offset: const Offset(0, AppSpace.xs))],
        ),
        child: Row(children: [
          AppAvatar(name: r.displayName, url: r.imageUrl, size: AppSpace.xl + AppSpace.xxs),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: InkWell(
              onTap: onOpen,
              borderRadius: AppRadius.chipAll,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(
                  '${r.displayName} ${t('يريد الانضمام', 'wants to join')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyStrong(context).copyWith(color: _text),
                ),
                Text(
                  '$who$more',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.meta(context).copyWith(color: _muted),
                ),
              ]),
            ),
          ),
          const SizedBox(width: AppSpace.xxs),
          if (busy)
            const Padding(
              padding: EdgeInsets.all(AppSpace.sm),
              child: SizedBox.square(dimension: AppIconSize.sm, child: CircularProgressIndicator(strokeWidth: 2, color: _text)),
            )
          else ...[
            IconButton(
              key: const ValueKey('lobby.banner.reject'),
              tooltip: t('رفض', 'Reject'),
              onPressed: onReject,
              icon: Icon(Icons.close_rounded, color: LivePalette.ink(0.86)),
            ),
            IconButton.filled(
              key: const ValueKey('lobby.banner.admit'),
              tooltip: t('قبول', 'Admit'),
              onPressed: onAdmit,
              style: IconButton.styleFrom(
                backgroundColor: c.primaryFill,
                foregroundColor: c.onHero,
                shape: RoundedRectangleBorder(borderRadius: AppRadius.controlAll),
              ),
              icon: const Icon(Icons.check_rounded, size: AppIconSize.md),
            ),
          ],
          if (onDismiss != null)
            IconButton(
              key: const ValueKey('lobby.banner.dismiss'),
              tooltip: t('إخفاء', 'Hide'),
              onPressed: onDismiss,
              icon: const Icon(Icons.expand_less_rounded, color: _muted, size: AppIconSize.md),
            ),
        ]),
      ),
    );
  }
}

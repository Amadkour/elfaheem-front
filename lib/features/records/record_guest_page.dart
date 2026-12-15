// lib/features/records/record_guest_page.dart — where a guest link to a VIDEO lands, straight to the player:
//   /s/record/g_<secret>   a recording shared with a guest (D-315) or by its open guest link (D-842)
//   /s/video/v_<secret>    a course session's video shared with guests (D-841, [GuestMediaKind.video])
// main.dart's router sends both here before the share-link page and outside _Guard, signed in or not.
// No account: the page calls ONLY the public guest routes with auth: false (RemoteGuestRecordApi /
// RemoteGuestVideoApi), and while it is open a stray 401 elsewhere never redirects to the login page
// (GuestLinkVisit, D-840). View only: the card, then Play → a short-lived signed stream in a plain player (play /
// pause, scrub, ±10 s), no download, and the window is screen-protected like the course player (ScreenSecurity,
// D-083). A signed-out guest sees the soft "create an account / sign in" card under it (GuestLinkCta, D-844).
// In a browser (teacher-home C3) the context menu and drag are off while the page is open and the <video> has no
// native controls (guest_video_guard_web.dart); the card's watermark drifts over the playing picture.
// A lesson video (teacher-home G2, D-2328 … D-2333): the player bar has "Audio only" (the SAME controller and stream under
// the course player's audio stage, no second /play, no background session) and Full screen (a route that draws the
// SAME controller in the course player's full chrome; phones turn landscape, the web uses the browser's fullscreen and
// re-hardens its <video>; Esc / Back leave). Screen protection, the web guard and the watermark stay on in every
// mode. At the end an end card offers the course (opened as /c/<id>, the ordinary share-link flow) and the next
// courses; under the player sit the course card + next row, or the teacher's public page (`guestRecommendOn`). A
// coded link (D-2333) shows [GuestCodeGate] and nothing else until the code is right; the pass lives in this
// page's memory only (never disk, never the URL) and goes out as X-Guest-Pass; a changed code (403 code_required)
// drops the player and the pass and asks again. Never an authenticated call.
// The body is the plain-values [GuestRecordView] (test/ui/records_guests_layout_test.dart,
// test/ui/guest_share_layout_test.dart).
library;

import 'dart:async' show Timer, unawaited;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/guest_link_visit.dart';
import 'package:flutter_education_app/core/screen_security.dart';
import 'package:flutter_education_app/core/share/app_links.dart' show AppLink;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/guest/guest_link_cta.dart';
import 'package:flutter_education_app/features/sessions/material/material_guest_links_api.dart' show RemoteGuestVideoApi;
import 'package:flutter_education_app/features/records/guest_video_parts.dart';
import 'package:flutter_education_app/features/records/records_api.dart' show mmss;
import 'package:flutter_education_app/features/records/records_guests_api.dart';
import 'package:flutter_education_app/features/records/records_guests_parts.dart';
import 'package:flutter_education_app/features/records/guest_video_guard_stub.dart'
    if (dart.library.js_interop) 'package:flutter_education_app/features/records/guest_video_guard_web.dart';
import 'package:flutter_education_app/features/sessions/video/fullscreen_stub.dart'
    if (dart.library.js_interop) 'package:flutter_education_app/features/sessions/video/fullscreen_web.dart' as webfs;
import 'package:flutter_education_app/features/sessions/video/vod_full_chrome.dart'
    show VodFullChrome, VodFullTransport, VodSeekBar, kVodFullLine;
import 'package:flutter_education_app/features/sessions/video/vod_player_parts.dart' show vodFinished;

/// What a guest link plays: a Records item (`g_`) or a course session's video (`v_`).
enum GuestMediaKind { record, video }

class GuestRecordPage extends StatefulWidget {
  const GuestRecordPage({super.key, required this.token, this.api, this.kind = GuestMediaKind.record, this.signedIn});
  final String token;
  final GuestRecordApi? api;
  final GuestMediaKind kind;

  /// Tests: whether the soft sign-up card shows (default: read from MyAuthProvider; no provider = signed out).
  final bool? signedIn;

  @override
  State<GuestRecordPage> createState() => _GuestRecordPageState();
}

class _GuestRecordPageState extends State<GuestRecordPage> {
  late final GuestRecordApi _api =
      widget.api ?? (widget.kind == GuestMediaKind.video ? RemoteGuestVideoApi() : RemoteGuestRecordApi());
  GuestRecordCard? _card;
  String? _error;
  VideoPlayerController? _player;
  bool _starting = false;

  // A coded link (D-2333): the gate, its state, and the code being typed. The pass itself lives in [_api].
  final TextEditingController _code = TextEditingController();
  bool _gate = false;
  bool _unlocking = false;
  bool _locked = false;
  String? _gateError;
  Timer? _lockTimer;

  @override
  void initState() {
    super.initState();
    GuestLinkVisit.enter(this);
    unawaited(ScreenSecurity.instance.protect(this)); // view only: no screenshots / recordings (D-083)
    armGuestVideoGuard(); // a browser: no context menu, no drag (a screenshot cannot be blocked there)
    _load();
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    _code.dispose();
    _api.pass = null;
    _player?.dispose();
    disarmGuestVideoGuard();
    unawaited(ScreenSecurity.instance.release(this));
    GuestLinkVisit.leave(this);
    super.dispose();
  }

  bool get _signedIn {
    if (widget.signedIn != null) return widget.signedIn!;
    try {
      return context.read<MyAuthProvider>().isAuthenticated;
    } catch (_) {
      return false; // no provider above (tests / previews)
    }
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final c = await _api.card(widget.token);
      if (mounted) {
        setState(() {
          _card = c;
          if (c.needsCode) _gate = true;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = guestRecordErrorText(e));
    }
  }

  Future<void> _unlock() async {
    final code = _code.text.trim();
    if (code.isEmpty || _unlocking || _locked) return;
    setState(() {
      _unlocking = true;
      _gateError = null;
    });
    try {
      final pass = await _api.unlock(widget.token, code);
      if (!mounted) return;
      if (pass == null) {
        setState(() {
          _unlocking = false;
          _gateError = guestRecordErrorText(const ApiException(message: '', statusCode: 403, code: 'bad_code'));
        });
        return;
      }
      _api.pass = pass;
      _code.clear();
      setState(() {
        _unlocking = false;
        _gate = false;
        _card = null; // the locked card is only a title: load the real one
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      final ex = ApiException.from(e);
      final tooMany = ex.code == 'too_many_attempts' || ex.statusCode == 429;
      setState(() {
        _unlocking = false;
        _locked = tooMany;
        _gateError = tooMany ? null : guestRecordErrorText(e);
      });
      if (tooMany) {
        _lockTimer?.cancel();
        _lockTimer = Timer(const Duration(seconds: 30), () {
          if (mounted) setState(() => _locked = false);
        });
      }
    }
  }

  /// The code was changed (or removed and set again) while watching: drop the player and the pass, ask again.
  void _relock() {
    final old = _player;
    _api.pass = null;
    if (!mounted) return;
    setState(() {
      _player = null;
      _starting = false;
      _gate = true;
      _gateError = guestRecordErrorText(const ApiException(message: '', statusCode: 403, code: 'code_required'));
    });
    if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  Future<void> _play({bool fromStart = false}) async {
    if (_starting) return;
    final at = fromStart ? null : _player?.value.position;
    setState(() => _starting = true);
    try {
      final p = await _api.play(widget.token);
      final ctl = VideoPlayerController.networkUrl(Uri.parse(p.url));
      try {
        await ctl.initialize();
        if (at != null) await ctl.seekTo(at);
        await ctl.play();
      } catch (_) {
        // a failed start must not leave the new controller behind
        await ctl.dispose();
        rethrow;
      }
      final old = _player;
      if (!mounted) {
        await ctl.dispose();
        return;
      }
      setState(() {
        _player = ctl;
        _starting = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => hardenGuestVideos()); // its <video> is on the page now
      await old?.dispose();
    } catch (e) {
      if (!mounted) return;
      if (ApiException.from(e).code == 'code_required') {
        _relock();
        return;
      }
      setState(() => _starting = false);
      showAppNotice(guestRecordErrorText(e), error: true);
    }
  }

  void _openCourse(GuestCourse course) {
    unawaited(_player?.pause());
    Navigator.of(context).pushNamed(AppLink.course(course.id).route);
  }

  void _openTeacher(String username) {
    unawaited(_player?.pause());
    Navigator.of(context).pushNamed('/@$username');
  }

  /// Under the player: the lesson's course and the next ones, or the teacher's public page, or nothing.
  Widget? _below(GuestRecordCard? c) {
    if (c == null || !c.video || !guestRecommendOn) return null;
    final course = c.course;
    if (course != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        GuestCourseCard(course: course, onOpen: () => _openCourse(course)),
        if (c.nextCourses.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          GuestNextCourses(courses: c.nextCourses, onOpen: _openCourse),
        ],
      ]);
    }
    final u = c.teacherUsername;
    if (u != null && c.ownerName.isNotEmpty) {
      return GuestTeacherLink(name: c.ownerName, imageUrl: c.ownerImage, onOpen: () => _openTeacher(u));
    }
    return null;
  }

  Widget _player_(GuestRecordCard c, VideoPlayerController p) {
    final recommend = c.video && guestRecommendOn;
    final u = c.teacherUsername;
    return _GuestPlayer(
      controller: p,
      onReload: _play,
      onReplayFromStart: () => _play(fromStart: true),
      title: c.title,
      audio: c.audio,
      watermark: c.watermark,
      course: recommend ? c.course : null,
      next: recommend ? c.nextCourses : const [],
      teacherName: recommend && c.course == null && u != null ? c.ownerName : null,
      onTeacher: recommend && c.course == null && u != null ? () => _openTeacher(u) : null,
      onOpenCourse: _openCourse,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = _player;
    final card = _card;
    final Widget body;
    if (_gate && _error == null) {
      body = Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: GuestCodeGate(
          title: card?.title ?? '',
          teacherName: card?.ownerName,
          controller: _code,
          onSubmit: _unlock,
          busy: _unlocking,
          error: _gateError,
          locked: _locked,
        ),
      );
    } else {
      body = GuestRecordView(
        card: card,
        error: _error,
        starting: _starting,
        onPlay: _play,
        onRetry: _load,
        player: p == null || card == null ? null : _player_(card, p),
        below: _below(card),
        footer: _signedIn
            ? null
            : GuestLinkCta(
                onRegister: () => openGuestSignUp(context, '/register'),
                onSignIn: () => openGuestSignUp(context, '/login'),
              ),
      );
    }
    return Scaffold(
      key: const ValueKey('records.guest'),
      backgroundColor: c.background,
      appBar: AppHeader(
          title: widget.kind == GuestMediaKind.video ? t('فيديو', 'Video') : t('تسجيل', 'Recording'),
          showBack: Navigator.of(context).canPop()),
      body: SafeArea(child: SingleChildScrollView(child: body)),
    );
  }
}

/// The guest player: the picture, tap to play / pause, the bar (play, ±10 s, scrub, Audio only, Full screen) and, at
/// the end, the end card. Audio only keeps the picture's player in the tree under the audio stage (same controller,
/// same stream); Full screen draws the SAME controller on a route. A stream that stops (the signed URL expired)
/// asks for a fresh one at the same place.
class _GuestPlayer extends StatefulWidget {
  const _GuestPlayer({
    required this.controller,
    required this.onReload,
    required this.onReplayFromStart,
    required this.title,
    required this.audio,
    required this.onOpenCourse,
    this.watermark,
    this.course,
    this.next = const [],
    this.teacherName,
    this.onTeacher,
  });

  final VideoPlayerController controller;
  final VoidCallback onReload;
  final VoidCallback onReplayFromStart;
  final String title;

  /// The media is sound only: always the audio stage, no toggle, no full screen.
  final bool audio;
  final String? watermark;
  final GuestCourse? course;
  final List<GuestCourse> next;
  final String? teacherName;
  final VoidCallback? onTeacher;
  final void Function(GuestCourse course) onOpenCourse;

  @override
  State<_GuestPlayer> createState() => _GuestPlayerState();
}

class _GuestPlayerState extends State<_GuestPlayer> {
  bool _audioOnly = false;
  bool _fs = false;
  NavigatorState? _nav;
  void Function()? _webUnlisten;

  VideoPlayerController get _c => widget.controller;

  void _skip(int s) {
    final to = _c.value.position + Duration(seconds: s);
    _c.seekTo(to < Duration.zero ? Duration.zero : to);
  }

  void _toggle() => _c.value.isPlaying ? _c.pause() : _c.play();

  void _replay() {
    if (_c.value.hasError) {
      widget.onReplayFromStart();
      return;
    }
    _c.seekTo(Duration.zero).then((_) => _c.play());
  }

  Future<void> _enterFull() async {
    if (_fs) return;
    final nav = Navigator.of(context);
    final phone = MediaQuery.sizeOf(context).shortestSide < 600;
    _nav = nav;
    setState(() => _fs = true); // the picture moves to the route: ONE player widget on this controller
    if (kIsWeb) {
      await webfs.enterLandscapeFullscreen();
      _webUnlisten ??= webfs.onFullscreenExit(() => _nav?.maybePop());
    } else if (phone) {
      unawaited(SystemChrome.setPreferredOrientations(const [DeviceOrientation.landscapeLeft]));
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
    }
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => hardenGuestVideos());
    await nav.push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _GuestFullscreen(
        controller: _c,
        title: widget.title,
        watermark: widget.watermark,
        onExit: () => nav.maybePop(),
      ),
    ));
    _leaveFull(phone: phone);
    if (mounted) {
      setState(() => _fs = false);
      WidgetsBinding.instance.addPostFrameCallback((_) => hardenGuestVideos());
    }
  }

  /// Undo what [_enterFull] set up outside the widget tree.
  void _leaveFull({required bool phone}) {
    if (kIsWeb) {
      _webUnlisten?.call();
      _webUnlisten = null;
      unawaited(webfs.exitLandscapeFullscreen());
    } else if (phone) {
      unawaited(SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]));
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
  }

  @override
  void dispose() {
    if (_fs) {
      // the page went away while the full screen was open (a changed code): close it, give the screen back
      final nav = _nav;
      final phone = !kIsWeb && (nav?.context.mounted ?? false) && MediaQuery.sizeOf(nav!.context).shortestSide < 600;
      _leaveFull(phone: phone);
      if (nav != null) Future.microtask(() => nav.maybePop());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dir = Directionality.of(context);
    final showAudio = widget.audio || _audioOnly;
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: _c,
      builder: (context, v, _) {
        final finished = vodFinished(v.position, v.duration, playing: v.isPlaying);
        return Directionality(
          textDirection: TextDirection.ltr, // media controls run left → right in every language (D-312)
          child: Stack(fit: StackFit.expand, children: [
            GestureDetector(
              onTap: _toggle,
              child: Center(
                child: AspectRatio(
                  aspectRatio: v.aspectRatio <= 0 ? 16 / 9 : v.aspectRatio,
                  child: _fs ? const SizedBox.shrink() : VideoPlayer(_c),
                ),
              ),
            ),
            // the picture's player stays in the tree: sound goes on, only the stage covers it
            if (showAudio) const Positioned.fill(child: GuestAudioCover()),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: GuestPlayerControls(
                playing: v.isPlaying,
                hasError: v.hasError,
                onReload: widget.onReload,
                onPlayPause: _toggle,
                onBack10: () => _skip(-10),
                onForward10: () => _skip(10),
                audioOnly: _audioOnly,
                onAudioOnly: widget.audio ? null : () => setState(() => _audioOnly = !_audioOnly),
                onFullscreen: widget.audio ? null : _enterFull,
                scrub: VideoProgressIndicator(_c,
                    allowScrubbing: true,
                    colors: VideoProgressColors(playedColor: c.primary, bufferedColor: c.onHeroMuted, backgroundColor: c.heroGlass)),
              ),
            ),
            if (finished)
              Positioned.fill(
                child: Directionality(
                  textDirection: dir,
                  child: GuestEndCard(
                    course: widget.course,
                    next: widget.next,
                    teacherName: widget.teacherName,
                    onTeacher: widget.onTeacher,
                    onOpen: widget.onOpenCourse,
                    onReplay: _replay,
                  ),
                ),
              ),
          ]),
        );
      },
    );
  }
}

/// Full screen: the SAME controller in the course player's full chrome, the watermark over the picture, the exit pill
/// (Esc and Back leave too). Nothing else is reachable from here.
class _GuestFullscreen extends StatefulWidget {
  const _GuestFullscreen({required this.controller, required this.title, required this.onExit, this.watermark});

  final VideoPlayerController controller;
  final String title;
  final String? watermark;
  final VoidCallback onExit;

  @override
  State<_GuestFullscreen> createState() => _GuestFullscreenState();
}

class _GuestFullscreenState extends State<_GuestFullscreen> {
  static const _speeds = [0.75, 1.0, 1.25, 1.5, 2.0];
  bool _seeking = false;
  double _frac = 0;
  double _speed = 1;

  VideoPlayerController get _c => widget.controller;

  void _toggle() => _c.value.isPlaying ? _c.pause() : _c.play();

  void _skip(int s) {
    final to = _c.value.position + Duration(seconds: s);
    _c.seekTo(to < Duration.zero ? Duration.zero : to);
  }

  void _cycleSpeed() {
    final i = _speeds.indexOf(_speed);
    setState(() => _speed = _speeds[(i + 1) % _speeds.length]);
    _c.setPlaybackSpeed(_speed);
  }

  @override
  void dispose() {
    if (_speed != 1) _c.setPlaybackSpeed(1); // the inline player is back at the normal speed
    super.dispose();
  }

  Widget _disc(BuildContext context, IconData icon, String tip, VoidCallback onTap) {
    final c = context.colors;
    return IconButton(
      tooltip: tip,
      constraints: const BoxConstraints(minWidth: AppTouch.primary, minHeight: AppTouch.primary),
      style: IconButton.styleFrom(backgroundColor: c.heroGlass, side: BorderSide(color: c.heroGlassBorder)),
      icon: Icon(icon, color: c.onHero, size: AppIconSize.xl),
      onPressed: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): widget.onExit},
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: c.heroShade,
          body: ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: _c,
            builder: (context, v, _) {
              final total = v.duration.inMilliseconds;
              final fraction = _seeking ? _frac : (total <= 0 ? 0.0 : (v.position.inMilliseconds / total).clamp(0.0, 1.0));
              final buffered = total <= 0 || v.buffered.isEmpty
                  ? 0.0
                  : (v.buffered.last.end.inMilliseconds / total).clamp(0.0, 1.0);
              final finished = vodFinished(v.position, v.duration, playing: v.isPlaying);
              final shown = _seeking ? Duration(milliseconds: (_frac * total).round()) : v.position;
              return Stack(fit: StackFit.expand, children: [
                GestureDetector(
                  onTap: _toggle,
                  child: Center(
                    child: AspectRatio(aspectRatio: v.aspectRatio <= 0 ? 16 / 9 : v.aspectRatio, child: VideoPlayer(_c)),
                  ),
                ),
                if ((widget.watermark ?? '').isNotEmpty) GuestWatermark(text: widget.watermark!, site: guestWatermarkSite()),
                VodFullChrome(
                  title: widget.title,
                  elapsed: mmss(shown.inMilliseconds / 1000),
                  total: mmss(total / 1000),
                  speed: '$_speed×',
                  padding: MediaQuery.of(context).padding,
                  onExit: widget.onExit,
                  onSpeed: _cycleSpeed,
                  center: VodFullTransport(
                    playing: v.isPlaying,
                    finished: finished,
                    buffering: v.isBuffering,
                    onPlay: finished ? () => _c.seekTo(Duration.zero).then((_) => _c.play()) : _toggle,
                    back: _disc(context, Icons.replay_10_rounded, t('رجوع 10 ثوانٍ', 'Back 10 s'), () => _skip(-10)),
                    forward: _disc(context, Icons.forward_10_rounded, t('تقديم 10 ثوانٍ', 'Forward 10 s'), () => _skip(10)),
                  ),
                  seek: VodSeekBar(
                    fraction: fraction,
                    buffered: buffered,
                    dragging: _seeking,
                    accent: c.kit.accent(AppAccent.sun).color,
                    previewLabel: mmss(shown.inMilliseconds / 1000),
                    line: kVodFullLine,
                    onStart: (f) => setState(() {
                      _seeking = true;
                      _frac = f;
                    }),
                    onUpdate: (f) => setState(() => _frac = f),
                    onEnd: () {
                      final to = Duration(milliseconds: (_frac * total).round());
                      setState(() => _seeking = false);
                      _c.seekTo(to);
                    },
                  ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

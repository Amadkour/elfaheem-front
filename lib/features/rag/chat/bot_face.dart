// The assistant's face (design Bot.dc.html): a round field that slowly slides between the product's two brand colours
// (one goes from ~90 % to ~10 % while the other does the opposite, and back), a white ring, two white eyes with dark
// pupils and a smile, under a glow. Drawn in a 64 x 64 box and scaled to [size].
//   • [BotFace]: the still face (chat avatars, lists): no tickers, mix 50 %, pupils centred.
//   • [LiveBotFace]: the floating button's face. Both pupils always move together toward the pointer / touch
//     ([BotGaze], one shared listener); when nobody touches it glances around by itself and blinks; it winks when
//     the pointer comes over it (or a touch lands near it) and then goes back. Under Reduce motion: no gradient
//     movement, no idle glances, no blink, no wink; the pupils still follow the pointer (a direct response).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_display.dart' show syncMotionLoop;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase;
import 'package:flutter_education_app/features/rag/chat/bot_gaze.dart';

/// What changes on the face: the colour mix, where both pupils look, wink, blink. A painter listens to it.
class BotPose extends ChangeNotifier {
  BotPose({double mix = .5, Offset gaze = Offset.zero}) : _mix = mix, _gaze = gaze;

  double _mix;
  Offset _gaze;
  bool _wink = false, _blink = false;

  /// Where the colour boundary sits, 0.1 … 0.9.
  double get mix => _mix;

  /// The offset of BOTH pupils from their eye centres, in the 64 box.
  Offset get gaze => _gaze;
  bool get wink => _wink;
  bool get blink => _blink;

  void set({double? mix, Offset? gaze, bool? wink, bool? blink}) {
    final changed = (mix != null && mix != _mix) ||
        (gaze != null && gaze != _gaze) ||
        (wink != null && wink != _wink) ||
        (blink != null && blink != _blink);
    if (!changed) return;
    _mix = mix ?? _mix;
    _gaze = gaze ?? _gaze;
    _wink = wink ?? _wink;
    _blink = blink ?? _blink;
    notifyListeners();
  }
}

class BotFace extends StatelessWidget {
  const BotFace({super.key, this.size = 64, this.glow = true});

  final double size;

  /// The soft shadow under the face (off on tiny avatars).
  final bool glow;

  static final BotPose _still = BotPose();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: BotFacePainter(a: kit.botA, b: kit.botB, ring: c.onHero, ink: c.textDark, glow: glow, pose: _still),
        ),
      ),
    );
  }
}

class BotFacePainter extends CustomPainter {
  BotFacePainter({required this.a, required this.b, required this.ring, required this.ink, this.glow = true, required this.pose})
      : super(repaint: pose);

  final Color a, b, ring, ink;
  final bool glow;
  final BotPose pose;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 64;
    canvas.save();
    canvas.scale(k);
    if (glow) {
      canvas.drawCircle(
        const Offset(32, 42),
        30,
        Paint()
          ..color = a.withValues(alpha: .35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(32, 32), radius: 31)));
    final mix = pose.mix;
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 64, 64),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [a, a, b, b],
          stops: [0, (mix - .18).clamp(0.0, 1.0), (mix + .18).clamp(0.0, 1.0), 1],
        ).createShader(const Rect.fromLTWH(0, 0, 64, 64)),
    );
    canvas.restore();
    canvas.drawCircle(
      const Offset(32, 32),
      30.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ring.withValues(alpha: .85),
    );
    final white = Paint()..color = ring;
    final pupil = Paint()..color = ink;
    final eyeH = pose.blink ? 1.6 : 14.0;
    const left = Offset(23, 29), right = Offset(41, 29);
    canvas.drawOval(Rect.fromCenter(center: left, width: 13, height: eyeH), white);
    if (!pose.blink) canvas.drawCircle(left + pose.gaze, 3, pupil);
    if (pose.wink) {
      canvas.drawPath(
        Path()
          ..moveTo(35.5, 30)
          ..quadraticBezierTo(41, 25, 46.5, 30),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = ring,
      );
    } else {
      canvas.drawOval(Rect.fromCenter(center: right, width: 13, height: eyeH), white);
      if (!pose.blink) canvas.drawCircle(right + pose.gaze, 3, pupil);
    }
    final mouth = Path();
    if (pose.wink) {
      mouth
        ..moveTo(24, 43)
        ..quadraticBezierTo(32, 50, 41, 42);
    } else {
      mouth
        ..moveTo(24, 42)
        ..quadraticBezierTo(32, 48, 40, 42);
    }
    canvas.drawPath(
      mouth,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = ring,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(BotFacePainter old) =>
      old.a != a || old.b != b || old.ring != ring || old.ink != ink || old.glow != glow || old.pose != pose;
}

/// The face of the floating assistant button (see the header). [onWink] fires when it starts to wink.
class LiveBotFace extends StatefulWidget {
  const LiveBotFace({super.key, this.size = 56, this.glow = true, this.onWink});

  final double size;
  final bool glow;
  final VoidCallback? onWink;

  @override
  State<LiveBotFace> createState() => LiveBotFaceState();
}

@visibleForTesting
const botWinkTime = Duration(milliseconds: 650);
const _winkEvery = Duration(milliseconds: 2600);
const _idleEvery = Duration(seconds: 4);
const _blinkEvery = Duration(milliseconds: 4300);

class LiveBotFaceState extends State<LiveBotFace> with TickerProviderStateMixin {
  final BotPose pose = BotPose();
  late final AnimationController _mix = AnimationController(vsync: this, duration: const Duration(seconds: 8));
  late final AnimationController _look = AnimationController(vsync: this, duration: const Duration(milliseconds: 160));
  final math.Random _rng = math.Random(7);
  Offset _from = Offset.zero, _to = Offset.zero;
  Timer? _idle, _blink, _winkOff, _glanceBack;
  DateTime? _lastWink;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    BotGaze.instance.attach();
    BotGaze.instance.pointer.addListener(_onPointer);
    BotGaze.instance.downCount.addListener(_onDown);
    _mix.addListener(_onMix);
    _look.addListener(_onLook);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    syncMotionLoop(context, _mix, reverse: true, rest: .5);
    _onMix();
    _syncTimers();
  }

  @override
  void dispose() {
    BotGaze.instance.pointer.removeListener(_onPointer);
    BotGaze.instance.downCount.removeListener(_onDown);
    BotGaze.instance.detach();
    _cancelTimers();
    _mix.dispose();
    _look.dispose();
    pose.dispose();
    super.dispose();
  }

  void _cancelTimers() {
    _idle?.cancel();
    _blink?.cancel();
    _winkOff?.cancel();
    _glanceBack?.cancel();
    _idle = _blink = _winkOff = _glanceBack = null;
  }

  void _syncTimers() {
    if (_reduced) {
      _cancelTimers();
      pose.set(wink: false, blink: false);
      return;
    }
    _idle ??= Timer.periodic(_idleEvery, (_) => _glance());
    _blink ??= Timer.periodic(_blinkEvery, (_) {
      pose.set(blink: true);
      Timer(const Duration(milliseconds: 140), () {
        if (mounted) pose.set(blink: false);
      });
    });
  }

  void _onMix() {
    // the mix controller rests at .5 under Reduce motion (syncMotionLoop), which maps to an even 50 / 50
    pose.set(mix: .1 + .8 * Curves.easeInOut.transform(_mix.value));
  }

  void _onLook() {
    pose.set(gaze: Offset.lerp(_from, _to, AppEase.out.transform(_look.value)));
  }

  void _lookAt(Offset target) {
    _from = pose.gaze;
    _to = target;
    _look.forward(from: 0);
  }

  Offset? _center() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  void _onPointer() {
    final p = BotGaze.instance.pointer.value;
    final c = _center();
    if (p == null || c == null) return;
    _glanceBack?.cancel();
    _lookAt(botGazeOffset(c, p));
  }

  void _onDown() {
    final p = BotGaze.instance.lastDown;
    final c = _center();
    if (p == null || c == null) return;
    if ((p - c).distance <= 120) wink();
  }

  void _glance() {
    final last = BotGaze.instance.lastAt;
    if (last != null && DateTime.now().difference(last) < _idleEvery) return;
    const d = 2.6;
    final spots = <Offset>[const Offset(-d, 0), const Offset(d, 0), const Offset(0, -d), const Offset(0, d), Offset.zero];
    _lookAt(spots[_rng.nextInt(spots.length)]);
    _glanceBack?.cancel();
    _glanceBack = Timer(const Duration(milliseconds: 900), () {
      if (mounted) _lookAt(Offset.zero);
    });
  }

  /// Winks for [botWinkTime], at most once per 2.6 s; nothing under Reduce motion.
  void wink() {
    if (_reduced || !mounted) return;
    final now = DateTime.now();
    if (_lastWink != null && now.difference(_lastWink!) < _winkEvery) return;
    _lastWink = now;
    widget.onWink?.call();
    pose.set(wink: true);
    _winkOff?.cancel();
    _winkOff = Timer(botWinkTime, () {
      if (mounted) pose.set(wink: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    syncMotionLoop(context, _mix, reverse: true, rest: .5);
    final c = context.colors;
    final kit = c.kit;
    return MouseRegion(
      onEnter: (_) => wink(),
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: SizedBox.square(
            dimension: widget.size,
            child: CustomPaint(
              painter: BotFacePainter(a: kit.botA, b: kit.botB, ring: c.onHero, ink: c.textDark, glow: widget.glow, pose: pose),
            ),
          ),
        ),
      ),
    );
  }
}

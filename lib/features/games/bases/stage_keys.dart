// lib/features/games/bases/stage_keys.dart — playing a card game (QuestionStage, DragBoard and the templates on a StageFrame)
// with the keyboard alone (Hubs U8).
//
//   StageKeys    around a round: 1-9 press the answer (or pick the piece) of that place, the first arrow marks the first one,
//                Enter with nothing marked presses the round's own button (Check, Mix, Run). When the marked thing goes away
//                the keys come back here, so a new question is ready without a click. Nothing is marked by itself on a new
//                question: an impatient Enter never answers it
//   StageFocus   one thing to press: the keyboard's focus with a two-tone ring that shows on any sky and any paper, Enter and
//                Space press it once (a held key does not repeat), the arrows move to the nearest thing on that SIDE OF THE
//                SCREEN (so ← goes left in Arabic too). It adds no gesture: the child keeps its own tap
//   StageTap     a StageFocus with the tap of a finger
//
// Esc / P stay the shell's pause. The action games read the keyboard through core/game_input.dart instead.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart' show gameTypingNow;
import 'package:flutter_education_app/features/games/core/game_session.dart';

TraversalDirection? _arrow(KeyEvent e) => switch (e.logicalKey) {
      LogicalKeyboardKey.arrowLeft => TraversalDirection.left,
      LogicalKeyboardKey.arrowRight => TraversalDirection.right,
      LogicalKeyboardKey.arrowUp => TraversalDirection.up,
      LogicalKeyboardKey.arrowDown => TraversalDirection.down,
      _ => null,
    };

bool _press(KeyEvent e) =>
    e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter || e.logicalKey == LogicalKeyboardKey.space;

const List<PhysicalKeyboardKey> _row = [
  PhysicalKeyboardKey.digit1, PhysicalKeyboardKey.digit2, PhysicalKeyboardKey.digit3, //
  PhysicalKeyboardKey.digit4, PhysicalKeyboardKey.digit5, PhysicalKeyboardKey.digit6,
  PhysicalKeyboardKey.digit7, PhysicalKeyboardKey.digit8, PhysicalKeyboardKey.digit9,
];
const List<PhysicalKeyboardKey> _pad = [
  PhysicalKeyboardKey.numpad1, PhysicalKeyboardKey.numpad2, PhysicalKeyboardKey.numpad3, //
  PhysicalKeyboardKey.numpad4, PhysicalKeyboardKey.numpad5, PhysicalKeyboardKey.numpad6,
  PhysicalKeyboardKey.numpad7, PhysicalKeyboardKey.numpad8, PhysicalKeyboardKey.numpad9,
];

/// The number of a key (1-9) by its place on the keyboard, so it works on an Arabic layout; 0 = not a number.
int stageDigit(KeyEvent e) {
  final i = _row.indexOf(e.physicalKey);
  return (i >= 0 ? i : _pad.indexOf(e.physicalKey)) + 1;
}

bool _chord() {
  final k = HardwareKeyboard.instance;
  return k.isControlPressed || k.isMetaPressed || k.isAltPressed;
}

class StageKeys extends StatefulWidget {
  const StageKeys({super.key, required this.child, this.session});

  final Widget child;

  /// The numbers press nothing while the round is paused or over.
  final GameSession? session;

  static StageKeysState? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<_StageKeysScope>()?.state;

  @override
  State<StageKeys> createState() => StageKeysState();
}

class StageKeysState extends State<StageKeys> {
  final FocusNode _node = FocusNode(debugLabel: 'StageKeys', skipTraversal: true);
  final List<_StageFocusState> _targets = [];
  ModalRoute<dynamic>? _route;

  /// The last thing the learner used was the keyboard (a finger or a mouse never moves the mark).
  bool get byKey => _byKey;
  bool _byKey = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    _node.dispose();
    super.dispose();
  }

  /// The focus fell on nothing (the marked tile went away, a sheet closed): the round takes it back.
  void _onFocus() {
    final p = FocusManager.instance.primaryFocus;
    if (_wantNext && p == _node) return _next();
    if (!mounted || !(_route?.isCurrent ?? true) || (p != null && p is! FocusScopeNode)) return;
    if (p == null || _node.ancestors.contains(p)) _node.requestFocus();
  }

  /// True when nothing is marked.
  bool get idle => _node.hasPrimaryFocus;

  /// The thing [digit] presses now: an outgoing question may still be on its way out, so the newest one wins.
  _StageFocusState? _at(int digit) {
    for (final t in _targets.reversed) {
      if (t.widget.digit == digit && t.live) return t;
    }
    return null;
  }

  /// Marks the first thing to press, after this frame. Only for someone on the keyboard.
  void markFirst() {
    if (!_byKey) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _first()?.mark();
    });
  }

  /// The marked thing is leaving (a piece went to its place): the next numbered one is marked once the focus has come back
  /// here, which can be a frame later. With none left nothing is marked.
  void markNext() {
    if (!_byKey) return;
    _wantNext = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _wantNext && idle) _next();
    });
  }

  bool _wantNext = false;

  void _next() {
    _wantNext = false;
    for (var d = 1; d <= 9; d++) {
      final t = _at(d);
      if (t != null) return t.mark();
    }
  }

  _StageFocusState? _first() {
    for (var d = 1; d <= 9; d++) {
      final t = _at(d);
      if (t != null) return t;
    }
    for (final t in _targets) {
      if (t.live && t.widget.focusable) return t;
    }
    return null;
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent || gameTypingNow() || _chord() || !(widget.session?.running ?? true)) return KeyEventResult.ignored;
    _wantNext = false;
    final dir = _arrow(e);
    if (dir != null) {
      _byKey = true;
      if (!idle) {
        FocusManager.instance.primaryFocus?.focusInDirection(dir);
        return KeyEventResult.handled;
      }
      final t = _first();
      // nothing to press: the page may scroll
      if (t == null) return KeyEventResult.ignored;
      t.mark();
      return KeyEventResult.handled;
    }
    final n = stageDigit(e);
    final t = n > 0 ? _at(n) : (idle && _press(e) ? _targets.where((t) => t.widget.enter && t.live).lastOrNull : null);
    if (t == null) return KeyEventResult.ignored;
    _byKey = true;
    if (e is KeyDownEvent) t.widget.onTap!();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => _StageKeysScope(
        state: this,
        child: Focus(
          focusNode: _node,
          autofocus: true,
          includeSemantics: false,
          onKeyEvent: _key,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => _byKey = _wantNext = false,
            child: widget.child,
          ),
        ),
      );
}

class _StageKeysScope extends InheritedWidget {
  const _StageKeysScope({required this.state, required super.child});
  final StageKeysState state;

  @override
  bool updateShouldNotify(_StageKeysScope old) => old.state != state;
}

class StageFocus extends StatefulWidget {
  const StageFocus({
    super.key,
    required this.child,
    required this.onTap,
    this.digit,
    this.enter = false,
    this.focusable = true,
    this.release = false,
    this.radius = AppRadius.control,
  });

  final Widget child;

  /// What a press does; null = not to be pressed now (and not reached by the keyboard).
  final VoidCallback? onTap;

  /// The number key (1-9) of it; anything else = none.
  final int? digit;

  /// Enter presses it while nothing is marked.
  final bool enter;

  /// False: only [digit] and [enter] press it (it is never marked).
  final bool focusable;

  /// After a press the keys go back to the game (a button of the HUD).
  final bool release;

  /// The corner of the ring.
  final double radius;

  @override
  State<StageFocus> createState() => _StageFocusState();
}

class _StageFocusState extends State<StageFocus> {
  final FocusNode _node = FocusNode(debugLabel: 'StageFocus');
  StageKeysState? _keys;

  bool get live => mounted && widget.onTap != null;

  @override
  void initState() {
    super.initState();
    _keys = StageKeys.maybeOf(context)?.._targets.add(this);
    FocusManager.instance.addHighlightModeListener(_onMode);
  }

  @override
  void dispose() {
    _keys?._targets.remove(this);
    FocusManager.instance.removeHighlightModeListener(_onMode);
    _node.dispose();
    super.dispose();
  }

  void _onMode(FocusHighlightMode _) {
    if (mounted && _node.hasPrimaryFocus) setState(() {});
  }

  void mark() {
    _node.requestFocus();
    Scrollable.ensureVisible(context, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    Scrollable.ensureVisible(context, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent || !node.hasPrimaryFocus || _chord()) return KeyEventResult.ignored;
    final dir = _arrow(e);
    if (dir != null) {
      _keys?._byKey = true;
      node.focusInDirection(dir);
      return KeyEventResult.handled;
    }
    if (!_press(e)) return KeyEventResult.ignored;
    _keys?._byKey = true;
    if (e is KeyDownEvent) {
      if (widget.release) node.unfocus(disposition: UnfocusDisposition.previouslyFocusedChild);
      widget.onTap?.call();
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final p = AgeThemeScope.of(context).palette;
    final on = widget.focusable && widget.onTap != null;
    final ring = on && _node.hasPrimaryFocus && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Focus(
      focusNode: _node,
      canRequestFocus: on,
      skipTraversal: !on,
      onKeyEvent: _key,
      onFocusChange: (_) => setState(() {}),
      child: CustomPaint(foregroundPainter: ring ? StageRingPainter(p.paper, p.ink, widget.radius) : null, child: widget.child),
    );
  }
}

/// A [StageFocus] that also takes the tap of a finger: a small button of a stage.
class StageTap extends StatelessWidget {
  const StageTap({super.key, required this.child, required this.onTap, this.digit, this.enter = false, this.radius = AppRadius.control});

  final Widget child;
  final VoidCallback? onTap;
  final int? digit;
  final bool enter;
  final double radius;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: StageFocus(onTap: onTap, digit: digit, enter: enter, radius: radius, child: child),
      );
}

/// The keyboard's mark: a light line and a dark line round the thing, so one of the two shows on any ground.
class StageRingPainter extends CustomPainter {
  const StageRingPainter(this.light, this.dark, this.radius);
  final Color light, dark;
  final double radius;

  static const double _line = AppBorder.line;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _line;
    final box = Offset.zero & size;
    for (final (i, c) in [light, dark].indexed) {
      final out = _line * (i + 0.5);
      canvas.drawRRect(RRect.fromRectAndRadius(box.inflate(out), Radius.circular(radius + out)), p..color = c);
    }
  }

  @override
  bool shouldRepaint(StageRingPainter old) => old.light != light || old.dark != dark || old.radius != radius;
}

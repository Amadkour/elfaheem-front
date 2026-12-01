// lib/features/games/core/game_input.dart — ONE input layer for every action game (v5 G1).
//
//   GameInput          what the player is doing right now, whatever they do it with. A game never reads the keyboard,
//                      a pointer or a joystick itself: it asks this object.
//                        polled (a Flame `update(dt)`):  axis · firing · pointer / pointerUnit · takeDrag() ·
//                                                        take(action) / takeFire()
//                        events (a widget game):         addEventListener((GameInputEvent e) { … })
//                      Sources: the keyboard (arrows and WASD move, Space fires, Enter confirms, Esc / P asks for a
//                      pause), the mouse (moving sets `pointer`, a click fires), a finger (a drag is continuous:
//                      `takeDrag()`), the on-screen joystick and the fire button.
//   GameInputSurface   wraps the scene: feeds the keyboard and the pointer into a GameInput while the route is on
//                      top, no text field has the focus and the round runs (`session:`). Keys it uses never move the
//                      focus or scroll the page.
//   VirtualJoystick    the on-screen stick (analog, with a dead zone), 112 px, the screen reader gets four "move"
//                      actions
//   FireButton         the on-screen fire button, 72 px, hold to keep firing
//   GameControls       the usual layout: the surface, the stick at the bottom START corner and the fire button at the
//                      bottom END corner (so they swap sides in Arabic), shown only where a finger plays
//                      (`gameTouchLikely`)
//
// Directions are the SCREEN's: `left` is the left of the screen in Arabic too (an arrow key and a thumb do not
// mirror). Vibration goes through `GameFeedback.vibrate`, so the vibration switch always wins. Nothing here animates
// by itself except the fire button's press, which is instant under Reduce motion.
library;

import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';

/// What a player can ask for.
enum GameAction { left, right, up, down, fire, confirm, pause }

/// Where an input came from.
enum GameInputSource { keyboard, mouse, touch, joystick, button }

/// One discrete input: [action] went [down] (or was released). [position] is the pointer's place in the surface for
/// a click or a tap.
@immutable
class GameInputEvent {
  const GameInputEvent(this.action, {this.down = true, this.source = GameInputSource.keyboard, this.position});

  final GameAction action;
  final bool down;
  final GameInputSource source;
  final Offset? position;

  @override
  String toString() => 'GameInputEvent(${action.name}, ${down ? 'down' : 'up'}, ${source.name})';
}

typedef GameInputListener = void Function(GameInputEvent event);

/// The sizes of the on-screen controls, from the kit's touch tokens.
abstract final class GameControlSize {
  /// The joystick's base.
  static const double stick = AppTouch.primary * 2;

  /// The joystick's knob.
  static const double knob = AppTouch.min;

  /// The fire button.
  static const double fire = AppTouch.primary + AppSpace.md;

  /// Stick movement under this share of the radius counts as "not moving".
  static const double deadZone = 0.14;
}

/// The action of a key, or null. Arrows are read by meaning, WASD and P by their place on the keyboard (so they
/// work on an Arabic layout).
GameAction? gameActionOfKey(KeyEvent e) {
  final l = e.logicalKey;
  if (l == LogicalKeyboardKey.arrowLeft) return GameAction.left;
  if (l == LogicalKeyboardKey.arrowRight) return GameAction.right;
  if (l == LogicalKeyboardKey.arrowUp) return GameAction.up;
  if (l == LogicalKeyboardKey.arrowDown) return GameAction.down;
  if (l == LogicalKeyboardKey.space) return GameAction.fire;
  if (l == LogicalKeyboardKey.enter || l == LogicalKeyboardKey.numpadEnter) return GameAction.confirm;
  if (l == LogicalKeyboardKey.escape) return GameAction.pause;
  final p = e.physicalKey;
  if (p == PhysicalKeyboardKey.keyA) return GameAction.left;
  if (p == PhysicalKeyboardKey.keyD) return GameAction.right;
  if (p == PhysicalKeyboardKey.keyW) return GameAction.up;
  if (p == PhysicalKeyboardKey.keyS) return GameAction.down;
  if (p == PhysicalKeyboardKey.keyP) return GameAction.pause;
  return null;
}

/// True while the person is typing in a text field: no key belongs to the game then.
bool gameTypingNow() => FocusManager.instance.primaryFocus?.context?.widget is EditableText;

/// True where a finger is the likely way to play (phones and tablets, also in their browsers): the on-screen stick
/// and fire button are drawn there.
bool gameTouchLikely() =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.fuchsia;

/// The player's input, merged from every source. Notifies when [axis], [firing] or [pointer] change.
class GameInput extends ChangeNotifier {
  GameInput({this.calm = false});

  /// A calm (sacred) round: the controls give no strong vibration.
  final bool calm;

  /// How many presses of one action wait for [take] at most (a game that stopped polling loses the oldest).
  static const int maxPending = 8;

  final List<GameInputListener> _listeners = [];
  final Map<GameAction, Set<GameInputSource>> _held = {};
  final Map<GameAction, int> _pending = {};
  Offset _stick = Offset.zero;
  Offset _drag = Offset.zero;
  Offset? _pointer;
  Size _surface = Size.zero;
  bool _enabled = true;
  bool _disposed = false;

  /// False = every source is ignored and nothing is held (a paused or finished round).
  bool get enabled => _enabled;
  set enabled(bool v) {
    if (_enabled == v) return;
    _enabled = v;
    if (!v) releaseAll();
  }

  /// The direction asked for: x from -1 (screen left) to 1 (screen right), y from -1 (up) to 1 (down), never longer
  /// than 1. The joystick wins while it is held; otherwise the held keys.
  Offset get axis {
    if (_stick != Offset.zero) return _stick;
    final x = (held(GameAction.right) ? 1.0 : 0.0) - (held(GameAction.left) ? 1.0 : 0.0);
    final y = (held(GameAction.down) ? 1.0 : 0.0) - (held(GameAction.up) ? 1.0 : 0.0);
    if (x != 0 && y != 0) return Offset(x, y) / math.sqrt2;
    return Offset(x, y);
  }

  /// True while a fire key, the fire button or a click is held.
  bool get firing => held(GameAction.fire);

  bool held(GameAction a) => _held[a]?.isNotEmpty ?? false;

  /// The mouse's or the finger's place inside the surface (null = no pointer there).
  Offset? get pointer => _pointer;

  /// The size of the surface the pointer is measured in.
  Size get surface => _surface;

  /// [pointer] as shares of the surface (0..1 on both axes), or null.
  Offset? get pointerUnit {
    final p = _pointer;
    if (p == null || _surface.isEmpty) return null;
    return Offset((p.dx / _surface.width).clamp(0.0, 1.0), (p.dy / _surface.height).clamp(0.0, 1.0));
  }

  /// How far a finger (or a pressed mouse) was dragged since the last call, in pixels: continuous steering.
  Offset takeDrag() {
    final d = _drag;
    _drag = Offset.zero;
    return d;
  }

  /// How many times [a] was pressed since the last call (a quick tap between two frames is never lost).
  int take(GameAction a) => _pending.remove(a) ?? 0;

  /// True when fire was pressed since the last call.
  bool takeFire() => take(GameAction.fire) > 0;

  void addEventListener(GameInputListener l) => _listeners.add(l);
  void removeEventListener(GameInputListener l) => _listeners.remove(l);

  void _emit(GameInputEvent e) {
    for (final l in List.of(_listeners)) {
      l(e);
    }
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  // ---- the sources feed these (a test may call them too) ----

  /// [a] went down from [source]. A second press of a held action from the same source is ignored (key repeat).
  void press(GameAction a, {GameInputSource source = GameInputSource.keyboard, Offset? position}) {
    if (!_enabled || _disposed) return;
    final set = _held.putIfAbsent(a, () => {});
    if (!set.add(source)) return;
    _pending[a] = math.min((_pending[a] ?? 0) + 1, maxPending);
    _emit(GameInputEvent(a, source: source, position: position));
    _changed();
  }

  /// [a] was released by [source].
  void release(GameAction a, {GameInputSource source = GameInputSource.keyboard, Offset? position}) {
    if (_disposed || !(_held[a]?.remove(source) ?? false)) return;
    _emit(GameInputEvent(a, down: false, source: source, position: position));
    _changed();
  }

  /// A press and its release at once (a screen reader's action, a one-shot button).
  void tap(GameAction a, {GameInputSource source = GameInputSource.button, Offset? position}) {
    press(a, source: source, position: position);
    release(a, source: source, position: position);
  }

  /// A key event. True = the game used the key. `pause` is reported to the listeners but never claimed, so the
  /// shell's own Esc / P still opens the pause sheet.
  bool handleKey(KeyEvent e) {
    if (!_enabled || _disposed) return false;
    final a = gameActionOfKey(e);
    if (a == null) return false;
    if (e is KeyUpEvent) {
      release(a);
    } else if (e is KeyDownEvent) {
      press(a);
      if (a == GameAction.pause) release(a);
    }
    return a != GameAction.pause;
  }

  /// The joystick's vector (length 0..1; inside the dead zone it is zero).
  void setStick(Offset v) {
    if (!_enabled || _disposed) v = Offset.zero;
    final d = v.distance;
    final next = d < GameControlSize.deadZone ? Offset.zero : (d > 1 ? v / d : v);
    if (next == _stick) return;
    _stick = next;
    _changed();
  }

  /// The surface was laid out at [size].
  void setSurface(Size size) => _surface = size;

  /// The pointer is at [local] in the surface; [delta] is added to the drag when it moved while pressed.
  void pointerAt(Offset? local, {Offset delta = Offset.zero}) {
    if (!_enabled || _disposed) return;
    _drag += delta;
    if (local == _pointer) return;
    _pointer = local;
    _changed();
  }

  /// Lets go of everything (the round paused, the surface went away).
  void releaseAll() {
    final had = _held.values.any((s) => s.isNotEmpty) || _stick != Offset.zero || _pointer != null;
    for (final entry in _held.entries.toList()) {
      for (final source in entry.value.toList()) {
        entry.value.remove(source);
        _emit(GameInputEvent(entry.key, down: false, source: source));
      }
    }
    _pending.clear();
    _stick = Offset.zero;
    _drag = Offset.zero;
    _pointer = null;
    if (had) _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _listeners.clear();
    super.dispose();
  }
}

/// Feeds the keyboard and the pointer over [child] into [input].
class GameInputSurface extends StatefulWidget {
  const GameInputSurface({
    super.key,
    required this.input,
    required this.child,
    this.session,
    this.keyboard = true,
    this.pointerFires = true,
    this.autofocus = true,
  });

  final GameInput input;
  final Widget child;

  /// With a session the input is live only while the round runs (not paused, not over).
  final GameSession? session;

  /// False = this surface does not read the keyboard.
  final bool keyboard;

  /// True: a mouse click or a tap on the surface is `fire` (held while the button is down).
  final bool pointerFires;
  final bool autofocus;

  @override
  State<GameInputSurface> createState() => _GameInputSurfaceState();
}

class _GameInputSurfaceState extends State<GameInputSurface> {
  final FocusNode _focus = FocusNode(debugLabel: 'GameInputSurface');
  ModalRoute<dynamic>? _route;
  int? _firePointer;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    widget.session?.addListener(_sync);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void didUpdateWidget(GameInputSurface old) {
    super.didUpdateWidget(old);
    if (old.session != widget.session) {
      old.session?.removeListener(_sync);
      widget.session?.addListener(_sync);
    }
    if (old.input != widget.input) old.input.releaseAll();
    _sync();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    widget.session?.removeListener(_sync);
    widget.input.releaseAll();
    _focus.dispose();
    super.dispose();
  }

  void _sync() {
    final s = widget.session;
    if (s != null) widget.input.enabled = s.running;
  }

  bool get _onTop => mounted && (_route?.isCurrent ?? true);

  bool _onKey(KeyEvent e) {
    if (!widget.keyboard || !_onTop || gameTypingNow()) return false;
    return widget.input.handleKey(e);
  }

  /// The focus tree's turn: a key the game uses must not also move the focus, scroll or press a focused button.
  KeyEventResult _claim(FocusNode node, KeyEvent e) {
    if (!widget.keyboard || !widget.input.enabled) return KeyEventResult.ignored;
    final a = gameActionOfKey(e);
    return a == null || a == GameAction.pause ? KeyEventResult.ignored : KeyEventResult.handled;
  }

  GameInputSource _source(PointerEvent e) => e.kind == PointerDeviceKind.mouse ? GameInputSource.mouse : GameInputSource.touch;

  void _down(PointerDownEvent e) {
    if (!_focus.hasFocus && !gameTypingNow()) _focus.requestFocus();
    final input = widget.input;
    input.setSurface(context.size ?? Size.zero);
    input.pointerAt(e.localPosition);
    if (!widget.pointerFires || _firePointer != null) return;
    if (e.kind == PointerDeviceKind.mouse && e.buttons != kPrimaryButton) return;
    _firePointer = e.pointer;
    input.press(GameAction.fire, source: _source(e), position: e.localPosition);
  }

  void _move(PointerMoveEvent e) => widget.input.pointerAt(e.localPosition, delta: e.localDelta);

  void _up(PointerEvent e) {
    final input = widget.input;
    if (_firePointer == e.pointer) {
      _firePointer = null;
      input.release(GameAction.fire, source: _source(e), position: e.localPosition);
    }
    // a lifted finger is nowhere; a mouse stays where it is
    if (e.kind != PointerDeviceKind.mouse) input.pointerAt(null);
  }

  void _hover(PointerHoverEvent e) {
    widget.input.setSurface(context.size ?? Size.zero);
    widget.input.pointerAt(e.localPosition);
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focus,
      autofocus: widget.autofocus,
      onKeyEvent: _claim,
      child: MouseRegion(
        opaque: false,
        onExit: (_) => widget.input.pointerAt(null),
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _up,
          onPointerHover: _hover,
          child: widget.child,
        ),
      ),
    );
  }
}

/// The on-screen joystick. It writes its vector to [input] (and [onChanged]); letting go centres it.
class VirtualJoystick extends StatefulWidget {
  const VirtualJoystick({
    super.key,
    this.input,
    this.onChanged,
    this.size = GameControlSize.stick,
    this.color,
    this.label,
  }) : assert(size >= AppTouch.min);

  final GameInput? input;

  /// The vector (length 0..1) each time it changes.
  final ValueChanged<Offset>? onChanged;
  final double size;

  /// The ink of the stick on a painted scene (`AgeTheme.onSky`); null = the page's text colour.
  final Color? color;

  /// The screen reader's name; null = "Movement stick".
  final String? label;

  @override
  State<VirtualJoystick> createState() => _VirtualJoystickState();
}

class _VirtualJoystickState extends State<VirtualJoystick> {
  int? _pointer;
  Offset _v = Offset.zero;

  double get _reach => (widget.size - GameControlSize.knob) / 2;

  void _set(Offset v) {
    final d = v.distance;
    final next = d > 1 ? v / d : v;
    if (next == _v) return;
    setState(() => _v = next);
    widget.input?.setStick(next);
    widget.onChanged?.call(next.distance < GameControlSize.deadZone ? Offset.zero : next);
  }

  void _track(Offset local) {
    final centre = Offset(widget.size / 2, widget.size / 2);
    _set((local - centre) / _reach);
  }

  void _down(PointerDownEvent e) {
    if (_pointer != null) return;
    _pointer = e.pointer;
    GameFeedback.instance.vibrate(GameHaptic.select);
    _track(e.localPosition);
  }

  void _end(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _set(Offset.zero);
  }

  void _nudge(GameAction a) => widget.input?.tap(a, source: GameInputSource.joystick);

  @override
  void dispose() {
    widget.input?.setStick(Offset.zero);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = widget.color ?? context.colors.textDark;
    final held = _pointer != null;
    return Semantics(
      container: true,
      label: widget.label ?? translate('v5_game_stick'),
      hint: translate('v5_game_stick_hint'),
      customSemanticsActions: widget.input == null
          ? null
          : {
              CustomSemanticsAction(label: translate('v5_game_move_left')): () => _nudge(GameAction.left),
              CustomSemanticsAction(label: translate('v5_game_move_right')): () => _nudge(GameAction.right),
              CustomSemanticsAction(label: translate('v5_game_move_up')): () => _nudge(GameAction.up),
              CustomSemanticsAction(label: translate('v5_game_move_down')): () => _nudge(GameAction.down),
            },
      child: ExcludeSemantics(
        child: Listener(
          key: const ValueKey('games.input.stick'),
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: (e) {
            if (e.pointer == _pointer) _track(e.localPosition);
          },
          onPointerUp: _end,
          onPointerCancel: _end,
          child: SizedBox.square(
            dimension: widget.size,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ink.withValues(alpha: held ? 0.2 : 0.12),
                border: Border.all(color: ink.withValues(alpha: 0.45), width: AppBorder.strong),
              ),
              child: Align(
                alignment: Alignment(_v.dx * _reach / (widget.size / 2), _v.dy * _reach / (widget.size / 2)),
                child: SizedBox.square(
                  dimension: GameControlSize.knob,
                  child: DecoratedBox(
                    decoration: BoxDecoration(shape: BoxShape.circle, color: ink.withValues(alpha: held ? 0.9 : 0.7)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The on-screen fire button: down = `fire` held on [input] (and [onFire] once), up = released.
class FireButton extends StatefulWidget {
  const FireButton({
    super.key,
    this.input,
    this.onFire,
    this.icon = Icons.bolt_rounded,
    this.label,
    this.size = GameControlSize.fire,
    this.color,
    this.action = GameAction.fire,
  }) : assert(size >= AppTouch.min);

  final GameInput? input;
  final VoidCallback? onFire;
  final IconData icon;

  /// The screen reader's name; null = "Fire".
  final String? label;
  final double size;

  /// The fill; null = the theme's primary.
  final Color? color;

  /// What the button presses on [input] (a second button can be `confirm`).
  final GameAction action;

  @override
  State<FireButton> createState() => _FireButtonState();
}

class _FireButtonState extends State<FireButton> {
  int? _pointer;

  void _down(PointerDownEvent e) {
    if (_pointer != null) return;
    setState(() => _pointer = e.pointer);
    GameFeedback.instance.vibrate(GameHaptic.light);
    widget.input?.press(widget.action, source: GameInputSource.button);
    widget.onFire?.call();
  }

  void _end(PointerEvent e) {
    if (e.pointer != _pointer) return;
    setState(() => _pointer = null);
    widget.input?.release(widget.action, source: GameInputSource.button);
  }

  void _once() {
    widget.input?.tap(widget.action);
    widget.onFire?.call();
  }

  @override
  void dispose() {
    widget.input?.release(widget.action, source: GameInputSource.button);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fill = widget.color ?? context.colors.primary;
    final down = _pointer != null;
    return Semantics(
      container: true,
      button: true,
      label: widget.label ?? translate('v5_game_fire'),
      onTap: _once,
      child: ExcludeSemantics(
        child: Listener(
          key: const ValueKey('games.input.fire'),
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerUp: _end,
          onPointerCancel: _end,
          child: AnimatedScale(
            scale: down ? 0.92 : 1,
            duration: AppMotion.of(context).fast,
            curve: AppMotion.curve,
            child: SizedBox.square(
              dimension: widget.size,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: down ? Color.alphaBlend(appInkOnFill(context, fill).withValues(alpha: 0.18), fill) : fill,
                  boxShadow: down ? null : AppShadow.card(context),
                ),
                child: Icon(widget.icon, size: AppIconSize.xl, color: appInkOnFill(context, fill)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The scene with its controls: [GameInputSurface] around [child], the stick at the bottom start corner and the fire
/// button at the bottom end corner (they swap sides with the reading direction). The on-screen controls show only
/// where a finger plays, unless [touch] says otherwise.
class GameControls extends StatelessWidget {
  const GameControls({
    super.key,
    required this.input,
    required this.child,
    this.session,
    this.joystick = true,
    this.fire = true,
    this.touch,
    this.keyboard = true,
    this.pointerFires,
    this.onScene,
    this.fireIcon = Icons.bolt_rounded,
    this.fireLabel,
    this.fireColor,
  });

  final GameInput input;
  final Widget child;
  final GameSession? session;
  final bool joystick, fire, keyboard;

  /// Null = [gameTouchLikely].
  final bool? touch;

  /// A click / tap on the scene fires. Null = only when no fire button is drawn (a mouse game).
  final bool? pointerFires;

  /// The stick's ink on a painted scene (`AgeTheme.onSky`).
  final Color? onScene;
  final IconData fireIcon;
  final String? fireLabel;
  final Color? fireColor;

  @override
  Widget build(BuildContext context) {
    final onScreen = touch ?? gameTouchLikely();
    final showFire = onScreen && fire;
    return Stack(children: [
      Positioned.fill(
        child: GameInputSurface(
          input: input,
          session: session,
          keyboard: keyboard,
          pointerFires: pointerFires ?? !showFire,
          child: child,
        ),
      ),
      if (onScreen && joystick)
        PositionedDirectional(
          start: AppSpace.md,
          bottom: AppSpace.md,
          child: SafeArea(child: VirtualJoystick(input: input, color: onScene)),
        ),
      if (showFire)
        PositionedDirectional(
          end: AppSpace.md,
          bottom: AppSpace.md,
          child: SafeArea(child: FireButton(input: input, icon: fireIcon, label: fireLabel, color: fireColor)),
        ),
    ]);
  }
}

# The shared game module (v5 G1)

What a template gets for free, and what it must do. Tests: `test/games/v5_shell_test.dart`.

## A new Flame template in five steps

```dart
// 1. the game: GuardedFlame with step / paint (not update / render), and it reads GameInput only
class ShooterGame extends FlameGame with GuardedFlame {
  ShooterGame(this.input, this.session);
  final GameInput input;
  final GameSession session;

  @override
  void step(double dt) {                    // after the components; a throw here shows the crash view
    ship.x += input.axis.dx * speed * dt;   // arrows, WASD, joystick: one vector, length 0..1
    ship.x += input.takeDrag().dx;          // a finger dragged on the scene (continuous)
    final aim = input.pointerUnit;          // the mouse / finger, 0..1 of the scene, or null
    if (input.takeFire()) shoot();          // Space, the fire button, a click: each press once
    if (input.firing) autoFire(dt);         // held
  }
}

// 2. the widget
final input = GameInput(calm: session.calm);   // dispose it with the state

GameSessionShell(                 // pause sheet, Esc / P, back guard, lives, timer, hint, effects
  session: session,
  kinds: template.kinds,
  overlay: true,
  onScene: theme.onSky,
  child: GameControls(            // keyboard + pointer + the stick and the fire button on phones
    input: input,
    session: session,             // input is live only while the round runs
    onScene: theme.onSky,
    child: FlameHost(
      game: game,
      session: session,           // the engine stops while the round is paused
      semanticLabel: '…',
      onReduceMotion: game.setReduced,
    ),
  ),
)
```

3. Report answers with `session.answer(i, a)` as before. Never keep your own clock: use `session.elapsedMs`.
4. Gate anything that moves by itself (a widget ticker, a `Timer`) on `session.running`.
5. Vibrate only with `GameFeedback.instance.vibrate(GameHaptic.x, calm: session.calm)`, play sounds with
   `GameFeedback.instance.play(GameSound.x, sacred: session.sacred)`.

The play page already wraps every template in `GameGuard`, so step 1's mixin is all a crash needs.

## core/game_input.dart

| | |
|---|---|
| `GameInput` | `axis` (x −1 left … 1 right, y −1 up … 1 down, screen directions, not mirrored in Arabic) · `firing` · `held(action)` · `pointer` / `pointerUnit` / `surface` · `takeDrag()` · `take(action)` / `takeFire()` · `addEventListener((GameInputEvent e) {})` · `enabled` · `releaseAll()`. A `ChangeNotifier` (axis / firing / pointer changes). Feeding it by hand (tests, custom controls): `press`, `release`, `tap`, `setStick`, `pointerAt`, `handleKey`. |
| `GameAction` | `left right up down fire confirm pause` |
| Keys | arrows + WASD (by key position, works on an Arabic layout) move · Space fires · Enter confirms · Esc / P ask for a pause (the shell opens the sheet; `GameInput` only reports the event) |
| `GameInputSurface` | keyboard + mouse + touch over its child. Ignores keys while a text field has the focus or another route is on top. Options: `session`, `keyboard`, `pointerFires`, `autofocus`. |
| `VirtualJoystick` | 112 px, analog, dead zone 0.14; `input:` and / or `onChanged:`; `color:` for a painted scene. Screen reader: four "move" actions. |
| `FireButton` | 72 px, hold = `firing`; `action:` makes a second button (`GameAction.confirm`); `onFire:` for a widget game without a `GameInput`. |
| `GameControls` | surface + stick (bottom start) + fire (bottom end): they swap sides in Arabic. Drawn only where a finger plays (`gameTouchLikely()`), or force with `touch:`. With a fire button on screen a tap on the scene does not fire (`pointerFires:` overrides). |

A widget game uses the same parts: `GameInputSurface` + `input.addEventListener`, or just `FireButton(onFire:)`.

## core/game_session.dart

- `pause([GamePauseReason by])` / `resume([by])`: reasons `user`, `background`, `guard`. The round runs when none is
  left. While paused the countdown's timer is cancelled (the spent part of the second is kept), `elapsedMs` stands
  still and `answer` records nothing.
- `running` (started, not paused, not over) · `started` · `paused` · `pausedBy(reason)`.
- The session watches the app lifecycle itself: background, a hidden browser tab or a window without focus =
  `background`, lifted when the app is back.
- `onRestart`: set by the play page; the pause sheet shows "Start again" when it is not null. After it is called the
  session is disposed: call nothing on it.
- `fromDraw`: `sacred` is true when the draw says so or any item is sacred / Quran / Hadith.
- `settings.bossEvery` (`boss_every`, 0..20, default 5): the arcade templates' boss rhythm.
- A template that keeps its own hearts (rocket_shooter, soldier): `session.ownLives = true` (answers take no life),
  `session.loseLife()` for each heart it loses (`end: true` ends the round at zero), `finish('lives')` after its own
  animation, and `GameSessionShell(showLives: false)` so only its heart row is drawn.

## core/game_guard.dart and core/flame_host.dart

- `GameGuard(child:, session:, onRetry:, onLeave:, name:)`: a build error under it, or
  `GameGuard.maybeOf(context)?.report(e, st)`, replaces the template with `GameCrashView` (Try again / Leave) and
  holds the round. Errors reach `FlutterError.onError` (Crashlytics on phones).
- `mixin GuardedFlame on FlameGame`: exceptions of the components, of `step(dt)` and of `paint(canvas)` freeze the
  game (`crashed`) and go to the guard. Put the game's own frame code in `step` / `paint`: an `update` / `render`
  override in the game class runs outside the mixin. `guard(() { … })` covers timers and callbacks.
- `FlameHost(session:)`: the engine pauses with the round. A failed `onLoad` goes to the guard too.

## shell/

- `GameSessionShell`: the pause button, Esc / P and the app leaving the front open `showGamePauseSheet` (Resume,
  Start again, End the round, Sound and Vibration switches). End the round = `finish('quit')` on the paused session.
  Back button during a round: "Leave the round?" (`guardBack: false` for an embedded preview). `showLives: false`
  hides the heart row; `fx: false` stops the shell's confetti, ring and shake (its sounds still play); `fxOrigin`
  moves where they start (0..1 of the frame). Same switches on `GameFxLayer` (`enabled`, `origin`).
- `FloatingTokensView(session:)` (balloon_pop, word_fishing, word_train, platform_jumper): one screen-reader button
  per live token, the arrows move a focus ring between tokens, Enter / Space choose (through `GameInput`).
- `GameShell` (classic engines): the same back guard once something was answered.
- `GameFeedback`: `muted` is the sound, `hapticsOn` the vibration (`setHaptics`), both kept on the device;
  `vibrate(GameHaptic, {calm})`. A sacred / calm round never gets the wrong sound, the wrong buzz or the heavy buzz.
- `GameShellController.sacred`: category `quran` / `tajweed` / `hadith`, or `sacredContent`
  (`gameConfigSacred(config)`: a `sacred: true` flag or a `source_kind` of quran / hadith anywhere in the config).
- `GameTile(calm:)`: a wrong tile in a calm round is amber with a retry mark and does not shake; read from the shell
  when not passed.

## core/game_audio.dart (API only, no UI yet)

- `setRecitationSpeed(0.75 | 1 | 1.25)` (`GameAudio.recitationSpeeds`, snaps), `recitationSpeed` notifier.
- `setRecitationRepeat(n)` / `playRecitation(..., repeat: n, speed: v)`: each ayah plays n times (1..10);
  `recitationRepeat` notifier, `currentRepeat` (0-based pass).
- `recitationIndex` notifier (G7): the playlist entry being played; a page highlights its ayah from it.

## paths/ (v5 G7: the Quran and Nahw learning paths)

- `paths_entry.dart` is the eager half (`PathEntryCards` on the Games home, `openLearningPaths`); the pages are a
  deferred library (`quran_path_page.dart` → `memorize_stage.dart`, `recite_stage.dart`). Kill switch `games.paths`.
- `PathPlayer` (`path_player.dart`) maps `GameAudio`'s playlist to the ayah on screen: pause / resume from the ayah,
  repeat 1 · 3 · 5 · ∞ (∞ = the one ayah until another is picked), `playOne` (the recite stage).
- `AyahText` (`path_kit.dart`) is the ONLY widget that draws an ayah of a path: the server's string in
  `quranTextStyle`, read-only, cut at its own spaces only (the hide-words mode makes a word's ink transparent), the
  end-of-ayah mark a drawn widget. Never build a Quran string in the app.
- `PathRecorder` (`path_recorder.dart`) is the only import of the `record` package: a phone or the browser; no
  recorder (a desktop build, a refused permission) = the plain self-check. A take never leaves the device.
- Stages 3 and 4 are normal levels: `GamePlayPage` with the stage's `game_id`; the map reloads on return.

## Text keys

`v5_game_*` in `assets/translation.json`, right after `games`; the paths' are `v5_path_*`, after `v5_game_car_preview`.

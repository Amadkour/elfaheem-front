// lib/features/games/shell/game_sounds.dart — the games' sound and vibration (Games v3 §11, D-1741): ONE seam,
// `GameFeedback.instance.play(GameSound.x)`, so the engines never import the audio package. The sounds are our own,
// synthesized by tool/gen_game_sounds.py into assets/sounds/games/<name>.mp3 (MP3 plays on Android, iOS and the web).
//
// Rules:
//   - nothing loads at app start: the first shell that opens with sound on creates the players and preloads the 7
//     short sounds (on the web it waits for the first touch, the browser's autoplay rule); `champion` loads when it
//     is first played (the winner sheet). The players are released when the last shell closes;
//   - three switches on the device: `games.muted` is the EFFECTS (muted = no player is ever created), `games.music` the
//     background MUSIC (Hubs U8; core/game_audio.dart plays it; a device muted before it existed starts with none) and
//     `games.haptics` the VIBRATION (v5 G1). The HUD's one sound button is both sounds at once ([GameFeedback.toggleSound]):
//     it gives back what was on before. A device that was muted before the second switch existed keeps its
//     vibration off until the person turns it on. EVERY vibration of the games goes through [GameFeedback.vibrate]
//     (never `HapticFeedback` directly), so the switch always wins;
//   - a calm round (sacred text) never gets the `wrong` buzz: no sound and no vibration for it;
//   - the kill switch `games.sounds` off = vibration only;
//   - iOS: the `ambient` session (follows the silent switch, mixes with other audio); Android: usage `game` with no
//     audio-focus request (music keeps playing). Reduce motion does not mute;
//   - never: `wrong` in a quran / tajweed game (vibration + colour only), any sound in the editor's preview, any sound
//     while a live room is open (a video is a full page over the game, so no tap reaches a game under it);
//   - `tap` is dropped when the last one played under 60 ms ago; `combo` REPLACES `correct` on every third right
//     answer in a row, they never play together;
//   - a game's own effect that is not in the set (the shooter's guns) is a [GameVoice] made by [gameEffectVoice] and asks
//     [GameFeedback.soundAllowed] before it plays, so every rule here holds for it;
//   - every failure (no codec, no plugin, a lost file) is swallowed: a sound never fails a round.
library;

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/live/live_room_host.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A vibration of the games, by strength. Played by [GameFeedback.vibrate].
enum GameHaptic { select, light, medium, heavy }

/// The set (PLAN §11).
enum GameSound { tap, correct, wrong, combo, snap, flip, finish, champion }

/// The sounds' kill switch (front only: off = vibration only).
const String kGamesSoundsFeatureKey = 'games.sounds';

bool gameSoundsOff() => AppConfig.disableList.contains(kGamesSoundsFeatureKey);

/// The asset of [s] (under the `assets/` prefix the audio package adds).
String gameSoundAsset(GameSound s) => 'sounds/games/${s.name}.mp3';

/// What plays the sounds (the real one is [AudioGameSoundPlayer]; tests pass a fake).
abstract class GameSoundPlayer {
  Future<void> preload(Iterable<GameSound> sounds);
  Future<void> play(GameSound sound);
  Future<void> dispose();
}

AudioContext get _effects => AudioContext(
        android: const AudioContextAndroid(
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.game,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
      );

/// A player of one short effect, ready to start: it mixes with music and follows the silent switch.
Future<AudioPlayer> _effectPlayer(String asset) async {
  final p = AudioPlayer();
  if (!kIsWeb) {
    await p.setAudioContext(_effects);
    await p.setPlayerMode(PlayerMode.lowLatency);
  }
  await p.setReleaseMode(ReleaseMode.stop);
  await p.setSource(AssetSource(asset));
  return p;
}

/// One voice of a game's own effect: starts its sound again from the beginning.
abstract class GameVoice {
  Future<void> play();
  Future<void> dispose();
}

/// A voice for [asset] (under `assets/`), made on its first play; null under a test binding (no audio plugin there). The
/// caller asks [GameFeedback.soundAllowed] before each play.
GameVoice? gameEffectVoice(String asset) => WidgetsBinding.instance is WidgetsFlutterBinding ? _EffectVoice(asset) : null;

class _EffectVoice implements GameVoice {
  _EffectVoice(this.asset);
  final String asset;
  Future<AudioPlayer>? _player;

  @override
  Future<void> play() async {
    final p = await (_player ??= _effectPlayer(asset));
    await p.stop();
    await p.resume();
  }

  @override
  Future<void> dispose() async {
    final f = _player;
    _player = null;
    if (f != null) await (await f).dispose();
  }
}

/// The low-latency players of the audio package: one per sound, its source set once, restarted on each play.
class AudioGameSoundPlayer implements GameSoundPlayer {
  final Map<GameSound, Future<AudioPlayer>> _players = {};
  bool _disposed = false;

  Future<AudioPlayer> _player(GameSound s) => _players[s] ??= _effectPlayer(gameSoundAsset(s));

  @override
  Future<void> preload(Iterable<GameSound> sounds) async {
    for (final s in sounds) {
      if (_disposed) return;
      try {
        await _player(s);
      } catch (_) {
        _players.remove(s); // tried again on its first play
      }
    }
  }

  @override
  Future<void> play(GameSound sound) async {
    if (_disposed) return;
    final p = await _player(sound);
    if (_disposed) return;
    await p.stop();
    await p.resume();
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    final all = [..._players.values];
    _players.clear();
    for (final f in all) {
      try {
        await (await f).dispose();
      } catch (_) {}
    }
  }
}

/// The games' sound and vibration, and the per-device switches (SharedPreferences `games.muted`, `games.music`,
/// `games.haptics`).
class GameFeedback {
  GameFeedback._();

  static final GameFeedback instance = GameFeedback._();

  static const String _key = 'games.muted';
  static const String _musicKey = 'games.music';
  static const String _hapticsKey = 'games.haptics';

  /// What the HUD's button turned off, so it can give it back: `effects`, `music`.
  static const String _restoreKey = 'games.sound_before';

  /// The short sounds preloaded when a shell opens (`champion` loads when first played).
  static const List<GameSound> preloaded = [
    GameSound.tap,
    GameSound.correct,
    GameSound.wrong,
    GameSound.combo,
    GameSound.snap,
    GameSound.flip,
    GameSound.finish,
  ];

  /// How close two `tap` sounds may be.
  static const Duration tapGap = Duration(milliseconds: 60);

  /// True = no sound effects. Read from the device once, the first time a shell opens.
  final ValueNotifier<bool> muted = ValueNotifier<bool>(false);

  /// False = no background music. Read with [muted].
  final ValueNotifier<bool> musicOn = ValueNotifier<bool>(true);

  /// Changes with either of the two sound switches.
  late final Listenable sound = Listenable.merge([muted, musicOn]);

  /// True when neither the effects nor the music is on.
  bool get quiet => muted.value && !musicOn.value;

  /// False = no vibration at all. Read with [muted].
  final ValueNotifier<bool> hapticsOn = ValueNotifier<bool>(true);
  bool _loaded = false;

  /// Makes the player (null = no sound here). The default makes the real one in the app and none under a test
  /// binding (no audio plugin there).
  GameSoundPlayer? Function() playerFactory = _defaultPlayer;

  static GameSoundPlayer? _defaultPlayer() => WidgetsBinding.instance is WidgetsFlutterBinding ? AudioGameSoundPlayer() : null;

  /// True while something else owns the sound (a live room).
  bool Function() mediaBusy = () => LiveRoomHost.isOpen;

  /// The vibration of a sound (tests replace it). Called only while [hapticsOn].
  late void Function(GameSound sound) haptic = _haptic;

  /// The device's vibration (tests replace it). Called only while [hapticsOn].
  void Function(GameHaptic kind) vibrator = _vibrate;

  /// The clock of the tap rate limit (tests replace it).
  DateTime Function() now = DateTime.now;

  GameSoundPlayer? _player;
  bool _preloaded = false;
  int _shells = 0;
  DateTime? _lastTap;

  /// Tests: back to a fresh state.
  @visibleForTesting
  void reset() {
    unawaited(_release());
    _shells = 0;
    _lastTap = null;
    _loaded = false;
    muted.value = false;
    musicOn.value = true;
    hapticsOn.value = true;
    playerFactory = _defaultPlayer;
    mediaBusy = () => LiveRoomHost.isOpen;
    haptic = _haptic;
    vibrator = _vibrate;
    now = DateTime.now;
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      muted.value = p.getBool(_key) ?? false;
      // before Hubs U8 the one switch was for both
      musicOn.value = p.getBool(_musicKey) ?? !muted.value;
      // before v5 the mute also stopped the vibration: a muted device stays still until its owner says otherwise
      hapticsOn.value = p.getBool(_hapticsKey) ?? !muted.value;
    } catch (_) {}
  }

  Future<void> setHaptics(bool on) async {
    hapticsOn.value = on;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_hapticsKey, on);
    } catch (_) {}
  }

  /// One vibration, when the vibration switch is on. [calm] (a sacred round): never the heavy "wrong" buzz.
  /// Every game calls this instead of `HapticFeedback`.
  void vibrate(GameHaptic kind, {bool calm = false}) {
    if (!hapticsOn.value || (calm && kind == GameHaptic.heavy)) return;
    try {
      vibrator(kind);
    } catch (_) {}
  }

  /// The effects switch.
  Future<void> setMuted(bool v) async {
    muted.value = v;
    if (v) unawaited(_release());
    try {
      final p = await SharedPreferences.getInstance();
      // a device that has only the old switch keeps the music it has now
      if (!p.containsKey(_musicKey)) await p.setBool(_musicKey, musicOn.value);
      await p.setBool(_key, v);
    } catch (_) {}
  }

  /// The music switch.
  Future<void> setMusic(bool on) async {
    musicOn.value = on;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_musicKey, on);
    } catch (_) {}
  }

  /// The one sound button of a round: everything off, or back to what was on (both, when that is not known).
  Future<void> toggleSound() async {
    final was = [if (!muted.value) 'effects', if (musicOn.value) 'music'];
    if (was.isNotEmpty) {
      await Future.wait([setMuted(true), setMusic(false)]);
      try {
        await (await SharedPreferences.getInstance()).setStringList(_restoreKey, was);
      } catch (_) {}
      return;
    }
    var back = const ['effects', 'music'];
    try {
      back = (await SharedPreferences.getInstance()).getStringList(_restoreKey) ?? back;
    } catch (_) {}
    await Future.wait([setMuted(!back.contains('effects')), setMusic(back.contains('music'))]);
  }

  /// True when an effect may be heard now: the switch, the kill switch, a live room or a recitation that owns the sound.
  bool soundAllowed({bool silent = false}) {
    if (silent || !_soundAllowed) return false;
    try {
      return !mediaBusy();
    } catch (_) {
      return true;
    }
  }

  bool get _soundAllowed => !muted.value && !gameSoundsOff();

  /// A shell opened: on a phone the players are made and the short sounds preloaded now (after the mute is read).
  void attach() {
    _shells++;
    if (!kIsWeb) unawaited(load().then((_) => _warm()));
  }

  /// A shell closed: the last one releases the players.
  void detach() {
    _shells = _shells > 0 ? _shells - 1 : 0;
    if (_shells == 0) unawaited(_release());
  }

  /// A touch inside a shell: on the web the preload waits for this (the browser's autoplay rule).
  void userGesture() {
    if (kIsWeb) _warm();
  }

  void _warm() {
    if (_preloaded || _shells == 0 || !_soundAllowed) return;
    final p = _ensurePlayer();
    if (p == null) return;
    _preloaded = true;
    _swallow(() => p.preload(preloaded));
  }

  GameSoundPlayer? _ensurePlayer() {
    if (_player != null) return _player;
    try {
      return _player = playerFactory();
    } catch (_) {
      return null;
    }
  }

  Future<void> _release() async {
    final p = _player;
    _player = null;
    _preloaded = false;
    if (p != null) await _swallowAsync(p.dispose);
  }

  /// Plays [sound] with its vibration. [sacred] (a quran / tajweed game): never the `wrong` sound. [silent] (the
  /// editor's preview): vibration only.
  void play(GameSound sound, {bool sacred = false, bool silent = false}) {
    // a calm round never hears or feels a wrong answer
    if (sacred && sound == GameSound.wrong) return;
    if (hapticsOn.value) {
      try {
        haptic(sound);
      } catch (_) {}
    }
    if (!soundAllowed(silent: silent)) return;
    if (sound == GameSound.tap) {
      final at = now();
      final last = _lastTap;
      if (last != null && at.difference(last) < tapGap) return;
      _lastTap = at;
    }
    final p = _ensurePlayer();
    if (p == null) return;
    _swallow(() => p.play(sound));
  }

  /// The super admin's Sound check: [sound] alone, whatever the mute or a live room (the kill switch still wins).
  void audition(GameSound sound) {
    if (gameSoundsOff()) return;
    final p = _ensurePlayer();
    if (p == null) return;
    _swallow(() => p.play(sound));
  }

  /// One answer: `correct`, `wrong`, or `combo` instead of `correct` on every [kComboEvery]-th right answer in a row
  /// ([streak] counts this one).
  void answer(bool correct, {int streak = 0, bool sacred = false, bool silent = false}) =>
      play(answerSound(correct, streak), sacred: sacred, silent: silent);

  static const int kComboEvery = 3;

  /// The sound of one answer (pure).
  static GameSound answerSound(bool correct, int streak) {
    if (!correct) return GameSound.wrong;
    return streak >= kComboEvery && streak % kComboEvery == 0 ? GameSound.combo : GameSound.correct;
  }

  /// The old cue (one answer, no streak).
  void cue(bool correct) => answer(correct);

  void _haptic(GameSound s) {
    switch (s) {
      case GameSound.correct:
      case GameSound.combo:
        vibrator(GameHaptic.select);
      case GameSound.wrong:
        vibrator(GameHaptic.light);
      default:
        break;
    }
  }

  static void _vibrate(GameHaptic kind) {
    switch (kind) {
      case GameHaptic.select:
        HapticFeedback.selectionClick();
      case GameHaptic.light:
        HapticFeedback.lightImpact();
      case GameHaptic.medium:
        HapticFeedback.mediumImpact();
      case GameHaptic.heavy:
        HapticFeedback.heavyImpact();
    }
  }

  static void _swallow(Future<void> Function() f) {
    try {
      f().catchError((Object _) {});
    } catch (_) {}
  }

  static Future<void> _swallowAsync(Future<void> Function() f) async {
    try {
      await f();
    } catch (_) {}
  }
}

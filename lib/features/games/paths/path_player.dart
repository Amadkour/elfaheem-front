// lib/features/games/paths/path_player.dart — the recitation of a Quran path over the shared audio (v5 G7).
//
// `GameAudio` (core/game_audio.dart) plays the playlist, stops each ayah at its `end_ms`, repeats and changes the
// speed; this class only maps its playlist entry to the ayah on screen and adds what a memorising page needs:
//   - [current]: the ayah to highlight, from `GameAudio.recitationIndex` (so it follows a per-ayah file and a
//     window of a surah file alike);
//   - pause = stop and remember the ayah; play = start again from it;
//   - repeat 1 / 3 / 5 = each ayah that many times; [loopForever] (∞) = the one ayah again and again until the
//     learner picks another;
//   - [playOne]: one ayah once (the recite stage's "listen to the reciter").
// An ayah the server has no audio for is skipped. Nothing here touches the text.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/paths/paths_api.dart';

class PathPlayer extends ChangeNotifier {
  PathPlayer({GameAudio? audio}) : audio = audio ?? GameAudio.instance {
    this.audio.recitationIndex.addListener(_onIndex);
    this.audio.recitationActive.addListener(_onActive);
  }

  final GameAudio audio;

  /// The repeat choices of the memorise page; [loopForever] is ∞.
  static const List<int> repeats = [1, 3, 5, loopForever];
  static const int loopForever = 0;

  List<PathAyah> _ayat = const [];
  String? _reciter;

  /// The ayah index of each entry of the playlist that is playing.
  List<int> _playing = const [];
  int? _current;
  bool _want = false;
  bool _single = false;
  int _repeat = 1;
  bool _disposed = false;
  final Stopwatch _since = Stopwatch();
  static const int _minLoopMs = 250;

  /// The reader's two ways to memorise (the owner, 2026-12-09). Read with the reciter: after each ayah the player
  /// waits about as long as the ayah took, for the learner to say it, then recites the next. Passes: the whole path
  /// plays this many times ([passChoices]).
  static const List<int> passChoices = [1, 2, 3, 5];
  static const int _gapMinMs = 1500, _gapMaxMs = 90000;
  bool _echo = false;
  int _passes = 1, _passesLeft = 1;
  Timer? _gap;
  bool _waiting = false;

  bool get echo => _echo;
  int get passes => _passes;

  /// The learner's turn: the reciter waits.
  bool get waiting => _waiting;

  void setEcho(bool on) {
    if (on == _echo) return;
    _echo = on;
    _notify();
    if (_want && !_single) unawaited(_from(_current));
  }

  void setPasses(int times) {
    if (times == _passes || times < 1) return;
    _passes = _passesLeft = times;
    _notify();
  }

  /// The ayah to highlight (an index into the path's ayat); null before anything played.
  int? get current => _current;
  bool get playing => _want;
  int get repeat => _repeat;
  double get speed => audio.recitationSpeed.value;
  bool get hasAudio => _ayat.any((a) => a.audio != null);
  bool hasAudioAt(int i) => i >= 0 && i < _ayat.length && _ayat[i].audio != null;

  /// Every recitation entry of the path (the offline download).
  List<RecitationSegment> get segments => [for (final a in _ayat) if (a.audio != null) a.audio!];

  void load(List<PathAyah> ayat, {String? reciter}) {
    _ayat = ayat;
    _reciter = reciter;
    _current = null;
  }

  /// Plays from [from] (default: the highlighted ayah, else the first) to the end of the path.
  Future<void> play([int? from]) {
    _passesLeft = _passes;
    return _from(from);
  }

  Future<void> _from(int? from) async {
    _endGap();
    final start = _withAudioFrom(from ?? _current ?? 0);
    if (start == null) return;
    _single = false;
    if (_repeat == loopForever) {
      await _start([start], 0, GameAudio.maxRepeat);
    } else if (_echo) {
      // one ayah at a time: the wait comes when it ends ([_onActive])
      await _start([start], 0, _repeat);
    } else {
      final list = [for (var i = 0; i < _ayat.length; i++) if (_ayat[i].audio != null) i];
      await _start(list, list.indexOf(start), _repeat);
    }
  }

  /// Plays ayah [i] once and stops.
  Future<void> playOne(int i) async {
    if (!hasAudioAt(i)) return;
    _endGap();
    _single = true;
    await _start([i], 0, 1);
  }

  Future<void> _start(List<int> ayat, int at, int times) async {
    _playing = ayat;
    _since
      ..reset()
      ..start();
    _want = true;
    _current = ayat[at];
    _notify();
    await audio.playRecitation([for (final i in ayat) _ayat[i].audio!], from: at, reciter: _reciter, repeat: times);
  }

  int? _withAudioFrom(int i) {
    for (var k = i.clamp(0, _ayat.isEmpty ? 0 : _ayat.length - 1); k < _ayat.length; k++) {
      if (_ayat[k].audio != null) return k;
    }
    return null;
  }

  void _endGap() {
    _gap?.cancel();
    _gap = null;
    _waiting = false;
  }

  /// The path ended: plays it again while passes are left.
  bool _nextPass() {
    final first = _withAudioFrom(0);
    if (_passesLeft <= 1 || first == null) return false;
    _passesLeft--;
    unawaited(_from(first));
    return true;
  }

  Future<void> pause() async {
    _endGap();
    if (!_want) return;
    _want = false;
    _notify();
    await audio.stopRecitation();
  }

  Future<void> toggle() => _want ? pause() : play();

  /// The ayah before / after the highlighted one (plays it when something is playing).
  Future<void> step(int by) async {
    if (_ayat.isEmpty) return;
    final to = ((_current ?? (by > 0 ? -1 : _ayat.length)) + by).clamp(0, _ayat.length - 1);
    if (_want) return play(to);
    _current = to;
    _notify();
  }

  /// [times] is one of [repeats]. A change between ∞ and a count restarts the ayah in the new mode.
  Future<void> setRepeat(int times) async {
    if (times == _repeat) return;
    final modeChange = (times == loopForever) != (_repeat == loopForever);
    _repeat = times;
    if (times != loopForever) audio.setRecitationRepeat(times);
    _notify();
    if (_want && !_single && modeChange) await play(_current);
  }

  Future<void> setSpeed(double v) async {
    await audio.setRecitationSpeed(v);
    _notify();
  }

  void _onIndex() {
    if (!_want || _playing.isEmpty) return;
    final i = _playing[audio.recitationIndex.value.clamp(0, _playing.length - 1)];
    if (i == _current) return;
    _current = i;
    _notify();
  }

  void _onActive() {
    if (audio.recitationActive.value || !_want) return;
    // the playlist ended by itself
    // (a pass that ended at once played nothing, e.g. no sound on this device: it is not started again)
    final at = _current;
    if (!_single && at != null && _since.elapsedMilliseconds >= _minLoopMs) {
      if (_repeat == loopForever) {
        unawaited(_from(at));
        return;
      }
      if (_echo) {
        // the learner's turn: about as long as the ayah took
        final ms = (_since.elapsedMilliseconds ~/ _repeat).clamp(_gapMinMs, _gapMaxMs);
        _waiting = true;
        _notify();
        _gap = Timer(Duration(milliseconds: ms), () {
          _gap = null;
          _waiting = false;
          if (!_want || _disposed) return;
          final next = at + 1 < _ayat.length ? _withAudioFrom(at + 1) : null;
          if (next != null) {
            unawaited(_from(next));
          } else if (!_nextPass()) {
            _want = false;
            _notify();
          }
        });
        return;
      }
      if (_nextPass()) return;
    }
    _want = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _gap?.cancel();
    audio.recitationIndex.removeListener(_onIndex);
    audio.recitationActive.removeListener(_onActive);
    final was = _want;
    _want = false;
    if (was) unawaited(audio.stopRecitation());
    // the repeat belongs to this page: the next game's recitation plays each ayah once again
    audio.setRecitationRepeat(1);
    super.dispose();
  }
}

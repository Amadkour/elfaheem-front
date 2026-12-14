// Grade Cam: the sounds and vibrations of the scan loop. "نيو" (gc_new.wav) = a clean cover, a short vibration;
// gc_problem.wav = any problem, a strong vibration. Two players are loaded once and replayed from the start (low
// latency). Every failure is swallowed: a sound never fails a scan.
library;

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract class GcFeedback {
  Future<void> load();
  void clean();
  void problem();
  void dispose();
}

class GcSystemFeedback implements GcFeedback {
  AudioPlayer? _new, _problem;

  static const _newAsset = 'sounds/grade_cam/gc_new.wav';
  static const _problemAsset = 'sounds/grade_cam/gc_problem.wav';

  Future<AudioPlayer?> _make(String asset) async {
    try {
      final p = AudioPlayer();
      if (!kIsWeb) {
        await p.setAudioContext(AudioContext(
          android: const AudioContextAndroid(contentType: AndroidContentType.sonification, usageType: AndroidUsageType.game, audioFocus: AndroidAudioFocus.none),
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
        ));
        await p.setPlayerMode(PlayerMode.lowLatency);
      }
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setSource(AssetSource(asset));
      return p;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> load() async {
    _new ??= await _make(_newAsset);
    _problem ??= await _make(_problemAsset);
  }

  Future<void> _play(AudioPlayer? p) async {
    if (p == null) return;
    try {
      await p.stop();
      await p.resume();
    } catch (_) {}
  }

  @override
  void clean() {
    unawaited(_play(_new));
    unawaited(HapticFeedback.lightImpact().catchError((_) {}));
  }

  @override
  void problem() {
    unawaited(_play(_problem));
    // a pattern, not one tick: heavy, pause, heavy
    unawaited(HapticFeedback.heavyImpact().catchError((_) {}));
    unawaited(Future<void>.delayed(const Duration(milliseconds: 160), () => HapticFeedback.heavyImpact()).catchError((_) {}));
  }

  @override
  void dispose() {
    _new?.dispose();
    _problem?.dispose();
    _new = _problem = null;
  }
}

/// Tests: remembers what was asked.
class FakeGcFeedback implements GcFeedback {
  final List<String> log = [];
  @override
  Future<void> load() async {}
  @override
  void clean() => log.add('new');
  @override
  void problem() => log.add('problem');
  @override
  void dispose() {}
}

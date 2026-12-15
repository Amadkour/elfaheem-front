// lib/features/exams/proctor/companion/companion_mic.dart
//
// The phone's microphone as the exam hall's microphone (plan §4.5): the same [ProctorMic] shape (a stream of
// [MicSample]s, about 10 a second), so the device check's one-second hold and the sitting's rules run unchanged.
//   - Web: a WebAudio AnalyserNode on the phone's remote audio track. It is never connected to the output, and the
//     track's own LiveKit <audio> element is muted by the viewer room (exam_companion_link.dart): nothing is heard on
//     the laptop and nothing is stored.
//   - Desktop app: LiveKit's speaking level of the phone.
// A phone that drops sends no samples (the level stops, the hold keeps what it heard); an ENDED link is an error on
// the stream, like a microphone that failed.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:flutter_education_app/features/exams/proctor/companion/companion_camera.dart' show CompanionFeed, CompanionFeedState, CompanionMedia;
import 'package:flutter_education_app/features/exams/proctor/proctor_mic.dart';

import 'package:flutter_education_app/features/exams/proctor/companion/companion_mic_stub.dart'
    if (dart.library.js_interop) 'package:flutter_education_app/features/exams/proctor/companion/companion_mic_web.dart' as impl;

/// The platform part: reads the phone's level now, in dBFS (null: nothing to read yet).
abstract class CompanionLevelMeter {
  Future<void> attach(CompanionMedia media);
  double? readDb();
  Future<void> dispose();
}

CompanionLevelMeter createCompanionLevelMeter(CompanionFeed feed) => impl.createCompanionLevelMeter(feed);

/// dBFS of float samples in -1...1 (RMS); -90 for silence or nothing.
double floatSamplesDb(List<double> samples) {
  if (samples.isEmpty) return -90;
  var sum = 0.0;
  for (final v in samples) {
    sum += v * v;
  }
  final rms = math.sqrt(sum / samples.length);
  if (rms < 1e-5) return -90;
  return 20 * math.log(rms) / math.ln10;
}

/// LiveKit's level (0...1, an amplitude) in dBFS; -90 for silence.
double audioLevelDb(double level) => level <= 1e-5 ? -90 : (20 * math.log(level.clamp(0.0, 1.0)) / math.ln10);

class CompanionProctorMic implements ProctorMic {
  CompanionProctorMic(this.feed,
      {CompanionLevelMeter? meter, this.every = const Duration(milliseconds: 100), this.waitFor = const Duration(seconds: 15)})
      : _meter = meter ?? createCompanionLevelMeter(feed);

  final CompanionFeed feed;
  final CompanionLevelMeter _meter;
  final Duration every;
  final Duration waitFor;

  Timer? _tick;
  StreamController<MicSample>? _out;
  Object? _attached;
  bool _ended = false;

  @visibleForTesting
  void tick() => _sample();

  @override
  Future<Stream<MicSample>> start() async {
    await stop();
    _ended = false;
    if (feed.state == CompanionFeedState.ended) throw const ProctorMicException(ProctorMicIssue.failed, 'companion_ended');
    if (!_hasSound) {
      final ready = Completer<void>();
      void check() {
        if (ready.isCompleted) return;
        if (_hasSound) {
          ready.complete();
        } else if (feed.state == CompanionFeedState.ended) {
          ready.completeError(const ProctorMicException(ProctorMicIssue.failed, 'companion_ended'));
        }
      }

      feed.addListener(check);
      try {
        await ready.future.timeout(waitFor,
            onTimeout: () => throw const ProctorMicException(ProctorMicIssue.failed, 'companion_not_connected'));
      } finally {
        feed.removeListener(check);
      }
    }
    await _attach();
    final out = StreamController<MicSample>.broadcast();
    _out = out;
    feed.addListener(_onFeed);
    _tick = Timer.periodic(every, (_) => _sample());
    return out.stream;
  }

  bool get _hasSound => feed.state == CompanionFeedState.live && feed.audio != null;

  Future<void> _attach() async {
    final a = feed.audio;
    if (a == null || identical(a.track, _attached)) return;
    _attached = a.track;
    try {
      await _meter.attach(a);
    } catch (e) {
      throw ProctorMicException(ProctorMicIssue.failed, '$e');
    }
  }

  void _onFeed() {
    final out = _out;
    if (out == null || out.isClosed || _ended) return;
    if (feed.state == CompanionFeedState.ended) {
      _ended = true;
      out.addError(const ProctorMicException(ProctorMicIssue.failed, 'companion_ended'));
    } else if (feed.state == CompanionFeedState.live && feed.audio != null) {
      unawaited(_attach().catchError((Object _) {}));
    }
  }

  void _sample() {
    final out = _out;
    if (out == null || out.isClosed || _ended || feed.state != CompanionFeedState.live) return;
    final db = _meter.readDb();
    if (db == null) return;
    out.add(MicSample(db, dbToLevel(db)));
  }

  @override
  Future<void> stop() async {
    _tick?.cancel();
    _tick = null;
    feed.removeListener(_onFeed);
    final out = _out;
    _out = null;
    if (out != null && !out.isClosed) await out.close();
    _attached = null;
    try {
      await _meter.dispose();
    } catch (_) {}
  }
}

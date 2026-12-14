// The hall's microphone (PROCTOR_PLAN B6, S3 spike): ONE `record` stream of PCM16 16 kHz mono with every processing
// flag off (an echo canceller or auto gain would hide exactly what the check measures), turned into a level
// 0...1 and dBFS per chunk. The camera is opened first, the microphone second (S3: on iOS the camera may set the
// audio session). No audio is ever stored: a chunk is measured and dropped.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

/// Why the microphone is not running.
enum ProctorMicIssue { denied, blocked, noMic, failed }

class ProctorMicException implements Exception {
  const ProctorMicException(this.issue, [this.detail]);
  final ProctorMicIssue issue;
  final String? detail;

  @override
  String toString() => 'ProctorMicException($issue${detail == null ? '' : ': $detail'})';
}

/// One measured chunk.
class MicSample {
  const MicSample(this.db, this.level);

  /// dBFS of the chunk (about -90 for silence, 0 for a full-scale wave).
  final double db;

  /// [db] mapped onto 0...1 for the level bar ([dbToLevel]).
  final double level;
}

/// The silence floor of the level bar; anything under it reads 0.
const double kMicFloorDb = -60;

/// dBFS of PCM16 little-endian bytes (RMS); -90 for an empty or silent chunk.
double pcm16Db(Uint8List bytes) {
  final n = bytes.lengthInBytes ~/ 2;
  if (n == 0) return -90;
  final view = ByteData.sublistView(bytes);
  var sum = 0.0;
  for (var i = 0; i < n; i++) {
    final v = view.getInt16(i * 2, Endian.little) / 32768.0;
    sum += v * v;
  }
  final rms = math.sqrt(sum / n);
  if (rms < 1e-5) return -90;
  return 20 * math.log(rms) / math.ln10;
}

/// [db] on 0...1 between [kMicFloorDb] and 0.
double dbToLevel(double db) => ((db - kMicFloorDb) / -kMicFloorDb).clamp(0.0, 1.0);

class ProctorMic {
  AudioRecorder? _rec;
  StreamSubscription<Uint8List>? _sub;
  StreamController<MicSample>? _out;

  /// Starts the stream and returns the levels; throws [ProctorMicException] before the first sample.
  Future<Stream<MicSample>> start() async {
    await stop();
    final rec = AudioRecorder();
    _rec = rec;
    bool ok;
    try {
      ok = await rec.hasPermission();
    } catch (e) {
      throw ProctorMicException(ProctorMicIssue.failed, '$e');
    }
    if (!ok) {
      var forever = false;
      if (!kIsWeb) {
        final s = await Permission.microphone.status;
        forever = s.isPermanentlyDenied || s.isRestricted;
      }
      throw ProctorMicException(forever ? ProctorMicIssue.blocked : ProctorMicIssue.denied);
    }
    Stream<Uint8List> raw;
    try {
      raw = await rec.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
        echoCancel: false,
        noiseSuppress: false,
        autoGain: false,
        audioInterruption: AudioInterruptionMode.pauseResume,
        androidConfig: AndroidRecordConfig(audioSource: AndroidAudioSource.mic, manageBluetooth: false),
      ));
    } catch (e) {
      final m = '$e'.toLowerCase();
      if (m.contains('notfound') || m.contains('no input') || m.contains('devicesnotfound')) {
        throw ProctorMicException(ProctorMicIssue.noMic, '$e');
      }
      if (m.contains('notallowed') || m.contains('permission')) throw ProctorMicException(ProctorMicIssue.blocked, '$e');
      throw ProctorMicException(ProctorMicIssue.failed, '$e');
    }
    final out = StreamController<MicSample>.broadcast();
    _out = out;
    _sub = raw.listen((b) {
      final db = pcm16Db(b);
      if (!out.isClosed) out.add(MicSample(db, dbToLevel(db)));
    }, onError: (Object e) {
      if (!out.isClosed) out.addError(ProctorMicException(ProctorMicIssue.failed, '$e'));
    });
    return out.stream;
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    final out = _out;
    _out = null;
    if (out != null && !out.isClosed) await out.close();
    final rec = _rec;
    _rec = null;
    try {
      await rec?.stop();
    } catch (_) {}
    try {
      await rec?.dispose();
    } catch (_) {}
  }
}

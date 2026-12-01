// lib/features/games/paths/path_recorder.dart — the microphone of the recite stage (v5 G7, owner decision 6).
//
// The learner records an ayah, hears it beside the reciter and judges it THEMSELVES: nothing is uploaded and
// nothing is judged by the app. The recording stays on the device (a temp file; a blob in the browser) and the
// next take of the same ayah replaces it.
//
// The only file that imports the `record` package. A phone and the browser can record; a desktop build, a refused
// permission or a failed start all answer "no", and the page then shows the plain self-check.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

abstract class PathRecorder {
  /// Starts a take named [name]. False = no microphone here (no permission, no device, a failure).
  Future<bool> start(String name);

  /// Ends the take: the file's path (a blob URL on the web), or null when nothing was kept.
  Future<String?> stop();

  Future<void> dispose();
}

/// Makes the page's recorder; null = this device does not record (tests replace it).
PathRecorder? Function() pathRecorderFactory = defaultPathRecorder;

PathRecorder? defaultPathRecorder() {
  // no plugin under a test binding
  if (WidgetsBinding.instance is! WidgetsFlutterBinding) return null;
  final phone = defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
  return kIsWeb || phone ? DeviceRecorder() : null;
}

class DeviceRecorder implements PathRecorder {
  AudioRecorder? _rec;

  @override
  Future<bool> start(String name) async {
    try {
      final r = _rec ??= AudioRecorder();
      if (!await r.hasPermission()) return false;
      var encoder = AudioEncoder.aacLc;
      if (!await r.isEncoderSupported(encoder)) encoder = kIsWeb ? AudioEncoder.opus : AudioEncoder.wav;
      final ext = switch (encoder) { AudioEncoder.wav => 'wav', AudioEncoder.opus => 'webm', _ => 'm4a' };
      // the browser keeps the take in memory and names it itself
      final path = kIsWeb ? '' : '${(await getTemporaryDirectory()).path}/$name.$ext';
      await r.start(RecordConfig(encoder: encoder), path: path);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> stop() async {
    try {
      final p = await _rec?.stop();
      return p == null || p.isEmpty ? null : p;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> dispose() async {
    final r = _rec;
    _rec = null;
    try {
      await r?.dispose();
    } catch (_) {}
  }
}

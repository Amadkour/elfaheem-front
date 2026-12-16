// The phone's microphone level in the browser (plan §4.5): a WebAudio AnalyserNode on the remote audio track. The
// graph ends at the analyser: it is never connected to the speakers, and the track's LiveKit <audio> element (which
// Chrome needs for a remote track to reach WebAudio at all) is muted by the viewer room.
library;

import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'package:flutter_education_app/features/exams/proctor/companion/companion_camera.dart' show CompanionFeed, CompanionMedia;
import 'package:flutter_education_app/features/exams/proctor/companion/companion_camera_web.dart' show companionJsTrack;
import 'package:flutter_education_app/features/exams/proctor/companion/companion_mic.dart';

CompanionLevelMeter createCompanionLevelMeter(CompanionFeed feed) => _WebMeter(feed);

class _WebMeter implements CompanionLevelMeter {
  _WebMeter(this.feed);
  final CompanionFeed feed;

  web.AudioContext? _ctx;
  web.MediaStreamAudioSourceNode? _source;
  web.AnalyserNode? _analyser;
  JSFloat32Array? _buf;

  @override
  Future<void> attach(CompanionMedia media) async {
    await dispose();
    final js = companionJsTrack(media.track);
    if (js == null) throw StateError('companion: no browser audio track');
    final ctx = web.AudioContext();
    _ctx = ctx;
    final analyser = ctx.createAnalyser()..fftSize = 1024;
    final source = ctx.createMediaStreamSource(web.MediaStream([js].toJS));
    source.connect(analyser);
    _source = source;
    _analyser = analyser;
    _buf = JSFloat32Array.withLength(analyser.fftSize);
    try {
      await ctx.resume().toDart;
    } catch (_) {}
  }

  @override
  double? readDb() {
    final a = _analyser, b = _buf;
    if (a == null || b == null) return null;
    a.getFloatTimeDomainData(b);
    return floatSamplesDb(b.toDart);
  }

  @override
  Future<void> dispose() async {
    try {
      _source?.disconnect();
    } catch (_) {}
    final ctx = _ctx;
    _ctx = null;
    _source = null;
    _analyser = null;
    _buf = null;
    if (ctx != null) {
      try {
        await ctx.close().toDart;
      } catch (_) {}
    }
  }
}

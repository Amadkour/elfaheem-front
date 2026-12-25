// lib/features/messaging/chat/chat_voice.dart — voice notes (D-2903): recording and playing.
//
//   ChatRecorder / chatRecorderFactory   the microphone (`record`), replaced by a fake in tests
//   ChatAudio / chatAudioFactory         the speaker (`audioplayers`), the same
//   ChatVoicePlayer.instance             ONE note plays at a time; where each one stopped, and the speed
//   ChatVoiceView · ChatRecordingBar     plain values only (the layout tests draw these)
//   ChatVoiceBubble · ChatVoiceComposer  the two wired to the above
//
// Media controls read left to right in both languages, like every player.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'package:flutter_education_app/features/messaging/chat/chat_models.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_widgets.dart';

const kChatVoiceMax = Duration(minutes: 2);

/// "1:05".
String chatClock(Duration d) => ltrIsolate(appDigits('${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}'));

// ── recording ────────────────────────────────────────────────────────────────────────────────────────────────

enum ChatRecorderStart { ok, denied, failed }

abstract class ChatRecorder {
  Future<ChatRecorderStart> start();

  /// Loudness, 0 (silence) to 1.
  Stream<double> get levels;

  /// Ends the take as a file ready to send; null when nothing was kept.
  Future<ChatLocalFile?> stop(Duration length);

  /// Throws the take away.
  Future<void> cancel();

  Future<void> dispose();
}

/// Null = this device does not record (the mic button is not drawn).
ChatRecorder? Function() chatRecorderFactory = _deviceRecorder;

/// A phone or the browser can record.
bool get chatCanRecord {
  if (chatRecorderFactory != _deviceRecorder) return true;
  // no plugin under a test binding
  if (WidgetsBinding.instance is! WidgetsFlutterBinding) return false;
  return kIsWeb || defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
}

ChatRecorder? _deviceRecorder() => chatCanRecord ? _DeviceRecorder() : null;

class _DeviceRecorder implements ChatRecorder {
  final AudioRecorder _rec = AudioRecorder();
  String _ext = 'm4a';

  @override
  Future<ChatRecorderStart> start() async {
    try {
      if (!await _rec.hasPermission()) return ChatRecorderStart.denied;
      // AAC plays everywhere; a browser without it records opus, which the server converts
      var encoder = AudioEncoder.aacLc;
      if (!await _rec.isEncoderSupported(encoder)) encoder = AudioEncoder.opus;
      _ext = encoder == AudioEncoder.opus ? 'webm' : 'm4a';
      // the browser keeps the take in memory and names it itself
      final path = kIsWeb ? '' : '${(await getTemporaryDirectory()).path}/chat_voice_${DateTime.now().millisecondsSinceEpoch}.$_ext';
      await _rec.start(RecordConfig(encoder: encoder, numChannels: 1, bitRate: 64000), path: path);
      return ChatRecorderStart.ok;
    } catch (_) {
      return ChatRecorderStart.failed;
    }
  }

  @override
  Stream<double> get levels => _rec.onAmplitudeChanged(const Duration(milliseconds: 100)).map((a) => ((a.current + 45) / 45).clamp(0.0, 1.0));

  @override
  Future<ChatLocalFile?> stop(Duration length) async {
    try {
      final path = await _rec.stop();
      if (path == null || path.isEmpty) return null;
      final name = 'voice.$_ext';
      if (!kIsWeb) return ChatLocalFile(name: name, path: path, durationMs: length.inMilliseconds);
      // a blob: address of this page: read it into memory for the upload
      final res = await Dio().get<List<int>>(path, options: Options(responseType: ResponseType.bytes));
      final data = res.data;
      if (data == null || data.isEmpty) return null;
      return ChatLocalFile(name: name, bytes: Uint8List.fromList(data), size: data.length, durationMs: length.inMilliseconds);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _rec.cancel();
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    try {
      await _rec.dispose();
    } catch (_) {}
  }
}

/// The writing box while a voice note is recorded: bin, the time and the live level, send. At two minutes the take
/// stops by itself and waits to be sent.
class ChatVoiceComposer extends StatefulWidget {
  const ChatVoiceComposer({super.key, required this.onSend, required this.onClose, this.enterSends = false, this.max = kChatVoiceMax});
  final ValueChanged<ChatLocalFile> onSend;
  final VoidCallback onClose;
  final bool enterSends;
  final Duration max;

  @override
  State<ChatVoiceComposer> createState() => _ChatVoiceComposerState();
}

class _ChatVoiceComposerState extends State<ChatVoiceComposer> {
  ChatRecorder? _rec;
  StreamSubscription<double>? _levels;
  Timer? _tick;
  final _watch = Stopwatch();
  Duration _elapsed = Duration.zero;
  final List<double> _bars = [];
  bool _recording = false, _done = false;
  ChatLocalFile? _take;

  @override
  void initState() {
    super.initState();
    unawaited(ChatVoicePlayer.instance.pause());
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final rec = _rec = chatRecorderFactory();
    final res = rec == null ? ChatRecorderStart.failed : await rec.start();
    if (!mounted) {
      if (res == ChatRecorderStart.ok) await rec?.cancel();
      await rec?.dispose();
      return;
    }
    if (res != ChatRecorderStart.ok) {
      showAppNotice((res == ChatRecorderStart.denied ? (kIsWeb ? 'chat_voice_denied_web' : 'chat_voice_denied') : 'chat_voice_failed').tr, error: true);
      widget.onClose();
      return;
    }
    HapticFeedback.selectionClick();
    _watch.start();
    _levels = rec!.levels.listen((v) {
      if (!mounted || !_recording) return;
      setState(() {
        _bars.add(v);
        if (_bars.length > 80) _bars.removeAt(0);
      });
    }, onError: (_) {});
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      // by the ticks as well as the clock, so a test's fake time moves it
      final next = _elapsed + const Duration(milliseconds: 250);
      setState(() => _elapsed = _watch.elapsed > next ? _watch.elapsed : next);
      if (_elapsed >= widget.max) _finish();
    });
    setState(() => _recording = true);
  }

  /// Stops the microphone and keeps the take.
  Future<void> _finish() async {
    if (!_recording) return;
    _recording = false;
    _tick?.cancel();
    _watch.stop();
    if (_elapsed > widget.max) _elapsed = widget.max;
    unawaited(_levels?.cancel()); // awaiting it would only delay the stop
    _take = await _rec?.stop(_elapsed);
    if (mounted) setState(() {});
  }

  Future<void> _send() async {
    if (_done || (!_recording && _take == null)) return;
    // under half a second is a slip of the finger
    if (_elapsed < const Duration(milliseconds: 500)) return;
    _done = true;
    await _finish();
    final take = _take;
    if (!mounted) return;
    if (take == null) {
      showAppNotice('chat_voice_failed'.tr, error: true);
    } else {
      widget.onSend(take);
    }
    widget.onClose();
  }

  void _cancel() {
    if (_done) return;
    _done = true;
    _recording = false;
    _tick?.cancel();
    unawaited(_rec?.cancel());
    widget.onClose();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _levels?.cancel();
    final rec = _rec;
    if (rec != null) {
      unawaited((_recording ? rec.cancel() : Future<void>.value()).then((_) => rec.dispose()));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _cancel,
        if (widget.enterSends) const SingleActivator(LogicalKeyboardKey.enter): _send,
      },
      child: Focus(
        autofocus: true,
        child: ChatRecordingBar(
          elapsed: _elapsed,
          levels: _bars,
          stopped: !_recording && _take != null,
          onCancel: _cancel,
          onSend: (_recording || _take != null) && _elapsed >= const Duration(milliseconds: 500) ? _send : null,
        ),
      ),
    );
  }
}

class ChatRecordingBar extends StatelessWidget {
  const ChatRecordingBar({super.key, required this.elapsed, required this.onCancel, this.onSend, this.levels = const [], this.stopped = false});
  final Duration elapsed;
  final List<double> levels;

  /// Two minutes reached: the take is kept, ready to send.
  final bool stopped;
  final VoidCallback onCancel;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.xs),
      decoration: BoxDecoration(color: c.cardBg, border: Border(top: BorderSide(color: c.divider.withValues(alpha: 0.5)))),
      child: SafeArea(
        top: false,
        child: chatColumn(Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (stopped)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xxs),
              child: Text('chat_voice_max'.tr, textAlign: TextAlign.center, style: appText(12, w: FontWeight.w500, c: c.textMedium)),
            ),
          Row(children: [
            IconButton(
              tooltip: 'chat_voice_cancel'.tr,
              constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
              icon: Icon(Icons.delete_outline_rounded, color: c.danger),
              onPressed: onCancel,
            ),
            const SizedBox(width: AppSpace.xxs),
            Expanded(
              child: Semantics(
                liveRegion: stopped,
                label: 'chat_voice_recording'.tr,
                child: Container(
                  height: AppTouch.min,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                  decoration: BoxDecoration(color: c.inputBg, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Row(textDirection: TextDirection.ltr, children: [
                    Container(width: AppSpace.xs, height: AppSpace.xs, decoration: BoxDecoration(color: stopped ? c.textLight : c.danger, shape: BoxShape.circle)),
                    const SizedBox(width: AppSpace.xs),
                    Text(chatClock(elapsed), style: appText(13.5, w: FontWeight.w600, c: c.textDark)),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(child: SizedBox(height: AppSpace.lg, child: CustomPaint(painter: _LevelPainter(List.of(levels), c.textMedium)))),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            ChatSendButton(enabled: onSend != null, onTap: onSend ?? () {}),
          ]),
        ])),
      ),
    );
  }
}

/// The take so far: the newest bar at the right, older ones walking left.
class _LevelPainter extends CustomPainter {
  _LevelPainter(this.levels, this.color);
  final List<double> levels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const step = 5.0;
    final paint = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final n = (size.width / step).floor();
    for (var i = 0; i < n; i++) {
      final at = levels.length - 1 - i;
      final v = at >= 0 ? levels[at] : 0.0;
      final h = math.max(1.0, v * (size.height - 4));
      final x = size.width - 2 - i * step;
      paint.color = color.withValues(alpha: at >= 0 ? 0.85 : 0.25);
      canvas.drawLine(Offset(x, size.height / 2 - h / 2), Offset(x, size.height / 2 + h / 2), paint);
    }
  }

  @override
  bool shouldRepaint(_LevelPainter old) => true;
}

// ── playing ──────────────────────────────────────────────────────────────────────────────────────────────────

abstract class ChatAudio {
  Stream<Duration> get positions;
  Stream<void> get completed;
  Future<void> play(String url, {String? mime, Duration from = Duration.zero});
  Future<void> pause();
  Future<void> seek(Duration to);
  Future<void> setRate(double rate);
  Future<void> stop();
}

ChatAudio Function() chatAudioFactory = _DeviceAudio.new;

class _DeviceAudio implements ChatAudio {
  final AudioPlayer _p = AudioPlayer();

  @override
  Stream<Duration> get positions => _p.onPositionChanged;

  @override
  Stream<void> get completed => _p.onPlayerComplete;

  @override
  Future<void> play(String url, {String? mime, Duration from = Duration.zero}) => _p.play(UrlSource(url, mimeType: mime), position: from > Duration.zero ? from : null);

  @override
  Future<void> pause() => _p.pause();

  @override
  Future<void> seek(Duration to) => _p.seek(to);

  @override
  Future<void> setRate(double rate) => _p.setPlaybackRate(rate);

  @override
  Future<void> stop() => _p.stop();
}

const kChatVoiceSpeeds = <double>[1, 1.5, 2];

/// One note at a time: playing another pauses the first, which keeps its place.
class ChatVoicePlayer extends ChangeNotifier {
  ChatVoicePlayer._();
  static ChatVoicePlayer instance = ChatVoicePlayer._();

  @visibleForTesting
  static void reset() => instance = ChatVoicePlayer._();

  ChatAudio? _audio;
  String? _current;
  bool _playing = false, _loading = false;
  double _speed = 1;
  int _turn = 0;
  final Map<String, Duration> _at = {};

  double get speed => _speed;
  bool playing(String key) => _current == key && _playing;
  bool loading(String key) => _current == key && _loading;
  Duration position(String key) => _at[key] ?? Duration.zero;

  ChatAudio _ensure() {
    var a = _audio;
    if (a != null) return a;
    a = _audio = chatAudioFactory();
    a.positions.listen((p) {
      final key = _current;
      if (key == null || !_playing) return;
      _at[key] = p;
      notifyListeners();
    }, onError: (_) {});
    a.completed.listen((_) {
      final key = _current;
      if (key != null) _at.remove(key);
      _playing = false;
      _current = null;
      notifyListeners();
    }, onError: (_) {});
    return a;
  }

  /// [url] is asked for on every start: the signed link lives ten minutes.
  Future<void> toggle(String key, Future<String> Function() url, {String? mime}) async {
    if (playing(key)) return pause();
    if (loading(key)) return;
    final turn = ++_turn;
    _current = key;
    _playing = false;
    _loading = true;
    notifyListeners();
    try {
      final a = _ensure();
      await a.stop();
      final link = await url();
      if (turn != _turn) return;
      await a.play(link, mime: mime, from: position(key));
      if (turn != _turn) return;
      await a.setRate(_speed);
      _playing = true;
    } catch (_) {
      if (turn != _turn) return;
      _current = null;
      showAppNotice('chat_voice_play_failed'.tr, error: true);
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> pause() async {
    ++_turn;
    final was = _playing || _loading;
    _playing = false;
    _loading = false;
    if (!was) return;
    notifyListeners();
    try {
      await _audio?.pause();
    } catch (_) {}
  }

  Future<void> seek(String key, Duration to) async {
    _at[key] = to;
    notifyListeners();
    if (playing(key)) {
      try {
        await _audio?.seek(to);
      } catch (_) {}
    }
  }

  Future<void> cycleSpeed() async {
    _speed = kChatVoiceSpeeds[(kChatVoiceSpeeds.indexOf(_speed) + 1) % kChatVoiceSpeeds.length];
    notifyListeners();
    if (_playing) {
      try {
        await _audio?.setRate(_speed);
      } catch (_) {}
    }
  }
}

/// Play / pause, a bar to drag, the time and the speed.
class ChatVoiceView extends StatelessWidget {
  const ChatVoiceView({
    super.key,
    required this.playing,
    required this.position,
    required this.duration,
    required this.speed,
    required this.ink,
    required this.soft,
    required this.fill,
    required this.on,
    this.loading = false,
    this.onToggle,
    this.onSeek,
    this.onSpeed,
  });

  final bool playing, loading;
  final Duration position, duration;
  final double speed;

  /// The bubble's colours: words, quiet words, a tint of the words, and what stands on [ink].
  final Color ink, soft, fill, on;
  final VoidCallback? onToggle, onSpeed;
  final ValueChanged<Duration>? onSeek;

  @override
  Widget build(BuildContext context) {
    final total = duration.inMilliseconds;
    final at = position.inMilliseconds.clamp(0, math.max(total, 0));
    final rate = appDigits('${speed == speed.roundToDouble() ? speed.round() : speed}×');
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [
        IconButton(
          tooltip: (playing ? 'chat_voice_pause' : 'chat_voice_play').tr,
          constraints: const BoxConstraints.tightFor(width: AppTouch.min, height: AppTouch.min),
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(backgroundColor: ink, disabledBackgroundColor: fill, shape: const CircleBorder()),
          onPressed: onToggle,
          icon: loading || onToggle == null
              ? SizedBox(width: AppIconSize.sm, height: AppIconSize.sm, child: CircularProgressIndicator(strokeWidth: 2, color: onToggle == null ? soft : on))
              : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: on),
        ),
        const SizedBox(width: AppSpace.xxs),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SliderTheme(
              data: SliderThemeData(
                trackHeight: 3,
                activeTrackColor: ink,
                inactiveTrackColor: ink.withValues(alpha: 0.22),
                thumbColor: ink,
                disabledActiveTrackColor: soft,
                disabledInactiveTrackColor: ink.withValues(alpha: 0.18),
                disabledThumbColor: soft,
                overlayColor: ink.withValues(alpha: 0.12),
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6, disabledThumbRadius: 5),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              ),
              child: SizedBox(
                height: AppSpace.xl,
                child: Slider(
                  value: total <= 0 ? 0 : at / total,
                  semanticFormatterCallback: (v) => chatClock(Duration(milliseconds: (v * total).round())),
                  onChanged: onSeek == null || total <= 0 ? null : (v) => onSeek!(Duration(milliseconds: (v * total).round())),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
              child: Text(chatClock(playing || at > 0 ? position : duration), style: appText(11, w: FontWeight.w500, c: soft, h: 1.1)),
            ),
          ]),
        ),
        Semantics(
          button: true,
          label: 'chat_voice_speed'.tr,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            onTap: onSpeed,
            child: SizedBox(
              width: AppSpace.xxl,
              height: AppTouch.min,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.hair),
                  decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Text(rate, maxLines: 1, textScaler: TextScaler.noScaling, style: appText(11.5, w: FontWeight.w700, c: ink)),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// A voice note of a message, on [ChatVoicePlayer]. [url] null: still going out, nothing to play yet.
class ChatVoiceBubble extends StatelessWidget {
  const ChatVoiceBubble({super.key, required this.voiceKey, required this.duration, required this.ink, required this.soft, required this.fill, required this.on, this.url, this.mime});
  final String voiceKey;
  final Duration duration;
  final Color ink, soft, fill, on;
  final Future<String> Function()? url;
  final String? mime;

  @override
  Widget build(BuildContext context) {
    final player = ChatVoicePlayer.instance;
    return ListenableBuilder(
      listenable: player,
      builder: (_, _) => ChatVoiceView(
        playing: player.playing(voiceKey),
        loading: player.loading(voiceKey),
        position: player.position(voiceKey),
        duration: duration,
        speed: player.speed,
        ink: ink,
        soft: soft,
        fill: fill,
        on: on,
        onToggle: url == null ? null : () => player.toggle(voiceKey, url!, mime: mime),
        onSeek: url == null ? null : (to) => player.seek(voiceKey, to),
        onSpeed: url == null ? null : player.cycleSpeed,
      ),
    );
  }
}

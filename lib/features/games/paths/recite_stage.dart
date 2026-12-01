// lib/features/games/paths/recite_stage.dart — stage 2 of a Quran path: recite and check yourself (v5 G7, owner
// decision 6: record, play back beside the reciter, self-check; the app never judges a recitation).
//
//   ReciteStagePage   loads `GET /games/paths/{id}`, sends the self-check → `POST …/stages/2/done {self_check}`
//   ReciteView        plain values. Ayah by ayah: listen to the reciter, recite, then "I got it" / "Needs work".
//                     With a microphone (a phone, a browser that allows it) the learner can record the ayah and
//                     hear the take beside the reciter first; without one (a desktop build, a refused permission,
//                     a failed start) the page is the same without the recorder. After the last ayah: a summary,
//                     then the stars the server answered.
//
// A recording never leaves the device. The text is the server's, drawn by `AyahText`; "Needs work" is a calm amber
// note, never red, and nothing shakes.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show quranFontGate;
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/games_api.dart' show gamesDefiniteAnswer;
import 'package:flutter_education_app/features/games/paths/memorize_stage.dart' show PathAttribution;
import 'package:flutter_education_app/features/games/paths/path_kit.dart';
import 'package:flutter_education_app/features/games/paths/path_player.dart';
import 'package:flutter_education_app/features/games/paths/path_recorder.dart';
import 'package:flutter_education_app/features/games/paths/paths_api.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:uuid/uuid.dart';

class ReciteStagePage extends StatefulWidget {
  const ReciteStagePage({super.key, required this.pathId, this.stage = 2, this.title = '', this.api, this.audio, this.recorder});

  final int pathId, stage;
  final String title;
  final PathsApi? api;
  final GameAudio? audio;

  /// Tests: the microphone. Null = [pathRecorderFactory].
  final PathRecorder? recorder;

  @override
  State<ReciteStagePage> createState() => _ReciteStagePageState();
}

class _ReciteStagePageState extends State<ReciteStagePage> {
  late final PathsApi _api = widget.api ?? PathsApi();
  late final PathPlayer _player = PathPlayer(audio: widget.audio);
  late final PathRecorder? _recorder = widget.recorder ?? pathRecorderFactory();
  PathDetail? _detail;
  String? _error;
  String _clientId = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _player.dispose();
    unawaited(_recorder?.dispose());
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = await _api.detail(widget.pathId);
      if (!mounted) return;
      _player.load(d.ayat, reciter: d.reciterKey);
      setState(() => _detail = d);
    } catch (e) {
      if (mounted) setState(() => _error = pathsErrorText(e));
    }
  }

  Future<StageDoneResult> _submit(List<int> checks) async {
    try {
      final r = await _api.stageDone(widget.pathId, widget.stage, clientId: _clientId, selfCheck: checks);
      // the next send (Try again) is a new attempt: the old id would be answered with this result again
      _clientId = const Uuid().v4();
      return r;
    } catch (e) {
      if (gamesDefiniteAnswer(e)) _clientId = const Uuid().v4();
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _detail;
    return SdArea(
      area: AppArea.games,
      child: BasePage(
        width: AppWidth.reading,
        appBar: ScreenAppBar(title: d?.path.title ?? widget.title),
        child: SafeArea(
          child: d == null
              ? (_error != null
                  ? AppErrorState(message: _error, onRetry: _load)
                  : const Padding(padding: EdgeInsets.all(AppSpace.md), child: AppListSkeleton(items: 4, padding: EdgeInsets.zero)))
              : d.ayat.isEmpty
              ? AppErrorState(key: const ValueKey('v5.path.recite.gone'), message: translate('v5_path_gone'), onRetry: _load)
              : quranFontGate(ReciteView(
                  detail: d,
                  player: _player,
                  recorder: _recorder,
                  onSubmit: _submit,
                  onAgain: () => _clientId = const Uuid().v4(),
                  onClose: () => Navigator.of(context).pop(true),
                )),
        ),
      ),
    );
  }
}

enum _Take { idle, recording, recorded }

class ReciteView extends StatefulWidget {
  const ReciteView({super.key, required this.detail, required this.player, this.recorder, this.onSubmit, this.onClose, this.onAgain, this.voice});

  final PathDetail detail;
  final PathPlayer player;

  /// Null = no microphone: the plain self-check.
  final PathRecorder? recorder;

  /// Sends one 0 / 1 per ayah, in order.
  final Future<StageDoneResult> Function(List<int> selfCheck)? onSubmit;
  final VoidCallback? onClose;

  /// "Try again" after a result: the page starts a new attempt (a new client id).
  final VoidCallback? onAgain;

  /// Plays the learner's own take (tests). Null = a voice of the shared audio.
  final AudioVoice? Function()? voice;

  @override
  State<ReciteView> createState() => _ReciteViewState();
}

class _ReciteViewState extends State<ReciteView> {
  late final List<int?> _checks = List<int?>.filled(widget.detail.ayat.length, null);
  final Map<int, String> _takes = {};
  int _index = 0;
  bool _summary = false;

  /// The open ayah was picked from the summary: its check goes back to the summary.
  bool _revisit = false;
  bool _textHidden = false;
  bool _sending = false;
  StageDoneResult? _result;

  late bool _mic = widget.recorder != null;
  _Take _take = _Take.idle;
  int _seconds = 0;
  Timer? _tick;
  AudioVoice? _mine;
  StreamSubscription<void>? _mineDone;
  bool _minePlaying = false;

  PathPlayer get _p => widget.player;
  List<PathAyah> get _ayat => widget.detail.ayat;

  @override
  void dispose() {
    _tick?.cancel();
    _mineDone?.cancel();
    final v = _mine;
    if (v != null) unawaited(v.stop().then((_) => v.dispose()).catchError((Object _) {}));
    if (_take == _Take.recording) unawaited(widget.recorder?.stop());
    super.dispose();
  }

  Future<void> _stopMine() async {
    if (!_minePlaying) return;
    setState(() => _minePlaying = false);
    try {
      await _mine?.stop();
    } catch (_) {}
  }

  Future<void> _listen() async {
    await _stopMine();
    if (_p.playing) return _p.pause();
    await _p.playOne(_index);
  }

  Future<void> _record() async {
    final r = widget.recorder;
    if (r == null) return;
    await _p.pause();
    await _stopMine();
    final ok = await r.start('v5_recite_$_index');
    if (!mounted) return;
    if (!ok) {
      // no microphone after all: the page goes on as a plain self-check
      setState(() => _mic = false);
      showAppNotice(translate('v5_path_mic_off'));
      return;
    }
    _tick?.cancel();
    setState(() {
      _take = _Take.recording;
      _seconds = 0;
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _take == _Take.recording) setState(() => _seconds++);
    });
  }

  Future<void> _stopRecording() async {
    _tick?.cancel();
    final path = await widget.recorder?.stop();
    if (!mounted) return;
    setState(() {
      if (path != null) _takes[_index] = path;
      _take = path != null ? _Take.recorded : _Take.idle;
    });
  }

  Future<void> _playMine() async {
    final path = _takes[_index];
    if (path == null) return;
    if (_minePlaying) return _stopMine();
    await _p.pause();
    final v = _mine ??= (widget.voice ?? GameAudio.instance.voiceFactory)();
    if (v == null) return;
    _mineDone ??= v.completed.listen((_) {
      if (mounted) setState(() => _minePlaying = false);
    });
    setState(() => _minePlaying = true);
    try {
      await v.play(kIsWeb ? AudioRef.url(path) : AudioRef.file(path));
    } catch (_) {
      if (mounted) setState(() => _minePlaying = false);
    }
  }

  Future<void> _quiet() async {
    if (_take == _Take.recording) await _stopRecording();
    await _stopMine();
    await _p.pause();
  }

  Future<void> _check(int v) async {
    await _quiet();
    if (!mounted) return;
    setState(() {
      _checks[_index] = v;
      if (_revisit) {
        _revisit = false;
        _summary = true;
      } else if (_index + 1 < _ayat.length) {
        _go(_index + 1);
      } else {
        _summary = true;
      }
    });
  }

  void _go(int i) {
    _index = i;
    _summary = false;
    _take = _takes.containsKey(i) ? _Take.recorded : _Take.idle;
  }

  Future<void> _back() async {
    await _quiet();
    if (mounted && _index > 0) setState(() => _go(_index - 1));
  }

  Future<void> _send() async {
    final send = widget.onSubmit;
    if (send == null || _sending) return;
    setState(() => _sending = true);
    try {
      final r = await send([for (final c in _checks) c ?? 0]);
      if (mounted) setState(() => _result = r);
    } catch (e) {
      if (mounted) showAppNotice(pathsErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _again() {
    widget.onAgain?.call();
    setState(() {
      _checks.fillRange(0, _checks.length, null);
      _result = null;
      _revisit = false;
      _go(0);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_ayat.isEmpty) {
      // nothing to recite (the passage was emptied on the server): never index an empty list
      return AppErrorState(key: const ValueKey('v5.path.recite.gone'), message: translate('v5_path_gone'));
    }
    final r = _result;
    final Widget body;
    if (r != null) {
      body = _ResultCard(result: r, onClose: widget.onClose, onAgain: _again);
    } else if (_summary) {
      body = _SummaryCard(
        ayat: _ayat,
        checks: _checks,
        sending: _sending,
        onSend: _send,
        onRevisit: (i) => setState(() {
          _go(i);
          _revisit = true;
        }),
      );
    } else {
      body = ListenableBuilder(listenable: _p, builder: (context, _) => _step(context));
    }
    return LayoutBuilder(builder: (context, box) {
      // one calm column, centred on a wide window
      final side = (box.maxWidth - AppWidth.form.inside(box.maxWidth)) / 2;
      return ListView(
        padding: EdgeInsets.fromLTRB(side, AppSpace.sm, side, AppSpace.xl),
        children: [body, const SizedBox(height: AppSpace.md), PathAttribution(detail: widget.detail)],
      );
    });
  }

  Widget _step(BuildContext context) {
    final c = context.colors;
    final d = widget.detail;
    final a = _ayat[_index];
    final wide = MediaQuery.sizeOf(context).width >= 600;
    final hasAudio = _p.hasAudioAt(_index);
    final listening = _p.playing && _p.current == _index;
    final warning = appKitTone(context, AppTone.warning);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _Steps(checks: _checks, index: _index),
      const SizedBox(height: AppSpace.xs),
      Row(children: [
        Expanded(
          child: Text(
            translate('v5_path_ayah_of').replaceAll('{n}', appDigits('${_index + 1}')).replaceAll('{m}', appDigits('${_ayat.length}')),
            style: AppType.label(context).copyWith(color: c.textMedium),
          ),
        ),
        if (_index > 0)
          AppButton.ghost(
            key: const ValueKey('v5.path.recite.back'),
            label: translate('v5_path_prev'),
            size: AppButtonSize.sm,
            onPressed: _back,
          ),
      ]),
      const SizedBox(height: AppSpace.xs),
      MushafFrame(
        title: d.path.title,
        caption: translate('v5_path_ayah_n').replaceAll('{n}', appDigits('${a.ayah}')),
        trailing: AppIconButton(
          key: const ValueKey('v5.path.recite.eye'),
          icon: _textHidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
          tooltip: translate(_textHidden ? 'v5_path_show_text' : 'v5_path_hide_text'),
          onPressed: () => setState(() => _textHidden = !_textHidden),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          // the surah's opening, above its first ayah only; never hidden, never part of the self-check
          if (_index == 0 && d.basmala != null) BasmalaHeader(text: d.basmala!, size: wide ? 26 : 22),
          Semantics(
          container: true,
          label: _textHidden
              ? '${translate('v5_path_ayah_n').replaceAll('{n}', '${a.ayah}')}, ${translate('v5_path_hidden_words')}'
              : '${translate('v5_path_ayah_n').replaceAll('{n}', '${a.ayah}')}. ${a.text}',
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
            child: AyahText(
              key: ValueKey('v5.path.recite.ayah.$_index'),
              ayah: a,
              size: wide ? 26 : 22,
              hide: _textHidden ? kHideAll : 0,
            ),
          ),
          ),
        ]),
      ),
      const SizedBox(height: AppSpace.md),
      Text(translate(_mic ? 'v5_path_recite_hint_mic' : 'v5_path_recite_hint'),
          key: const ValueKey('v5.path.recite.hint'),
          textAlign: TextAlign.center,
          style: AppType.body(context).copyWith(color: c.textMedium)),
      const SizedBox(height: AppSpace.sm),
      if (hasAudio)
        AppButton.tonal(
          key: const ValueKey('v5.path.recite.listen'),
          label: translate(listening ? 'v5_path_pause' : 'v5_path_listen_reciter'),
          icon: listening ? Icons.pause_rounded : Icons.volume_up_rounded,
          expand: true,
          onPressed: _take == _Take.recording ? null : _listen,
        ),
      if (_mic) ...[
        const SizedBox(height: AppSpace.xs),
        if (_take == _Take.recording)
          Container(
            key: const ValueKey('v5.path.recite.recording'),
            decoration: BoxDecoration(color: warning.tint, borderRadius: AppRadius.controlAll),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            child: Row(children: [
              Icon(Icons.fiber_manual_record_rounded, size: AppIconSize.sm, color: warning.ink),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    '${translate('v5_path_recording')} ${appDigits('${_seconds ~/ 60}:${(_seconds % 60).toString().padLeft(2, '0')}')}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.label(context).copyWith(color: warning.ink),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              AppButton.secondary(
                key: const ValueKey('v5.path.recite.stop'),
                label: translate('v5_path_stop'),
                icon: Icons.stop_rounded,
                size: AppButtonSize.sm,
                onPressed: _stopRecording,
              ),
            ]),
          )
        else if (_take == _Take.recorded) ...[
          AppButton.tonal(
            key: const ValueKey('v5.path.recite.mine'),
            label: translate(_minePlaying ? 'v5_path_stop' : 'v5_path_play_mine'),
            icon: _minePlaying ? Icons.stop_rounded : Icons.play_arrow_rounded,
            expand: true,
            onPressed: _playMine,
          ),
          const SizedBox(height: AppSpace.xxs),
          AppButton.ghost(
            key: const ValueKey('v5.path.recite.retake'),
            label: translate('v5_path_record_again'),
            icon: Icons.mic_rounded,
            size: AppButtonSize.sm,
            onPressed: _record,
          ),
        ] else
          AppButton.secondary(
            key: const ValueKey('v5.path.recite.record'),
            label: translate('v5_path_record'),
            icon: Icons.mic_rounded,
            expand: true,
            onPressed: _record,
          ),
      ],
      const SizedBox(height: AppSpace.lg),
      Text(translate('v5_path_check_q'), textAlign: TextAlign.center, style: AppType.section(context)),
      const SizedBox(height: AppSpace.sm),
      _Pair(
        wide: wide,
        first: AppButton.secondary(
          key: const ValueKey('v5.path.recite.needs'),
          label: translate('v5_path_needs_work'),
          icon: Icons.refresh_rounded,
          expand: true,
          onPressed: () => _check(0),
        ),
        second: AppButton.primary(
          key: const ValueKey('v5.path.recite.got'),
          label: translate('v5_path_got_it'),
          icon: Icons.check_rounded,
          expand: true,
          onPressed: () => _check(1),
        ),
      ),
    ]);
  }
}

/// Two actions: side by side on a wide window, stacked (the main one first) on a phone.
class _Pair extends StatelessWidget {
  const _Pair({required this.wide, required this.first, required this.second});
  final bool wide;
  final Widget first, second;

  @override
  Widget build(BuildContext context) => wide
      ? Row(children: [Expanded(child: first), const SizedBox(width: AppSpace.sm), Expanded(child: second)])
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          second,
          const SizedBox(height: AppSpace.xs),
          first,
        ]);
}

/// One bar per ayah: checked (got it · needs work), the open one, the ones to come.
class _Steps extends StatelessWidget {
  const _Steps({required this.checks, required this.index});
  final List<int?> checks;
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brand = appKitTone(context, AppTone.brand);
    final ok = appKitTone(context, AppTone.success);
    final warn = appKitTone(context, AppTone.warning);
    return ExcludeSemantics(
      child: Row(children: [
        for (var i = 0; i < checks.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.xxs),
          Expanded(
            child: Container(
              height: i == index ? AppSpace.xs : AppSpace.xxs,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                color: i == index
                    ? brand.color
                    : switch (checks[i]) { 1 => ok.color, 0 => warn.color, _ => c.divider },
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.ayat, required this.checks, required this.sending, this.onSend, this.onRevisit});

  final List<PathAyah> ayat;
  final List<int?> checks;
  final bool sending;
  final VoidCallback? onSend;
  final ValueChanged<int>? onRevisit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final got = checks.where((v) => v == 1).length;
    final weak = [for (var i = 0; i < checks.length; i++) if (checks[i] != 1) i];
    return AppCard(
      key: const ValueKey('v5.path.recite.summary'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Center(
          child: AppProgressRing(
            value: checks.isEmpty ? 0 : got / checks.length,
            size: AppDashSize.ring,
            tone: appKitTone(context, AppTone.brand),
            label: ltrCount(appDigits('$got / ${checks.length}')),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(translate('v5_path_summary_title'), textAlign: TextAlign.center, style: AppType.section(context)),
        const SizedBox(height: AppSpace.xxs),
        Text(
          translate(weak.isEmpty ? 'v5_path_summary_all' : 'v5_path_summary_some'),
          textAlign: TextAlign.center,
          style: AppType.body(context).copyWith(color: c.textMedium),
        ),
        if (weak.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          Wrap(alignment: WrapAlignment.center, spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final i in weak)
              AppButton.tonal(
                key: ValueKey('v5.path.recite.revisit.$i'),
                label: translate('v5_path_ayah_n').replaceAll('{n}', appDigits('${ayat[i].ayah}')),
                size: AppButtonSize.sm,
                onPressed: onRevisit == null ? null : () => onRevisit!(i),
              ),
          ]),
        ],
        const SizedBox(height: AppSpace.md),
        AppButton.primary(
          key: const ValueKey('v5.path.recite.send'),
          label: translate('v5_path_finish'),
          icon: Icons.check_rounded,
          expand: true,
          busy: sending,
          onPressed: onSend,
        ),
      ]),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, this.onClose, this.onAgain});
  final StageDoneResult result;
  final VoidCallback? onClose, onAgain;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = result;
    final due = r.reviewDueAt;
    return AppCard(
      key: const ValueKey('v5.path.recite.result'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(
          label: translate('v5_path_stars_of').replaceAll('{n}', '${r.stageStars}').replaceAll('{m}', '3'),
          child: Center(child: PathStars(stars: r.stageStars, size: AppIconSize.hero)),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(translate(r.passed ? 'v5_path_result_pass' : 'v5_path_result_retry'),
            textAlign: TextAlign.center, style: AppType.section(context)),
        const SizedBox(height: AppSpace.xxs),
        Text(
          translate(r.passed ? (r.done ? 'v5_path_result_done_hint' : 'v5_path_result_pass_hint') : 'v5_path_result_retry_hint'),
          textAlign: TextAlign.center,
          style: AppType.body(context).copyWith(color: c.textMedium),
        ),
        if (r.done && due != null) ...[
          const SizedBox(height: AppSpace.xs),
          Text(translate('v5_path_next_review').replaceAll('{d}', AppTime.date(due)),
              textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
        const SizedBox(height: AppSpace.md),
        AppButton.primary(
          key: const ValueKey('v5.path.recite.close'),
          label: translate('v5_path_back_to_path'),
          expand: true,
          onPressed: onClose,
        ),
        if (!r.passed) ...[
          const SizedBox(height: AppSpace.xs),
          AppButton.ghost(label: translate('v5_path_try_again'), icon: Icons.refresh_rounded, onPressed: onAgain),
        ],
      ]),
    );
  }
}

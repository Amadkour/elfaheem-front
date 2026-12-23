// lib/features/games/paths/memorize_stage.dart — stage 1 of a Quran path: listen and memorise (v5 G7).
//
//   MemorizeStagePage   loads `GET /games/paths/{id}`, then "I've memorised it" → `POST …/stages/1/done`
//   MemorizeView        plain values + a [PathPlayer]: the passage on a mushaf page (read-only, the Quran role,
//                       right to left, each ayah closed by its numbered mark), the ayah being recited on a soft
//                       wash, a tap on an ayah plays it, and a bar with play / pause, the ayah before / after,
//                       repeat (1 · 3 · 5 · ∞), speed (0.75 · 1 · 1.25) and the hide-words test. The Quran section's
//                       daily session (quran/memo/quran_today_session.dart) leads it step by step: [MemorizeView.hide]
//
// HARD RULE: the text is the server's. It is drawn by `AyahText` and by nothing else; hiding a word only makes its
// ink transparent (the string and its layout stay). No red, no shake, no burst on this page.
library;


import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/share/external_link.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show quranFontGate;
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/games_api.dart' show gamesDefiniteAnswer;
import 'package:flutter_education_app/features/games/paths/path_kit.dart';
import 'package:flutter_education_app/features/games/paths/path_player.dart';
import 'package:flutter_education_app/features/games/paths/paths_api.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:uuid/uuid.dart';

/// "Text: Tanzil.net · Reciter: …": the source the text's licence asks to be named, as a link.
class PathAttribution extends StatelessWidget {
  const PathAttribution({super.key, required this.detail});
  final PathDetail detail;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = detail;
    if (d.attributionText.isEmpty && d.reciterName.isEmpty) return const SizedBox.shrink();
    final style = AppType.meta(context).copyWith(color: c.textMedium);
    final uri = Uri.tryParse(d.attributionUrl);
    final link = uri != null && uri.hasScheme;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (d.attributionText.isNotEmpty)
        Semantics(
          link: link,
          child: InkWell(
            key: const ValueKey('v5.path.attribution'),
            borderRadius: AppRadius.chipAll,
            onTap: link ? () => openExternalLink(d.attributionUrl) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Center(
                widthFactor: 1,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                  child: Text(
                    translate('v5_path_text_source').replaceAll('{s}', d.attributionText),
                    textAlign: TextAlign.center,
                    style: link ? style.copyWith(decoration: TextDecoration.underline, decorationColor: c.textLight) : style,
                  ),
                ),
              ),
            ),
          ),
        ),
      if (d.reciterName.isNotEmpty)
        Text(translate('v5_path_reciter').replaceAll('{s}', d.reciterName), textAlign: TextAlign.center, style: style),
    ]);
  }
}

class MemorizeStagePage extends StatefulWidget {
  const MemorizeStagePage({super.key, required this.pathId, this.stage = 1, this.title = '', this.api, this.audio});

  final int pathId, stage;
  final String title;
  final PathsApi? api;
  final GameAudio? audio;

  @override
  State<MemorizeStagePage> createState() => _MemorizeStagePageState();
}

class _MemorizeStagePageState extends State<MemorizeStagePage> {
  late final PathsApi _api = widget.api ?? PathsApi();
  late final PathPlayer _player = PathPlayer(audio: widget.audio);
  PathDetail? _detail;
  String? _error;
  bool _saving = false;
  String _clientId = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _player.dispose();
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

  Future<void> _done() async {
    if (_saving) return;
    setState(() => _saving = true);
    await _player.pause();
    try {
      await _api.stageDone(widget.pathId, widget.stage, clientId: _clientId);
      if (!mounted) return;
      showAppNotice(translate('v5_path_memorized_ok'));
      Navigator.of(context).pop(true);
    } catch (e) {
      // a settled refusal ends this try; a lost connection keeps the id, so the retry is the same one
      if (gamesDefiniteAnswer(e)) _clientId = const Uuid().v4();
      if (!mounted) return;
      setState(() => _saving = false);
      showAppNotice(pathsErrorText(e), error: true);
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
              : quranFontGate(MemorizeView(detail: d, player: _player, saving: _saving, onDone: _done)),
        ),
      ),
    );
  }
}

class MemorizeView extends StatefulWidget {
  const MemorizeView({
    super.key,
    required this.detail,
    required this.player,
    this.onDone,
    this.saving = false,
    this.canDownload,
    this.hero,
    this.lead,
    this.hide,
    this.hideOf,
    this.transport = true,
    this.shown = const {},
    this.onAyah,
    this.ayahHint,
    this.doneLabel,
    this.doneIcon = Icons.check_rounded,
    this.after = const [],
  });

  /// The page's hero, and the card that rides up over it in place of the hint line (both or neither).
  final Widget? hero, lead;

  /// How many words are hidden when the page decides it (0..[kHideAll]); the bar then has no hide button. Null = the
  /// learner steps through it with that button.
  final int? hide;

  /// How much of ayah i is hidden, when the page decides it per ayah (wins over [hide] and [shown]).
  final int Function(int index)? hideOf;

  /// False = the page plays the recitation itself: no player bar, and a tap on an ayah does not play it.
  final bool transport;

  /// The ayat (by index) shown in full in spite of [hide].
  final Set<int> shown;

  /// What a tap on an ayah does instead of playing it, and how a screen reader names that.
  final ValueChanged<int>? onAyah;
  final String? ayahHint;

  /// The words and the icon of the button that calls [onDone] (null: "I've memorised it"), and what follows it.
  final String? doneLabel;
  final IconData doneIcon;
  final List<Widget> after;

  final PathDetail detail;
  final PathPlayer player;
  final VoidCallback? onDone;
  final bool saving;

  /// The offline download button. Null = where files can be kept (not in the browser).
  final bool? canDownload;

  @override
  State<MemorizeView> createState() => _MemorizeViewState();
}

enum _Offline { idle, busy, saved }

class _MemorizeViewState extends State<MemorizeView> {
  int _ownHide = 0;
  int get _hide => widget.hide ?? _ownHide;
  _Offline _offline = _Offline.idle;
  final Map<int, GlobalKey> _keys = {};
  int? _shown;

  PathPlayer get _p => widget.player;

  @override
  void initState() {
    super.initState();
    _p.addListener(_follow);
    _checkOffline();
  }

  @override
  void didUpdateWidget(MemorizeView old) {
    super.didUpdateWidget(old);
    if (old.player != widget.player) {
      old.player.removeListener(_follow);
      _p.addListener(_follow);
    }
  }

  @override
  void dispose() {
    _p.removeListener(_follow);
    super.dispose();
  }

  bool get _canDownload => (widget.canDownload ?? !kIsWeb) && _p.hasAudio;

  /// Already on the device? (every file of the passage)
  Future<void> _checkOffline() async {
    if (!_canDownload) return;
    try {
      for (final s in _p.segments) {
        if (await _p.audio.cache.cached(s.reciter ?? widget.detail.reciterKey ?? 'default', s.url) == null) return;
      }
      if (mounted) setState(() => _offline = _Offline.saved);
    } catch (_) {}
  }

  Future<void> _download() async {
    if (_offline != _Offline.idle) return;
    setState(() => _offline = _Offline.busy);
    final segs = _p.segments;
    final who = widget.detail.reciterKey;
    await _p.audio.prefetch(segs, reciter: who);
    var all = true;
    for (final s in segs) {
      if (await _p.audio.cache.cached(s.reciter ?? who ?? 'default', s.url) == null) all = false;
    }
    if (!mounted) return;
    setState(() => _offline = all ? _Offline.saved : _Offline.idle);
    showAppNotice(translate(all ? 'v5_path_offline_ok' : 'v5_path_offline_failed'), error: !all);
  }

  /// Keeps the ayah being recited on screen.
  void _follow() {
    final i = _p.current;
    if (i == _shown || !_p.playing) return;
    _shown = i;
    final ctx = _keys[i]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx, alignment: 0.3, duration: AppMotion.of(context).slow, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = widget.detail;
    return ListenableBuilder(
      listenable: _p,
      builder: (context, _) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 600;
        final size = wide ? 26.0 : 22.0;
        // the page's reading column, centred on a wide window (the bar's controls line up with it)
        final side = (box.maxWidth - AppWidth.reading.inside(box.maxWidth)) / 2;
        final hero = widget.hero;
        final children = [
                widget.lead ??
                    Text(translate('v5_path_memorize_hint'),
                        textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
                const SizedBox(height: AppSpace.sm),
                MushafFrame(
                  title: d.path.title,
                  caption: ayatCountText(d.ayat.length),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                    if (d.basmala != null) BasmalaHeader(text: d.basmala!, size: size),
                    for (final (i, a) in d.ayat.indexed)
                      _AyahRow(
                        key: _keys[i] ??= GlobalKey(debugLabel: 'ayah $i'),
                        index: i,
                        ayah: a,
                        size: size,
                        hide: widget.hideOf?.call(i) ?? (widget.shown.contains(i) ? 0 : _hide),
                        active: _p.current == i,
                        playing: _p.playing && _p.current == i,
                        hint: widget.ayahHint,
                        onTap: widget.onAyah != null
                            ? () => widget.onAyah!(i)
                            : (widget.transport && _p.hasAudioAt(i) ? () => _p.play(i) : null),
                      ),
                  ]),
                ),
                const SizedBox(height: AppSpace.md),
                if (_canDownload) ...[
                  AppButton.ghost(
                    key: const ValueKey('v5.path.offline'),
                    label: translate(_offline == _Offline.saved ? 'v5_path_offline_saved' : 'v5_path_offline'),
                    icon: _offline == _Offline.saved ? Icons.download_done_rounded : Icons.download_rounded,
                    busy: _offline == _Offline.busy,
                    onPressed: _offline == _Offline.saved ? null : _download,
                  ),
                  const SizedBox(height: AppSpace.xs),
                ],
                AppButton.primary(
                  key: const ValueKey('v5.path.memorized'),
                  label: widget.doneLabel ?? translate('v5_path_memorized'),
                  icon: widget.doneIcon == Icons.arrow_forward_rounded ? null : widget.doneIcon,
                  trailingIcon: widget.doneIcon == Icons.arrow_forward_rounded ? widget.doneIcon : null,
                  expand: true,
                  busy: widget.saving,
                  onPressed: widget.onDone,
                ),
                ...widget.after,
                const SizedBox(height: AppSpace.sm),
                PathAttribution(detail: d),
        ];
        return Column(children: [
          Expanded(
            child: hero == null
                ? ListView(padding: EdgeInsets.fromLTRB(side, AppSpace.sm, side, AppSpace.lg), children: children)
                : ListView(padding: const EdgeInsets.only(bottom: AppSpace.lg), children: [
                    AppHeroOverlap(
                      hero: hero,
                      body: Padding(
                        padding: EdgeInsets.symmetric(horizontal: side),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children),
                      ),
                    ),
                  ]),
          ),
          if (widget.transport)
            _PlayerBar(
              player: _p,
              wide: wide,
              side: side,
              hide: _hide,
              onHide: widget.hide != null ? null : () => setState(() => _ownHide = (_ownHide + 1) % (kHideLevels + 1)),
            ),
        ]);
      }),
    );
  }
}

class _AyahRow extends StatelessWidget {
  const _AyahRow({
    super.key,
    required this.index,
    required this.ayah,
    required this.size,
    required this.hide,
    required this.active,
    required this.playing,
    this.onTap,
    this.hint,
  });

  final int index;
  final PathAyah ayah;
  final double size;
  final int hide;
  final bool active, playing;
  final VoidCallback? onTap;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brand = appKitTone(context, AppTone.brand);
    final number = translate('v5_path_ayah_n').replaceAll('{n}', '${ayah.ayah}');
    return Semantics(
      container: true,
      button: onTap != null,
      selected: active,
      // a screen reader reads the ayah itself; with words hidden it only names the ayah
      label: hide > 0 ? '$number, ${translate('v5_path_hidden_words')}' : '$number. ${ayah.text}',
      hint: onTap != null ? (hint ?? translate('v5_path_tap_listen')) : null,
      onTap: onTap,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
        child: Material(
          color: c.cardBg.withValues(alpha: 0),
          child: InkWell(
            onTap: onTap,
            borderRadius: AppRadius.cardAll,
            child: AnimatedContainer(
              key: ValueKey('v5.path.ayah.row.$index'),
              duration: AppMotion.of(context).base,
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
              decoration: BoxDecoration(
                color: active ? brand.tint : brand.tint.withValues(alpha: 0),
                borderRadius: AppRadius.cardAll,
                border: Border.all(
                  color: playing ? brand.color : brand.color.withValues(alpha: 0),
                  width: AppBorder.hairline,
                ),
              ),
              child: AyahText(key: ValueKey('v5.path.ayah.$index'), ayah: ayah, size: size, hide: hide),
            ),
          ),
        ),
      ),
    );
  }
}

String _speedText(double v) => '${appDigits(v == v.roundToDouble() ? '${v.round()}' : '$v')}×';

class _PlayerBar extends StatelessWidget {
  const _PlayerBar({required this.player, required this.wide, required this.side, required this.hide, required this.onHide});

  final PathPlayer player;
  final bool wide;

  /// The page's side margin.
  final double side;
  final int hide;

  /// Null = the page hides the words itself: no button.
  final VoidCallback? onHide;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = player;
    final has = p.hasAudio;
    final repeatValue = p.repeat == PathPlayer.loopForever ? '∞' : '${appDigits('${p.repeat}')}×';
    final pills = [
      PathCyclePill(
        key: const ValueKey('v5.path.repeat'),
        label: translate('v5_path_repeat'),
        value: repeatValue,
        icon: Icons.repeat_rounded,
        active: p.repeat != 1,
        onTap: has ? () => p.setRepeat(PathPlayer.repeats[(PathPlayer.repeats.indexOf(p.repeat) + 1) % PathPlayer.repeats.length]) : null,
      ),
      PathCyclePill(
        key: const ValueKey('v5.path.speed'),
        label: translate('v5_path_speed'),
        value: _speedText(p.speed),
        icon: Icons.speed_rounded,
        active: p.speed != 1,
        onTap: has
            ? () => p.setSpeed(GameAudio.recitationSpeeds[(GameAudio.recitationSpeeds.indexOf(p.speed) + 1) % GameAudio.recitationSpeeds.length])
            : null,
      ),
      if (onHide != null)
        PathCyclePill(
        key: const ValueKey('v5.path.hide'),
        label: translate('v5_path_hide'),
        value: translate('v5_path_hide_$hide'),
        icon: hide == 0 ? Icons.visibility_rounded : Icons.visibility_off_rounded,
        active: hide != 0,
        onTap: onHide,
      ),
    ];
    final brand = appKitTone(context, AppTone.brand);
    // media transport: LTR in every language, icons unmirrored, D-2861
    final transport = Directionality(textDirection: TextDirection.ltr, child: Row(mainAxisSize: MainAxisSize.min, children: [
      AppIconButton(
        key: const ValueKey('v5.path.prev'),
        icon: Icons.skip_previous_rounded,
        tooltip: translate('v5_path_prev'),
        onPressed: has ? () => p.step(-1) : null,
      ),
      const SizedBox(width: AppSpace.xs),
      Semantics(
        button: true,
        enabled: has,
        label: translate(p.playing ? 'v5_path_pause' : 'v5_path_play'),
        excludeSemantics: true,
        onTap: has ? p.toggle : null,
        child: Material(
          key: const ValueKey('v5.path.play'),
          color: has ? brand.color : c.inputBg,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: has ? p.toggle : null,
            child: SizedBox(
              width: AppTouch.primary,
              height: AppTouch.primary,
              child: Icon(p.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: AppIconSize.xl, color: has ? c.onHero : c.textLight),
            ),
          ),
        ),
      ),
      const SizedBox(width: AppSpace.xs),
      AppIconButton(
        key: const ValueKey('v5.path.next'),
        icon: Icons.skip_next_rounded,
        tooltip: translate('v5_path_next_ayah'),
        onPressed: has ? () => p.step(1) : null,
      ),
    ]));
    final controls = transport;
    return Container(
      decoration: BoxDecoration(color: c.cardBg, border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
      padding: EdgeInsets.fromLTRB(side, AppSpace.xs, side, AppSpace.xs),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (!has)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: Text(translate('v5_path_no_audio'), textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textMedium)),
          ),
        if (wide)
          Row(children: [
            controls,
            const SizedBox(width: AppSpace.lg),
            for (final (i, w) in pills.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.xs), Expanded(child: w)],
          ])
        else ...[
          Row(children: [
            for (final (i, w) in pills.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.xs), Expanded(child: w)],
          ]),
          const SizedBox(height: AppSpace.xs),
          controls,
        ],
      ]),
    );
  }
}

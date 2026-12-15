// lib/features/games/learner/hub_mix_page.dart — the mix of a hub (Hubs U2): several short rounds of different games in a row,
// a step between two of them, one summary at the end. Server: POST /games/hubs/{hub}/mix (../back docs/hubs/api_games.md §2).
//
//   HubMixPage         draws the mix, plays its rounds (each on its own GameSession, drawn by its template) and sends every
//                      finished round at once to ITS game with ITS draw (V4PlaySubmission.of; a lost answer goes to the
//                      outbox, or waits for Retry on the summary). The finished rounds are never lost: a round that cannot be
//                      read, that crashes or that the learner leaves is passed over, and "Play more" that fails keeps the
//                      summary
//   HubMixStepView     plain values: between two rounds (the last result, the next game; start, skip, stop)
//   HubMixSummaryView  plain values: the result card over every finished round ([HubMixRounds] inside) and what was missed
//
// Back: in a round the shell asks, then the round is dropped and the step shows; on the step it opens the summary; on the
// summary it leaves. The Games home reloads once, when the page closes (GamesBus).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart' show keptOnDeviceText;
import 'package:flutter_education_app/core/offline/sync/outbox.dart' show SyncKinds;
import 'package:flutter_education_app/core/offline/sync/sync_engine.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';
import 'package:flutter_education_app/features/games/game_play_page.dart';
import 'package:flutter_education_app/features/games/games_api.dart';
import 'package:flutter_education_app/features/games/games_models.dart';
import 'package:flutter_education_app/features/games/shell/game_shell.dart';
import 'package:flutter_education_app/features/games/templates/register_all.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter.dart' show shooterGunEarned;
import 'package:flutter_education_app/features/hubs/games_hub.dart';
import 'package:flutter_education_app/features/learn_kit/learn_grading.dart' show learnStars;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// `open`: not played yet · `done` · `skipped` by the learner · `failed`: this app could not play it.
enum HubRoundState { open, done, skipped, failed }

class _Round {
  _Round(this.draw);

  final V4Draw draw;
  HubRoundState state = HubRoundState.open;

  /// The session that finished (a template may play on its own one) and its play.
  GameSession? played;
  V4PlaySubmission? sub;

  int get score => sub?.result?.score ?? sub?.score ?? 0;
  int get max => sub?.result?.maxScore ?? sub?.shownMax ?? 0;
  HubRoundRow get row => (template: draw.template, state: state == HubRoundState.open ? HubRoundState.skipped : state, score: score, max: max);
}

/// A round as the step and the summary draw it.
typedef HubRoundRow = ({String template, HubRoundState state, int score, int max});

String hubTemplateName(String key) {
  final tp = kGameTemplates[key];
  return tp == null || tp.nameAr == tp.key ? 'hub_mix_a_game'.tr : t(tp.nameAr, tp.nameEn);
}

IconData hubTemplateIcon(String key) => kGameTemplates[key]?.icon ?? Icons.extension_rounded;

class HubMixPage extends StatefulWidget {
  const HubMixPage({super.key, required this.hub, required this.title, this.level, this.rounds, this.api, this.v4, this.games});

  /// `culture` | `nahw` | `quran`, and its name.
  final String hub, title;

  /// Null = the level the learner's skill suggests.
  final String? level;

  /// Null = the server's own number.
  final int? rounds;

  /// Tests.
  final GamesHubApi? api;
  final GamesV4Api? v4;
  final GamesApi? games;

  @override
  State<HubMixPage> createState() => _HubMixPageState();
}

class _HubMixPageState extends State<HubMixPage> {
  late final GamesHubApi _api = widget.api ?? GamesHubApi();
  late final GamesV4Api _v4 = widget.v4 ?? GamesV4Api();
  late final GamesApi _games = widget.games ?? GamesApi();

  List<_Round> _rounds = const [];
  bool _loading = true, _over = false;
  String? _error, _errorCode;

  /// The round on screen, or the one the step offers.
  int _at = 0;
  GameSession? _session;
  final List<GameSession> _old = [];
  int? _ghostId;

  /// Grows with every start, so a late answer of a round already left changes nothing.
  int _turn = 0;
  final Stopwatch _clock = Stopwatch();
  final Set<String> _sending = {};
  bool _saved = false;

  bool get _off => gamesHubMixOff();

  /// The round before the one the step offers (null: nothing was played yet).
  _Round? get _last => _rounds.take(_at).where((r) => r.state != HubRoundState.open).lastOrNull;
  bool get _onStep => !_loading && !_off && _error == null && !_over && _session == null && _last != null;

  @override
  void initState() {
    super.initState();
    registerGameTemplates();
    GamesBus.wireSync();
    SyncEngine.instance.listen(SyncKinds.gamePlay, _onSync);
    if (!_off) _load();
  }

  @override
  void dispose() {
    _session?.dispose();
    _dropOld();
    GameAudio.instance.stopMusic();
    SyncEngine.instance.unlisten(SyncKinds.gamePlay, _onSync);
    // the home behind this page reads its counts again, once, when the tree is free
    if (_saved) scheduleMicrotask(() => GamesBus.revision.value++);
    super.dispose();
  }

  void _dropOld() {
    for (final s in _old) {
      s.dispose();
    }
    _old.clear();
  }

  void _onSync(SyncResult r) {
    for (final x in _rounds) {
      if (x.sub?.clientId == r.id && mounted) setState(() => x.sub!.settle(r));
    }
  }

  // ---- the mix ----

  Future<void> _load() async {
    final more = _rounds.isNotEmpty;
    setState(() {
      _loading = true;
      _error = _errorCode = null;
    });
    try {
      final m = await _api.mix(widget.hub, level: widget.level, rounds: widget.rounds, ladder: !gamesAdaptiveOff());
      if (!mounted) return;
      _dropOld();
      _rounds = [for (final d in m.rounds) _Round(d)];
      _at = 0;
      _loading = _over = false;
      _open(0);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!more) {
          _error = gamesErrorText(e);
          _errorCode = ApiException.from(e).code;
        }
      });
      // "Play more" failed: the summary stays
      if (more) showAppNotice(gamesErrorText(e), error: true);
    }
  }

  /// The first round from [i] that is left and that this app has a template for; -1 = none.
  int _playable(int i) {
    for (var k = i; k < _rounds.length; k++) {
      final r = _rounds[k];
      if (r.state != HubRoundState.open) continue;
      if (kGameTemplates.containsKey(r.draw.template)) return k;
      r.state = HubRoundState.failed;
    }
    return -1;
  }

  /// Starts round [i], or the first one after it that works.
  Future<void> _open(int i) async {
    final turn = ++_turn;
    _retire();
    for (var k = _playable(i); k >= 0; k = _playable(k)) {
      final r = _rounds[k];
      final s = GameSession.fromDraw(r.draw.raw, onFinished: (s) => _finished(r, s));
      if (s == null) {
        r.state = HubRoundState.failed;
        continue;
      }
      _ghostId = null;
      if (r.draw.template == 'ghost_duel') {
        // a recorded opponent, or the training partner when there is none
        try {
          final g = await _v4.ghost(r.draw.gameId).timeout(const Duration(seconds: 4));
          s.ghost = g?.toDuel();
          _ghostId = g?.id;
        } catch (_) {}
        if (!mounted || turn != _turn) return s.dispose();
      }
      s.onExit = _leaveRound;
      setState(() {
        _at = k;
        _session = s;
      });
      _clock
        ..reset()
        ..start();
      s.start();
      playGameMusic(s);
      return;
    }
    setState(() => _over = true);
  }

  /// The round is over for this page. Its session lives on until the next mix: the last frame and the summary read it.
  void _retire() {
    final s = _session;
    if (s != null) {
      s.onFinished = null;
      s.onExit = null;
      if (!s.finished) s.pause();
      _old.add(s);
    }
    _session = null;
    _clock.stop();
    GameAudio.instance.stopMusic();
  }

  void _finished(_Round r, GameSession s) {
    if (r.state != HubRoundState.open || _session == null) return;
    final secs = _clock.elapsed.inSeconds;
    _retire();
    if (s.endedBy == 'quit' && s.result == null) {
      // left before the first answer: nothing to grade
      r.state = HubRoundState.skipped;
    } else {
      r
        ..state = HubRoundState.done
        ..played = s
        ..sub = V4PlaySubmission.of(s, gameId: r.draw.gameId, durationS: secs, ghostPlayId: _ghostId, v4: _v4);
      _send(r.sub!);
    }
    _step();
  }

  /// The learner left the round ([failed]: after a crash).
  void _leaveRound({bool failed = false}) {
    if (_session == null) return;
    _rounds[_at].state = failed ? HubRoundState.failed : HubRoundState.skipped;
    _turn++;
    _retire();
    _step();
  }

  /// After a round: the step with the next game, or the end.
  void _step() {
    if (!mounted) return;
    final next = _playable(_at + 1);
    setState(() {
      if (next < 0) {
        _over = true;
      } else {
        _at = next;
      }
    });
  }

  void _skip() {
    _rounds[_at].state = HubRoundState.skipped;
    _step();
  }

  void _stop() => setState(() {
        _turn++;
        _over = true;
      });

  // ---- saving ----

  Future<void> _send(V4PlaySubmission sub) async {
    if (sub.done || sub.queued || !_sending.add(sub.clientId)) return;
    if (mounted) setState(() {});
    final r = await sub.send(_games);
    if (r == null && !sub.done) await sub.enqueue();
    _sending.remove(sub.clientId);
    if (mounted) {
      setState(() => _saved = _saved || r != null);
    } else if (r != null) {
      GamesBus.revision.value++;
    }
  }

  void _retrySave() {
    for (final r in _rounds) {
      if (r.sub != null) _send(r.sub!);
    }
  }

  // ---- what is drawn ----

  void _leave() => Navigator.of(context).pop();

  Widget _summary() {
    final done = [for (final r in _rounds) if (r.state == HubRoundState.done) r];
    if (done.isEmpty) {
      final broken = _rounds.isEmpty || _rounds.every((r) => r.state == HubRoundState.failed);
      return _Middle(
        child: AppEmpty(
          key: const ValueKey('games.mix.none'),
          icon: broken ? Icons.system_update_rounded : Icons.extension_rounded,
          title: (broken ? 'hub_mix_broken' : 'hub_mix_nothing').tr,
          message: (broken ? 'hub_mix_broken_sub' : 'hub_mix_nothing_sub').tr,
          actionLabel: 'hub_mix_again'.tr,
          onAction: _load,
          hot: true,
        ),
      );
    }
    final subs = [for (final r in done) r.sub!];
    final results = [for (final s in subs) ?s.v4Result];
    // from the start of the first round to the end of the last one
    final skills = [for (final r in results) ?r.skill];
    final skill = skills.isEmpty
        ? null
        : GameHubSkill(hub: skills.last.hub, rating: skills.last.rating, level: skills.last.level, was: skills.first.was, levelWas: skills.first.levelWas);
    final waiting = [for (final s in subs) if (!s.done && !s.queued) s];
    final saving = waiting.any((s) => _sending.contains(s.clientId));
    final failed = [for (final s in subs) if (s.error != null && !s.queued) s];
    return HubMixSummaryView(
      title: widget.title,
      rows: [for (final r in _rounds) r.row],
      points: results.fold(0, (a, r) => a + r.play.pointsAwarded),
      coins: results.fold(0, (a, r) => a + r.coinsAwarded),
      unlocked: {for (final r in results) ...r.unlocked}.length,
      badges: [for (final r in results) for (final b in r.play.newBadges) (icon: b.iconData, label: b.name)],
      levelUp: gameLevelUpText(skill),
      upgrade: shooterGunEarned([for (final r in results) for (final u in r.upgradesUnlocked) (template: u.template, key: u.key, level: u.level)]),
      missed: [for (final r in done) ...gameMissedOf(r.played, leftOut: r.sub!.v4Result?.excludedIds ?? const [])],
      saving: saving,
      saveError: saving || failed.isEmpty ? null : failed.first.error,
      onRetrySave: saving || waiting.isEmpty ? null : _retrySave,
      kept: subs.any((s) => s.queued && !s.done),
      // a new mix would drop a play that still waits for its answer
      onMore: waiting.isEmpty ? _load : null,
      onDone: _leave,
    );
  }

  Widget _body() {
    if (_off) {
      return _Middle(child: AppEmpty(key: const ValueKey('games.mix.off'), icon: Icons.extension_off_rounded, title: 'hub_mix_off'.tr, message: 'hub_mix_off_sub'.tr));
    }
    if (_error != null) {
      return _Middle(
        child: _errorCode == 'no_items'
            ? AppEmpty(
                key: const ValueKey('games.mix.empty'),
                icon: Icons.extension_rounded,
                title: 'hub_mix_none'.tr,
                message: _error,
                actionLabel: 'hub_mix_other_level'.tr,
                onAction: _leave,
              )
            : AppErrorState(message: _error, onRetry: const {'feature_disabled', 'quran_hub_off', 'hub_unknown'}.contains(_errorCode) ? null : _load),
      );
    }
    if (!_loading && _over) return _summary();
    final s = _session;
    if (!_loading && s != null) {
      final r = _rounds[_at];
      return GamePlayView(
        game: GameSummary(id: r.draw.gameId, key: '', engine: r.draw.template, titleAr: widget.title, titleEn: widget.title),
        round: _turn,
        v4Session: s,
        // the same questions again: nothing of this round was sent
        onRestart: () => _open(_at),
        onDone: () => _leaveRound(failed: true),
      );
    }
    final last = _last;
    if (_loading || last == null) {
      return const AppWidthBox(width: AppWidth.reading, child: Padding(padding: EdgeInsets.all(AppSpace.md), child: AppListSkeleton(items: 4, padding: EdgeInsets.zero)));
    }
    return HubMixStepView(
      last: last.row,
      next: _rounds[_at].draw.template,
      number: _at + 1,
      total: _rounds.length,
      onStart: () => _open(_at),
      onSkip: _skip,
      onStop: _stop,
    );
  }

  @override
  Widget build(BuildContext context) {
    final playing = _session != null && !_over && !_loading;
    return SdArea(
      area: AppArea.games,
      child: PopScope(
        // a round has the shell's own question; the step's Back opens the summary
        canPop: !_onStep,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _onStep) _stop();
        },
        child: BasePage(
          // every stage paints its own scene to the edges (or centres itself)
          useWebCard: false,
          appBar: ScreenAppBar(
            title: playing
                ? appDigits('hub_mix_bar'.tr.replaceAll('{h}', widget.title).replaceAll('{n}', '${_at + 1}').replaceAll('{t}', '${_rounds.length}'))
                : widget.title,
            compact: true,
            helpPageId: 'games.play',
          ),
          child: SafeArea(child: _body()),
        ),
      ),
    );
  }
}

class _Middle extends StatelessWidget {
  const _Middle({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(child: SingleChildScrollView(padding: AppSpace.card, child: child));
}

/// A card on the games' painted scene, scrolled when the window is short.
class _OnScene extends StatelessWidget {
  const _OnScene({required this.child, this.top = AppSpace.xl});

  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) => GameSceneBackdrop(
        theme: gameSceneTheme(null, dark: Theme.of(context).brightness == Brightness.dark),
        child: SizedBox.expand(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(AppSpace.md, top, AppSpace.md, AppSpace.xl),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: (box.maxHeight - top - AppSpace.xl).clamp(0, double.infinity)),
                child: Center(child: child),
              ),
            ),
          ),
        ),
      );
}

/// Between two rounds: how the last one went, what comes next, and the three ways on.
class HubMixStepView extends StatelessWidget {
  const HubMixStepView({super.key, required this.last, required this.next, required this.number, required this.total, this.onStart, this.onSkip, this.onStop});

  final HubRoundRow last;

  /// The next round's template.
  final String next;

  /// Its number and how many rounds there are.
  final int number, total;
  final VoidCallback? onStart, onSkip, onStop;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.accent(AppAccent.grape);
    final done = last.state == HubRoundState.done;
    // after a round played on the keyboard, Enter goes on (a focused button keeps its own Enter)
    return CallbackShortcuts(bindings: {
      if (onStart != null) const SingleActivator(LogicalKeyboardKey.enter): onStart!,
      if (onStart != null) const SingleActivator(LogicalKeyboardKey.numpadEnter): onStart!,
    }, child: Focus(autofocus: true, child: _OnScene(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: GameFinishView.cardMaxWidth),
        child: AppCard(
          key: const ValueKey('games.mix.step'),
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (done) ...[
              Center(child: GameStarsFill(stars: learnStars(last.score, last.max), sizes: const [36, 48, 36], color: c.kit.accent(AppAccent.sun).color)),
              const SizedBox(height: AppSpace.sm),
            ],
            Semantics(
              liveRegion: true,
              child: Text(
                done
                    ? appDigits((learnStars(last.score, last.max) > 0 ? 'hub_mix_got' : 'hub_mix_got_low').tr.replaceAll('{n}', '${last.score}').replaceAll('{t}', '${last.max}'))
                    : (last.state == HubRoundState.failed ? 'hub_mix_failed_step' : 'hub_mix_skipped_step').tr,
                textAlign: TextAlign.center,
                style: AppType.pageTitle(context),
              ),
            ),
            const SizedBox(height: AppSpace.ml),
            Container(
              padding: const EdgeInsets.all(AppSpace.sm),
              decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
              child: Row(children: [
                Icon(hubTemplateIcon(next), size: AppIconSize.xl, color: tone.ink),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(appDigits('hub_mix_next'.tr.replaceAll('{n}', '$number').replaceAll('{t}', '$total')), style: AppType.meta(context).copyWith(color: tone.ink)),
                    Text(hubTemplateName(next), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: tone.ink)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: AppSpace.md),
            AppButton.hot(key: const ValueKey('games.mix.next'), label: 'hub_mix_go'.tr, glyph: 'playtri', expand: true, onPressed: onStart),
            const SizedBox(height: AppSpace.xs),
            Wrap(alignment: WrapAlignment.center, spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              AppButton.ghost(key: const ValueKey('games.mix.skip'), label: 'hub_mix_skip'.tr, onPressed: onSkip),
              AppButton.ghost(key: const ValueKey('games.mix.stop'), label: 'hub_mix_stop'.tr, onPressed: onStop),
            ]),
          ]),
        ),
      ),
    )));
  }
}

/// The end of a mix: the result card over every finished round, its rounds inside it, then what was missed in all of them.
class HubMixSummaryView extends StatelessWidget {
  const HubMixSummaryView({
    super.key,
    required this.title,
    required this.rows,
    this.points = 0,
    this.coins = 0,
    this.unlocked = 0,
    this.badges = const [],
    this.levelUp,
    this.upgrade,
    this.missed = const [],
    this.saving = false,
    this.saveError,
    this.onRetrySave,
    this.kept = false,
    this.onMore,
    this.onDone,
    this.canHide,
    this.onHide,
  });

  final String title;
  final List<HubRoundRow> rows;
  final int points, coins, unlocked;
  final List<GameEarned> badges;
  final String? levelUp, saveError;
  final GameEarned? upgrade;
  final List<GameMissed> missed;
  final bool saving, kept;
  final VoidCallback? onRetrySave, onMore, onDone;

  /// See [GameFinishView.canHide] / [GameFinishView.onHide].
  final bool? canHide;
  final Future<bool> Function(GameMissed question)? onHide;

  @override
  Widget build(BuildContext context) {
    final done = [for (final r in rows) if (r.state == HubRoundState.done) r];
    return _OnScene(
      top: AppSpace.xxl + AppSpace.md,
      child: GameFinishView(
        key: const ValueKey('games.mix.summary'),
        score: done.fold(0, (a, r) => a + r.score),
        max: done.fold(0, (a, r) => a + r.max),
        gameTitle: title,
        points: points,
        coins: coins,
        unlocked: unlocked,
        badges: badges,
        levelUp: levelUp,
        upgrade: upgrade,
        missed: missed,
        details: HubMixRounds(rows: rows),
        replayLabel: 'hub_mix_more'.tr,
        saving: saving,
        saveError: saveError,
        onRetrySave: onRetrySave,
        note: kept ? keptOnDeviceText() : null,
        onReplay: onMore,
        onDone: onDone,
        canHide: canHide,
        onHide: onHide,
      ),
    );
  }
}

class HubMixRounds extends StatelessWidget {
  const HubMixRounds({super.key, required this.rows});

  final List<HubRoundRow> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final quiet = AppType.meta(context).copyWith(color: c.textMedium);
    return Column(key: const ValueKey('games.mix.rounds'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final (i, r) in rows.indexed) ...[
        if (i > 0) Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Row(children: [
            Icon(hubTemplateIcon(r.template), size: AppIconSize.md, color: r.state == HubRoundState.done ? c.kit.accent(AppAccent.grape).ink : c.textLight),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(hubTemplateName(r.template), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textDark))),
            const SizedBox(width: AppSpace.sm),
            switch (r.state) {
              HubRoundState.done => Text(appDigits(gt('s9_x_of_y', {'a': r.score, 'b': r.max})), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
              HubRoundState.failed => Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, heightFactor: 1, child: Text('hub_mix_row_failed'.tr, textAlign: TextAlign.end, style: quiet))),
              _ => Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, heightFactor: 1, child: Text('hub_mix_row_skipped'.tr, textAlign: TextAlign.end, style: quiet))),
            },
          ]),
        ),
      ],
    ]);
  }
}

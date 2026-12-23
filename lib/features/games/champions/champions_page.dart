// lib/features/games/champions/champions_page.dart — the Hall of Champions (Games v3 §2.4, CONTRACT §6; kill switch
// `games.champions`, help page `games.champions`).
//
//   HallOfChampionsPage  the page: the scope chips (Everyone · a category · My organization, from the server's
//                        `scopes`), Today / This week / Past winners. Today and This week load GET
//                        /games/champions/standings once per scope and period; Past winners GET /games/champions
//                        (10 periods a page). The countdown to the period's end ticks every 30 s.
//   HallOfChampionsView  the body with plain values (test/ui/champions_layout_test.dart)
//   ChampionsPodium      the top 3: an initial in a theme tone on a step (no avatar, D-1770)
//   ChampionRowTile      one row of the standings (rank · "First L." · games · points); mine is tinted
//
// Tone (ANALYSIS.md): modest. No "you lost your place", no red for a low rank; what I still lack to enter is said
// plainly ("2 more games today").
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart' show KitLineIcon;
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/games/learner/games_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/games/champions/champions_api.dart';
import 'package:flutter_education_app/features/games/champions/champions_models.dart';
import 'package:flutter_education_app/features/games/games_models.dart' show kGameCategories;
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart' show currencySymbolFor;

/// The chips before the server named them: Everyone and the five categories (an organization chip comes with the
/// first answer of GET /games/champions).
final List<ChampionScope> kDefaultChampionScopes = [
  ChampionScope.platform,
  for (final k in kGameCategories) ChampionScope(scope: 'category', key: k),
];

String championsGamesText(int n) => countText(n,
    ar1: 'لعبة واحدة', ar2: 'لعبتان', arFew: '{n} ألعاب', arMany: '{n} لعبة', en1: '1 game', en: '$n games');

String championsPointsText(int n) => countText(n,
    ar1: 'نقطة واحدة', ar2: 'نقطتان', arFew: '{n} نقاط', arMany: '{n} نقطة', en1: '1 point', en: '$n points');

String championsDaysText(int n) => countText(n,
    ar1: 'يوم واحد', ar2: 'يومان', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '$n days');

/// "Ends in 5 h 12 min" (days for a week), or "Ended".
String championsCountdownText(Duration left) {
  if (left <= Duration.zero) return t('انتهت الفترة', 'This period has ended');
  final d = left.inDays, h = left.inHours % 24, m = left.inMinutes % 60;
  if (d > 0) return appDigits(t('تنتهي بعد $d ي $h س', 'Ends in $d d $h h'));
  if (h > 0) return appDigits(t('تنتهي بعد $h س $m د', 'Ends in $h h $m min'));
  return appDigits(t('تنتهي بعد ${m < 1 ? 1 : m} د', 'Ends in ${m < 1 ? 1 : m} min'));
}

/// What I still lack to enter, in one sentence (null = nothing).
String? championsNeedsText(ChampionStandings s) {
  if (s.eligible || s.me == null) return null;
  final parts = [
    if (s.needGames > 0) t('${championsGamesText(s.needGames)} أخرى', '${championsGamesText(s.needGames)} more'),
    if (s.needDays > 0) t('${championsDaysText(s.needDays)} لعب أخرى', '${championsDaysText(s.needDays)} of play more'),
  ];
  if (parts.isEmpty) return null;
  return s.period == 'weekly'
      ? t('لتدخل لوحة هذا الأسبوع: ${parts.join(' و')}', 'To enter this week\'s board: ${parts.join(' and ')}')
      : t('لتدخل لوحة اليوم: ${parts.join(' و')}', 'To enter today\'s board: ${parts.join(' and ')}');
}

class HallOfChampionsPage extends StatefulWidget {
  const HallOfChampionsPage({super.key, this.api, this.scope, this.tab = 0});

  final ChampionsApi? api;

  /// The scope to open on (a notification names it), else Everyone.
  final ChampionScope? scope;

  /// 0 = Today, 1 = This week, 2 = Past winners.
  final int tab;

  @override
  State<HallOfChampionsPage> createState() => _HallOfChampionsPageState();
}

class _HallOfChampionsPageState extends State<HallOfChampionsPage> {
  late final ChampionsApi _api = widget.api ?? ChampionsApi();
  late ChampionScope _scope = widget.scope ?? ChampionScope.platform;
  late int _tab = widget.tab.clamp(0, 2);
  String _pastPeriod = 'daily';
  List<ChampionScope> _scopes = kDefaultChampionScopes;

  final Map<String, ChampionStandings> _boards = {};
  final Map<String, ChampionHistory> _past = {};
  String? _error;
  bool _loading = false, _loadingMore = false;
  Timer? _clock;
  StreamSubscription<LiveEvent>? _events;

  String get _boardKey => '${_scope.id}|${kChampionPeriods[_tab.clamp(0, 1)]}';
  String get _pastKey => '${_scope.id}|$_pastPeriod';

  @override
  void initState() {
    super.initState();
    _load();
    // the scope chips: the first page of past winners names them (an organization chip only comes from there)
    if (_tab != 2) _loadPast(chipsOnly: true);
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    // a period was computed (I or someone else won): the boards are stale
    _events = LiveEvents.instance.listen({LiveEvents.gamesChampions}, (_) {
      _boards.clear();
      _past.clear();
      _load();
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _events?.cancel();
    super.dispose();
  }

  Future<void> _load() async => _tab == 2 ? _loadPast() : _loadBoard();

  Future<void> _loadBoard() async {
    final key = _boardKey;
    if (_boards.containsKey(key)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final b = await _api.standings(_scope, period: kChampionPeriods[_tab]);
      if (!mounted) return;
      setState(() {
        _boards[key] = b;
        if (key == _boardKey) _loading = false;
      });
    } catch (e) {
      if (!mounted || key != _boardKey) return;
      setState(() {
        _loading = false;
        _error = championsErrorText(e);
      });
    }
  }

  Future<void> _loadPast({bool chipsOnly = false, bool more = false}) async {
    final key = _pastKey;
    final had = _past[key];
    if (had != null && !more) return;
    if (!chipsOnly) {
      setState(() {
        if (more) {
          _loadingMore = true;
        } else {
          _loading = true;
        }
        _error = null;
      });
    }
    try {
      final h = await _api.history(_scope, period: _pastPeriod, page: more ? (had?.page ?? 1) + 1 : 1);
      if (!mounted) return;
      setState(() {
        if (h.scopes.isNotEmpty) _scopes = h.scopes;
        _past[key] = more && had != null
            ? ChampionHistory(items: [...had.items, ...h.items], page: h.page, total: h.total, hasMore: h.hasMore, scopes: h.scopes)
            : h;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || chipsOnly) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (more) {
          showAppNotice(championsErrorText(e), error: true);
        } else {
          _error = championsErrorText(e);
        }
      });
    }
  }

  Future<void> _refresh() async {
    if (_tab == 2) {
      _past.remove(_pastKey);
    } else {
      _boards.remove(_boardKey);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final board = _tab == 2 ? null : _boards[_boardKey];
    // on a running board the last days' winners stand at the end (the daily page the chips came with)
    final past = _tab == 2 ? _past[_pastKey] : _past['${_scope.id}|daily'];
    return SdArea(area: AppArea.games, child: BasePage(
      key: const ValueKey(kGamesChampionsKey),
      width: AppWidth.wide,
      appBar: ScreenAppBar(title: t('لوحة الأبطال', 'Hall of Champions'), helpPageId: 'games.champions', onRefresh: _refresh),
      child: SafeArea(
        child: HallOfChampionsView(
          scopes: _scopes,
          scope: _scope,
          onScope: (s) {
            if (s == _scope) return;
            setState(() => _scope = s);
            _load();
          },
          tab: _tab,
          onTab: (i) {
            if (i == _tab) return;
            setState(() => _tab = i);
            _load();
          },
          standings: board,
          history: past,
          pastPeriod: _pastPeriod,
          onPastPeriod: (p) {
            if (p == _pastPeriod) return;
            setState(() => _pastPeriod = p);
            _loadPast();
          },
          loading: _loading && (_tab == 2 ? past == null : board == null),
          loadingMore: _loadingMore,
          error: (_tab == 2 ? past == null : board == null) ? _error : null,
          onRetry: _load,
          onRefresh: _refresh,
          onMore: _tab == 2 && past != null && past.hasMore && !_loadingMore ? () => _loadPast(more: true) : null,
          now: DateTime.now().toUtc(),
          onPlay: () => Navigator.maybePop(context),
        ),
      ),
    ));
  }
}

/// The Hall's body with plain values (Stu2Games "أبطال اليوم"): the hero with the Today / This week / Past winners
/// segment, the countdown and the scope chips; then the podium card and the standings card on the start side, the
/// "how to enter" card in the 340 column at the end (a phone stacks them).
class HallOfChampionsView extends StatelessWidget {
  const HallOfChampionsView({
    super.key,
    required this.scopes,
    required this.scope,
    required this.tab,
    required this.now,
    this.onScope,
    this.onTab,
    this.standings,
    this.history,
    this.pastPeriod = 'daily',
    this.onPastPeriod,
    this.loading = false,
    this.loadingMore = false,
    this.error,
    this.onRetry,
    this.onRefresh,
    this.onMore,
    this.onPlay,
  });

  final List<ChampionScope> scopes;
  final ChampionScope scope;
  final ValueChanged<ChampionScope>? onScope;

  /// 0 = Today, 1 = This week, 2 = Past winners.
  final int tab;
  final ValueChanged<int>? onTab;
  final ChampionStandings? standings;
  final ChampionHistory? history;
  final String pastPeriod;
  final ValueChanged<String>? onPastPeriod;
  final bool loading, loadingMore;
  final String? error;
  final VoidCallback? onRetry, onMore;
  final Future<void> Function()? onRefresh;
  final DateTime now;

  /// The empty board's "Play now" (back to the games).
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final phone = gmPhone(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final s = tab == 2 ? null : standings;
    final end = s?.periodEnd;
    final seg = GmHeroSeg(
      key: const ValueKey('champions.tabs'),
      labels: [t('اليوم', 'Today'), t('الأسبوع', 'This week'), t('السابقون', 'Past winners')],
      keys: const [ValueKey('champions.tab.0'), ValueKey('champions.tab.1'), ValueKey('champions.tab.2')],
      index: tab,
      onChanged: onTab,
      expand: !wide,
    );
    final Widget? countdown = end == null || !end.isAfter(now)
        ? null
        : Wrap(
            key: const ValueKey('champions.countdown'),
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.sm,
            runSpacing: AppSpace.xxs,
            children: [
              Text(t('تنتهي بعد', 'Ends in'), style: AppType.label(context).copyWith(color: context.colors.onHeroMuted, fontWeight: FontWeight.w700)),
              AppCountdown(until: end, onHero: true),
            ],
          );
    final chips = scopes.length < 2
        ? null
        : SingleChildScrollView(
            key: const ValueKey('champions.scopes'),
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final (i, sc) in scopes.indexed) ...[
                if (i > 0) const SizedBox(width: AppSpace.xs),
                AppChip(
                  key: ValueKey('champions.scope.${sc.id}'),
                  label: sc.name,
                  icon: sc.scope == 'org' ? Icons.account_balance_rounded : (sc.scope == 'platform' ? Icons.public_rounded : null),
                  selected: sc == scope,
                  onHero: true,
                  onTap: () => onScope?.call(sc),
                ),
              ],
            ]),
          );
    final hero = AppHero(
      kicker: wide ? t('لوحة الأبطال', 'Hall of Champions') : null,
      title: switch (tab) {
        0 when s != null && s.items.isEmpty => t('لا بطل لليوم بعد', 'No champion today yet'),
        1 when s != null && s.items.isEmpty => t('لا بطل لهذا الأسبوع بعد', 'No champion this week yet'),
        0 => t('أبطال اليوم', 'Today\'s champions'),
        1 => t('أبطال الأسبوع', 'This week\'s champions'),
        _ => t('الأبطال السابقون', 'Past winners'),
      },
      subtitle: wide ? t('اجمع النقاط بلعبك، والثلاثة الأوائل على المنصة.', 'Collect points as you play; the top three stand on the podium.') : null,
      wipe: false,
      trailing: wide
          ? Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
              seg,
              if (countdown != null) ...[const SizedBox(height: AppSpace.sm), countdown],
            ])
          : null,
      bottom: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (!wide) ...[
          seg,
          if (countdown != null) ...[const SizedBox(height: AppSpace.sm), countdown],
          if (chips != null) const SizedBox(height: AppSpace.sm),
        ],
        ?chips,
      ]),
    );
    final gap = phone ? StuHome.gapPhone : StuHome.gapWide;
    final List<Widget> body;
    if (loading) {
      body = [const AppListSkeleton(items: 5, padding: EdgeInsets.zero)];
    } else if (error != null) {
      body = [GmCard(child: AppErrorState(message: error, onRetry: onRetry))];
    } else if (tab == 2) {
      body = [_PastWinners(history: history, period: pastPeriod, onPeriod: onPastPeriod, onMore: onMore, loadingMore: loadingMore)];
    } else if (s == null) {
      body = const [];
    } else {
      final main = ChampionStandingsView(standings: s, now: now, onPlay: onPlay);
      final past = history?.items.take(4).toList() ?? const <ChampionPeriod>[];
      final side = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (s.prize != null) _PrizeCard(prize: s.prize!) else _RulesCard(standings: s),
        if (past.isNotEmpty) ...[SizedBox(height: gap), _LastChampions(items: past)],
      ]);
      body = [
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: main),
            SizedBox(width: gap),
            SizedBox(width: StuHome.sideColumn, child: side),
          ])
        else ...[main, SizedBox(height: gap), side],
      ];
    }
    final list = SdHeroList(hero: hero, width: AppWidth.wide, children: body);
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }
}

/// `أبطال سابقون`: the last periods' first places, one line each.
class _LastChampions extends StatelessWidget {
  const _LastChampions({required this.items});

  final List<ChampionPeriod> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    return GmCard(
      key: const ValueKey('champions.last'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        GmCardHead(title: t('الأبطال السابقون', 'Past winners')),
        for (final p in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Row(children: [
              KitLineIcon('crown', size: AppIconSize.md, color: p.winners.isEmpty ? c.textLight : kit.accent(AppAccent.sun).color),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(p.winners.isEmpty ? 'c1_gm_no_champ'.tr : (p.winners.first.isMe ? t('أنت', 'You') : p.winners.first.name),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                  Text(
                    [
                      if (p.start != null) AppTime.date(p.start!),
                      if (p.winners.isEmpty) 'c1_gm_few'.tr else championsPointsText(p.winners.first.points),
                    ].join(t('، ', ', ')),
                    style: AppType.meta(context),
                  ),
                ]),
              ),
              const SizedBox(width: AppSpace.xs),
              GmTag(
                text: p.kind == 'weekly' ? t('أسبوعي', 'Weekly') : t('يومي', 'Daily'),
                tone: p.winners.isEmpty ? KitTone(c.textMedium, kit.track, c.textMedium) : kit.accent(p.kind == 'weekly' ? AppAccent.grape : AppAccent.sky),
              ),
            ]),
          ),
      ]),
    );
  }
}

/// The rules of the running board, in plain lines (the side card and the "?" sheet).
List<String> championsRulesLines(ChampionStandings s) {
  final weekly = s.period == 'weekly';
  return [
    weekly
        ? t('العب ${championsGamesText(s.minGames)} مختلفة في ${championsDaysText(s.minDays)} على الأقل هذا الأسبوع.',
            'Play ${championsGamesText(s.minGames)} on at least ${championsDaysText(s.minDays)} this week.')
        : t('العب ${championsGamesText(s.minGames)} مختلفة اليوم.', 'Play ${championsGamesText(s.minGames)} today.'),
    t('كل جولة تمنحك نقاطاً بحسب نتيجتك، ومن يجمع أكثر يتصدّر.', 'Every round earns points for your score; whoever collects the most leads.'),
    if (s.minPlayers > 0)
      t('تُعلن النتيجة إذا لعب ${appNumber(s.minPlayers)} لاعبين على الأقل.', 'The board counts once at least ${s.minPlayers} players took part.'),
    t('يظهر اسمك المختصر فقط، ويمكنك إخفاؤه من إعدادات الألعاب.', 'Only your short name shows, and you can hide it in the games settings.'),
  ];
}

class _RuleLines extends StatelessWidget {
  const _RuleLines({required this.standings});

  final ChampionStandings standings;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sun = c.kit.accent(AppAccent.sun);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final line in championsRulesLines(standings))
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.hair),
              child: Icon(Icons.check_circle_rounded, size: AppIconSize.sm, color: sun.ink),
            ),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(line, style: AppType.body(context).copyWith(color: c.textDark))),
          ]),
        ),
    ]);
  }
}

/// `.gm-prize`: the sun-washed side card, "how to enter the board".
class _RulesCard extends StatelessWidget {
  const _RulesCard({required this.standings});

  final ChampionStandings standings;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sun = c.kit.accent(AppAccent.sun);
    return GmCard(
      key: const ValueKey('champions.rules'),
      wash: sun.tint,
      edge: sun.color.withValues(alpha: 0.5),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Container(
            width: AppDashSize.glyph,
            height: AppDashSize.glyph,
            decoration: BoxDecoration(color: sun.color, borderRadius: BorderRadius.circular(AppRadius.glyph)),
            child: Icon(Icons.emoji_events_rounded, color: sun.ink, size: AppIconSize.md),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(t('كيف تدخل اللوحة؟', 'How to get on the board'),
                style: AppType.tileTitle(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: AppSpace.xs),
        _RuleLines(standings: standings),
      ]),
    );
  }
}

/// `.gm-prize`: what the first place wins.
class _PrizeCard extends StatelessWidget {
  const _PrizeCard({required this.prize});

  final ({String type, double value, String? currency, int rankTo}) prize;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sun = c.kit.accent(AppAccent.sun);
    final value = switch (prize.type) {
      'coupon_percent' => appPercent(prize.value),
      _ => '${appNumber(prize.value, decimals: 2)} ${currencySymbolFor(prize.currency)}'.trim(),
    };
    final what = prize.type == 'points'
        ? countText(prize.value.round(), ar1: 'نقطة واحدة', ar2: 'نقطتان', arFew: '{n} نقاط', arMany: '{n} نقطة', en1: '1 point', en: '{n} points')
        : t('قسيمة خصم $value على أي دورة', 'A $value discount coupon for any course');
    final who = prize.rankTo > 1 ? t('، للمراكز من ${appNumber(1)} إلى ${appNumber(prize.rankTo)}', ', for places 1 to ${prize.rankTo}') : '';
    return GmCard(
      key: const ValueKey('champions.prize'),
      wash: sun.tint,
      edge: sun.color.withValues(alpha: .5),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        GmGlyphBox(glyph: 'gift', tone: sun),
        AppSpace.gapSm,
        Text(t('جائزة البطل', 'The champion\'s prize'), style: StuHomeType.tileTitle(context).copyWith(color: c.textDark, fontSize: 17)),
        const SizedBox(height: AppSpace.xxs),
        Text('$what$who.', style: AppType.meta(context)),
      ]),
    );
  }
}

Future<void> _showRules(BuildContext context, ChampionStandings s) => showAppSheet<void>(
      context,
      (ctx) => AppSheetContent(
        title: t('كيف تُحسب البطولة؟', 'How is the champion decided?'),
        footer: AppButton(label: t('فهمت', 'Got it'), expand: true, onPressed: () => Navigator.pop(ctx)),
        children: [ChampionRules(standings: s)],
      ),
    );

/// The "?" sheet's three rules (`.k-rules`), in a few words each.
class ChampionRules extends StatelessWidget {
  const ChampionRules({super.key, required this.standings});

  final ChampionStandings standings;

  @override
  Widget build(BuildContext context) {
    final s = standings;
    return AppRules(items: [
      (
        icon: Icons.sports_esports_rounded,
        text: s.period == 'weekly'
            ? t('العب ${championsGamesText(s.minGames)} في ${championsDaysText(s.minDays)}', 'Play ${championsGamesText(s.minGames)} on ${championsDaysText(s.minDays)}')
            : t('العب ${championsGamesText(s.minGames)} مختلفة اليوم', 'Play ${championsGamesText(s.minGames)} today'),
      ),
      (icon: Icons.bolt_rounded, text: t('كل جولة تمنحك نقاطًا بحسب نتيجتك', 'Every round earns points for your score')),
      (
        icon: Icons.emoji_events_rounded,
        text: s.minPlayers > 0
            ? t('تُعلن النتيجة حين يلعب ${appNumber(s.minPlayers)} على الأقل', 'The board counts once ${s.minPlayers} have played')
            : t('من يجمع نقاطًا أكثر يتصدّر', 'Whoever collects the most leads'),
      ),
    ]);
  }
}

/// The running period: the podium card (or the empty board), then the standings card: my row first, the "?" with
/// the rules, the rest of the board.
class ChampionStandingsView extends StatelessWidget {
  const ChampionStandingsView({super.key, required this.standings, required this.now, this.onPlay});

  final ChampionStandings standings;
  final DateTime now;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final s = standings;
    final c = context.colors;
    final needs = championsNeedsText(s);
    final me = s.me;
    final rest = s.items.skip(3).toList();
    final tones = gmAvatarTones(context);
    final gap = gmPhone(context) ? StuHome.gapPhone : StuHome.gapWide;
    final pink = c.kit.accent(AppAccent.pink);
    final String? myMeta;
    if (me != null && s.eligible && me.rank != null) {
      myMeta = t('ترتيبك ${appNumber(me.rank!)} من ${appNumber(s.total)}', 'You are number ${me.rank} of ${s.total}');
    } else {
      myMeta = needs;
    }
    return Column(key: const ValueKey('champions.standings'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (s.items.isEmpty)
        GmCard(
          child: AppEmpty(
            key: const ValueKey('champions.empty'),
            icon: Icons.emoji_events_rounded,
            tone: AppBlockTone.gold,
            title: t('لم يكتمل عدد اللاعبين', 'Not enough players yet'),
            message: s.minPlayers > 0
                ? 'c1_gm_need_players'.tr.replaceAll('{n}', appNumber(s.minPlayers))
                : t('العب الآن وكن أول من يدخل اللوحة.', 'Play now and be the first on the board.'),
            actionLabel: onPlay == null ? null : t('العب الآن', 'Play now'),
            onAction: onPlay,
            hot: true,
          ),
        )
      else
        GmCard(wash: pink.tint, washDown: true, child: ChampionsPodium(rows: s.podium)),
      // nobody on the board and nothing of mine: the empty card says it all
      if (s.items.isNotEmpty || me != null || !s.visible) ...[SizedBox(height: gap), GmCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (me != null)
            KeyedSubtree(
              key: const ValueKey('champions.me'),
              child: GmLeaderRow(
                key: s.meListed ? null : const ValueKey('champions.row.me'),
                rank: me.rank,
                name: me.name,
                initial: me.initial,
                meta: myMeta,
                points: me.points,
                tone: tones.first,
                me: true,
              ),
            ),
          if (!s.visible)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text(t('اسمك مخفي عن الآخرين، فلا تدخل لوحة الأبطال.', 'Your name is hidden from others, so you are not on the champions\' board.'),
                  style: AppType.meta(context)),
            ),
          if (me != null || !s.visible) const SizedBox(height: AppSpace.sm),
          GmCardHead(
            title: t('الترتيب', 'Standings'),
            trailing: _AskButton(onTap: () => _showRules(context, s)),
          ),
          if (rest.isEmpty)
            Text(
              s.items.isEmpty
                  ? t('تظهر هنا قائمة اللاعبين حين تبدأ اللوحة.', 'The players show here once the board starts.')
                  : t('الأوائل على المنصة أعلاه.', 'The leaders are on the podium above.'),
              style: AppType.meta(context),
            )
          else
            for (final (i, r) in rest.indexed)
              GmLeaderRow(
                key: ValueKey('champions.row.${r.rank}'),
                rank: r.rank,
                name: r.name,
                initial: r.initial,
                meta: championsGamesText(r.games),
                points: r.points,
                tone: tones[(i + 1) % tones.length],
                me: r.isMe,
              ),
        ]),
      )],
    ]);
  }
}

/// `.gm-q`: a 32 px round "?" in the area's tint (in a 48 hit area), opening the rules.
class _AskButton extends StatelessWidget {
  const _AskButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final area = AppAreaScope.of(context);
    return Semantics(
      button: true,
      label: t('القواعد', 'Rules'),
      child: InkResponse(
        key: const ValueKey('champions.rules.ask'),
        onTap: onTap,
        radius: AppTouch.min / 2,
        child: SizedBox(
          width: AppTouch.min,
          height: AppTouch.min,
          child: Center(
            child: Container(
              width: AppSpace.xl,
              height: AppSpace.xl,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: area.tint),
              child: Text('؟', style: AppType.label(context).copyWith(color: area.ink, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      ),
    );
  }
}

/// The podium tone of a rank: gold for the first (achievements only), then sage and peach.
AppBlockTone championTone(int? rank) => switch (rank) {
      1 => AppBlockTone.gold,
      2 => AppBlockTone.sage,
      _ => AppBlockTone.peach,
    };

/// The top 3 on steps: 2 · 1 · 3 (the first in the middle and highest), Stu2Games `.gm-pod`: 130 px columns (96 on
/// a phone) 14 apart, a crown over the first, the avatar, the name and the points, then the block with the rank.
/// Fewer than 3 rows draw what there is.
class ChampionsPodium extends StatelessWidget {
  const ChampionsPodium({super.key, required this.rows});

  final List<ChampionRow> rows;

  @override
  Widget build(BuildContext context) {
    ChampionRow? at(int i) => i < rows.length ? rows[i] : null;
    final order = [at(1), at(0), at(2)];
    final phone = gmPhone(context);
    return Semantics(
      container: true,
      label: t('المنصة', 'Podium'),
      child: LayoutBuilder(builder: (context, box) {
        const gap = AppSpace.sm + AppSpace.hair;
        final col = ((box.maxWidth - gap * 2) / 3).clamp(0.0, phone ? 96.0 : 130.0);
        return Row(
          key: const ValueKey('champions.podium'),
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: gap),
              SizedBox(width: col, child: order[i] == null ? const SizedBox.shrink() : _PodiumStep(row: order[i]!, place: i == 1 ? 1 : (i == 0 ? 2 : 3))),
            ],
          ],
        );
      }),
    );
  }
}

class _PodiumStep extends StatelessWidget {
  const _PodiumStep({required this.row, required this.place});

  final ChampionRow row;
  final int place;

  /// The blocks: 130 / 90 / 64 high.
  static const _heights = {1: 130.0, 2: 90.0, 3: 64.0};

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final tone = switch (place) { 1 => kit.accent(AppAccent.sun), 2 => kit.accent(AppAccent.grape), _ => kit.accent(AppAccent.pink) };
    final first = place == 1;
    final phone = gmPhone(context);
    final name = row.name.isEmpty ? t('طالب', 'Student') : row.name;
    final h = _heights[place]!;
    return Semantics(
      label: [t('المركز ${appNumber(place)}', 'Rank $place'), if (row.isMe) t('أنت', 'You') else name, championsPointsText(row.points)].join(', '),
      excludeSemantics: true,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (first) Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: KitLineIcon('crown', color: tone.color, size: AppIconSize.xl, fill: true)),
        GmAvatar(
          text: row.initial,
          tone: tone,
          size: first ? (phone ? 56 : 64) : (phone ? 44 : 52),
          ring: row.isMe ? kit.accent(AppAccent.grape).ink : Color.lerp(tone.color, c.cardBg, .55),
          ringWidth: AppBorder.line,
        ),
        const SizedBox(height: AppSpace.xs),
        Text(row.isMe ? t('أنت', 'You') : name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
        Text(appNumber(row.points), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppType.meta(context)),
        const SizedBox(height: AppSpace.xs),
        Container(
          height: h,
          width: double.infinity,
          alignment: Alignment.topCenter,
          padding: const EdgeInsets.only(top: AppSpace.xs),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(tone.color, c.cardBg, first ? .3 : .5)!, tone.color]),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.tile), bottom: Radius.circular(AppSpace.xs - AppSpace.hair)),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(appNumber(place), style: AppType.figureLarge(context).copyWith(fontSize: 24, height: 1.4, color: place == 1 ? tone.ink : c.onHero, fontWeight: FontWeight.w700)),
          ),
        ),
      ]),
    );
  }
}

/// One player of the standings: rank, "First L." (or "You"), the games played, the points; mine tinted.
class ChampionRowTile extends StatelessWidget {
  const ChampionRowTile({super.key, required this.row});

  final ChampionRow row;

  @override
  Widget build(BuildContext context) => GmLeaderRow(
        rank: row.rank,
        name: row.name,
        initial: row.initial,
        meta: championsGamesText(row.games),
        points: row.points,
        tone: gmAvatarTones(context)[(row.rank ?? 0) % 5],
        me: row.isMe,
      );
}

class _PastWinners extends StatelessWidget {
  const _PastWinners({required this.history, required this.period, this.onPeriod, this.onMore, this.loadingMore = false});

  final ChampionHistory? history;
  final String period;
  final ValueChanged<String>? onPeriod;
  final VoidCallback? onMore;
  final bool loadingMore;

  @override
  Widget build(BuildContext context) {
    final h = history;
    final c = context.colors;
    final kit = c.kit;
    final gap = gmPhone(context) ? StuHome.gapPhone : StuHome.gapWide;
    KitTone toneOf(int? rank) => switch (rank) { 1 => kit.accent(AppAccent.sun), 2 => kit.accent(AppAccent.grape), _ => kit.accent(AppAccent.pink) };
    return Column(key: const ValueKey('champions.past'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppChip(
            key: const ValueKey('champions.past.daily'),
            label: t('أبطال الأيام', 'Daily'),
            selected: period == 'daily',
            onTap: () => onPeriod?.call('daily')),
        AppChip(
            key: const ValueKey('champions.past.weekly'),
            label: t('أبطال الأسابيع', 'Weekly'),
            selected: period == 'weekly',
            onTap: () => onPeriod?.call('weekly')),
      ]),
      const SizedBox(height: AppSpace.sm),
      if (h == null || h.items.isEmpty)
        GmCard(
          child: AppEmpty(
            key: const ValueKey('champions.past.empty'),
            icon: Icons.emoji_events_outlined,
            tone: AppBlockTone.gold,
            title: t('لا أبطال سابقون بعد', 'No past winners yet'),
            message: t('يظهر هنا أبطال كل فترة بعد انتهائها.', 'Each period\'s winners show here once it ends.'),
          ),
        )
      else
        LayoutBuilder(builder: (context, box) {
          final cols = box.maxWidth >= 900 ? 2 : 1;
          final w = (box.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final p in h.items)
              SizedBox(
                width: w,
                child: GmCard(
                  key: ValueKey('champions.period.${p.id}'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                    GmCardHead(
                      title: p.kind == 'weekly' && p.start != null && p.end != null
                          ? '${AppTime.date(p.start!)} – ${AppTime.date(p.end!.subtract(const Duration(minutes: 1)))}'
                          : (p.start == null ? '' : AppTime.date(p.start!)),
                      trailing: GmTag(
                        text: p.kind == 'weekly' ? t('أسبوع', 'Week') : t('يوم', 'Day'),
                        tone: kit.accent(p.kind == 'weekly' ? AppAccent.grape : AppAccent.sky),
                      ),
                    ),
                    if (p.empty)
                      Text(t('لا بطل: لم يكتمل عدد اللاعبين', 'No champion: not enough players'), style: AppType.meta(context).copyWith(color: c.textMedium))
                    else
                      for (final w in p.winners)
                        GmLeaderRow(rank: w.rank, name: w.name, initial: w.initial, points: w.points, tone: toneOf(w.rank), me: w.isMe),
                  ]),
                ),
              ),
          ]);
        }),
      if (onMore != null || loadingMore) ...[
        const SizedBox(height: AppSpace.sm),
        AppButton.ghost(
          key: const ValueKey('champions.past.more'),
          label: t('عرض المزيد', 'Show more'),
          busy: loadingMore,
          onPressed: onMore,
        ),
      ],
    ]);
  }
}

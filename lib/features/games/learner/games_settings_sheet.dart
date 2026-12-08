// lib/features/games/learner/games_settings_sheet.dart — the games settings sheet (Games v4 T72): the reciter picker
// (name + a 3 s sample), the age band (editable only while it was asked, never read from the profile), the Effects /
// Music / Vibration switches of this device (GameFeedback), and the About
// credits (Tanzil.net with its link, the hadith dataset, the reciters' sources: CONTRACT §13). Also the once-only age
// ask (`needs_age`). Plain-values widgets (`GamesSettingsBody`, `AgeBandChoices`) + `show…` functions that wire them.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';
import 'package:flutter_education_app/features/games/learner/games_kit.dart' show GmTag;
import 'package:flutter_education_app/features/games/learner/games_owl.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';

import 'package:flutter_education_app/core/share/external_link.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart';
import 'package:flutter_education_app/features/games/games_api.dart' show GamesApi, gamesErrorText, kGamesLeaderboardFeatureKey;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart';

const kTanzilUrl = 'https://tanzil.net';

/// The four bands of CONTRACT §8 and their labels.
const kAgeBands = ['6-9', '10-13', '14-17', '18+'];

String ageBandLabel(String band) => switch (band) {
      '6-9' => t('٦ – ٩ سنوات', '6 to 9 years'),
      '10-13' => t('١٠ – ١٣ سنة', '10 to 13 years'),
      '14-17' => t('١٤ – ١٧ سنة', '14 to 17 years'),
      _ => t('١٨ سنة فأكثر', '18 and over'),
    };

/// "Quran text: Tanzil.net" with its link: visible under the Quran levels (the licence asks for the source and a link).
class TanzilCredit extends StatelessWidget {
  const TanzilCredit({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      link: true,
      label: t('نص القرآن من Tanzil.net', 'Quran text from Tanzil.net'),
      excludeSemantics: true,
      child: InkWell(
        key: const ValueKey('games.v4.tanzil'),
        borderRadius: AppRadius.chipAll,
        onTap: () => openExternalLink(kTanzilUrl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Center(
            child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.xs, children: [
              Icon(Icons.menu_book_rounded, size: AppIconSize.sm, color: c.textLight),
              Text('${t('نص القرآن', 'Quran text')}: ', style: AppType.meta(context)),
              Text('Tanzil.net', style: AppType.meta(context).copyWith(color: c.primary, decoration: TextDecoration.underline)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The band alone ("14–17"), for the settings' track.
String ageBandShort(String band) => appDigits(band.replaceAll('-', '–'));

/// The once-only ask's choices: the four bands over what each gives.
class AgeBandChoices extends StatelessWidget {
  const AgeBandChoices({super.key, required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => GameChoiceGrid(
        keyPrefix: 'games.v4.age',
        value: value,
        onChanged: onChanged,
        items: [
          for (final b in kAgeBands)
            (key: b, title: ageBandShort(b), sub: 'c1_gm_age_${b.startsWith('18') ? '18' : b.split('-').first}'.tr, tag: null, enabled: true),
        ],
      );
}

/// One choice of a [GameChoiceGrid]; [tag] is a small pill under the text.
typedef GameChoice = ({String key, String title, String sub, String? tag, bool enabled});

/// Choices two by two (Stu2Games `sheet-age`): a bordered tile each, the chosen one tinted. Used by the age ask and by a hub's
/// levels.
class GameChoiceGrid extends StatelessWidget {
  const GameChoiceGrid({super.key, required this.items, required this.value, required this.onChanged, required this.keyPrefix});

  final List<GameChoice> items;
  final String? value;
  final ValueChanged<String>? onChanged;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final grape = c.kit.accent(AppAccent.grape);
    Widget tile(GameChoice x) {
      final on = value == x.key;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          enabled: x.enabled,
          child: Material(
            color: on ? Color.alphaBlend(grape.tint.withValues(alpha: .4), c.cardBg) : c.cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.tile),
              side: BorderSide(color: on ? grape.color : c.kit.line, width: AppBorder.focus),
            ),
            child: InkWell(
              key: ValueKey('$keyPrefix.${x.key}'),
              borderRadius: BorderRadius.circular(AppRadius.tile),
              onTap: x.enabled ? () => onChanged?.call(x.key) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.md),
                child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(x.title,
                      textAlign: TextAlign.center,
                      style: AppType.section(context).copyWith(fontSize: 22, fontWeight: FontWeight.w700, color: x.enabled ? null : c.textMedium)),
                  const SizedBox(height: AppSpace.xxs),
                  Text(x.sub, textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.textMedium)),
                  if (x.tag != null) ...[const SizedBox(height: AppSpace.xs), GmTag(text: x.tag!, tone: grape)],
                ]),
              ),
            ),
          ),
        ),
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < items.length; i += 2) ...[
        if (i > 0) const SizedBox(height: AppSpace.sm),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            tile(items[i]),
            const SizedBox(width: AppSpace.sm),
            if (i + 1 < items.length) tile(items[i + 1]) else const Spacer(),
          ]),
        ),
      ],
    ]);
  }
}

/// The ask's body with plain values: the owl, one line, the four bands.
class AgeAskBody extends StatelessWidget {
  const AgeAskBody({super.key, this.value, this.onChanged});

  final String? value;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const Center(child: GamesOwl(width: 120, equipped: {'outfit': 'scarf'})),
        const SizedBox(height: AppSpace.md),
        Text('c1_gm_age_sub'.tr, textAlign: TextAlign.center, style: AppType.body(context).copyWith(fontSize: 15, height: 1.8, color: context.colors.textDark)),
        const SizedBox(height: AppSpace.md),
        AgeBandChoices(value: value, onChanged: onChanged),
      ]);
}

/// The sheet's body with plain values.
class GamesSettingsBody extends StatelessWidget {
  const GamesSettingsBody({
    super.key,
    required this.reciters,
    required this.selectedReciter,
    this.onReciter,
    this.onSample,
    this.sampling,
    this.reciterError,
    this.ageBand,
    this.ageEditable = false,
    this.onAge,
    this.boardVisible,
    this.onBoardVisible,
  });

  /// "Show me on the leaderboards" (null: no switch, an older server or the boards are off).
  final bool? boardVisible;
  final ValueChanged<bool>? onBoardVisible;

  /// Null while loading.
  final List<GameReciter>? reciters;
  final String? selectedReciter, reciterError;
  final ValueChanged<GameReciter>? onReciter, onSample;

  /// The key of the reciter whose sample plays now.
  final String? sampling;
  final String? ageBand;
  final bool ageEditable;
  final ValueChanged<String>? onAge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final list = reciters;
    final fb = GameFeedback.instance;
    final sky = c.kit.accent(AppAccent.sky);
    final label = AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark);
    GameReciter? current;
    for (final r in list ?? const <GameReciter>[]) {
      if (r.key == selectedReciter) current = r;
    }
    String nameOf(GameReciter r) => t(r.nameAr.isEmpty ? r.nameEn : r.nameAr, r.nameEn.isEmpty ? r.nameAr : r.nameEn);
    Widget ruled(Widget child) => DecoratedBox(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline))),
          child: child,
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('c1_gm_reciter'.tr, style: label),
      const SizedBox(height: AppSpace.xs),
      if (list == null)
        const AppListSkeleton(items: 1, padding: EdgeInsets.zero)
      else if (list.isEmpty)
        Text(reciterError ?? t('لا قرّاء متاحون الآن', 'No reciters available now'), style: AppType.body(context))
      else ...[
        LayoutBuilder(builder: (context, box) {
          final picker = AppDropdown<String>(
            key: const ValueKey('games.v4.reciter'),
            value: current?.key,
            items: [for (final r in list) DropdownMenuItem(value: r.key, child: Text(nameOf(r)))],
            onChanged: onReciter == null ? null : (k) => onReciter!(list.firstWhere((r) => r.key == k)),
          );
          if (current?.sample == null || onSample == null) return picker;
          // a small phone with large text: the sample goes under the picker
          final tight = box.maxWidth < MediaQuery.textScalerOf(context).scale(AppWidth.form.max / 2);
          final sample = AppButton.ghost(
            key: ValueKey('games.v4.sample.${current!.key}'),
            label: 'c1_gm_sample'.tr,
            glyph: sampling == current.key ? 'sound' : 'playtri',
            size: AppButtonSize.sm,
            expand: tight,
            onPressed: () => onSample!(current!),
          );
          return tight
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [picker, const SizedBox(height: AppSpace.xs), sample])
              : Row(children: [Expanded(child: picker), const SizedBox(width: AppSpace.xs), sample]);
        }),
      ],
      const SizedBox(height: AppSpace.md),
      Text(t('الفئة العمرية', 'Age group'), style: label),
      const SizedBox(height: AppSpace.xs),
      if (ageEditable)
        AppTabs(
          key: const ValueKey('games.v4.age.tabs'),
          expand: true,
          items: [for (final b in kAgeBands) AppTabItem(ageBandShort(b))],
          index: math.max(0, kAgeBands.indexOf(ageBand ?? '')),
          onChanged: (i) => onAge?.call(kAgeBands[i]),
        )
      else
        Text(ageBand == null ? t('غير محددة', 'Not set') : '${ageBandLabel(ageBand!)}${t('، ', ', ')}${t('من بيانات حسابك', 'from your account')}',
            key: const ValueKey('games.v4.age.fixed'), style: AppType.body(context)),
      const SizedBox(height: AppSpace.sm),
      if (!gameSoundsOff()) ...[
        ruled(ValueListenableBuilder<bool>(
          valueListenable: fb.muted,
          builder: (context, muted, _) => AppSwitchTile(
            key: const ValueKey('games.settings.sound'),
            title: 'hub_games_effects'.tr,
            glyph: 'sound',
            value: !muted,
            onChanged: (on) => fb.setMuted(!on),
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          ),
        )),
        ruled(ValueListenableBuilder<bool>(
          valueListenable: fb.musicOn,
          builder: (context, on, _) => AppSwitchTile(
            key: const ValueKey('games.settings.music'),
            title: 'hub_games_music'.tr,
            icon: Icons.music_note_rounded,
            value: on,
            onChanged: fb.setMusic,
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          ),
        )),
      ],
      if (gameTouchLikely())
        ruled(ValueListenableBuilder<bool>(
          valueListenable: fb.hapticsOn,
          builder: (context, on, _) => AppSwitchTile(
            key: const ValueKey('games.settings.haptics'),
            title: 'v5_game_haptics'.tr,
            glyph: 'phone',
            value: on,
            onChanged: fb.setHaptics,
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          ),
        )),
      if (boardVisible != null)
        ruled(AppSwitchTile(
          key: const ValueKey('games.settings.board'),
          title: t('أظهرني في لوحات المتصدرين', 'Show me on leaderboards'),
          glyph: 'eye',
          value: boardVisible!,
          onChanged: onBoardVisible,
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        )),
      const SizedBox(height: AppSpace.sm),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
        decoration: BoxDecoration(color: sky.tint, borderRadius: AppRadius.controlAll),
        child: Row(children: [
          Icon(Icons.info_outline_rounded, size: AppIconSize.sm, color: sky.ink),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text('c1_gm_quran_quiet'.tr, style: AppType.label(context).copyWith(color: sky.ink))),
        ]),
      ),
      const SizedBox(height: AppSpace.md),
      const _About(),
    ]);
  }
}

/// "About the games" as one row; the sources and their licences unfold under it.
class _About extends StatefulWidget {
  const _About();

  @override
  State<_About> createState() => _AboutState();
}

class _AboutState extends State<_About> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Semantics(
        button: true,
        expanded: _open,
        child: InkWell(
          key: const ValueKey('games.settings.about'),
          borderRadius: AppRadius.controlAll,
          onTap: () => setState(() => _open = !_open),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            child: Row(children: [
              Icon(Icons.info_outline_rounded, size: AppIconSize.md, color: c.textDark),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(t('عن الألعاب', 'About the games'), style: AppType.row(context).copyWith(fontWeight: FontWeight.w700))),
              Icon(_open ? Icons.expand_more_rounded : Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textDark),
            ]),
          ),
        ),
      ),
      if (_open) ...[
        const SizedBox(height: AppSpace.xs),
        _Credit(
          icon: Icons.menu_book_rounded,
          title: t('نص القرآن: Tanzil.net', 'Quran text: Tanzil.net'),
          body: t('نص المصحف العثماني من tanzil.net (رخصة المشاع الإبداعي ${appDigits('3.0')}، بلا تعديل).', 'The Uthmani text from tanzil.net (Creative Commons Attribution 3.0, unchanged).'),
          action: const TanzilCredit(),
        ),
        _Credit(
          icon: Icons.format_quote_rounded,
          title: t('الحديث', 'Hadith'),
          body: t('صحيح البخاري وصحيح مسلم من مشروع hadith-api (مشاع عام).', 'Sahih al-Bukhari and Sahih Muslim from the hadith-api project (public domain).'),
        ),
        _Credit(
          icon: Icons.record_voice_over_rounded,
          title: t('التلاوات', 'Recitations'),
          body: t('مشاري العفاسي والحصري (المعلّم) من everyayah.com، ومختار الحاج من mp3quran.net. تُبثّ من مصدرها ولا تُعاد استضافتها، وحقوق التلاوة لأصحابها.',
              'Mishary Alafasy and Al-Husary (Muallim) from everyayah.com, Mukhtar Al-Haj from mp3quran.net. Streamed from their source, never re-hosted; the rights stay with the reciters.'),
        ),
      ],
    ]);
  }
}

class _Credit extends StatelessWidget {
  const _Credit({required this.icon, required this.title, required this.body, this.action});
  final IconData icon;
  final String title, body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: AppIconSize.md, color: context.colors.textLight),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppType.row(context)),
              const SizedBox(height: AppSpace.xxs),
              Text(body, style: AppType.meta(context)),
              if (action != null) Align(alignment: AlignmentDirectional.centerStart, child: action!),
            ]),
          ),
        ]),
      );
}

/// The settings sheet: loads the reciters, saves the picks through [api].
Future<V4Profile?> showGamesSettingsSheet(BuildContext context, {required V4Profile profile, GamesV4Api? api, GameAudio? audio}) {
  return showAppSheet<V4Profile>(context, (ctx) => _SettingsHost(profile: profile, api: api ?? GamesV4Api(), audio: audio ?? GameAudio.instance));
}

class _SettingsHost extends StatefulWidget {
  const _SettingsHost({required this.profile, required this.api, required this.audio});
  final V4Profile profile;
  final GamesV4Api api;
  final GameAudio audio;

  @override
  State<_SettingsHost> createState() => _SettingsHostState();
}

class _SettingsHostState extends State<_SettingsHost> {
  late V4Profile _p = widget.profile;
  List<GameReciter>? _reciters;
  String? _selected, _sampling, _error;
  late bool? _board = AppConfig.disableList.contains(kGamesLeaderboardFeatureKey) ? null : widget.profile.boardVisible;

  Future<void> _showBoard(bool on) async {
    setState(() => _board = on);
    try {
      await GamesApi().setLeaderboardVisible(on);
      widget.profile.raw['leaderboard_visible'] = on;
    } catch (e) {
      if (!mounted) return;
      setState(() => _board = !on);
      showAppNotice(gamesErrorText(e), error: true);
    }
  }

  @override
  void initState() {
    super.initState();
    _selected = _p.reciterKey ?? _p.reciterEffective;
    widget.audio.loadReciters().then((l) {
      if (mounted) setState(() => _reciters = l.items);
    }).catchError((Object e) {
      if (mounted) {
        setState(() {
          _reciters = const [];
          _error = gamesErrorText(e);
        });
      }
    });
  }

  Future<void> _pick(GameReciter r) async {
    final before = _selected;
    setState(() => _selected = r.key);
    try {
      _p = await widget.api.saveProfile(reciterKey: r.key);
    } catch (e) {
      if (!mounted) return;
      setState(() => _selected = before);
      showAppNotice(gamesErrorText(e), error: true);
    }
  }

  Future<void> _sample(GameReciter r) async {
    setState(() => _sampling = r.key);
    try {
      await widget.audio.playSample(r);
    } catch (_) {}
    await Future<void>.delayed(const Duration(seconds: 3));
    if (mounted && _sampling == r.key) setState(() => _sampling = null);
  }

  Future<void> _age(String b) async {
    try {
      final p = await widget.api.saveProfile(ageBand: b);
      if (mounted) setState(() => _p = p);
    } catch (e) {
      if (mounted) showAppNotice(gamesErrorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editable = _p.ageSource == null || _p.ageSource == 'asked';
    return AppSheetContent(
      title: t('إعدادات الألعاب', 'Games settings'),
      headerTrailing: const HelpInfoButton(pageId: 'games.settings'),
      children: [
        GamesSettingsBody(
        reciters: _reciters,
        reciterError: _error,
        selectedReciter: _selected,
        onReciter: _pick,
        onSample: _sample,
        sampling: _sampling,
        ageBand: _p.ageBand,
        ageEditable: editable,
        onAge: _age,
        boardVisible: _board,
        onBoardVisible: _showBoard,
        ),
      ],
    );
  }
}

/// The once-only age ask (`needs_age`): the band only. Returns the saved profile, or null when dismissed.
Future<V4Profile?> showAgeBandAsk(BuildContext context, {GamesV4Api? api}) {
  final a = api ?? GamesV4Api();
  String? band;
  var busy = false;
  return showAppSheet<V4Profile>(
    context,
    (ctx) => StatefulBuilder(builder: (ctx, set) {
      Future<void> save() async {
        set(() => busy = true);
        try {
          final p = await a.saveProfile(ageBand: band);
          if (ctx.mounted) Navigator.of(ctx).pop(p);
        } catch (e) {
          if (ctx.mounted) set(() => busy = false);
          showAppNotice(gamesErrorText(e), error: true);
        }
      }

      return AppSheetContent(
        title: t('كم عمرك؟', 'How old are you?'),
        footer: AppButton.primary(
          key: const ValueKey('games.v4.age.go'),
          label: 'c1_gm_age_go'.tr,
          expand: true,
          busy: busy,
          onPressed: band == null || busy ? null : save,
        ),
        children: [
          AgeAskBody(value: band, onChanged: (b) => set(() => band = b)),
        ],
      );
    }),
  );
}

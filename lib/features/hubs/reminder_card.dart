// lib/features/hubs/reminder_card.dart — the daily ayah / hadith card (hubs U4), in the look of the student home's cards.
//
//   HubReminderCard   plain values. The home gives it `reminder` of GET /me/home (no request of its own); no reminder
//                     from the server = no card. [onSeen] once, when the card was on screen for [dwell]
//   hubReminderOf()   the card's reminder from a /me/home answer: null with a switch off, and from another day's answer
//                     (the copy kept on the device)
//   HubReminderSlot   the same card for a page that does not hold /me/home: asks GET /me/reminder/next
//
// The texts are drawn whole and exactly as sent. A hadith shows `source_ref` as it is: the collection's numbers follow
// the data's own numbering, so "collection + number" is never put together here.
library;

import 'dart:async' show Timer;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/core/home/me_home.dart' show MeHome;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show quranFontGate;
import 'package:flutter_education_app/features/games/paths/path_kit.dart' show AyahText;
import 'package:flutter_education_app/features/games/paths/paths_api.dart' show PathAyah;
import 'package:flutter_education_app/features/quran/quran_api.dart' show kQuranTabKey;
import 'package:flutter_education_app/features/quran/reader/quran_place.dart' show quranJoin, quranSurahTitle;
import 'package:flutter_education_app/utils/widget/view_as_state.dart';

import 'reminders_hub.dart';
import 'sources_page.dart' show QuranSourceLine;

bool hubReminderOff() => AppConfig.disableList.contains(kQuranTabKey) || quranRemindersOff();

HubReminder? hubReminderOf(MeHome home, DateTime nowUtc) {
  if (hubReminderOff()) return null;
  final w = AppTime.toZone(nowUtc);
  final today = DateTime.utc(w.year, w.month, w.day).toIso8601String().substring(0, 10);
  if (home.todayDate.isNotEmpty && home.todayDate != today) return null;
  return HubReminder.from(home.raw['reminder']);
}

/// Marks it seen; a failure only means the server asks again. "View as" never marks for the student.
void hubReminderSeen(int id, {RemindersHubApi? api}) {
  if (ViewAsState.active) return;
  (api ?? RemindersHubApi()).seen(id).catchError((_) {});
}

class HubReminderCard extends StatefulWidget {
  const HubReminderCard({super.key, required this.reminder, this.onSeen, this.onRead, this.onSettings, this.bare = false});

  /// How long it must be on screen to count as seen. It also keeps the call away from the page's first frames.
  static const dwell = Duration(seconds: 1);

  /// Drawn inside another card (the Quran tab's journey block): no card of its own, the title a step smaller.
  final bool bare;

  final HubReminder reminder;
  final ValueChanged<int>? onSeen;

  /// Opens the ayat in the reader.
  final void Function(ReminderAyah ayah)? onRead;
  final VoidCallback? onSettings;

  @override
  State<HubReminderCard> createState() => _HubReminderCardState();
}

class _HubReminderCardState extends State<HubReminderCard> {
  ScrollPosition? _position;
  late bool _told = widget.reminder.seen;
  bool _waiting = false;
  Timer? _dwell;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // a tab or a route that comes to the front builds again, and looks again
    TickerMode.valuesOf(context);
    ModalRoute.of(context);
    _listen(Scrollable.maybeOf(context)?.position);
  }

  @override
  void didUpdateWidget(HubReminderCard old) {
    super.didUpdateWidget(old);
    final a = old.reminder, b = widget.reminder;
    if (b.seen) {
      _told = true;
    } else if (a.id != b.id || a.seen) {
      _told = false; // another reminder, or the same one on a new day
      _dwell?.cancel();
      _dwell = null;
    }
    _listen(_position);
  }

  void _listen(ScrollPosition? p) {
    _position?.removeListener(_lookSoon);
    _position = p;
    if (!_told) p?.addListener(_lookSoon);
  }

  @override
  void dispose() {
    _position?.removeListener(_lookSoon);
    _dwell?.cancel();
    super.dispose();
  }

  /// After the frame: a scroll position tells its listeners before the new layout, so a jump would be measured too early.
  void _lookSoon() {
    if (_waiting) return;
    _waiting = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _waiting = false;
      _look();
    });
  }

  /// On screen = in front, and most of the card (or half of a short window) is inside the window.
  bool get _onScreen {
    if (!mounted || !TickerMode.valuesOf(context).enabled || ModalRoute.of(context)?.isCurrent == false) return false;
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed) return false;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final screen = MediaQuery.sizeOf(context).height;
    final top = box.localToGlobal(Offset.zero).dy;
    final shown = (top + box.size.height).clamp(0.0, screen) - top.clamp(0.0, screen);
    final most = box.size.height * 0.6;
    return shown >= (most < screen / 2 ? most : screen / 2);
  }

  void _look() {
    if (_told || !_onScreen) {
      _dwell?.cancel();
      _dwell = null;
      return;
    }
    _dwell ??= Timer(HubReminderCard.dwell, () {
      _dwell = null;
      if (_told || !_onScreen) return;
      _told = true;
      _listen(_position);
      widget.onSeen?.call(widget.reminder.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_told) _lookSoon();
    return AppAreaScope(area: AppArea.quran, budget: false, child: Builder(builder: _card));
  }

  Widget _card(BuildContext context) {
    final c = context.colors;
    final r = widget.reminder;
    final area = AppAreaScope.of(context);
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    final pad = phone ? StuHome.cardPadPhone : StuHome.cardPadWide;
    final slack = widget.onSettings == null ? 0.0 : StuHome.headSlack;
    final ayah = r.ayah;
    final ref = ayah == null ? r.sourceRef : _ayahRef(ayah);
    final ink = appInkOn(context, c.textDark, area.tint);
    final bare = widget.bare;
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text('hub_rem_title'.tr,
                  style: (bare ? StuHomeType.tileTitle(context) : StuHomeType.cardTitle(context)).copyWith(color: c.textDark)),
            ),
          ),
          if (widget.onSettings != null)
            TextButton(
              key: const ValueKey('home.reminder.settings'),
              onPressed: widget.onSettings,
              style: TextButton.styleFrom(
                minimumSize: const Size(AppTouch.min, AppTouch.min),
                padding: EdgeInsets.zero,
                alignment: AlignmentDirectional.centerEnd,
                foregroundColor: area.ink,
              ),
              child: Text('hub_rem_settings'.tr, style: StuHomeType.link(context).copyWith(color: area.ink)),
            ),
        ]),
        SizedBox(height: StuHome.cardInnerGap - slack),
        Container(
          padding: EdgeInsets.all(pad),
          decoration: BoxDecoration(color: area.tint, borderRadius: BorderRadius.circular(StuHome.ccRadius)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (ayah != null)
              quranFontGate(Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                for (final a in ayah.ayat)
                  AyahText(
                    ayah: PathAyah(surah: ayah.surah, ayah: a.ayah, text: a.text),
                    size: phone ? 18 : 21,
                    textAlign: TextAlign.center,
                    color: ink,
                  ),
              ]))
            else
              Text(
                r.hadith?.text ?? '',
                key: const ValueKey('home.reminder.hadith'),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: AppType.bodyStrong(context).copyWith(height: 1.9, color: ink, fontFamilyFallback: AppFonts.fallback), // Arabic in the English app too
              ),
            if (ref.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xs),
              Text(
                ref,
                key: const ValueKey('home.reminder.ref'),
                textAlign: TextAlign.center,
                style: StuHomeType.tileNext(context).copyWith(color: appInkOn(context, area.ink, area.tint), fontFamilyFallback: AppFonts.fallback),
              ),
            ],
          ]),
        ),
        if (r.note != null) ...[
          const SizedBox(height: AppSpace.sm),
          Text(r.note!, style: AppType.body(context).copyWith(color: c.textMedium, fontFamilyFallback: AppFonts.fallback)),
        ],
        if (ayah != null) ...[
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (widget.onRead != null)
              AppButton.tonal(
                key: const ValueKey('home.reminder.read'),
                label: 'hub_rem_read'.tr,
                icon: Icons.menu_book_rounded,
                size: AppButtonSize.sm,
                onPressed: () => widget.onRead!(ayah),
              ),
            IntrinsicWidth(child: QuranSourceLine(source: ayah.attribution)),
          ]),
        ],
      ]);
    if (bare) return KeyedSubtree(key: const ValueKey('home.reminder'), child: body);
    return AppCard(
      key: const ValueKey('home.reminder'),
      padding: EdgeInsets.fromLTRB(pad, pad - slack, pad, pad),
      child: body,
    );
  }

  static String _ayahRef(ReminderAyah a) => quranJoin([
        quranSurahTitle(a.surahName.text),
        a.to > a.from
            ? 'hub_rem_ayat_n'.tr.replaceAll('{a}', appDigits('${a.from}')).replaceAll('{b}', appDigits('${a.to}'))
            : 'hub_q_ayah_n'.tr.replaceAll('{n}', appDigits('${a.from}')),
      ]);
}

/// Nothing until the server sent a reminder for today.
class HubReminderSlot extends StatefulWidget {
  const HubReminderSlot({super.key, this.api, this.onRead, this.onSettings, this.padding = EdgeInsets.zero});

  final RemindersHubApi? api;
  final void Function(ReminderAyah ayah)? onRead;
  final VoidCallback? onSettings;

  /// Around the card, only while there is one.
  final EdgeInsetsGeometry padding;

  @override
  State<HubReminderSlot> createState() => _HubReminderSlotState();
}

class _HubReminderSlotState extends State<HubReminderSlot> {
  late final RemindersHubApi _api = widget.api ?? RemindersHubApi();
  HubReminder? _reminder;

  @override
  void initState() {
    super.initState();
    if (hubReminderOff()) return;
    _api.next().then((s) {
      if (mounted) setState(() => _reminder = s.reminder);
    }, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final r = _reminder;
    if (r == null || hubReminderOff()) return const SizedBox.shrink();
    return Padding(
      padding: widget.padding,
      child: HubReminderCard(
        reminder: r,
        onSeen: (id) => hubReminderSeen(id, api: _api),
        onRead: widget.onRead,
        onSettings: widget.onSettings,
      ),
    );
  }
}

// lib/features/profile/private/quran_settings_page.dart — More › Settings › Quran section (hubs U4; kill switch
// `student_tab_quran`): the student's own switch of the section, and the daily reminder.
//
//   QuranSettingsTile   the row (it draws no state, so the More page asks nothing)
//   QuranSettingsPage   GET / PUT /me/quran/hub, and GET /me/reminder/next for the line about the next reminder
//   QuranSettingsView   the rows with plain values
//   quranHubChanged()   the section or the reminder changed: the home is asked again, [quranHubEpoch] tells the others
//
// The state stays in the page (it may have been set by a private choice): no cache, no provider. The server has no hour
// for the reminder: its notification goes out in the morning, after the platform's quiet hours.
library;

import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/home/me_home.dart' show MeHomeService;
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_settings_drill.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show ErrorRetry;
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/hubs/reminders_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart' show kQuranTabKey;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// Counts the changes; it says nothing about the state (a page that shows the section reads it again).
final ValueNotifier<int> quranHubEpoch = ValueNotifier<int>(0);

void quranHubChanged() {
  quranHubEpoch.value++;
  if (MeHomeService.instance.home != null) unawaited(MeHomeService.instance.refresh()); // the reminder's card
}

Future<void> openQuranSettings(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(
    settings: const RouteSettings(name: '/profile/quran'), builder: (_) => const QuranSettingsPage()));

class QuranSettingsTile extends StatelessWidget implements AppSettingsVisibility {
  const QuranSettingsTile({super.key});

  @override
  bool get visibleNow => !AppConfig.disableList.contains(kQuranTabKey);

  @override
  Widget build(BuildContext context) => AppSettingsTile(
        key: const ValueKey('profile.quran'),
        featureKey: kQuranTabKey,
        icon: Icons.menu_book_rounded,
        label: 'hub_qs_title'.tr,
        subtitle: 'hub_qs_tile_sub'.tr,
        keywords: 'quran reminder ayah hadith قرآن تذكير آية حديث',
        onTap: () => openQuranSettings(context),
      );
}

class QuranSettingsPage extends StatefulWidget {
  const QuranSettingsPage({super.key, this.hub, this.reminders});

  final QuranHubApi? hub;
  final RemindersHubApi? reminders;

  @override
  State<QuranSettingsPage> createState() => _QuranSettingsPageState();
}

class _QuranSettingsPageState extends State<QuranSettingsPage> {
  late final QuranHubApi _api = widget.hub ?? QuranHubApi();
  late final RemindersHubApi _reminders = widget.reminders ?? RemindersHubApi();
  QuranHubState? _state;
  HubReminderState? _next;
  String? _error;
  bool _busy = false;

  /// The days a week to come back to when the reminder is switched on again.
  int _days = 7;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      _take(await _api.hub());
    } catch (e) {
      if (mounted) setState(() => _error = apiErrorText(ApiException.from(e)));
    }
  }

  void _take(QuranHubState s) {
    if (!mounted) return;
    setState(() {
      _state = s;
      _next = null;
      if (s.reminderPerWeek > 0) _days = s.reminderPerWeek;
    });
    if (s.enabled && s.reminders && s.reminderPerWeek > 0 && !quranRemindersOff()) _loadNext();
  }

  Future<void> _loadNext() async {
    final asked = _state;
    try {
      final n = await _reminders.next();
      if (mounted && identical(asked, _state)) setState(() => _next = n);
    } catch (_) {} // only a line of help
  }

  Future<void> _save({bool? enabled, int? perWeek, List<String>? kinds, bool? notify}) async {
    if (_busy || offlineBlocked()) return;
    setState(() => _busy = true);
    try {
      final s = await _api.saveHub(enabled: enabled, reminderPerWeek: perWeek, reminderKinds: kinds, notify: notify);
      quranHubChanged();
      _take(s);
    } catch (e) {
      showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDays() async {
    final s = _state;
    if (s == null) return;
    final n = await showAppPickSheet<int>(context,
        title: 'hub_qs_days'.tr, options: {for (var d = 7; d >= 1; d--) d: quranReminderDays(d)}, current: s.reminderPerWeek);
    if (n != null && n != s.reminderPerWeek) await _save(perWeek: n);
  }

  @override
  Widget build(BuildContext context) {
    final s = _state;
    return SdArea(
      area: AppArea.quran,
      child: BasePage(
        key: const ValueKey(kQuranTabKey),
        appBar: ScreenAppBar(title: 'hub_qs_title'.tr, helpPageId: 'quran.settings'),
        child: SdHeroColumn(
          title: 'hub_qs_title'.tr,
          subtitle: 'hub_qs_tile_sub'.tr,
          child: s == null
            ? (_error != null ? ErrorRetry(message: _error!, onRetry: _load) : const AppListSkeleton(items: 4))
            : QuranSettingsView(
                state: s,
                next: _next,
                busy: _busy,
                onEnabled: (v) => _save(enabled: v),
                onReminder: (v) => _save(perWeek: v ? _days : 0, kinds: v && s.reminderKinds.isEmpty ? const ['ayah'] : null),
                onDays: _pickDays,
                onKinds: (k) => _save(kinds: k),
                onNotify: (v) => _save(notify: v),
              ),
        ),
      ),
    );
  }
}

/// "Every day" · "3 days a week".
String quranReminderDays(int n) => n >= 7
    ? 'hub_qs_every_day'.tr
    : appDigits(countText(n,
        ar1: 'يوم واحد في الأسبوع',
        ar2: 'يومان في الأسبوع',
        arFew: '$n أيام في الأسبوع',
        arMany: '$n يومًا في الأسبوع',
        en1: '1 day a week',
        en: '$n days a week'));

class QuranSettingsView extends StatelessWidget {
  const QuranSettingsView({
    super.key,
    required this.state,
    this.next,
    this.busy = false,
    this.onEnabled,
    this.onReminder,
    this.onDays,
    this.onKinds,
    this.onNotify,
  });

  final QuranHubState state;
  final HubReminderState? next;
  final bool busy;
  final ValueChanged<bool>? onEnabled, onReminder, onNotify;
  final VoidCallback? onDays;
  final ValueChanged<List<String>>? onKinds;

  String? get _nextLine => switch (next?.state) {
        'ready' => 'hub_qs_next_ready'.tr,
        'not_today' when next?.nextDate != null =>
          'hub_qs_next_on'.tr.replaceAll('{d}', AppTime.wall(next!.nextDate!, pattern: 'EEEE d MMMM')),
        'empty' => 'hub_qs_next_empty'.tr,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = state;
    final on = s.reminderPerWeek > 0 && s.reminderKinds.isNotEmpty;
    Widget toggle(String id, IconData icon, String label, String? sub, bool value, ValueChanged<bool>? set) => AppSettingsTile(
          key: ValueKey('quran.set.$id'),
          icon: icon,
          label: label,
          subtitle: sub,
          trailing: AppSwitch(value: value, onChanged: busy ? null : set, semanticLabel: label),
        );
    // the last kind cannot be switched off: that is the reminder's own switch
    Widget kind(String id, IconData icon, String label) {
      final has = s.reminderKinds.contains(id);
      final last = has && s.reminderKinds.length == 1;
      List<String> withKind(bool v) => [
            for (final k in const ['ayah', 'hadith'])
              if (k == id ? v : s.reminderKinds.contains(k)) k,
          ];
      return toggle(id, icon, label, null, has, onKinds == null || last ? null : (v) => onKinds!(withKind(v)));
    }

    final line = _nextLine;
    return AppSettingsPage(
      groups: [
        AppSettingsGroup(title: 'hub_qs_section'.tr, spaceAbove: false, children: [
          toggle('enabled', Icons.menu_book_rounded, 'hub_qs_title'.tr, 'hub_qs_enabled_sub'.tr, s.enabled, onEnabled),
        ]),
        if (s.enabled && s.reminders && !quranRemindersOff())
          AppSettingsGroup(title: 'hub_rem_title'.tr, children: [
            toggle('reminder', Icons.wb_sunny_outlined, 'hub_qs_reminder'.tr, 'hub_qs_reminder_sub'.tr, on, onReminder),
            if (on) ...[
              AppSettingsTile(
                key: const ValueKey('quran.set.days'),
                icon: Icons.calendar_month_rounded,
                label: 'hub_qs_days'.tr,
                subtitle: quranReminderDays(s.reminderPerWeek),
                onTap: busy ? null : onDays,
              ),
              kind('ayah', Icons.auto_stories_outlined, 'hub_qs_kind_ayah'.tr),
              kind('hadith', Icons.format_quote_rounded, 'hub_qs_kind_hadith'.tr),
              toggle('notify', Icons.notifications_none_rounded, 'hub_qs_notify'.tr, 'hub_qs_notify_sub'.tr, s.notify, onNotify),
            ],
          ]),
      ],
      footer: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (on && s.enabled && line != null) ...[
          Text(line, key: const ValueKey('quran.set.next'), style: AppType.body(context)),
          const SizedBox(height: AppSpace.sm),
        ],
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.lock_outline_rounded, size: AppIconSize.sm, color: c.textMedium),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text('hub_q_off_private'.tr, style: AppType.meta(context).copyWith(color: c.textMedium))),
        ]),
      ]),
    );
  }
}

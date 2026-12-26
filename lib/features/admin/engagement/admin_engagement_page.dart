// lib/features/admin/engagement/admin_engagement_page.dart — the super admin's engagement settings (V5 E5, owner
// decisions 9 and 10): the come-back reminders (days without activity, a weekly cap, channels, quiet hours, the
// message in both languages with a live preview), the course milestones a student may share and the reward rule
// that pays the coupon, and the parents' weekly games summary (the games module's `parent_summary`, which lost its
// page with the play break).
//
//   GET|PUT /api/v1/admin/engagement/settings        (EngagementApi; 400 engagement_bad_value {key})
//   GET     /api/v1/admin/rewards/rules              the rule picker (AdminRewardsApi)
//   GET|PUT /api/v1/admin/module-settings/games      parent_summary at platform scope (ModuleSettingsApi; the PUT
//                                                    sends the platform row's other values back unchanged)
//
// Kill switch admin.engagement (the hub entry and the page's BasePage key). Every value is checked here first with
// the server's ranges (EngagementSettings.problems) so Save names the field instead of a bare 400.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_time_picker.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/engagement/engagement_api.dart';

import '../admin_page.dart';
import '../modules/module_settings_api.dart';
import '../rewards/admin_rewards_api.dart';
import '../rewards/admin_rewards_page.dart' show rewardTriggerName;
import '../sup/sup_kit.dart';

/// The notice's title the server sends (features/engagement/settings.py TITLE_AR / TITLE_EN).
String engageNoticeTitle() => 'v5_engage_notice_title'.tr;

/// "50 % · 100 %" for a milestone set.
String milestoneSetLabel(String set) => set.split(',').map((m) => '${m.trim()}%').join(' · ');

/// The field name of a settings key (the error of a refused value names it).
String engageFieldName(String key) => switch (key) {
      'inactive_days' => 'v5_engage_f_inactive'.tr,
      'weekly_cap' => 'v5_engage_f_cap'.tr,
      'quiet_from_min' => 'v5_engage_f_quiet_from'.tr,
      'quiet_to_min' => 'v5_engage_f_quiet_to'.tr,
      'channels' => 'v5_engage_f_channels'.tr,
      'copy_ar' => 'v5_engage_f_copy_ar'.tr,
      'copy_en' => 'v5_engage_f_copy_en'.tr,
      'milestones' => 'v5_engage_f_milestones'.tr,
      'share_reward_rule_id' => 'v5_engage_f_rule'.tr,
      _ => key,
    };

/// A reward rule the share may pay with (the server refuses others, 400 engagement_bad_value): a milestone rule that
/// gives a coupon (percent or fixed) at once, not one locked until friends join.
bool engageRuleEligible(RewardRule r) =>
    r.id != null &&
    r.trigger == 'milestone' &&
    (r.rewardKind == 'coupon_percent' || r.rewardKind == 'coupon_fixed') &&
    (r.unlockReferrals ?? 0) <= 0;

String engageChannelName(String v) => switch (v) {
      'push' => 'v5_engage_ch_push'.tr,
      'in_app' => 'v5_engage_ch_in_app'.tr,
      _ => 'v5_engage_ch_both'.tr,
    };

class AdminEngagementPage extends StatefulWidget {
  const AdminEngagementPage({super.key, this.api = const EngagementApi(), this.rewards, this.modules = const ModuleSettingsApi()});

  final EngagementApi api;
  final AdminRewardsApi? rewards;
  final ModuleSettingsApi modules;

  @override
  State<AdminEngagementPage> createState() => _AdminEngagementPageState();
}

class _AdminEngagementPageState extends State<AdminEngagementPage> {
  late final AdminRewardsApi _rewards = widget.rewards ?? AdminRewardsApi();
  final _copyAr = TextEditingController(), _copyEn = TextEditingController();

  EngagementSettings? _saved, _draft;
  List<RewardRule> _rules = const [];
  ModuleView? _games;
  bool? _parentSummary;
  String? _error;
  bool _saving = false, _tried = false;
  int _rev = 0;
  DateTime? _loadedAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _copyAr.dispose();
    _copyEn.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = await widget.api.adminSettings();
      if (!mounted) return;
      _copyAr.text = s.copyAr;
      _copyEn.text = s.copyEn;
      setState(() {
        _saved = s;
        _draft = s;
        _rev++;
        _tried = false;
        _loadedAt = DateTime.now().toUtc();
      });
    } catch (e) {
      if (!mounted) return;
      // a refresh over a drawn page keeps it (and its draft) and says why nothing changed
      if (_draft != null) showAppNotice(appErrorMessage(e), error: true);
      setState(() => _error = appErrorMessage(e));
      return;
    }
    // the rule list and the parents' switch are extras: a failure leaves their rows quieter, never the page
    try {
      final rules = await _rewards.rules();
      if (mounted) setState(() => _rules = rules);
    } catch (_) {}
    final g = await widget.modules.load('games', 'platform', null);
    if (mounted && g.value != null) {
      setState(() {
        _games = g.value;
        _parentSummary = g.value!.effective['parent_summary'] != false;
      });
    }
  }

  bool get _dirty {
    final a = _saved, b = _draft;
    if (a == null || b == null) return false;
    return a.toJson().toString() != b.toJson().toString();
  }

  void _edit(EngagementSettings Function(EngagementSettings s) f) {
    final d = _draft;
    if (d != null) setState(() => _draft = f(d));
  }

  Future<void> _save() async {
    final d = _draft;
    if (d == null) return;
    setState(() => _tried = true);
    final bad = d.problems();
    if (bad.isNotEmpty) {
      showAppNotice('v5_engage_fix'.tr.replaceAll('{field}', engageFieldName(bad.first)), error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final s = await widget.api.saveAdminSettings(d);
      if (!mounted) return;
      setState(() {
        _saved = s;
        _draft = s;
        _tried = false;
      });
      showAppNotice('v5_engage_saved'.tr);
    } catch (e) {
      final err = ApiException.from(e);
      final key = (ApiException.asMap(err.body)?['detail'] as Map?)?['key'];
      showAppNotice(
          err.code == 'engagement_bad_value' && key != null
              ? 'v5_engage_fix'.tr.replaceAll('{field}', engageFieldName('$key'))
              : appErrorMessage(e),
          error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setParentSummary(bool v) async {
    final g = _games;
    if (g == null) return;
    final was = _parentSummary;
    setState(() => _parentSummary = v);
    final r = await widget.modules.save('games', 'platform', null, {...g.values, 'parent_summary': v});
    if (!mounted) return;
    if (r.value != null) {
      setState(() => _games = r.value);
    } else {
      setState(() => _parentSummary = was);
      showAppNotice(r.error ?? appErrorMessage(null), error: true);
    }
  }

  Future<void> _pickTime(bool from) async {
    final d = _draft;
    if (d == null) return;
    final m = from ? d.quietFromMin : d.quietToMin;
    final picked = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
      // the platform's 12h / 24h, as every clock on the page (AppTime.clockMinutes)
      builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: AppTime.use24h), child: child!),
    );
    if (picked == null) return;
    final v = picked.hour * 60 + picked.minute;
    _edit((s) => from ? s.copyWith(quietFromMin: v) : s.copyWith(quietToMin: v));
  }

  @override
  Widget build(BuildContext context) {
    final d = _draft;
    final Widget body;
    if (d == null) {
      body = ListView(padding: AdminPage.bodyPadding(context), children: [
        _error == null ? const AppListSkeleton(items: 4) : AppErrorState(message: _error, onRetry: _load),
      ]);
    } else {
      body = ListView(padding: AdminPage.bodyPadding(context), children: [
        EngagementSettingsForm(
          key: ValueKey('v5.engage.admin.form.$_rev'),
          draft: d,
          copyAr: _copyAr,
          copyEn: _copyEn,
          rules: _rules,
          showErrors: _tried,
          parentSummary: _parentSummary,
          onParentSummary: _games == null ? null : _setParentSummary,
          onChanged: (s) => setState(() => _draft = s),
          onPickTime: _pickTime,
        ),
      ]);
    }
    return SupPage(
      pageKey: const ValueKey(kAdminEngagementKey),
      kicker: 'v5_engage_admin_kicker'.tr,
      title: 'v5_engage_admin_title'.tr,
      headline: 'v5_engage_admin_head'.tr,
      line: 'v5_engage_admin_line'.tr,
      width: AppWidth.reading,
      dirty: _dirty,
      updatedAt: _loadedAt,
      onRefresh: _saving ? null : _load,
      body: body,
      actions: [
        if (d != null)
          AppButton.primary(
            key: const ValueKey('v5.engage.admin.save'),
            label: 'v5_engage_save'.tr,
            busy: _saving,
            onPressed: _dirty && !_saving ? _save : null,
          ),
      ],
    );
  }
}

/// The form over plain values: [onChanged] gets the edited copy; the copy fields write through their controllers.
class EngagementSettingsForm extends StatelessWidget {
  const EngagementSettingsForm({
    super.key,
    required this.draft,
    required this.copyAr,
    required this.copyEn,
    required this.onChanged,
    this.rules = const [],
    this.showErrors = false,
    this.parentSummary,
    this.onParentSummary,
    this.onPickTime,
  });

  final EngagementSettings draft;
  final TextEditingController copyAr, copyEn;
  final ValueChanged<EngagementSettings> onChanged;
  final List<RewardRule> rules;

  /// Draws each refused value's line (after a Save).
  final bool showErrors;

  /// The parents' summary switch (null: the games settings did not load).
  final bool? parentSummary;
  final ValueChanged<bool>? onParentSummary;

  /// Opens the clock for the quiet hours' start (true) or end (false).
  final ValueChanged<bool>? onPickTime;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bad = showErrors ? draft.problems() : const <String>{};
    Widget err(String key) => bad.contains(key)
        ? Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Text('v5_engage_bad'.tr, key: ValueKey('v5.engage.admin.err.$key'), style: AppType.meta(context).copyWith(color: c.danger)),
          )
        : const SizedBox.shrink();
    Widget num(String key, int value, String label) {
      final r = kEngageRanges[key]!;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppNumberField(
          key: ValueKey('v5.engage.admin.$key'),
          initialValue: value,
          label: '$label (${r.$1}-${r.$2})',
          min: r.$1,
          max: r.$2,
          onChanged: (v) => onChanged(switch (key) {
            'inactive_days' => draft.copyWith(inactiveDays: v?.toInt() ?? -1),
            _ => draft.copyWith(weeklyCap: v?.toInt() ?? -1),
          }),
        ),
        err(key),
      ]);
    }

    final milestoneRules = [for (final r in rules) if (engageRuleEligible(r)) r];
    final lang = AppConfig.lang;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppSettingsGroup(
        title: 'v5_engage_g_nudges'.tr,
        subtitle: 'v5_engage_g_nudges_sub'.tr,
        icon: Icons.notifications_active_rounded,
        spaceAbove: false,
        children: [
          Padding(
            padding: AppSpace.card,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              num('inactive_days', draft.inactiveDays, 'v5_engage_f_inactive'.tr),
              AppSpace.gapSm,
              num('weekly_cap', draft.weeklyCap, 'v5_engage_f_cap'.tr),
              AppSpace.gapSm,
              AppDropdown<String>(
                key: const ValueKey('v5.engage.admin.channels'),
                value: draft.channels,
                decoration: InputDecoration(labelText: 'v5_engage_f_channels'.tr),
                items: [for (final ch in kEngageChannels) DropdownMenuItem(value: ch, child: Text(engageChannelName(ch)))],
                onChanged: (v) => onChanged(draft.copyWith(channels: v)),
              ),
            ]),
          ),
          AppSettingsTile(
            key: const ValueKey('v5.engage.admin.quiet_from'),
            icon: Icons.bedtime_rounded,
            label: 'v5_engage_f_quiet_from'.tr,
            subtitle: AppTime.clockMinutes(draft.quietFromMin),
            onTap: onPickTime == null ? null : () => onPickTime!(true),
          ),
          AppSettingsTile(
            key: const ValueKey('v5.engage.admin.quiet_to'),
            icon: Icons.wb_sunny_rounded,
            label: 'v5_engage_f_quiet_to'.tr,
            subtitle: draft.quietFromMin == draft.quietToMin ? 'v5_engage_no_quiet'.tr : AppTime.clockMinutes(draft.quietToMin),
            onTap: onPickTime == null ? null : () => onPickTime!(false),
          ),
        ],
      ),
      AppSettingsGroup(
        title: 'v5_engage_g_copy'.tr,
        subtitle: 'v5_engage_g_copy_sub'.tr,
        icon: Icons.chat_bubble_rounded,
        children: [
          Padding(
            padding: AppSpace.card,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // the Arabic message is typed right to left whatever the page language
              Directionality(
                textDirection: TextDirection.rtl,
                child: AppField(
                  key: const ValueKey('v5.engage.admin.copy_ar'),
                  controller: copyAr,
                  label: 'v5_engage_f_copy_ar'.tr,
                  maxLines: 3,
                  maxLength: kCopyMax,
                  onChanged: (v) => onChanged(draft.copyWith(copyAr: v)),
                ),
              ),
              err('copy_ar'),
              AppSpace.gapSm,
              AppField(
                key: const ValueKey('v5.engage.admin.copy_en'),
                controller: copyEn,
                label: 'v5_engage_f_copy_en'.tr,
                maxLines: 3,
                maxLength: kCopyMax,
                ltr: true,
                onChanged: (v) => onChanged(draft.copyWith(copyEn: v)),
              ),
              err('copy_en'),
              AppSpace.gapMd,
              Text('v5_engage_preview'.tr, style: AppType.overline(context).copyWith(color: c.textMedium)),
              AppSpace.gapXs,
              EngagementNoticePreview(
                title: engageNoticeTitle(),
                body: (lang == 'en' ? draft.copyEn : draft.copyAr).trim(),
              ),
            ]),
          ),
        ],
      ),
      AppSettingsGroup(
        title: 'v5_engage_g_milestones'.tr,
        subtitle: 'v5_engage_g_milestones_sub'.tr,
        icon: Icons.flag_rounded,
        children: [
          Padding(
            padding: AppSpace.card,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('v5_engage_f_milestones'.tr, style: AppType.label(context)),
              AppSpace.gapXs,
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                for (final m in kMilestoneChoices)
                  ChoiceChip(
                    key: ValueKey('v5.engage.admin.ms.$m'),
                    label: Directionality(textDirection: TextDirection.ltr, child: Text(milestoneSetLabel(m))),
                    selected: draft.milestones == m,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => onChanged(draft.copyWith(milestones: m)),
                  ),
              ]),
              err('milestones'),
              AppSpace.gapMd,
              AppDropdown<int>(
                key: const ValueKey('v5.engage.admin.rule'),
                value: draft.shareRewardRuleId,
                decoration: InputDecoration(labelText: 'v5_engage_f_rule'.tr),
                items: [
                  DropdownMenuItem(value: 0, child: Text('v5_engage_rule_default'.tr, overflow: TextOverflow.ellipsis)),
                  for (final r in milestoneRules)
                    if (r.id != 0)
                      DropdownMenuItem(
                        value: r.id!,
                        child: Text('#${r.id} · ${rewardTriggerName(r.trigger)} · ${r.value.toStringAsFixed(0)}${r.rewardKind == 'coupon_percent' ? '%' : ''}${r.active ? '' : ' · ${'v5_engage_rule_off'.tr}'}',
                            overflow: TextOverflow.ellipsis),
                      ),
                  if (draft.shareRewardRuleId != 0 && !milestoneRules.any((r) => r.id == draft.shareRewardRuleId))
                    DropdownMenuItem(value: draft.shareRewardRuleId, child: Text('#${draft.shareRewardRuleId}')),
                ],
                onChanged: (v) => onChanged(draft.copyWith(shareRewardRuleId: v ?? 0)),
              ),
              AppSpace.gapXs,
              Text('v5_engage_rule_hint'.tr, style: AppType.meta(context)),
            ]),
          ),
        ],
      ),
      if (parentSummary != null)
        AppSettingsGroup(
          title: 'v5_engage_g_parents'.tr,
          icon: Icons.family_restroom_rounded,
          children: [
            AppSwitchTile(
              key: const ValueKey('v5.engage.admin.parent_summary'),
              title: 'v5_engage_parent_summary'.tr,
              subtitle: 'v5_engage_parent_summary_sub'.tr,
              icon: Icons.summarize_rounded,
              value: parentSummary!,
              onChanged: onParentSummary,
            ),
          ],
        ),
    ]);
  }
}

/// What a student's phone shows: the app's mark, the title and the message (live while the admin types).
class EngagementNoticePreview extends StatelessWidget {
  const EngagementNoticePreview({super.key, required this.title, required this.body});

  final String title, body;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      key: const ValueKey('v5.engage.admin.preview'),
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.cardBg2,
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: c.divider),
        boxShadow: AppElevation.of(context, 1),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: AppSpace.xl,
          height: AppSpace.xl,
          decoration: BoxDecoration(color: c.primary, borderRadius: AppRadius.chipAll),
          child: Icon(Icons.sports_esports_rounded, size: AppIconSize.md, color: c.onHero),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
            const SizedBox(height: AppSpace.xxs),
            Text(body.isEmpty ? '—' : body, style: AppType.body(context).copyWith(color: c.textMedium)),
          ]),
        ),
      ]),
    );
  }
}

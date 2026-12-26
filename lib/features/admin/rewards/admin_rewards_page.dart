// lib/features/admin/rewards/admin_rewards_page.dart — the super admin's Rewards page (Games v3 §3.3, CONTRACT §9;
// kill switch `admin.rewards`, help page `admin.rewards`). Opened from the admin services hub (Finance group).
//
//   Rules       the reward rules: one card each (trigger, who, reward, limits) with an AppSwitch that turns it on /
//               off (PUT with every field), add / edit in a sheet, delete (409 reward_rule_used → switch it off)
//   Champions   the winners by period (daily / weekly), status and "flagged only": Award (optionally by a rule),
//               Revoke (a reason), Void the whole period (a reason, recomputed by the server)
//   Coupons     search by code / name, a status filter, Give a coupon by hand, Revoke with a reason
//   Referrals   the review queue (review first), Approve / Reject with an optional reason
//
// Each list is one card with its filters (SupPricing 032-037); a row's full record opens in a drawer. The bodies take plain values (AdminRewardRulesView, AdminChampionsView,
// AdminCouponsView, AdminReferralsView and their detail / form widgets) so test/ui/admin_rewards_layout_test.dart
// pumps them without the network.
library;

import 'package:flutter_education_app/core/app_market.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits, appNumber;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show ltrIsolate;
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/payments/points/points_api.dart' show PointsApi;
import 'package:flutter_education_app/utils/widget/base_page.dart';

import '../admin_common.dart' show t;
import '../admin_points_page.dart' show AdminPointsPage, PointsSettingsLoader;
import '../sup/sup_kit.dart';
import '../sup/sup_parts_d.dart' show SupGlyph, SupGrid;
import '../sup/sup_parts_fin.dart';
import 'admin_rewards_api.dart';
import 'reward_course_picker.dart';

// ═════════════════════════════════════════════════════════════════════════════
//  Labels
// ═════════════════════════════════════════════════════════════════════════════

const kRewardTriggers = ['champion_daily', 'champion_weekly', 'referrals', 'shares', 'referee_welcome', 'milestone', 'lesson_complete'];
const kRewardScopes = <String?>[null, 'platform', 'age', 'category', 'org'];
const kRewardWindows = ['month', 'lifetime'];
const kRewardKinds = ['coupon_percent', 'coupon_fixed', 'points'];
const kRewardAppliesTo = ['any', 'course', 'package', 'store'];

String rewardTriggerName(String v) => switch (v) {
      'champion_daily' => t('بطل اليوم', 'Daily champion'),
      'champion_weekly' => t('بطل الأسبوع', 'Weekly champion'),
      'referrals' => t('دعوات مؤهلة', 'Qualified referrals'),
      'shares' => t('فتحات رابط المشاركة', 'Share link opens'),
      'referee_welcome' => t('ترحيب بالمدعو', 'Welcome for the invited'),
      // V5 E3: a shared course milestone (50 % / 100 %) and a finished lesson
      'milestone' => t('مشاركة إنجاز في دورة', 'A shared course milestone'),
      'lesson_complete' => t('إنهاء درس', 'A finished lesson'),
      _ => v,
    };

String rewardScopeName(String? v) => switch (v) {
      null => t('أي نطاق', 'Any scope'),
      'platform' => t('الجميع', 'Everyone'),
      'age' => t('كل فئة عمرية على حدة', 'Per age group'),
      'category' => t('تصنيف', 'A category'),
      'org' => t('مؤسسة', 'An organization'),
      _ => v,
    };

String rewardWindowName(String? v) => switch (v) {
      'month' => t('في الشهر', 'per month'),
      'lifetime' => t('منذ البداية', 'lifetime'),
      _ => '',
    };

String rewardKindName(String v) => switch (v) {
      'coupon_percent' => t('قسيمة نسبة', 'Percent coupon'),
      'coupon_fixed' => t('قسيمة مبلغ', 'Fixed coupon'),
      'points' => t('نقاط', 'Points'),
      _ => v,
    };

String rewardAppliesName(String v) => switch (v) {
      'any' => t('أي شراء', 'Anything'),
      'course' => t('الدورات', 'Courses'),
      'package' => t('الباقات', 'Packages'),
      'store' => t('المتجر', 'The store'),
      _ => v,
    };

/// A number for an input (plain digits).
String _num(double v) => v == v.truncateToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

String get _comma => t('، ', ', ');

/// "٣٠٪" · "٥٠ ج.م" · "١٠٠ نقطة".
String rewardValueText({required String kind, required double value, String? currency}) => switch (kind) {
      'coupon_percent' || 'percent' => finPct(value),
      'points' => countText(value.round(),
          ar1: 'نقطة واحدة', ar2: 'نقطتان', arFew: '{n} نقاط', arMany: '{n} نقطة', en1: '1 point', en: '{n} points'),
      _ => finMoney(value, currency),
    };

String rewardStatusName(String v) => switch (v) {
      'pending' => t('بانتظار المراجعة', 'Waiting for review'),
      'issued' => t('صدرت', 'Issued'),
      'revoked' => t('أُلغيت', 'Revoked'),
      _ => t('بلا مكافأة', 'No reward'),
    };

AppTone rewardStatusTone(String v) => switch (v) {
      'pending' => AppTone.warning,
      'issued' => AppTone.success,
      'revoked' => AppTone.danger,
      _ => AppTone.neutral,
    };

String championFlagName(String v) => switch (v) {
      'too_fast' => t('سريع جداً', 'Too fast'),
      'grade_mismatch' => t('نتيجة لا تطابق', 'Score mismatch'),
      'burst' => t('جولات كثيرة', 'Many rounds'),
      'shared_device' => t('جهاز مشترك', 'Shared device'),
      _ => v,
    };

String couponStatusName(String? v) => switch (v) {
      null => t('الكل', 'All'),
      'active' => t('نشطة', 'Active'),
      'locked' => t('مقفلة بانتظار الدعوات', 'Locked, waiting for referrals'),
      'reserved' => t('محجوزة', 'Held'),
      'redeemed' => t('مستخدمة', 'Used'),
      'expired' => t('منتهية', 'Expired'),
      'revoked' => t('ملغاة', 'Revoked'),
      _ => v,
    };

AppTone couponStatusTone(String v) => switch (v) {
      'active' => AppTone.success,
      'reserved' || 'locked' => AppTone.warning,
      'redeemed' => AppTone.brand,
      'revoked' => AppTone.danger,
      _ => AppTone.neutral,
    };

String couponSourceName(String v) => v == 'manual' ? t('يدوية', 'By hand') : rewardTriggerName(v);

String referralStatusName(String? v) => switch (v) {
      null => t('الكل', 'All'),
      'review' => t('للمراجعة', 'To review'),
      'pending' => t('قيد الانتظار', 'Pending'),
      'qualified' => t('مؤهلة', 'Qualified'),
      'rejected' => t('مرفوضة', 'Rejected'),
      _ => v,
    };

AppTone referralStatusTone(String v) => switch (v) {
      'review' => AppTone.warning,
      'qualified' => AppTone.success,
      'rejected' => AppTone.danger,
      _ => AppTone.info,
    };

String referralReasonName(String? v) => switch (v) {
      'self' => t('دعوة النفس', 'Self-referral'),
      'device_seen' => t('الجهاز نفسه', 'Same device'),
      'ip_burst' => t('دعوات كثيرة من شبكة واحدة', 'Many from one network'),
      'referrer_inactive' => t('الداعي غير نشط', 'Referrer inactive'),
      'admin' => t('قرار المشرف', 'Admin decision'),
      _ => '',
    };

String _dm(DateTime d) => AppTime.date(d, pattern: 'd MMMM');

/// "أسبوع ١٧–٢٣ نوفمبر" / "يوم ٢٣ نوفمبر".
String rewardsPeriodRange(RewardsPeriod p) {
  final a = p.start, weekly = p.kind == 'weekly';
  if (a == null) return weekly ? t('الأسبوع', 'the week') : t('اليوم', 'the day');
  if (!weekly) return t('يوم ${_dm(a)}', _dm(a));
  final z = (p.end ?? a.add(const Duration(days: 7))).subtract(const Duration(minutes: 1)); // the end is exclusive
  final sameMonth = AppTime.toZone(a).month == AppTime.toZone(z).month;
  final from = sameMonth ? AppTime.date(a, pattern: 'd') : _dm(a);
  return t('الأسبوع $from–${_dm(z)}', 'the week $from–${_dm(z)}');
}

/// Who a period ranks: an age group, a category, an organization, or everyone.
String rewardsScopeTag(RewardsPeriod p) {
  final k = p.scopeKey;
  if (k == null) return rewardScopeName(p.scopeKind);
  if (p.scopeKind == 'age' && RegExp(r'^\d+-\d+$').hasMatch(k)) return t('${appDigits(k.replaceFirst('-', '–'))} سنة', 'Age ${k.replaceFirst('-', '–')}');
  return k;
}

String _periodText(RewardsPeriod p) => [rewardsPeriodRange(p), rewardsScopeTag(p)].join(_comma);

// ═════════════════════════════════════════════════════════════════════════════
//  Page
// ═════════════════════════════════════════════════════════════════════════════

class AdminRewardsPage extends StatefulWidget {
  const AdminRewardsPage({super.key, this.api});

  final AdminRewardsApi? api;

  @override
  State<AdminRewardsPage> createState() => _AdminRewardsPageState();
}

class _AdminRewardsPageState extends State<AdminRewardsPage> {
  late final AdminRewardsApi _api = widget.api ?? AdminRewardsApi();
  final _rules = GlobalKey<_RulesTabState>();
  final _champions = GlobalKey<_ChampionsTabState>();
  final _coupons = GlobalKey<_CouponsTabState>();
  final _referrals = GlobalKey<_ReferralsTabState>();
  final _visited = <int>{0};
  int _tab = 0;

  // the hero's figures: rules from the rules tab, the two counts from one small page each
  int? _rulesOn, _rulesAll, _couponsActive, _refsPending;
  RewardsBudget? _budget;

  /// The tabs in the reference's order (SupPricing 032-037).
  static const _tRules = 0, _tCoupons = 1, _tChampions = 2, _tReferrals = 3;

  @override
  void initState() {
    super.initState();
    _counts();
  }

  Future<void> _counts() async {
    try {
      final r = await Future.wait([_api.coupons(status: 'active', limit: 1), _api.referrals(status: 'review', limit: 1)]);
      if (!mounted) return;
      setState(() {
        _couponsActive = r[0].total;
        _refsPending = r[1].total;
      });
    } catch (_) {
      // the figures are a summary: a failure leaves them out, the tabs say what went wrong
    }
  }

  void _refresh() {
    _counts();
    switch (_tab) {
      case _tRules:
        _rules.currentState?._load();
      case _tChampions:
        _champions.currentState?._load();
      case _tCoupons:
        _coupons.currentState?._load();
      case _tReferrals:
        _referrals.currentState?._load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final on = _rulesOn, all = _rulesAll, coupons = _couponsActive, refs = _refsPending;
    return BasePage(
      key: const ValueKey(kAdminRewardsFeatureKey),
      child: SupPage(
        title: t('المكافآت والقسائم', 'Rewards & coupons'),
        kicker: 'a2_rewards_kicker'.tr,
        headline: 'a2_rewards_head'.tr,
        line: 'a2_rewards_line'.tr,
        helpPageId: 'admin.rewards',
        onRefresh: _refresh,
        actions: [
          AppButton.hot(
            key: const ValueKey('admin.rewards.rules.add'),
            label: t('قاعدة جديدة', 'New rule'),
            icon: Icons.add_rounded,
            onPressed: () {
              if (_tab != _tRules) setState(() => _tab = _tRules);
              _rules.currentState?.add();
            },
          ),
        ],
        stats: [
          if (on != null && all != null)
            AppHeroStat(value: 'a2i_n_of_m'.tr.replaceAll('{n}', appNumber(on)).replaceAll('{m}', appNumber(all)), label: 'a2i_rules_on'.tr),
          if (coupons != null) AppHeroStat(value: appNumber(coupons), label: 'a2i_coupons_active'.tr),
          if (_budget case final b? when b.limit > 0)
            AppHeroStat(
                value: finMoney(b.spent, b.currency),
                label: t('من ميزانية ${finNumber(b.limit)} هذا الشهر', 'of the ${finNumber(b.limit)} budget this month')),
          if (refs != null) AppHeroStat(value: appNumber(refs), label: 'a2i_refs_review'.tr),
        ],
        tabs: [
          supTab(t('القواعد', 'Rules')),
          supTab(t('القسائم', 'Coupons')),
          supTab(t('الأبطال', 'Champions')),
          supTab(t('الدعوات', 'Referrals'), count: refs),
          supTab('a2i_points_tab'.tr),
        ],
        tab: _tab,
        onTab: (i) => setState(() {
          _tab = i;
          _visited.add(i);
        }),
        body: SupTabStack(index: _tab, children: [
          _RulesTab(key: _rules, api: _api, onLoaded: (n, m) => setState(() {
            _rulesOn = n;
            _rulesAll = m;
            _budget = _api.budget;
          })),
          _visited.contains(_tCoupons) ? _CouponsTab(key: _coupons, api: _api) : const SizedBox.shrink(),
          _visited.contains(_tChampions) ? _ChampionsTab(key: _champions, api: _api) : const SizedBox.shrink(),
          _visited.contains(_tReferrals) ? _ReferralsTab(key: _referrals, api: _api) : const SizedBox.shrink(),
          const RewardsPointsTab(),
        ]),
      ),
    );
  }
}

/// The Points tab (SupPricing 037): what each of the student's balances is, and the way to the Points & wallets
/// page (top-ups, balances, the package and minutes settings).
class RewardsPointsTab extends StatelessWidget {
  const RewardsPointsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tiles = <(IconData, KitTone, String, String)>[
      (Icons.monetization_on_outlined, c.kit.warn, 'a2i_bal_points'.tr, 'a2i_bal_points_line'.tr),
      (Icons.star_border_rounded, c.kit.accent(AppAccent.grape), 'a2i_bal_coins'.tr, 'a2i_bal_coins_line'.tr),
      (Icons.trending_up_rounded, c.kit.accent(AppAccent.sky), 'a2i_bal_rank'.tr, 'a2i_bal_rank_line'.tr),
      (Icons.card_giftcard_rounded, c.kit.ok, 'a2i_bal_coupons'.tr, 'a2i_bal_coupons_line'.tr),
    ];
    return ListView(padding: SupPage.bodyPadding(context), children: [
      AppCard(
        padding: const EdgeInsets.all(AppSpace.lg - AppSpace.xxs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('a2i_bal_title'.tr, style: AppType.section(context)),
          AppSpace.gapSm,
          SupGrid(columns: MediaQuery.sizeOf(context).width >= Breakpoints.mobile ? 4 : 2, min: 0, gap: AppSpace.sm, children: [
            for (final (icon, tone, title, line) in tiles)
              Container(
                padding: const EdgeInsets.all(AppSpace.sm + AppSpace.hair),
                decoration: BoxDecoration(
                  color: c.kit.well,
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                  border: Border.all(color: c.kit.line, width: AppBorder.hairline),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  SupGlyph(icon, tone),
                  AppSpace.gapSm,
                  Text(title, style: AppType.bodyStrong(context)),
                  Text(line, style: AppType.meta(context)),
                ]),
              ),
          ]),
        ]),
      ),
      AppSpace.gapMd,
      const PointsSettingsLoader(),
      AppSpace.gapMd,
      AppCard(
        padding: const EdgeInsets.all(AppSpace.lg - AppSpace.xxs),
        child: Wrap(spacing: AppSpace.md, runSpacing: AppSpace.sm, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('a2_points_wallets'.tr, style: AppType.bodyStrong(context)),
            Text(t('طلبات الشحن المنتظرة ورصيد كل مستخدم.', 'Waiting top-ups and every user\'s balance.'), style: AppType.meta(context)),
          ]),
          AppButton.secondary(
            label: 'a2i_points_open'.tr,
            size: AppButtonSize.sm,
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminPointsPage())),
          ),
        ]),
      ),
    ]);
  }
}

/// A reason in a sheet (null = cancelled). [required] refuses an empty one.
Future<String?> askRewardsReason(BuildContext context, {required String title, bool required = true, String? confirmLabel, bool danger = false}) =>
    showAppSheet<String>(context, (ctx) => RewardsReasonSheet(title: title, required: required, confirmLabel: confirmLabel, danger: danger));

class RewardsReasonSheet extends StatefulWidget {
  const RewardsReasonSheet({super.key, required this.title, this.required = true, this.confirmLabel, this.danger = false});

  final String title;
  final bool required, danger;
  final String? confirmLabel;

  @override
  State<RewardsReasonSheet> createState() => _RewardsReasonSheetState();
}

class _RewardsReasonSheetState extends State<RewardsReasonSheet> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = !widget.required || _c.text.trim().isNotEmpty;
    final label = widget.confirmLabel ?? t('تأكيد', 'Confirm');
    void done() => Navigator.of(context).pop(_c.text.trim());
    return AppSheetContent(title: widget.title, icon: Icons.edit_note_rounded, children: [
      AppField(
        controller: _c,
        label: widget.required ? t('السبب', 'Reason') : t('السبب (اختياري)', 'Reason (optional)'),
        maxLines: 3,
        autofocus: true,
        required: widget.required,
        onChanged: (_) => setState(() {}),
      ),
      AppSpace.gapLg,
      widget.danger
          ? AppButton.danger(label: label, expand: true, onPressed: ok ? done : null)
          : AppButton.primary(label: label, expand: true, onPressed: ok ? done : null),
    ]);
  }
}

/// A list's card on the page: the body's padding, the card's, the [head] then the [child].
class _ListCard extends StatelessWidget {
  const _ListCard({required this.listKey, required this.head, required this.child, this.title});

  final String listKey;
  final String? title;
  final Widget head, child;

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    return ListView(key: ValueKey(listKey), padding: SupPage.bodyPadding(context), children: [
      AppCard(
        padding: EdgeInsets.all(phone ? AppSpace.sm + AppSpace.hair : AppSpace.lg - AppSpace.xxs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title != null) ...[Text(title!, style: AppType.section(context)), AppSpace.gapSm],
          head,
          AppSpace.gapSm,
          child,
        ]),
      ),
    ]);
  }
}

/// The full record of a row in a drawer.
Future<void> _openRecord(BuildContext context, String title, WidgetBuilder body) =>
    showFinSheet<void>(context, (ctx) => FinSheet(title: title, body: body(ctx)));

/// A label · value line of a detail pane.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 2, child: Text(label, style: AppType.meta(context))),
          const SizedBox(width: AppSpace.sm),
          Expanded(flex: 3, child: Text(value.isEmpty ? '—' : value, style: AppType.body(context))),
        ]),
      );
}

Widget _stateBody({required bool loading, String? error, VoidCallback? onRetry, required bool empty, required Widget emptyState, required Widget list}) {
  if (loading) return const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
  if (error != null) return AppErrorState(message: error, onRetry: onRetry);
  if (empty) return emptyState;
  return list;
}

// ═════════════════════════════════════════════════════════════════════════════
//  Rules
// ═════════════════════════════════════════════════════════════════════════════

class _RulesTab extends StatefulWidget {
  const _RulesTab({super.key, required this.api, this.onLoaded});
  final AdminRewardsApi api;

  /// (switched on, all) after every load and toggle: the hero's figure.
  final void Function(int on, int all)? onLoaded;

  @override
  State<_RulesTab> createState() => _RulesTabState();
}

class _RulesTabState extends State<_RulesTab> with AutomaticKeepAliveClientMixin {
  List<RewardRule> _items = const [];
  bool _loading = true;
  String? _error;
  final _busy = <int>{};

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final r = await widget.api.rules();
      if (!mounted) return;
      setState(() {
        _items = r;
        _loading = false;
      });
      _tell();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = rewardsAdminErrorText(e);
      });
    }
  }

  void _tell() => widget.onLoaded?.call(_items.where((x) => x.active).length, _items.length);

  /// The hero's "New rule".
  Future<void> add() => _edit();

  Future<void> _toggle(RewardRule r, bool on) async {
    final id = r.id;
    if (id == null) return;
    setState(() => _busy.add(id));
    try {
      final saved = await widget.api.updateRule(id, r.copyWith(active: on));
      if (!mounted) return;
      setState(() => _items = [for (final x in _items) x.id == id ? saved : x]);
      _tell();
      showAppNotice(on ? t('القاعدة تعمل الآن', 'The rule is on') : t('أُوقفت القاعدة', 'The rule is off'));
    } catch (e) {
      showAppNotice(rewardsAdminErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _edit([RewardRule? r]) async {
    final saved = await showFinSheet<RewardRule>(
        context,
        (ctx) => RewardRuleForm(
              initial: r,
              api: widget.api,
              onDelete: r?.id == null
                  ? null
                  : () {
                      Navigator.of(ctx).pop();
                      _delete(r!);
                    },
              onSubmit: (draft) async {
                final out = r?.id == null ? await widget.api.createRule(draft) : await widget.api.updateRule(r!.id!, draft);
                if (ctx.mounted) Navigator.of(ctx).pop(out);
              },
              frame: (body, actions) => FinSheet(
                title: r == null ? t('قاعدة جديدة', 'New rule') : t('تعديل قاعدة: ${rewardTriggerName(r.trigger)}', 'Edit rule: ${rewardTriggerName(r.trigger)}'),
                subtitle: r == null ? t('تبدأ متوقفة حتى تشغّلها', 'It starts switched off') : t('ينطبق التغيير من الفترة القادمة', 'The change applies from the next period'),
                body: body,
                actions: actions,
              ),
            ));
    if (saved == null || !mounted) return;
    showAppNotice(t('حُفظت القاعدة', 'The rule is saved'));
    unawaited(_load());
  }

  Future<void> _delete(RewardRule r) async {
    final id = r.id;
    if (id == null) return;
    final ok = await appConfirm(context,
        message: t('حذف قاعدة "${rewardTriggerName(r.trigger)}"؟', 'Delete the "${rewardTriggerName(r.trigger)}" rule?'),
        danger: true,
        confirmLabel: t('احذف', 'Delete'));
    if (!ok) return;
    try {
      await widget.api.deleteRule(id);
      if (!mounted) return;
      setState(() => _items = [for (final x in _items) if (x.id != id) x]);
      showAppNotice(t('حُذفت القاعدة', 'The rule is deleted'));
    } catch (e) {
      showAppNotice(rewardsAdminErrorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AdminRewardRulesView(
      rules: _items,
      loading: _loading,
      error: _error,
      busyIds: _busy,
      onRetry: _load,
      onAdd: () => _edit(),
      onEdit: _edit,
      onToggle: _toggle,
    );
  }
}

/// The rules list with plain values.
class AdminRewardRulesView extends StatelessWidget {
  const AdminRewardRulesView({
    super.key,
    required this.rules,
    this.loading = false,
    this.error,
    this.busyIds = const {},
    this.onRetry,
    this.onAdd,
    this.onEdit,
    this.onToggle,
  });

  final List<RewardRule> rules;
  final bool loading;
  final String? error;
  final Set<int> busyIds;
  final VoidCallback? onRetry, onAdd;
  final ValueChanged<RewardRule>? onEdit;
  final void Function(RewardRule rule, bool on)? onToggle;

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const ValueKey('admin.rewards.rules'),
      padding: SupPage.bodyPadding(context),
      children: [
        _stateBody(
          loading: loading,
          error: error,
          onRetry: onRetry,
          empty: rules.isEmpty,
          emptyState: AppEmpty(
            icon: Icons.rule_rounded,
            title: t('لا توجد قواعد بعد', 'No rules yet'),
            message: t('أضف قاعدة لتمنح الأبطال والداعين قسائم خصم.', 'Add a rule to give champions and referrers discount coupons.'),
            actionLabel: t('قاعدة جديدة', 'New rule'),
            onAction: onAdd,
          ),
          list: SupGrid(columns: 2, min: AppWidth.strip * 1.6, children: [
            for (final r in rules)
              RewardRuleCard(
                key: ValueKey('admin.rewards.rule.${r.id}'),
                rule: r,
                busy: r.id != null && busyIds.contains(r.id),
                onEdit: onEdit == null ? null : () => onEdit!(r),
                onToggle: onToggle == null ? null : (v) => onToggle!(r, v),
              ),
          ]),
        ),
      ],
    );
  }
}

/// Who a rule rewards, in one line.
String rewardRuleWho(RewardRule r) {
  if (r.isChampion) {
    final from = r.rankFrom ?? 1, to = r.rankTo ?? from;
    final ranks = from == to ? t('المركز ${appNumber(from)}', 'rank $from') : t('المركز ${appNumber(from)} إلى ${appNumber(to)}', 'ranks $from–$to');
    return [rewardScopeName(r.scopeKind), ranks].join(_comma);
  }
  if (r.isThreshold) {
    final n = r.threshold ?? 0;
    final what = r.trigger == 'shares'
        ? countText(n, ar1: 'فتحة واحدة', ar2: 'فتحتان', arFew: '{n} فتحات', arMany: '{n} فتحة', en1: '1 open', en: '{n} opens')
        : countText(n, ar1: 'دعوة واحدة', ar2: 'دعوتان', arFew: '{n} دعوات', arMany: '{n} دعوة', en1: '1 referral', en: '{n} referrals');
    return '${t('الجميع، ', 'Everyone, ')}$what ${rewardWindowName(r.window)}'.trim();
  }
  if (r.trigger == 'referee_welcome') return t('كل حساب جديد مدعو', 'Every new invited account');
  return rewardScopeName('platform');
}

/// The gift of a rule: "قسيمة ٢٠٪ على أي شراء", "٢٠٠ نقطة".
String rewardRuleGift(RewardRule r) {
  final v = rewardValueText(kind: r.rewardKind, value: r.value, currency: r.currency);
  if (r.rewardKind == 'points') return v;
  final n = r.courseIds?.length ?? 0;
  final on = r.appliesTo == 'course' && r.courseIds != null
      ? countText(n, ar1: 'دورة واحدة', ar2: 'دورتين', arFew: '{n} دورات', arMany: '{n} دورة', en1: '1 course', en: '{n} courses')
      : switch (r.appliesTo) {
          'any' => t('أي شراء', 'any purchase'),
          'course' => t('أي دورة', 'any course'),
          'package' => t('الباقات', 'packages'),
          'store' => t('المتجر', 'the store'),
          _ => r.appliesTo,
        };
  return t('قسيمة $v على $on', '$v coupon on $on');
}

/// The limits of a rule: the cap, the budget, how long the coupon lasts, what unlocks it.
List<String> rewardRuleTerms(RewardRule r) {
  final coupon = r.rewardKind != 'points';
  return [
    if (r.perUserMonthCap != null) t('حد ${appNumber(r.perUserMonthCap!)} شهريًا', 'max ${r.perUserMonthCap} a month'),
    if (r.monthBudget != null) t('ميزانية ${finMoney(r.monthBudget!, r.currency)}', 'budget ${finMoney(r.monthBudget!, r.currency)}'),
    if (coupon && r.maxDiscount != null) t('حتى ${finMoney(r.maxDiscount!, r.currency)}', 'up to ${finMoney(r.maxDiscount!, r.currency)}'),
    if (coupon && r.validHours != null)
      t('صالحة ${appNumber(r.validHours!)} ساعة من الفتح', 'valid ${r.validHours} hours once unlocked')
    else if (coupon)
      t('صالحة ${_days(r.validDays)}', 'valid ${_days(r.validDays)}'),
    if (coupon && r.unlockReferrals != null)
      t('تُفتح بـ ${appNumber(r.unlockReferrals!)} دعوات خلال ${_days(r.unlockDays)}', 'unlocks with ${r.unlockReferrals} referrals in ${_days(r.unlockDays)}'),
    ?r.countryCode,
  ];
}

String _days(int n) => countText(n, ar1: 'يومًا واحدًا', ar2: 'يومين', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days');

/// What a rule gives, in one line.
String rewardRuleGives(RewardRule r) => [rewardRuleGift(r), ...rewardRuleTerms(r)].join(_comma);

class RewardRuleCard extends StatelessWidget {
  const RewardRuleCard({super.key, required this.rule, this.busy = false, this.onEdit, this.onToggle});

  final RewardRule rule;
  final bool busy;
  final VoidCallback? onEdit;
  final ValueChanged<bool>? onToggle;

  static IconData iconOf(String trigger) => switch (trigger) {
        'champion_daily' || 'champion_weekly' => Icons.star_border_rounded,
        'referrals' => Icons.group_outlined,
        'shares' => Icons.link_rounded,
        'referee_welcome' => Icons.card_giftcard_rounded,
        _ => Icons.emoji_events_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = rule;
    final tone = c.kit.warn;
    final quiet = KitTone(c.textMedium, c.kit.well, c.textMedium);
    Widget chip(String label, KitTone k) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
          decoration: BoxDecoration(color: k.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Text(label, style: AppType.meta(context).copyWith(color: k.ink, fontWeight: FontWeight.w600)),
        );
    final terms = rewardRuleTerms(r);
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: AppDashSize.glyph,
            height: AppDashSize.glyph,
            decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.glyph)),
            child: Icon(iconOf(r.trigger), size: AppIconSize.md, color: tone.ink),
          ),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(rewardTriggerName(r.trigger), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
              Text(rewardRuleWho(r), style: AppType.meta(context)),
            ]),
          ),
          AppSpace.gapSm,
          AppSwitch(
            value: r.active,
            semanticLabel: '${t('تشغيل القاعدة', 'Rule on')} ${rewardTriggerName(r.trigger)}',
            onChanged: busy || onToggle == null ? null : onToggle,
          ),
        ]),
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          chip(rewardRuleGift(r), c.kit.accent(AppAccent.grape)),
          if (terms.isNotEmpty) chip(terms.take(3).join(_comma), quiet),
          chip(r.active ? t('تعمل', 'On') : t('متوقفة', 'Off'), r.active ? c.kit.ok : quiet),
        ]),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: onEdit,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
              minimumSize: const Size(AppTouch.min, AppTouch.min),
              foregroundColor: supRoleInk(context),
              textStyle: AppType.label(context).copyWith(fontWeight: FontWeight.w700),
            ),
            child: Text(t('تعديل القاعدة', 'Edit the rule')),
          ),
        ),
      ]),
    );
  }
}

/// The add / edit form of a rule. [onSubmit] saves (its error shows under the form).
class RewardRuleForm extends StatefulWidget {
  const RewardRuleForm({super.key, this.initial, required this.onSubmit, this.api, this.onDelete, this.frame});

  final RewardRule? initial;

  /// The course picker's search and the saved courses' names (null: a default client for the search, and the
  /// saved courses show "Course #id").
  final AdminRewardsApi? api;
  final Future<void> Function(RewardRule draft) onSubmit;
  final VoidCallback? onDelete;

  /// Puts the fields and the buttons in a drawer; null = one column.
  final Widget Function(Widget body, List<Widget> actions)? frame;

  @override
  State<RewardRuleForm> createState() => _RewardRuleFormState();
}

class _RewardRuleFormState extends State<RewardRuleForm> {
  late final RewardRule _r = widget.initial ?? const RewardRule();
  late String _trigger = _r.trigger;
  late String? _scope = _r.scopeKind;
  late String _window = _r.window ?? 'month';
  late String _kind = _r.rewardKind;
  late String _applies = _r.appliesTo;
  late bool _active = _r.active;
  late final _rankFrom = TextEditingController(text: '${_r.rankFrom ?? 1}');
  late final _rankTo = TextEditingController(text: '${_r.rankTo ?? _r.rankFrom ?? 1}');
  late final _threshold = TextEditingController(text: _r.threshold == null ? '' : '${_r.threshold}');
  late final _value = TextEditingController(text: _num(_r.value));
  late final _currency = TextEditingController(text: _r.currency ?? AppMarket.currencyCode);
  late final _maxDiscount = TextEditingController(text: _r.maxDiscount == null ? '' : _num(_r.maxDiscount!));
  late final _minOrder = TextEditingController(text: _num(_r.minOrder));
  late final _validDays = TextEditingController(text: '${_r.validDays}');
  late final _cap = TextEditingController(text: _r.perUserMonthCap == null ? '' : '${_r.perUserMonthCap}');
  late final _budget = TextEditingController(text: _r.monthBudget == null ? '' : _num(_r.monthBudget!));
  late final _country = TextEditingController(text: _r.countryCode ?? '');
  // Games v4 (CONTRACT §11): validity in hours, referrals that unlock the coupon, the days to get them, the courses
  late final _validHours = TextEditingController(text: _r.validHours == null ? '' : '${_r.validHours}');
  late final _unlockReferrals = TextEditingController(text: _r.unlockReferrals == null ? '' : '${_r.unlockReferrals}');
  late final _unlockDays = TextEditingController(text: '${_r.unlockDays}');
  late List<int> _courseIds = List.of(_r.courseIds ?? const <int>[]);
  AdminRewardsApi? _ownApi;
  AdminRewardsApi get _coursesApi => widget.api ?? (_ownApi ??= AdminRewardsApi());
  late bool _selectedCourses = _r.courseIds != null;
  bool _busy = false;
  String? _error;

  bool get _champion => _trigger == 'champion_daily' || _trigger == 'champion_weekly';
  bool get _isThreshold => _trigger == 'referrals' || _trigger == 'shares';

  @override
  void dispose() {
    for (final c in [_rankFrom, _rankTo, _threshold, _value, _currency, _maxDiscount, _minOrder, _validDays, _cap, _budget, _country, _validHours, _unlockReferrals, _unlockDays]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());
  double? _dbl(TextEditingController c) => double.tryParse(c.text.trim());
  String? _str(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    final value = _dbl(_value);
    if (value == null || value <= 0) {
      setState(() => _error = t('اكتب قيمة المكافأة', 'Enter the reward value'));
      return;
    }
    if (_isThreshold && (_int(_threshold) ?? 0) <= 0) {
      setState(() => _error = t('اكتب العدد المطلوب', 'Enter the number needed'));
      return;
    }
    final ids = _applies == 'course' && _selectedCourses ? List.of(_courseIds) : null;
    if (ids != null && ids.isEmpty) {
      setState(() => _error = t('اختر دورة واحدة على الأقل من «إضافة دورات»، أو اختر «أي دورة»', 'Choose at least one course with "Add courses", or pick "Any course"'));
      return;
    }
    final draft = RewardRule(
      validHours: _kind == 'points' ? null : _int(_validHours),
      unlockReferrals: _kind == 'points' ? null : _int(_unlockReferrals),
      unlockDays: _int(_unlockDays) ?? 7,
      courseIds: ids,
      id: _r.id,
      trigger: _trigger,
      scopeKind: _champion ? _scope : null,
      rankFrom: _champion ? (_int(_rankFrom) ?? 1) : null,
      rankTo: _champion ? (_int(_rankTo) ?? _int(_rankFrom) ?? 1) : null,
      threshold: _isThreshold ? _int(_threshold) : null,
      window: _isThreshold ? _window : null,
      rewardKind: _kind,
      value: value,
      currency: _kind == 'points' ? null : _str(_currency)?.toUpperCase(),
      maxDiscount: _kind == 'points' ? null : _dbl(_maxDiscount),
      appliesTo: _applies,
      minOrder: _dbl(_minOrder) ?? 0,
      validDays: _int(_validDays) ?? 30,
      perUserMonthCap: _int(_cap),
      monthBudget: _dbl(_budget),
      countryCode: _str(_country)?.toUpperCase(),
      active: _active,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(draft);
    } catch (e) {
      if (mounted) setState(() => _error = rewardsAdminErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _labelled(String label, Widget field) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [AppFieldLabel(label), field],
      );

  Widget _drop(String key, String label, String value, List<String> values, String Function(String) name, ValueChanged<String> on) => _labelled(
        label,
        AppDropdown<String>(
          key: ValueKey('admin.rewards.form.$key'),
          value: value,
          items: [for (final v in values) DropdownMenuItem(value: v, child: Text(name(v), overflow: TextOverflow.ellipsis))],
          onChanged: (v) {
            if (v != null) setState(() => on(v));
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final money = _kind != 'points';
    Widget part(String label) => Text(label, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600));
    final rows = <Widget>[
      _drop('trigger', t('متى تُمنح', 'When it is given'), _trigger, kRewardTriggers, rewardTriggerName, (v) => _trigger = v),
      if (_champion) ...[
          _labelled(
            t('النطاق', 'Scope'),
            AppDropdown<String>(
              key: const ValueKey('admin.rewards.form.scope'),
              value: _scope ?? '',
              items: [
                for (final s in kRewardScopes) DropdownMenuItem(value: s ?? '', child: Text(rewardScopeName(s), overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _scope = v == null || v.isEmpty ? null : v),
            ),
          ),
          FinPair(
            AppNumberField(controller: _rankFrom, label: t('من المركز', 'From rank'), min: 1, max: 10),
            AppNumberField(controller: _rankTo, label: t('إلى المركز', 'To rank'), min: 1, max: 10),
          ),
      ],
      if (_isThreshold)
        FinPair(
          AppNumberField(controller: _threshold, label: t('العدد المطلوب', 'Number needed'), min: 1),
          _drop('window', t('خلال', 'Counted'), _window, kRewardWindows, rewardWindowName, (v) => _window = v),
        ),
      part(t('المكافأة', 'The reward')),
      AppTabs(
        key: const ValueKey('admin.rewards.form.kind'),
        hug: true,
        items: [for (final k in kRewardKinds) AppTabItem(rewardKindName(k))],
        index: kRewardKinds.indexOf(_kind).clamp(0, kRewardKinds.length - 1),
        onChanged: (i) => setState(() => _kind = kRewardKinds[i]),
      ),
      if (money)
        FinPair(_valueField(), AppNumberField(controller: _maxDiscount, label: t('أقصى خصم (اختياري)', 'Max discount (optional)'), min: 0, decimals: 2))
      else
        _valueField(),
      if (money) ...[
        FinPair(
          _drop('applies', t('تصلح لـ', 'Works on'), _applies, kRewardAppliesTo, rewardAppliesName, (v) => _applies = v),
          AppNumberField(controller: _minOrder, label: t('أقل قيمة للطلب', 'Minimum order'), min: 0, decimals: 2),
        ),
        if (_applies == 'course')
          _labelled(
            t('الدورات', 'Courses'),
            AppDropdown<bool>(
              key: const ValueKey('admin.rewards.form.courses'),
              value: _selectedCourses,
              items: [
                DropdownMenuItem(value: false, child: Text(t('أي دورة', 'Any course'), overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: true, child: Text(t('دورات محددة', 'Selected courses'), overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _selectedCourses = v ?? false),
            ),
          ),
        if (_applies == 'course' && _selectedCourses)
          RewardCoursesField(
            initialIds: _courseIds,
            onChanged: (ids) => setState(() => _courseIds = ids),
            search: (q) => _coursesApi.searchCourses(q),
            resolve: widget.api?.course,
          ),
      ],
      FinPair(
        AppNumberField(controller: _validDays, label: t('صالحة لعدد أيام', 'Valid for days'), min: 1, max: 365),
        AppNumberField(controller: _cap, label: t('حد لكل مستخدم شهريًا', 'Per user a month'), min: 1),
      ),
      if (money) ...[
        FinPair(
          AppNumberField(controller: _validHours, label: t('أو لعدد ساعات (اختياري)', 'Or for hours (optional)'), min: 1, max: 720),
          AppNumberField(controller: _unlockReferrals, label: t('دعوات لفتحها (اختياري)', 'Referrals to unlock (optional)'), min: 1, max: 50, onChanged: (_) => setState(() {})),
        ),
        if (_unlockReferrals.text.trim().isNotEmpty)
          AppNumberField(controller: _unlockDays, label: t('أيام لجمع الدعوات', 'Days to get the referrals'), min: 1, max: 30),
      ],
      part(t('الميزانية', 'The budget')),
      FinPair(
        AppNumberField(
            controller: _budget,
            label: t('ميزانية الشهر (اختياري)', 'Month budget (optional)'),
            min: 0,
            decimals: 2,
            helper: t('تتوقف القاعدة تلقائيًا إذا نفدت', 'The rule stops by itself when it runs out')),
        money
            ? FinPair(
                AppField(controller: _currency, label: t('العملة', 'Currency'), ltr: true),
                AppField(controller: _country, label: t('الدولة', 'Country'), hint: t('الكل', 'All'), ltr: true),
                always: true,
              )
            : AppField(controller: _country, label: t('رمز الدولة (اختياري)', 'Country code (optional)'), ltr: true),
      ),
      AppSwitchTile(
        key: const ValueKey('admin.rewards.form.active'),
        title: t('القاعدة تعمل', 'Rule is on'),
        subtitle: t('عند التشغيل تُمنح المكافأة تلقائيًا لمن يستحق.', 'When on, the reward is given to whoever qualifies.'),
        value: _active,
        onChanged: (v) => setState(() => _active = v),
      ),
      if (widget.onDelete != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.danger(
              label: t('حذف القاعدة', 'Delete the rule'),
              icon: Icons.delete_outline_rounded,
              dangerOutline: true,
              size: AppButtonSize.sm,
              onPressed: _busy ? null : widget.onDelete),
        ),
      if (_error != null) AppBanner(icon: Icons.error_outline_rounded, text: _error!, color: c.danger),
    ];
    final body = Column(
      key: const ValueKey('admin.rewards.rule_form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [for (final (i, w) in rows.indexed) ...[if (i > 0) AppSpace.gapMd, w]],
    );
    final actions = [
      AppButton.primary(
        key: const ValueKey('admin.rewards.form.save'),
        label: t('حفظ القاعدة', 'Save the rule'),
        icon: Icons.check_rounded,
        busy: _busy,
        onPressed: _busy ? null : _save,
      ),
      if (widget.frame != null) AppButton.secondary(label: 'a2d_cancel'.tr, onPressed: _busy ? null : () => Navigator.of(context).maybePop()),
    ];
    return widget.frame?.call(body, actions) ??
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [body, AppSpace.gapLg, ...actions]);
  }

  Widget _valueField() => AppNumberField(
      controller: _value,
      label: _kind == 'coupon_percent' ? t('النسبة ٪', 'Percent') : (_kind == 'points' ? t('النقاط', 'Points') : t('المبلغ', 'Amount')),
      min: 0,
      decimals: _kind == 'coupon_fixed' ? 2 : 0);
}

// ═════════════════════════════════════════════════════════════════════════════
//  Champions
// ═════════════════════════════════════════════════════════════════════════════

class _ChampionsTab extends StatefulWidget {
  const _ChampionsTab({super.key, required this.api});
  final AdminRewardsApi api;

  @override
  State<_ChampionsTab> createState() => _ChampionsTabState();
}

class _ChampionsTabState extends State<_ChampionsTab> with AutomaticKeepAliveClientMixin {
  String _period = 'weekly';
  bool _flagged = false, _scopeAge = false;
  String? _status;
  List<AdminChampion> _items = const [];
  List<RewardRule> _rules = const [];
  bool _loading = true, _busy = false;
  String? _error;
  int _seq = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
    widget.api.rules().then((r) {
      if (mounted) setState(() => _rules = r);
    }).catchError((_) {});
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.api.champions(period: _period, scope: _scopeAge ? 'age' : null, status: _status, flagged: _flagged);
      if (!mounted || seq != _seq) return;
      setState(() {
        _items = r.items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _loading = false;
        _error = rewardsAdminErrorText(e);
      });
    }
  }

  void _replace(AdminChampion c) => setState(() => _items = [for (final x in _items) x.id == c.id ? c : x]);

  Future<void> _run(Future<void> Function() fn, String done) async {
    setState(() => _busy = true);
    try {
      await fn();
      showAppNotice(done);
    } catch (e) {
      showAppNotice(rewardsAdminErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _award(AdminChampion c, int? ruleId) => _run(() async => _replace(await widget.api.award(c.id, ruleId: ruleId)), t('صدرت المكافأة', 'The reward is issued'));

  Future<void> _revoke(AdminChampion c) async {
    final reason = await askRewardsReason(context, title: t('إلغاء مكافأة ${c.name}', 'Revoke ${c.name}\'s reward'), danger: true, confirmLabel: t('ألغِ', 'Revoke'));
    if (reason == null || !mounted) return;
    await _run(() async => _replace(await widget.api.revokeChampion(c.id, reason)), t('أُلغيت المكافأة', 'The reward is revoked'));
  }

  Future<void> _void(RewardsPeriod p) async {
    final ok = await appConfirm(context,
        message: t('إلغاء نتيجة هذه الفترة كلها وإعادة حسابها؟ تُلغى مكافآت أبطالها.', 'Void this whole period and compute it again? Its champions\' rewards are revoked.'),
        danger: true,
        confirmLabel: t('ألغِ الفترة', 'Void the period'));
    if (!ok || !mounted) return;
    final reason = await askRewardsReason(context, title: t('سبب إلغاء الفترة', 'Why void the period'), danger: true, confirmLabel: t('ألغِ الفترة', 'Void the period'));
    if (reason == null || !mounted) return;
    await _run(() async {
      await widget.api.voidPeriod(p.id, reason);
      await _load();
    }, t('أُلغيت الفترة', 'The period is voided'));
  }

  void _open(AdminChampion c) => _openRecord(
        context,
        c.name.isEmpty ? '#${c.id}' : c.name,
        (ctx) {
          void close(VoidCallback then) {
            Navigator.of(ctx).pop();
            then();
          }

          return AdminChampionDetail(
            champion: c,
            rules: [for (final r in _rules) if (r.isChampion) r],
            onAward: (ruleId) => close(() => _award(c, ruleId)),
            onRevoke: () => close(() => _revoke(c)),
            onVoid: () => close(() => _void(c.period!)),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AdminChampionsView(
      items: _items,
      loading: _loading,
      busy: _busy,
      error: _error,
      onRetry: _load,
      period: _period,
      onPeriod: (v) {
        setState(() => _period = v);
        _load();
      },
      scopeAge: _scopeAge,
      onScopeAge: (v) {
        setState(() => _scopeAge = v);
        _load();
      },
      flagged: _flagged,
      onFlagged: (v) {
        setState(() => _flagged = v);
        _load();
      },
      status: _status,
      onStatus: (v) {
        setState(() => _status = v);
        _load();
      },
      onOpen: _open,
      onRevoke: _revoke,
      onVoid: _void,
    );
  }
}

/// The champions list with plain values (SupPricing 035): the period's card with its day / week switch, "flagged only"
/// and "void the whole period"; a row per winner with Award (its record, where a rule is chosen) and Revoke.
class AdminChampionsView extends StatelessWidget {
  const AdminChampionsView({
    super.key,
    required this.items,
    this.loading = false,
    this.busy = false,
    this.error,
    this.onRetry,
    this.period = 'weekly',
    this.onPeriod,
    this.flagged = false,
    this.onFlagged,
    this.scopeAge = false,
    this.onScopeAge,
    this.status,
    this.onStatus,
    this.onOpen,
    this.onRevoke,
    this.onVoid,
  });

  final List<AdminChampion> items;
  final bool loading, busy;
  final String? error;
  final VoidCallback? onRetry;
  final String period;
  final ValueChanged<String>? onPeriod;
  final bool flagged;
  final ValueChanged<bool>? onFlagged;

  /// Only the per-age-group winners (the `age` scope, Games v4).
  final bool scopeAge;
  final ValueChanged<bool>? onScopeAge;

  /// The reward status filter (null = every one).
  final String? status;
  final ValueChanged<String?>? onStatus;
  final ValueChanged<AdminChampion>? onOpen, onRevoke;
  final ValueChanged<RewardsPeriod>? onVoid;

  /// The periods shown, one entry each (every scope has its own).
  List<RewardsPeriod> get _periods {
    final seen = <int>{};
    return [for (final c in items) if (c.period != null && seen.add(c.period!.id)) c.period!];
  }

  Future<void> _void(BuildContext context) async {
    final all = _periods;
    if (all.length == 1) return onVoid?.call(all.first);
    final p = await showAppSheet<RewardsPeriod>(
      context,
      (ctx) => AppSheetContent(title: t('أي فترة تُلغى؟', 'Which period to void?'), icon: Icons.block_rounded, children: [
        for (final x in all)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: AppButton.secondary(label: _periodText(x), expand: true, onPressed: () => Navigator.of(ctx).pop(x)),
          ),
      ]),
    );
    if (p != null) onVoid?.call(p);
  }

  @override
  Widget build(BuildContext context) {
    final first = _periods.firstOrNull;
    return _ListCard(
      listKey: 'admin.rewards.champions',
      title: first == null
          ? (period == 'weekly' ? t('أبطال الأسبوع', 'Weekly champions') : t('أبطال اليوم', 'Daily champions'))
          : t('أبطال ${rewardsPeriodRange(first)}', 'Champions of ${rewardsPeriodRange(first)}'),
      head: Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppWidth.chip),
            child: AppTabs(
              hug: true,
              items: [AppTabItem(t('يومي', 'Daily')), AppTabItem(t('أسبوعي', 'Weekly'))],
              index: period == 'daily' ? 0 : 1,
              onChanged: (i) => onPeriod?.call(i == 0 ? 'daily' : 'weekly'),
            ),
          ),
          AppChoiceChip(
            key: const ValueKey('admin.rewards.champions.flagged'),
            icon: Icons.flag_outlined,
            label: t('المعلَّمة فقط', 'Flagged only'),
            selected: flagged,
            onTap: () => onFlagged?.call(!flagged),
          ),
          if (scopeAge) AppChoiceChip(label: '${t('حسب الفئة العمرية', 'By age group')} ×', selected: true, onTap: () => onScopeAge?.call(false)),
          if (status != null) AppChoiceChip(label: '${rewardStatusName(status!)} ×', selected: true, onTap: () => onStatus?.call(null)),
          FinMenu(key: const ValueKey('admin.rewards.champions.more'), items: [
            finItem(Icons.cake_outlined, t('حسب الفئة العمرية', 'By age group'), () => onScopeAge?.call(!scopeAge)),
            for (final s in const ['pending', 'issued', 'revoked']) finItem(Icons.filter_alt_outlined, rewardStatusName(s), () => onStatus?.call(s)),
          ]),
        ]),
        if (_periods.isNotEmpty)
          AppButton.danger(
            key: const ValueKey('admin.rewards.champions.void'),
            label: t('إلغاء الفترة كاملة', 'Void the whole period'),
            dangerOutline: true,
            size: AppButtonSize.sm,
            onPressed: busy || onVoid == null ? null : () => _void(context),
          ),
      ]),
      child: _stateBody(
        loading: loading,
        error: error,
        onRetry: onRetry,
        empty: items.isEmpty,
        emptyState: AppEmpty(
          icon: Icons.emoji_events_rounded,
          title: t('لا يوجد أبطال هنا بعد', 'No champions here yet'),
          message: t('يظهر الأبطال بعد انتهاء كل فترة.', 'Champions show up after each period ends.'),
        ),
        list: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, c) in items.indexed) ...[
            if (i > 0) const FinDashLine(),
            AdminChampionTile(
              key: ValueKey('admin.rewards.champion.${c.id}'),
              champion: c,
              busy: busy,
              onTap: onOpen == null ? null : () => onOpen!(c),
              onRevoke: onRevoke == null ? null : () => onRevoke!(c),
            ),
          ],
        ]),
      ),
    );
  }
}

class AdminChampionTile extends StatelessWidget {
  const AdminChampionTile({super.key, required this.champion, this.busy = false, this.onTap, this.onRevoke});

  final AdminChampion champion;
  final bool busy;
  final VoidCallback? onTap, onRevoke;

  @override
  Widget build(BuildContext context) {
    final c = champion;
    final tone = context.colors.kit.warn;
    final canAward = c.rewardStatus == 'none' || c.rewardStatus == 'pending';
    final canRevoke = c.rewardStatus == 'issued' || c.rewardStatus == 'pending';
    final tag = c.period?.scopeKey == null ? t('المركز ${appNumber(c.rank)}', 'Rank ${c.rank}') : rewardsScopeTag(c.period!);
    final who = Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        constraints: const BoxConstraints(maxWidth: AppWidth.chip * .7),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Text(tag, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone.ink, fontWeight: FontWeight.w600)),
      ),
      AppSpace.gapSm,
      Flexible(
        child: FinPerson(
          name: c.name.isEmpty ? (c.user?.label ?? '#${c.id}') : c.name,
          line: countText(c.points, ar1: 'نقطة واحدة', ar2: 'نقطتان', arFew: '{n} نقاط', arMany: '${finNumber(c.points)} نقطة', en1: '1 point', en: '${finNumber(c.points)} points'),
        ),
      ),
    ]);
    final end = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      for (final f in c.flags) AppStatusBadge(label: championFlagName(f), tone: AppTone.danger, icon: Icons.flag_outlined, dense: true),
      if (!canAward) AppStatusBadge(label: rewardStatusName(c.rewardStatus), tone: rewardStatusTone(c.rewardStatus), dense: true),
      if (canAward) AppButton.secondary(label: t('منح', 'Award'), size: AppButtonSize.sm, onPressed: busy ? null : onTap),
      if (canRevoke) AppButton.danger(label: t('سحب', 'Revoke'), dangerOutline: true, size: AppButtonSize.sm, onPressed: busy ? null : onRevoke),
    ]);
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.controlAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: LayoutBuilder(
          builder: (context, box) => box.maxWidth >= AppWidth.strip * 1.3
              ? Row(children: [
                  Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: who)),
                  AppSpace.gapSm,
                  ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * .6), child: end),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [who, AppSpace.gapXs, end]),
        ),
      ),
    );
  }
}

/// One champion: the facts, then Award (optionally by a rule) / Revoke / Void the period.
class AdminChampionDetail extends StatefulWidget {
  const AdminChampionDetail({super.key, required this.champion, this.rules = const [], this.busy = false, this.onAward, this.onRevoke, this.onVoid});

  final AdminChampion champion;
  final List<RewardRule> rules;
  final bool busy;
  final ValueChanged<int?>? onAward;
  final VoidCallback? onRevoke, onVoid;

  @override
  State<AdminChampionDetail> createState() => _AdminChampionDetailState();
}

class _AdminChampionDetailState extends State<AdminChampionDetail> {
  int? _rule;

  @override
  Widget build(BuildContext context) {
    final c = widget.champion;
    final acc = c.accuracy == null ? '' : finPct((c.accuracy! * (c.accuracy! <= 1 ? 100 : 1)).round());
    final mins = c.durationMs == null ? '' : '${appNumber(c.durationMs! / 60000, decimals: 1)} ${t('دقيقة', 'min')}';
    final canAward = c.rewardStatus == 'none' || c.rewardStatus == 'pending';
    final canRevoke = c.rewardStatus == 'issued' || c.rewardStatus == 'pending';
    return Column(key: const ValueKey('admin.rewards.champion_detail'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (c.user != null) _Fact(t('الحساب', 'Account'), c.user!.label),
      _Fact(t('المركز', 'Rank'), appNumber(c.rank)),
      _Fact(t('النقاط', 'Points'), appNumber(c.points)),
      _Fact(t('الألعاب', 'Games'), appNumber(c.games)),
      _Fact(t('الدقة', 'Accuracy'), acc),
      _Fact(t('الوقت الكلي', 'Total time'), mins),
      if (c.period != null) _Fact(t('الفترة', 'Period'), _periodText(c.period!)),
      _Fact(t('المكافأة', 'Reward'), rewardStatusName(c.rewardStatus)),
      if (c.couponId != null) _Fact(t('القسيمة', 'Coupon'), '#${c.couponId}'),
      if (c.notifiedAt != null) _Fact(t('أُبلغ', 'Notified'), AppTime.dateTime(c.notifiedAt!)),
      if (c.flags.isNotEmpty) ...[
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
          for (final f in c.flags) AppStatusBadge(label: championFlagName(f), tone: AppTone.danger, icon: Icons.flag_rounded, dense: true),
        ]),
      ],
      AppSpace.gapMd,
      if (canAward) ...[
        if (widget.rules.isNotEmpty) ...[
          AppDropdown<int>(
            key: const ValueKey('admin.rewards.award.rule'),
            decoration: InputDecoration(labelText: t('حسب القاعدة', 'By the rule')),
            value: _rule ?? 0,
            items: [
              DropdownMenuItem(value: 0, child: Text(t('القاعدة المطابقة تلقائياً', 'The matching rule'), overflow: TextOverflow.ellipsis)),
              for (final r in widget.rules)
                if (r.id != null)
                  DropdownMenuItem(value: r.id!, child: Text('${rewardTriggerName(r.trigger)}: ${rewardRuleGift(r)}', overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _rule = v == 0 ? null : v),
          ),
          AppSpace.gapSm,
        ],
        AppButton.primary(
          key: const ValueKey('admin.rewards.award'),
          label: t('امنح المكافأة', 'Award'),
          icon: Icons.card_giftcard_rounded,
          expand: true,
          busy: widget.busy,
          onPressed: widget.busy || widget.onAward == null ? null : () => widget.onAward!(_rule),
        ),
        AppSpace.gapXs,
      ],
      if (canRevoke) ...[
        AppButton.secondary(
          label: t('ألغِ المكافأة', 'Revoke'),
          icon: DirIcons.undo,
          expand: true,
          onPressed: widget.busy ? null : widget.onRevoke,
        ),
        AppSpace.gapXs,
      ],
      AppButton.danger(
        key: const ValueKey('admin.rewards.void'),
        label: t('ألغِ الفترة كلها', 'Void the whole period'),
        icon: Icons.block_rounded,
        expand: true,
        onPressed: widget.busy || c.period == null ? null : widget.onVoid,
      ),
    ]);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Coupons
// ═════════════════════════════════════════════════════════════════════════════

class _CouponsTab extends StatefulWidget {
  const _CouponsTab({super.key, required this.api});
  final AdminRewardsApi api;

  @override
  State<_CouponsTab> createState() => _CouponsTabState();
}

class _CouponsTabState extends State<_CouponsTab> with AutomaticKeepAliveClientMixin {
  String _q = '';
  String? _status;
  List<AdminCoupon> _items = const [];
  int _total = 0;
  bool _loading = true, _busy = false;
  String? _error;
  int _seq = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.api.coupons(q: _q, status: _status);
      if (!mounted || seq != _seq) return;
      setState(() {
        _items = r.items;
        _total = r.total;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _loading = false;
        _error = rewardsAdminErrorText(e);
      });
    }
  }

  Future<void> _give() async {
    final made = await showFinSheet<AdminCoupon>(
        context,
        (ctx) => RewardsGiveCouponForm(
              searchUsers: (q) async => [
                for (final r in (await const PointsApi().users(q: q)).$1) RewardsUser(id: r.user.id, name: r.user.name, username: r.user.username),
              ],
              onSubmit: (d) async {
                final c = await widget.api.giveCoupon(d);
                if (ctx.mounted) Navigator.of(ctx).pop(c);
              },
              frame: (body, actions) => FinSheet(
                title: t('منح قسيمة يدويًا', 'Give a coupon by hand'),
                subtitle: t('يصل إلى صاحبها إشعار برمزها', 'Its owner is notified with the code'),
                body: body,
                actions: actions,
              ),
            ));
    if (made == null || !mounted) return;
    showAppNotice(t('أُرسلت القسيمة ${made.code}', 'Coupon ${made.code} sent'));
    unawaited(_load());
  }

  Future<void> _revoke(AdminCoupon c) async {
    final reason = await askRewardsReason(context, title: t('إلغاء القسيمة ${c.code}', 'Revoke coupon ${c.code}'), danger: true, confirmLabel: t('ألغِ', 'Revoke'));
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final out = await widget.api.revokeCoupon(c.id, reason);
      if (!mounted) return;
      setState(() => _items = [for (final x in _items) x.id == c.id ? out : x]);
      showAppNotice(t('أُلغيت القسيمة', 'The coupon is revoked'));
    } catch (e) {
      showAppNotice(rewardsAdminErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open(AdminCoupon c) => _openRecord(
        context,
        ltrIsolate(c.code),
        (ctx) => AdminCouponDetail(
          coupon: c,
          onRevoke: () {
            Navigator.of(ctx).pop();
            _revoke(c);
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AdminCouponsView(
      items: _items,
      total: _total,
      loading: _loading,
      busy: _busy,
      error: _error,
      onRetry: _load,
      onSearch: (q) {
        _q = q;
        _load();
      },
      status: _status,
      onStatus: (v) {
        setState(() => _status = v);
        _load();
      },
      onGive: _give,
      onOpen: _open,
      onRevoke: _revoke,
    );
  }
}

/// The coupons list with plain values (SupPricing 034): search, the state chips and "give by hand" over one table.
class AdminCouponsView extends StatelessWidget {
  const AdminCouponsView({
    super.key,
    required this.items,
    this.total = 0,
    this.loading = false,
    this.busy = false,
    this.error,
    this.onRetry,
    this.onSearch,
    this.status,
    this.onStatus,
    this.onGive,
    this.onOpen,
    this.onRevoke,
  });

  final List<AdminCoupon> items;
  final int total;
  final bool loading, busy;
  final String? error;
  final VoidCallback? onRetry, onGive;
  final ValueChanged<String>? onSearch;
  final String? status;
  final ValueChanged<String?>? onStatus;
  final ValueChanged<AdminCoupon>? onOpen, onRevoke;

  /// The states on the row; the two rare ones are in its ⋮.
  static const _main = <String?>[null, 'active', 'locked', 'redeemed', 'expired'];
  static const _rare = ['reserved', 'revoked'];

  static String _chip(String? s) => s == 'locked' ? t('مقفلة', 'Locked') : couponStatusName(s);

  /// What the coupon takes off: "٢٠٪ حتى ٦٠ ج.م", "٥٠ ج.م على الباقات".
  static String valueText(AdminCoupon c) => [
        rewardValueText(kind: c.kind, value: c.value, currency: c.currency),
        if (c.maxDiscount != null) t('حتى ${finMoney(c.maxDiscount!, c.currency)}', 'up to ${finMoney(c.maxDiscount!, c.currency)}'),
        if (c.appliesTo != 'any') t('على ${rewardAppliesName(c.appliesTo)}', 'on ${rewardAppliesName(c.appliesTo)}'),
      ].join(' ');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final search = AppSearchField(
      key: const ValueKey('admin.rewards.coupons.search'),
      hint: t('الرمز أو اسم الطالب', 'Code or student name'),
      onChanged: (q) => onSearch?.call(q),
    );
    final chips = <Widget>[
      for (final s in _main) AppChoiceChip(label: _chip(s), selected: status == s, onTap: () => onStatus?.call(s)),
      if (_rare.contains(status)) AppChoiceChip(label: _chip(status), selected: true, onTap: () => onStatus?.call(null)),
      FinMenu(items: [for (final s in _rare) finItem(Icons.filter_alt_outlined, couponStatusName(s), () => onStatus?.call(s))]),
    ];
    final give = AppButton.primary(
      key: const ValueKey('admin.rewards.coupons.give'),
      label: t('منح قسيمة يدويًا', 'Give a coupon'),
      icon: Icons.add_rounded,
      size: AppButtonSize.sm,
      onPressed: onGive,
    );
    Widget code(AdminCoupon x) => Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
          decoration: BoxDecoration(color: c.kit.warn.tint, borderRadius: BorderRadius.circular(AppRadius.chip - AppSpace.hair)),
          child: Text(x.code,
              textDirection: TextDirection.ltr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.label(context).copyWith(color: appInkOn(context, c.kit.warn.ink, c.kit.warn.tint), fontWeight: FontWeight.w800, letterSpacing: .5)),
        ));
    return _ListCard(
      listKey: 'admin.rewards.coupons',
      head: LayoutBuilder(
        builder: (context, box) => wide && box.maxWidth >= AppWidth.strip * 2
            ? Row(children: [
                Expanded(child: search),
                AppSpace.gapSm,
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * .68),
                  child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [...chips, give]),
                ),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                search,
                AppSpace.gapXs,
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips),
                AppSpace.gapXs,
                give,
              ]),
      ),
      child: _stateBody(
        loading: loading,
        error: error,
        onRetry: onRetry,
        empty: items.isEmpty,
        emptyState: AppEmpty(
          icon: Icons.confirmation_number_rounded,
          title: t('لا توجد قسائم هنا', 'No coupons here'),
          message: t('تصدر القسائم من القواعد، أو امنح واحدة بيدك.', 'Coupons come from the rules, or give one by hand.'),
        ),
        list: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FinTable(
            columns: [
              FinCol(t('الرمز', 'Code'), flex: 13, primary: true),
              FinCol(t('لمن', 'For'), flex: 18),
              FinCol(t('القيمة', 'Value'), flex: 14),
              FinCol(t('الحالة', 'Status'), flex: 15),
              FinCol(t('تنتهي', 'Ends'), flex: 9),
            ],
            rows: items.length,
            onTap: onOpen == null ? null : (r) => onOpen!(items[r]),
            actions: (context, r) => [
              FinSquare(
                icon: Icons.close_rounded,
                tone: AppTone.danger,
                tooltip: '${t('إلغاء القسيمة', 'Revoke the coupon')} ${items[r].code}',
                onTap: busy || onRevoke == null || items[r].status != 'active' ? null : () => onRevoke!(items[r]),
              ),
            ],
            cell: (context, r, col) {
              final x = items[r];
              return switch (col) {
                0 => code(x),
                1 => Text([x.user?.name.isNotEmpty ?? false ? x.user!.name : (x.user?.label ?? '—'), couponSourceName(x.source)].join(_comma)),
                2 => Text(valueText(x)),
                3 => AppStatusBadge(label: couponStatusName(x.status), tone: couponStatusTone(x.status), dense: true),
                _ => Text(x.expiresAt == null ? '—' : _dm(x.expiresAt!)),
              };
            },
          ),
          if (total > items.length) ...[
            AppSpace.gapSm,
            Text(t('${appNumber(items.length)} من ${appNumber(total)}، ابحث لتصل إلى البقية', '${items.length} of ${appNumber(total)}, search to reach the rest'), style: AppType.meta(context)),
          ],
        ]),
      ),
    );
  }
}

class AdminCouponDetail extends StatelessWidget {
  const AdminCouponDetail({super.key, required this.coupon, this.busy = false, this.onRevoke});

  final AdminCoupon coupon;
  final bool busy;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    final c = coupon;
    final canRevoke = c.status == 'active';
    return Column(key: const ValueKey('admin.rewards.coupon_detail'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _Fact(t('الحالة', 'Status'), couponStatusName(c.status)),
      if (c.unlock != null)
        _Fact(t('الدعوات', 'Referrals'), appDigits(t('${c.unlock!['have'] ?? 0} من ${c.unlock!['need'] ?? 0}', '${c.unlock!['have'] ?? 0} of ${c.unlock!['need'] ?? 0}'))),
      if (c.unlock != null && c.unlock!['deadline'] != null && rewardsUtc(c.unlock!['deadline']) != null)
        _Fact(t('آخر موعد للفتح', 'Unlock deadline'), AppTime.dateTime(rewardsUtc(c.unlock!['deadline'])!)),
      if (c.validHours != null) _Fact(t('صالحة بعد الفتح', 'Valid once unlocked'), t('${appNumber(c.validHours!)} ساعة', '${c.validHours} hours')),
      if (c.courseIds != null) _Fact(t('الدورات', 'Courses'), c.courseIds!.join(', ')),
      _Fact(t('القيمة', 'Value'), rewardValueText(kind: c.kind, value: c.value, currency: c.currency)),
      if (c.maxDiscount != null) _Fact(t('أقصى خصم', 'Max discount'), finMoney(c.maxDiscount!, c.currency)),
      _Fact(t('تصلح لـ', 'Works on'), rewardAppliesName(c.appliesTo)),
      if (c.minOrder > 0) _Fact(t('أقل طلب', 'Minimum order'), finMoney(c.minOrder, c.currency)),
      _Fact(t('المصدر', 'Source'), couponSourceName(c.source)),
      _Fact(t('صاحبها', 'Owner'), c.user?.label ?? ''),
      if (c.issuedAt != null) _Fact(t('صدرت', 'Issued'), AppTime.dateTime(c.issuedAt!)),
      if (c.expiresAt != null) _Fact(t('تنتهي', 'Ends'), AppTime.dateTime(c.expiresAt!)),
      if (c.redeemedAt != null) _Fact(t('استُخدمت', 'Used'), AppTime.dateTime(c.redeemedAt!)),
      if (c.revokeReason != null) _Fact(t('سبب الإلغاء', 'Revoke reason'), c.revokeReason!),
      if (c.issueKey != null) _Fact(t('مفتاح الإصدار', 'Issue key'), c.issueKey!),
      if (canRevoke) ...[
        AppSpace.gapMd,
        AppButton.danger(
          key: const ValueKey('admin.rewards.coupon.revoke'),
          label: t('ألغِ القسيمة', 'Revoke the coupon'),
          icon: Icons.block_rounded,
          expand: true,
          busy: busy,
          onPressed: busy ? null : onRevoke,
        ),
      ],
    ]);
  }
}

/// "Give a coupon": find the person (by name, e-mail, @username or an id), the coupon's terms, a note.
class RewardsGiveCouponForm extends StatefulWidget {
  const RewardsGiveCouponForm({super.key, required this.onSubmit, this.searchUsers, this.frame});

  final Future<void> Function(RewardsCouponDraft draft) onSubmit;
  final Future<List<RewardsUser>> Function(String q)? searchUsers;

  /// Puts the fields and the buttons in a drawer; null = one column.
  final Widget Function(Widget body, List<Widget> actions)? frame;

  @override
  State<RewardsGiveCouponForm> createState() => _RewardsGiveCouponFormState();
}

class _RewardsGiveCouponFormState extends State<RewardsGiveCouponForm> {
  RewardsUser? _user;
  List<RewardsUser> _found = const [];
  bool _searching = false;
  String _kind = 'percent';
  String _applies = 'any';
  final _value = TextEditingController(text: '10');
  final _currency = TextEditingController(text: AppMarket.currencyCode);
  final _max = TextEditingController();
  final _min = TextEditingController();
  final _days = TextEditingController(text: '30');
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;
  int _seq = 0;

  @override
  void dispose() {
    for (final c in [_value, _currency, _max, _min, _days, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _search(String q) async {
    final s = q.trim();
    final id = int.tryParse(s);
    if (id != null) {
      setState(() => _found = [RewardsUser(id: id, name: '#$id')]);
      return;
    }
    final fn = widget.searchUsers;
    if (fn == null || s.length < 2) {
      setState(() => _found = const []);
      return;
    }
    final seq = ++_seq;
    setState(() => _searching = true);
    try {
      final r = await fn(s);
      if (mounted && seq == _seq) setState(() => _found = r.take(8).toList());
    } catch (_) {
      if (mounted && seq == _seq) setState(() => _found = const []);
    } finally {
      if (mounted && seq == _seq) setState(() => _searching = false);
    }
  }

  Future<void> _save() async {
    final u = _user;
    final value = double.tryParse(_value.text.trim());
    if (u == null) return setState(() => _error = t('اختر الشخص أولاً', 'Pick the person first'));
    if (value == null || value <= 0) return setState(() => _error = t('اكتب قيمة القسيمة', 'Enter the coupon value'));
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(RewardsCouponDraft(
        userId: u.id,
        kind: _kind,
        value: value,
        currency: _currency.text.trim().isEmpty ? null : _currency.text.trim().toUpperCase(),
        maxDiscount: double.tryParse(_max.text.trim()),
        appliesTo: _applies,
        minOrder: double.tryParse(_min.text.trim()),
        validDays: int.tryParse(_days.text.trim()),
        note: _note.text,
      ));
    } catch (e) {
      if (mounted) setState(() => _error = rewardsAdminErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final u = _user;
    final body = Column(key: const ValueKey('admin.rewards.give_form'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppFieldLabel(t('لمن', 'For')),
      if (u != null)
        AppCard(
          child: Row(children: [
            Icon(Icons.person_rounded, color: c.primary, size: AppIconSize.md),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(u.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context))),
            AppButton.ghost(label: t('تغيير', 'Change'), size: AppButtonSize.sm, onPressed: () => setState(() => _user = null)),
          ]),
        )
      else ...[
        AppSearchField(
          key: const ValueKey('admin.rewards.give.user'),
          hint: t('الاسم أو البريد أو @المستخدم أو الرقم', 'Name, e-mail, @username or id'),
          onChanged: _search,
        ),
        if (_searching) const Padding(padding: EdgeInsets.only(top: AppSpace.xs), child: AppListSkeleton(items: 2, padding: EdgeInsets.zero)),
        for (final f in _found)
          AppCard(
            margin: const EdgeInsets.only(top: AppSpace.xs),
            onTap: () => setState(() {
              _user = f;
              _found = const [];
            }),
            child: Text(f.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body(context)),
          ),
      ],
      AppSpace.gapMd,
      AppFieldLabel(t('النوع', 'Kind')),
      AppTabs(
        hug: true,
        items: [AppTabItem(t('نسبة ٪', 'Percent')), AppTabItem(t('مبلغ ثابت', 'Fixed amount'))],
        index: _kind == 'percent' ? 0 : 1,
        onChanged: (i) => setState(() => _kind = i == 0 ? 'percent' : 'fixed'),
      ),
      AppSpace.gapMd,
      FinPair(
        AppNumberField(controller: _value, label: _kind == 'percent' ? t('النسبة ٪', 'Percent') : t('المبلغ', 'Amount'), min: 0, decimals: _kind == 'fixed' ? 2 : 0),
        AppNumberField(controller: _max, label: t('أقصى خصم (اختياري)', 'Max discount (optional)'), min: 0, decimals: 2),
      ),
      AppSpace.gapMd,
      FinPair(
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          AppFieldLabel(t('تصلح لـ', 'Works on')),
          AppDropdown<String>(
            value: _applies,
            items: [for (final v in kRewardAppliesTo) DropdownMenuItem(value: v, child: Text(rewardAppliesName(v), overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => _applies = v ?? 'any'),
          ),
        ]),
        AppNumberField(controller: _min, label: t('أقل قيمة للطلب (اختياري)', 'Minimum order (optional)'), min: 0, decimals: 2),
      ),
      AppSpace.gapMd,
      FinPair(
        AppNumberField(controller: _days, label: t('صالحة لعدد أيام', 'Valid for days'), min: 1, max: 365),
        AppField(controller: _currency, label: t('العملة', 'Currency'), ltr: true),
      ),
      AppSpace.gapMd,
      AppField(controller: _note, label: t('ملاحظة (اختياري)', 'Note (optional)'), maxLines: 2),
      if (_error != null) ...[
        AppSpace.gapSm,
        AppBanner(icon: Icons.error_outline_rounded, text: _error!, color: c.danger),
      ],
    ]);
    final actions = [
      AppButton.primary(
        key: const ValueKey('admin.rewards.give.save'),
        label: t('منح القسيمة', 'Give the coupon'),
        icon: Icons.check_rounded,
        busy: _busy,
        onPressed: _busy ? null : _save,
      ),
      if (widget.frame != null) AppButton.secondary(label: 'a2d_cancel'.tr, onPressed: _busy ? null : () => Navigator.of(context).maybePop()),
    ];
    return widget.frame?.call(body, actions) ??
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [body, AppSpace.gapLg, ...actions]);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Referrals
// ═════════════════════════════════════════════════════════════════════════════

class _ReferralsTab extends StatefulWidget {
  const _ReferralsTab({super.key, required this.api});
  final AdminRewardsApi api;

  @override
  State<_ReferralsTab> createState() => _ReferralsTabState();
}

class _ReferralsTabState extends State<_ReferralsTab> with AutomaticKeepAliveClientMixin {
  String? _status = 'review';
  List<AdminReferral> _items = const [];
  int? _total;
  bool _loading = true, _busy = false;
  String? _error;
  int _seq = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.api.referrals(status: _status);
      if (!mounted || seq != _seq) return;
      setState(() {
        _items = r.items;
        if (_status == 'review') _total = r.total;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _loading = false;
        _error = rewardsAdminErrorText(e);
      });
    }
  }

  Future<void> _decide(AdminReferral r, bool approve, {BuildContext? sheet}) async {
    final reason = await askRewardsReason(context,
        title: approve ? t('قبول الدعوة', 'Approve the referral') : t('رفض الدعوة', 'Reject the referral'),
        required: false,
        danger: !approve,
        confirmLabel: approve ? t('اقبل', 'Approve') : t('ارفض', 'Reject'));
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final out = approve ? await widget.api.approveReferral(r.id, reason: reason) : await widget.api.rejectReferral(r.id, reason: reason);
      if (!mounted) return;
      setState(() => _items = [for (final x in _items) x.id == r.id ? out : x]);
      if (sheet != null && sheet.mounted) Navigator.of(sheet).pop();
      showAppNotice(approve ? t('قُبلت الدعوة', 'The referral is approved') : t('رُفضت الدعوة', 'The referral is rejected'));
    } catch (e) {
      showAppNotice(rewardsAdminErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open(AdminReferral r) => _openRecord(
        context,
        t('دعوة', 'Referral'),
        (ctx) => AdminReferralDetail(referral: r, busy: _busy, onApprove: () => _decide(r, true, sheet: ctx), onReject: () => _decide(r, false, sheet: ctx)),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AdminReferralsView(
      items: _items,
      reviewCount: _total,
      loading: _loading,
      busy: _busy,
      error: _error,
      onRetry: _load,
      status: _status,
      onStatus: (v) {
        setState(() => _status = v);
        _load();
      },
      onOpen: _open,
      onDecide: _decide,
    );
  }
}

/// The referrals list with plain values (SupPricing 036): the state chips, then who invited whom with the reason it
/// waits for and approve / reject.
class AdminReferralsView extends StatelessWidget {
  const AdminReferralsView({
    super.key,
    required this.items,
    this.reviewCount,
    this.loading = false,
    this.busy = false,
    this.error,
    this.onRetry,
    this.status = 'review',
    this.onStatus,
    this.onOpen,
    this.onDecide,
  });

  final List<AdminReferral> items;
  final int? reviewCount;
  final bool loading, busy;
  final String? error;
  final VoidCallback? onRetry;
  final String? status;
  final ValueChanged<String?>? onStatus;
  final ValueChanged<AdminReferral>? onOpen;
  final void Function(AdminReferral r, bool approve)? onDecide;

  static const _main = ['review', 'qualified', 'rejected'];

  @override
  Widget build(BuildContext context) {
    final n = reviewCount;
    return _ListCard(
      listKey: 'admin.rewards.referrals',
      title: switch (status) {
        'review' => t('دعوات للمراجعة', 'Referrals to review'),
        'qualified' => t('دعوات مؤهلة', 'Qualified referrals'),
        'rejected' => t('دعوات مرفوضة', 'Rejected referrals'),
        'pending' => t('دعوات قيد الانتظار', 'Pending referrals'),
        _ => t('كل الدعوات', 'All referrals'),
      },
      head: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (final s in _main)
          AppChoiceChip(
            label: s == 'review' && n != null && n > 0 ? '${referralStatusName(s)} ${appNumber(n)}' : referralStatusName(s),
            selected: status == s,
            onTap: () => onStatus?.call(s),
          ),
        if (!_main.contains(status)) AppChoiceChip(label: referralStatusName(status), selected: true, onTap: () => onStatus?.call('review')),
        FinMenu(items: [for (final s in const <String?>['pending', null]) finItem(Icons.filter_alt_outlined, referralStatusName(s), () => onStatus?.call(s))]),
      ]),
      child: _stateBody(
        loading: loading,
        error: error,
        onRetry: onRetry,
        empty: items.isEmpty,
        emptyState: AppEmpty(
          icon: Icons.person_add_alt_1_rounded,
          title: status == 'review' ? t('لا شيء للمراجعة', 'Nothing to review') : t('لا توجد دعوات هنا', 'No referrals here'),
          message: t('تصل هنا الدعوات التي تتجاوز الحد الشهري أو تبدو مريبة.', 'Referrals past the monthly cap or that look odd land here.'),
        ),
        list: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, r) in items.indexed) ...[
            if (i > 0) const FinDashLine(),
            AdminReferralTile(
              key: ValueKey('admin.rewards.referral.${r.id}'),
              referral: r,
              onTap: onOpen == null ? null : () => onOpen!(r),
              onDecide: busy || onDecide == null ? null : (v) => onDecide!(r, v),
            ),
          ],
        ]),
      ),
    );
  }
}

class AdminReferralTile extends StatelessWidget {
  const AdminReferralTile({super.key, required this.referral, this.onTap, this.onDecide});

  final AdminReferral referral;
  final VoidCallback? onTap;

  /// true = approve
  final ValueChanged<bool>? onDecide;

  static String _name(RewardsUser? u) => u == null ? '—' : (u.name.isEmpty ? u.label : u.name);

  @override
  Widget build(BuildContext context) {
    final r = referral;
    final reason = referralReasonName(r.reason);
    final signed = r.createdAt;
    final line = [
      if (signed != null) t('سجّل ${finAgo(signed.toIso8601String())}', 'Signed up ${finAgo(signed.toIso8601String())}'),
      if (r.profileDone != null) r.profileDone! ? t('أكمل ملفه', 'profile complete') : t('لم يكمل ملفه', 'profile not complete'),
      if (signed == null || r.profileDone == null) r.source == 'username' ? t('باسم المستخدم', 'by username') : t('برابط دعوة', 'by link'),
    ].join(_comma);
    final tag = r.status == 'review' || r.status == 'pending'
        ? (reason.isEmpty ? AppStatusBadge(label: t('سليمة', 'Looks fine'), tone: AppTone.success, dense: true) : AppStatusBadge(label: reason, tone: AppTone.danger, dense: true))
        : AppStatusBadge(label: reason.isEmpty ? referralStatusName(r.status) : reason, tone: referralStatusTone(r.status), dense: true);
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.controlAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('${_name(r.referrer)} دعا ${_name(r.referee)}', '${_name(r.referrer)} invited ${_name(r.referee)}'),
                  maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w700)),
              Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          AppSpace.gapXs,
          Flexible(flex: 0, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppWidth.chip * .6), child: tag)),
          if (r.open) ...[
            AppSpace.gapXs,
            FinSquare(icon: Icons.check_rounded, tone: AppTone.success, tooltip: t('قبول الدعوة', 'Approve the referral'), onTap: onDecide == null ? null : () => onDecide!(true)),
            FinSquare(icon: Icons.close_rounded, tone: AppTone.danger, tooltip: t('رفض الدعوة', 'Reject the referral'), onTap: onDecide == null ? null : () => onDecide!(false)),
          ],
        ]),
      ),
    );
  }
}

class AdminReferralDetail extends StatelessWidget {
  const AdminReferralDetail({super.key, required this.referral, this.busy = false, this.onApprove, this.onReject});

  final AdminReferral referral;
  final bool busy;
  final VoidCallback? onApprove, onReject;

  @override
  Widget build(BuildContext context) {
    final r = referral;
    return Column(key: const ValueKey('admin.rewards.referral_detail'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _Fact(t('الداعي', 'Referrer'), r.referrer?.label ?? ''),
      _Fact(t('المدعو', 'Invited'), r.referee?.label ?? ''),
      _Fact(t('الطريقة', 'How'), r.source == 'username' ? t('باسم المستخدم', 'By username') : t('برابط', 'By link')),
      _Fact(t('الحالة', 'Status'), referralStatusName(r.status)),
      _Fact(t('السبب', 'Reason'), referralReasonName(r.reason)),
      if (r.createdAt != null) _Fact(t('التسجيل', 'Signed up'), AppTime.dateTime(r.createdAt!)),
      if (r.qualifiedAt != null) _Fact(t('تأهلت', 'Qualified'), AppTime.dateTime(r.qualifiedAt!)),
      if (r.open) ...[
        AppSpace.gapMd,
        AppButton.primary(
            key: const ValueKey('admin.rewards.referral.approve'),
            label: t('اقبل', 'Approve'),
            icon: Icons.check_rounded,
            expand: true,
            busy: busy,
            onPressed: busy ? null : onApprove),
        AppSpace.gapXs,
        AppButton.danger(
            key: const ValueKey('admin.rewards.referral.reject'),
            label: t('ارفض', 'Reject'),
            icon: Icons.close_rounded,
            expand: true,
            onPressed: busy ? null : onReject),
      ],
    ]);
  }
}

// lib/features/admin/sup/sup_home_body.dart — the super admin's home (the reference's SupHome `screen=home`),
// presentational: plain values from ONE payload (AdminHomeData, GET /api/v1/admin/overview) and the callbacks.
// AdminHomeBody hands over to it when the signed-in person is a super admin; the admin keeps AdminHomeBody.
//
//   hero      the greeting kicker, ONE headline (how many decisions wait), when it was updated, "View as user"
//             (glass) and "Income breakdown" (the hot button), four glass figures with their change line
//   main      What waits for your decision (two columns on desktop, the SMS-codes warning at its foot) · Income
//             (30-day revenue with its daily bars, subscription income, the breakdown link) · sign-ups vs
//             enrollments (7 / 14 / 30 days, view state only) · System health (live events, failed jobs, live
//             classes, complaints)
//   side      the assistant now (dark card) · income sources (courses / subscriptions) · users by role ·
//             shortcuts (recently opened + quick commands)
// Phones stack: needs · income · assistant · sources · chart · users · health · shortcuts.
// A block the payload lacks (an older server) is left out; nothing crashes. Colours: context.colors only.
// Motion: M10 on the hero figures, M9 on the buttons, M13 in the chart tabs; nothing loops.
// Layout test: test/ui/sup_home_layout_test.dart. Review renders: test/visual/redesign/a2/sup_home_golden_test.dart.
library;

import '../admin_common.dart' show asInt, asStr, t;
import 'package:flutter_education_app/design/kit_line_icons.dart' show KitLineIcon;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appCompact, appDigits, appNumber, appPercent;
import 'package:provider/provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart' show countText, daysText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_keyboard.dart' show AppCommandPaletteScope;
import 'package:flutter_education_app/design/app_responsive.dart';
import 'package:flutter_education_app/design/home_kit.dart';

import '../../auth/auth_provider.dart' show MyAuthProvider;
import '../admin_home_body.dart';
import '../admin_home_data.dart';
import '../admin_global_search.dart' show AdminSearchLauncher;
import '../admin_recents.dart';
import '../admin_services_hub.dart' show AdminService, AdminServiceGroup, adminServiceGroups;
import 'sup_kit.dart' show SupHeroButton;

/// "486,200 SAR" (en) · "٤٨٦٬٢٠٠ ر.س" (ar): grouped digits through AppDigits, the currency as [supCurrency] reads it.
String supMoney(num v, [String? currency]) {
  final s = appNumber(v, decimals: v == v.roundToDouble() ? 0 : 2, fixed: true);
  return currency == null || currency.isEmpty ? s : '$s ${supCurrency(currency)}';
}

/// A currency code as the reader says it: the symbol in Arabic ("ر.س", "ج.م"), the code in English.
String supCurrency(String code) {
  if (AppConfig.lang != 'ar') return code;
  return switch (code.toUpperCase()) {
    'SAR' => 'ر.س',
    'EGP' => 'ج.م',
    'USD' => r'$',
    _ => code,
  };
}

/// "+12%" / "−4%" (null without a base). The fonts carry no triangle glyph, so the sign says the direction.
String? supDelta(double? d) {
  if (d == null || d.round() == 0) return null;
  return '\u2066${d > 0 ? '+' : '−'}${appPercent(d.abs().round())}\u2069';
}

/// The super admin's headline: the platform runs well, and how many things wait (polite فصحى; A1's helper keeps the
/// admin's line).
String supHomeHeadline(int waiting) => waiting <= 0
    ? 'a1_home_clear_sup'.tr
    : countText(waiting,
        ar1: 'المنصة تعمل بصورة سليمة، وأمر واحد ينتظر قرارك',
        ar2: 'المنصة تعمل بصورة سليمة، وأمران ينتظران قرارك',
        arFew: 'المنصة تعمل بصورة سليمة، و{n} أمور تنتظر قرارك',
        arMany: 'المنصة تعمل بصورة سليمة، و{n} أمرًا ينتظر قرارك',
        en1: 'The platform is running well, and one thing waits for you',
        en: 'The platform is running well, and {n} things wait for you');

class SupHomeBody extends StatelessWidget {
  const SupHomeBody({
    super.key,
    required this.data,
    required this.name,
    this.pendingPayouts = 0,
    this.actions = const AdminHomeActions(),
    this.notice,
    this.todoTabKey = AttentionTabs.adminSupport,
    this.assistant,
    this.updatedAt,
  });

  final AdminHomeData data;
  final String name;
  final int pendingPayouts;
  final AdminHomeActions actions;
  final String? notice;
  final String todoTabKey;
  final AdminAssistantHealth? assistant;
  final DateTime? updatedAt;

  @override
  Widget build(BuildContext context) {
    return AppAreaScope.role(
      role: AppRoleAccent.superAdmin,
      budget: false,
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= Breakpoints.desktop;
        final g = AppSpace.gutter(box.maxWidth);
        final showAi = assistant != null && !AppConfig.disableList.contains('rag.assistant');
        final needs = _NeedsCard(data: data, pendingPayouts: pendingPayouts, actions: actions, todoTabKey: todoTabKey);
        final income = data.hasSeries ? _IncomeCard(data: data, actions: actions) : null;
        final chart = data.hasSeries ? _ActivityChart(data: data) : null;
        final health = data.hasRealtime || data.hasAlerts || data.hasSeries ? _HealthCard(data: data, actions: actions) : null;
        final ai = showAi || data.liveNow != null
            ? _AssistantCard(
                health: showAi ? assistant : null,
                live: data.liveNow,
                activeToday: data.activeToday,
                onOpen: !showAi || AppConfig.disableList.contains('rag.admin') ? null : actions.openAssistant)
            : null;
        final sources = _SourcesCard.has(data) ? _SourcesCard(data: data, onTap: actions.openIncome) : null;
        final roles = _RolesCard(data: data, onAnalytics: actions.openAnalytics);
        final shortcuts = _ShortcutsCard.has(actions) ? _ShortcutsCard(actions: actions) : const _ShortcutsCard.recentsOnly();

        Widget column(List<Widget?> l) {
          final shown = l.whereType<Widget>().toList();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < shown.length; i++) ...[if (i > 0) AppSpace.gapMd, shown[i]],
          ]);
        }

        final Widget body = wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 2, child: column([needs, income, chart, health])),
                AppSpace.gapMd,
                Expanded(child: column([ai, sources, roles, shortcuts])),
              ])
            : column([needs, income, ai, sources, chart, roles, health, shortcuts]);

        return Material(
          type: MaterialType.transparency,
          child: ListView(padding: EdgeInsets.zero, children: [
            AppHeroOverlap(
              hero: _Hero(name: name, data: data, pendingPayouts: pendingPayouts, actions: actions, updatedAt: updatedAt),
              body: Padding(
                padding: EdgeInsets.fromLTRB(g, 0, g, AppSpace.xl),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: AppWidth.wide.max),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (notice != null) ...[
                        AppBanner(icon: Icons.cloud_off_rounded, text: notice!, color: context.colors.warning),
                        AppSpace.gapMd,
                      ],
                      body,
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        );
      }),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Hero
// ─────────────────────────────────────────────────────────────────────────────

class _Hero extends StatelessWidget {
  const _Hero({required this.name, required this.data, required this.pendingPayouts, required this.actions, this.updatedAt});

  final String name;
  final AdminHomeData data;
  final int pendingPayouts;
  final AdminHomeActions actions;
  final DateTime? updatedAt;

  List<AppHeroStat> _stats() {
    final main = data.mainCurrency;
    final users = AppHeroStat(
      value: supMoney(data.users + data.admins + (data.parents ?? 0)),
      label: 'a2h_all_users'.tr,
      delta: data.hasSeries && data.signups30 > 0 ? '+${'a2h_new_signups'.tr.replaceAll('{n}', supMoney(data.signups30))}' : null,
      onTap: actions.openStudents,
    );
    final teachers = AppHeroStat(value: supMoney(data.teachers), label: 'a2h_teachers'.tr, onTap: actions.openTeachers);
    if (!data.hasSeries || main == null) {
      return [
        users,
        teachers,
        AppHeroStat(value: supMoney(data.courses), label: 'a1_courses'.tr, onTap: actions.openCourses),
        AppHeroStat(value: supMoney(data.activeSubscriptions), label: 'admin_active_subscribers'.tr, onTap: actions.openSubscriptions),
      ];
    }
    String? vs(double? d) => supDelta(d) == null ? null : '${supDelta(d)} ${'a2h_vs_before'.tr}';
    return [
      AppHeroStat(
        value: supMoney(data.revenue30ByCurrency[main] ?? 0, main),
        label: 'a2h_revenue_30'.tr,
        delta: vs(data.revenueDelta),
        onTap: actions.openIncome,
      ),
      AppHeroStat(
        value: supMoney(data.enrollments30),
        label: 'a2h_enrollments_30'.tr,
        delta: supDelta(data.enrollmentsDelta),
        onTap: actions.openCourses,
      ),
      users,
      teachers,
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppTime.version, AttentionService.instance]),
      builder: (context, _) {
        final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
        final waiting = data.queueTotal(pendingPayouts) + adminHubWaiting();
        final at = updatedAt;
        final events = data.eventsLast24h;
        final line = [
          at != null ? appUpdatedText(at, DateTime.now()) : AppTime.date(DateTime.now().toUtc(), pattern: 'EEEE d MMMM'),
          if (events != null && events > 0) 'a2h_events_line'.tr.replaceAll('{n}', supMoney(events)),
        ].join('، ');
        final buttons = <Widget>[
          if (actions.openViewAs != null)
            SupHeroButton(label: 'view_as_user'.tr, icon: Icons.visibility_outlined, onTap: actions.openViewAs),
          if (actions.openIncome != null)
            AppButton.primary(label: 'a1_income_breakdown'.tr, icon: Icons.bar_chart_rounded, onPressed: actions.openIncome),
        ];
        final stats = _stats();
        final search = AppCommandPaletteScope.openerOf(context);
        Widget grid(int per) => Column(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < stats.length; i += per) ...[
                if (i > 0) AppSpace.gapXs,
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (var j = i; j < i + per; j++) ...[
                    if (j > i) AppSpace.gapXs,
                    Expanded(child: j < stats.length ? stats[j] : const SizedBox.shrink()),
                  ],
                ]),
              ],
            ]);
        return AppHero(
          kicker: HomeHeader.greetingLine(name.trim()),
          title: supHomeHeadline(waiting),
          subtitle: line,
          wipe: false,
          headAction: wide && buttons.isNotEmpty ? Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: buttons) : null,
          bottom: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (!wide && buttons.isNotEmpty) ...[
              Row(children: [
                for (var i = 0; i < buttons.length; i++) ...[if (i > 0) AppSpace.gapXs, Expanded(child: buttons[i])],
              ]),
              AppSpace.gapSm,
            ],
            grid(wide ? 4 : 2),
            // the phone shell bar has no search (the reference has it there): the glass pill closes the hero instead
            if (!wide && search != null) ...[AppSpace.gapSm, AdminSearchLauncher(onOpen: search, glass: true)],
          ]),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Pieces
// ─────────────────────────────────────────────────────────────────────────────

/// The tinted glyph box of a row (44 square, the tone's tint and ink).
class _Glyph extends StatelessWidget {
  const _Glyph(this.icon, this.tone, {this.size = AppDashSize.ringSm});
  final IconData icon;
  final KitTone tone;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
        child: Icon(icon, size: AppIconSize.md, color: tone.ink),
      );
}

/// Bars of a small series, bottom aligned, the newest at the reading end; [color] over a soft wash of itself.
class _MiniBars extends StatelessWidget {
  const _MiniBars({required this.values, required this.color, this.height = AppSpace.xxl, this.label});
  final List<double> values;
  final Color color;
  final double height;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final max = values.fold<double>(0, (m, v) => v > m ? v : m);
    return Semantics(
      label: '${label ?? ''}: ${values.map(appCompactNumber).join(', ')}',
      container: true,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.xxs),
              Expanded(
                child: FractionallySizedBox(
                  heightFactor: max <= 0 ? .08 : (values[i] / max).clamp(.08, 1.0),
                  alignment: Alignment.bottomCenter,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [color.withValues(alpha: .55), color],
                      ),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpace.xxs)),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// A big figure, its label under it, inside a soft panel (the reference's `.k-mini`).
class _MiniFigure extends StatelessWidget {
  const _MiniFigure({required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.kit.role(AppRoleAccent.superAdmin).tint.withValues(alpha: .35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        side: BorderSide(color: c.divider, width: AppBorder.hairline),
      ),
      child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(value, style: AppType.figure(context).copyWith(color: c.textDark)),
            ),
            const SizedBox(height: AppSpace.xxs),
            Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
    );
  }
}

/// A figure at a row's end: as wide as it needs up to a chip's width, then it scales down.
Widget _fig(Widget w) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppWidth.chip),
      child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd, child: w),
    );

/// A card header's end piece, never wider than a chip: it scales down on a narrow phone at a large text size
/// instead of pushing the title out.
Widget _act(Widget w) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppWidth.chip),
      child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd, child: w),
    );

/// Two children side by side when there is room, else stacked.
Widget _pair(BuildContext context, double width, Widget a, Widget? b, {double min = AppWidth.strip}) {
  if (b == null) return a;
  if (width >= min) {
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: a), AppSpace.gapSm, Expanded(child: b)]),
    );
  }
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, AppSpace.gapSm, b]);
}

/// [items] two per row from [min] px, else one per row.
Widget _grid(double width, List<Widget> items, {double min = AppWidth.strip, double gap = AppSpace.sm}) {
  final per = width >= min ? 2 : 1;
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    for (var i = 0; i < items.length; i += per) ...[
      if (i > 0) SizedBox(height: gap),
      if (per == 1)
        items[i]
      else
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: items[i]),
            SizedBox(width: gap),
            Expanded(child: i + 1 < items.length ? items[i + 1] : const SizedBox.shrink()),
          ]),
        ),
    ],
  ]);
}

// ─────────────────────────────────────────────────────────────────────────────
// What waits for your decision
// ─────────────────────────────────────────────────────────────────────────────

class _QueueTile extends StatelessWidget {
  const _QueueTile({required this.icon, required this.tone, required this.title, this.subtitle, this.count, this.onTap});
  final IconData icon;
  final KitTone tone;
  final String title;
  final String? subtitle;
  final int? count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = count;
    final sub = subtitle;
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: onTap != null,
      label: [title, if (n != null && n > 0) appNumber(n), ?sub].join('. '),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.divider, width: AppBorder.hairline)),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
            child: Row(children: [
              _Glyph(icon, tone),
              AppSpace.gapSm,
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                  if (sub != null && sub.isNotEmpty)
                    Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ]),
              ),
              if (n != null && n > 0) ...[
                AppSpace.gapSm,
                // a sixth of a phone at most (an Arabic compact figure is a word longer): it scales down instead
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width / 6),
                  child: _fig(Text(appCompact(n), style: AppType.figure(context).copyWith(color: c.textDark))),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// The SMS-codes warning at the foot of the queue card: the warning wash, a bold first sentence, the provider button.
class _OtpNotice extends StatelessWidget {
  const _OtpNotice({this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final w = c.kit.warn;
    final text = Text.rich(
      TextSpan(children: [
        TextSpan(text: '${'a2h_otp_title'.tr} ', style: const TextStyle(fontWeight: FontWeight.w700)),
        TextSpan(text: 'a2h_otp_text'.tr),
      ]),
      style: AppType.body(context).copyWith(color: c.textDark, height: 1.5),
    );
    final button = onTap == null
        ? null
        : AppButton.secondary(label: 'a1_set_provider'.tr, size: AppButtonSize.sm, onPressed: onTap);
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: w.tint.withValues(alpha: .6),
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: w.color.withValues(alpha: .45), width: AppBorder.hairline),
      ),
      child: LayoutBuilder(builder: (context, box) {
        final icon = Icon(Icons.sms_outlined, size: AppIconSize.md, color: w.ink);
        if (box.maxWidth >= AppWidth.strip && button != null) {
          return Row(children: [
            icon,
            AppSpace.gapSm,
            Expanded(child: text),
            AppSpace.gapSm,
            button,
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [icon, AppSpace.gapSm, Expanded(child: text)]),
          if (button != null) ...[AppSpace.gapSm, button],
        ]);
      }),
    );
  }
}

class _NeedsCard extends StatelessWidget {
  const _NeedsCard({required this.data, required this.pendingPayouts, required this.actions, required this.todoTabKey});
  final AdminHomeData data;
  final int pendingPayouts;
  final AdminHomeActions actions;
  final String todoTabKey;

  /// The reference's glyph and tone per queue (the paper plane for payouts, the receipt for transfers …).
  static (IconData, KitTone) _look(BuildContext context, AdminAlert a) {
    final kit = context.colors.kit;
    return switch (a.key) {
      'payouts_overdue' => (Icons.send_outlined, kit.warmTone),
      'transfers_pending' => (Icons.receipt_long_outlined, kit.accent(AppAccent.sky)),
      'jobs_failed_24h' => (Icons.warning_amber_rounded, kit.live),
      'teacher_documents_pending' => (Icons.fact_check_outlined, kit.accent(AppAccent.grape)),
      'orgs_pending_approval' => (Icons.domain_verification_rounded, kit.ok),
      'ads_pending' => (adminAlertIcon(a.key), kit.accent(AppAccent.grape)),
      'store_refunds_pending' => (adminAlertIcon(a.key), kit.warmTone),
      'release_ready' => (adminAlertIcon(a.key), kit.ok),
      _ => (adminAlertIcon(a.key), a.isDanger ? kit.live : (a.isWarning ? kit.warn : kit.accent(AppAccent.sky))),
    };
  }

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    String alertTitle(String key) {
      final k = adminAlertTitleKey(key);
      final text = k.tr;
      return text == k ? t2('تنبيه جديد', 'New alert') : text;
    }

    final otp = data.alerts.where(AdminHomeBody.isBannerAlert).firstOrNull;
    final rows = <Widget>[
      if (pendingPayouts > 0)
        _QueueTile(
          icon: Icons.send_outlined,
          tone: kit.warmTone,
          title: 'a2h_payouts'.tr,
          subtitle: adminAlertHint(data.alert('payouts_overdue') ?? const AdminAlert(key: '', severity: 'info', count: 0)),
          count: pendingPayouts,
          onTap: actions.openPayouts,
        ),
      for (final a in data.alerts)
        if (!AdminHomeBody.isBannerAlert(a) && !(a.key == 'payouts_overdue' && pendingPayouts > 0) && (a.count > 0 || a.isRag))
          () {
            final (icon, tone) = _look(context, a);
            return _QueueTile(
              icon: icon,
              tone: tone,
              title: a.title ??
                  switch (a.key) {
                    'transfers_pending' => 'a2h_transfers'.tr,
                    'jobs_failed_24h' => 'a2h_jobs_24h'.tr,
                    _ => alertTitle(a.key),
                  },
              subtitle: adminAlertHint(a),
              count: a.isRag ? null : a.count,
              onTap: actions.openAlert == null ? null : () => actions.openAlert!(a),
            );
          }(),
      if (!data.transfersInAlerts && data.pendingTransfers > 0)
        _QueueTile(
          icon: Icons.receipt_long_outlined,
          tone: kit.accent(AppAccent.sky),
          title: 'a2h_transfers'.tr,
          count: data.pendingTransfers,
          onTap: actions.openTransfers,
        ),
      if (data.pendingSubscriptions > 0)
        _QueueTile(
          icon: Icons.hourglass_top_rounded,
          tone: kit.accent(AppAccent.grape),
          title: 'admin_pending_subscriptions'.tr,
          count: data.pendingSubscriptions,
          onTap: actions.openSubscriptions,
        ),
      if (data.hasOrganizations && !data.orgApprovalsInAlerts && data.orgPendingApproval > 0)
        _QueueTile(
          icon: Icons.domain_verification_rounded,
          tone: kit.ok,
          title: 'admin_home_org_approvals'.tr,
          count: data.orgPendingApproval,
          onTap: actions.openOrganizations,
        ),
    ];
    final svc = AttentionService.instance;
    return ListenableBuilder(
      listenable: svc,
      builder: (context, _) {
        final todo = svc.count(todoTabKey);
        final all = [
          ...rows,
          for (final i in adminHubQueues())
            _QueueTile(
              icon: adminHubQueueIcon(i),
              tone: kit.accent(AppAccent.grape),
              title: t2(i.titleAr, i.titleEn),
              count: i.count,
              onTap: () => openAttentionItem(context, i),
            ),
          if (todo > 0)
            _QueueTile(
              icon: Icons.task_alt_rounded,
              tone: kit.warn,
              title: 'home_todo'.tr,
              subtitle: 'home_todo_hint'.tr,
              count: todo,
              onTap: () => showAttentionItems(context, todoTabKey),
            ),
        ];
        final total = data.queueTotal(pendingPayouts) + adminHubWaiting() + todo;
        final o = otp;
        return AppSectionCard(
          title: 'a2h_needs'.tr,
          actions: [if (total > 0) _act(AppCountBadge(count: total, tone: AppTone.warning))],
          child: LayoutBuilder(builder: (context, box) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (all.isEmpty)
                AppBanner(icon: Icons.check_circle_rounded, text: 'admin_home_all_clear'.tr, color: context.colors.success)
              else
                _grid(box.maxWidth, all, min: AppWidth.control * 1.6),
              if (o != null) ...[
                AppSpace.gapSm,
                _OtpNotice(onTap: actions.openAlert == null ? null : () => actions.openAlert!(o)),
              ],
            ]);
          }),
        );
      },
    );
  }
}

/// `t(ar, en)` without importing the admin helpers' whole file.
String t2(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

// ─────────────────────────────────────────────────────────────────────────────
// Income
// ─────────────────────────────────────────────────────────────────────────────

class _MoneyPanel extends StatelessWidget {
  const _MoneyPanel({required this.label, required this.value, required this.currency, this.delta, this.bars, this.barColor, this.caption});
  final String label, value, currency;
  final String? delta, caption;
  final List<double>? bars;
  final Color? barColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ok = c.kit.ok;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.kit.accent(AppAccent.sky).tint.withValues(alpha: .35),
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
          AppSpace.gapXs,
          AppStatusBadge(label: supCurrency(currency), tone: AppTone.gold, dense: true, icon: Icons.payments_outlined),
          const Spacer(),
          if (delta != null) ...[
            Icon(delta!.contains('−') ? Icons.arrow_drop_down_rounded : Icons.arrow_drop_up_rounded,
                size: AppIconSize.md, color: delta!.contains('−') ? c.kit.live.ink : ok.ink),
            Text(delta!.replaceAll('+', '').replaceAll('−', ''),
                style: AppType.meta(context).copyWith(color: delta!.contains('−') ? c.kit.live.ink : ok.ink, fontWeight: FontWeight.w700)),
          ],
        ]),
        AppSpace.gapXs,
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: value, style: AppType.figureLarge(context).copyWith(color: c.textDark)),
              TextSpan(text: ' ${supCurrency(currency)}', style: AppType.meta(context)),
            ]),
          ),
        ),
        if (bars != null && bars!.isNotEmpty) ...[
          AppSpace.gapSm,
          _MiniBars(values: bars!, color: barColor ?? appChartPalette(context).first, label: label),
        ],
        if (caption != null) ...[
          AppSpace.gapXs,
          Text(caption!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ],
      ]),
    );
  }
}

class _IncomeCard extends StatelessWidget {
  const _IncomeCard({required this.data, required this.actions});
  final AdminHomeData data;
  final AdminHomeActions actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final main = data.mainCurrency;
    final recent = data.recent(15);
    final revenue = main == null
        ? null
        : _MoneyPanel(
            label: 'a2h_revenue_30'.tr,
            value: supMoney(data.revenue30ByCurrency[main] ?? 0),
            currency: main,
            delta: supDelta(data.revenueDelta),
            bars: [for (final p in recent) p.revenue[main] ?? 0],
            barColor: c.kit.warmTone.color,
            caption: 'a2h_revenue_caption'.tr,
          );
    final subCur = main ?? data.subscriptionIncomeByCurrency.keys.firstOrNull;
    final subAmount = subCur == null ? 0.0 : data.subscriptionIncomeByCurrency[subCur] ?? 0;
    final subs = subCur == null || subAmount <= 0
        ? null
        : _MoneyPanel(
            label: 'a2h_sub_income'.tr,
            value: supMoney(subAmount),
            currency: subCur,
            caption: 'a2h_sub_caption'.tr.replaceAll('{n}', supMoney(data.activeSubscriptions)),
          );
    return AppSectionCard(
      title: 'a2h_income'.tr,
      actions: [
        if (actions.openLedger != null)
          _act(TextButton(
            onPressed: actions.openLedger,
            style: TextButton.styleFrom(foregroundColor: appInk(context, c.kit.warmTone.color)),
            child: Text('a2h_full_ledger'.tr),
          )),
      ],
      child: LayoutBuilder(builder: (context, box) {
        final first = revenue ?? subs;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (first != null) _pair(context, box.maxWidth, first, revenue == null ? null : subs),
          if (first == null)
            Text('admin_home_no_revenue'.tr, style: AppType.body(context).copyWith(color: c.textLight)),
          AppSpace.gapSm,
          _InfoNotice(
            text: 'a2h_income_note'.tr,
            action: actions.openIncome == null
                ? null
                : AppButton.secondary(label: 'a1_income_breakdown'.tr, size: AppButtonSize.sm, onPressed: actions.openIncome),
          ),
        ]);
      }),
    );
  }
}

/// The sky wash note with a warning glyph and an optional button (the reference's `.k-note`).
class _InfoNotice extends StatelessWidget {
  const _InfoNotice({required this.text, this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = c.kit.accent(AppAccent.sky);
    final label = Text(text, style: AppType.body(context).copyWith(color: c.textDark));
    final icon = Icon(Icons.warning_amber_rounded, size: AppIconSize.md, color: s.ink);
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: s.tint.withValues(alpha: .6),
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: s.color.withValues(alpha: .3), width: AppBorder.hairline),
      ),
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth >= AppWidth.strip && action != null) {
          return Row(children: [icon, AppSpace.gapSm, Expanded(child: label), AppSpace.gapSm, action!]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [icon, AppSpace.gapSm, Expanded(child: label)]),
          if (action != null) ...[AppSpace.gapSm, action!],
        ]);
      }),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Sign-ups vs enrollments
// ─────────────────────────────────────────────────────────────────────────────

class _ActivityChart extends StatefulWidget {
  const _ActivityChart({required this.data});
  final AdminHomeData data;

  @override
  State<_ActivityChart> createState() => _ActivityChartState();
}

class _ActivityChartState extends State<_ActivityChart> {
  static const _windows = [7, 14, 30];
  int _index = 1;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final recent = data.recent(_windows[_index]);
    final signups = recent.fold<int>(0, (s, p) => s + p.signups);
    final enrolls = recent.fold<int>(0, (s, p) => s + p.enrollments);
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final tabs = data.hasActivity
        ? AppTabs(
            hug: true,
            items: [for (final n in _windows) AppTabItem(daysText(n))],
            index: _index,
            onChanged: (i) => setState(() => _index = i),
          )
        : null;
    return AppSectionCard(
      title: t2('التسجيلات مقابل الالتحاقات', 'Sign-ups vs enrollments'),
      actions: [if (wide && tabs != null) tabs],
      tabs: wide ? null : tabs,
      child: data.hasActivity
          ? AppBarChart(
              title: 'admin_home_activity_title'.tr,
              height: AppDashSize.courseTile,
              integerAxis: true,
              labels: [for (final p in recent) appDigits(p.dayLabel)],
              series: [
                AppChartSeries('${'a2h_new_signups_l'.tr} ${supMoney(signups)}', [for (final p in recent) p.signups.toDouble()],
                    color: context.colors.kit.warmTone.color),
                AppChartSeries('${'a2h_course_enrolls_l'.tr} ${supMoney(enrolls)}', [for (final p in recent) p.enrollments.toDouble()],
                    color: appChartPalette(context).first),
              ],
            )
          : AppEmpty(
              icon: Icons.insights_rounded,
              title: 'admin_home_no_activity'.tr,
              message: 'admin_home_no_activity_hint'.tr,
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// System health
// ─────────────────────────────────────────────────────────────────────────────

class _HealthRow extends StatelessWidget {
  const _HealthRow({required this.icon, required this.tone, required this.label, required this.value, this.onTap});
  final IconData icon;
  final KitTone tone;
  final String label, value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline))),
        child: Row(children: [
          _Glyph(icon, tone, size: AppSpace.xl + AppSpace.xs),
          AppSpace.gapSm,
          Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark))),
          AppSpace.gapSm,
          _fig(Text(value, style: AppType.figure(context).copyWith(color: c.textDark))),
        ]),
      ),
    );
  }
}

class _HealthCard extends StatelessWidget {
  const _HealthCard({required this.data, required this.actions});
  final AdminHomeData data;
  final AdminHomeActions actions;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final failed = data.jobsFailed24h;
    final rows = <Widget>[
      if (data.hasRealtime)
        _HealthRow(
          icon: Icons.bolt_rounded,
          tone: kit.ok,
          label: 'a1_events_24h'.tr,
          value: data.eventsLast24h == null ? '—' : supMoney(data.eventsLast24h!),
        ),
      if (data.hasAlerts)
        _HealthRow(
          icon: Icons.warning_amber_rounded,
          tone: kit.live,
          label: 'a1_jobs_failed_24h'.tr,
          value: appNumber(failed),
          onTap: failed > 0 ? actions.openJobs : null,
        ),
      if (data.hasSeries) ...[
        _HealthRow(icon: Icons.videocam_outlined, tone: kit.accent(AppAccent.sky), label: 'a1_live_classes_30d'.tr, value: supMoney(data.liveSessions30)),
        _HealthRow(icon: Icons.chat_bubble_outline_rounded, tone: kit.warmTone, label: 'a1_complaints_30d'.tr, value: supMoney(data.complaints30)),
      ],
    ];
    return AppSectionCard(
      title: 'a2h_health'.tr,
      actions: [
        _act(failed > 0
            ? AppStatusBadge(label: 'a2h_jobs_failing'.tr, tone: AppTone.warning, dense: true)
            : AppStatusBadge(label: 'a2h_all_ok'.tr, tone: AppTone.success, dense: true)),
      ],
      child: LayoutBuilder(builder: (context, box) => _grid(box.maxWidth, rows, min: AppWidth.control * 1.6, gap: AppSpace.lg)),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Side column
// ─────────────────────────────────────────────────────────────────────────────

/// The assistant now: the dark hero-coloured card (the reference's "Live now"), questions today with the answered
/// share, the window's questions and the median answer time, then the daily bars.
class _AssistantCard extends StatelessWidget {
  const _AssistantCard({this.health, this.live, this.activeToday, this.onOpen});
  final AdminAssistantHealth? health;

  /// The rooms open now and today's active people: with them the card is the reference's "Live now".
  final AdminLiveNow? live;
  final int? activeToday;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final h = health;
    final l = live;
    final today = h == null || h.daily.isEmpty ? 0 : h.daily.last;
    final answered = h?.noAnswerRate == null ? null : ((1 - h!.noAnswerRate!) * 100).round();
    final gold = c.kit.warmOnDark;
    Widget row(String label, String sub, String value) => Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline))),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.onHero)),
                if (sub.isNotEmpty)
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
              ]),
            ),
            AppSpace.gapSm,
            _fig(Text(value, textDirection: TextDirection.ltr, style: AppType.figureLarge(context).copyWith(color: gold))),
          ]),
        );
    return AppHeroSurface(
      shapes: false,
      borderRadius: BorderRadius.circular(AppRadius.cardWide),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(l == null ? 'a2h_ai_now'.tr : 'w3_live_now'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.onHero)),
              ),
            ),
            if (onOpen != null)
              Flexible(
                child: TextButton(
                  onPressed: onOpen,
                  style: TextButton.styleFrom(foregroundColor: gold),
                  child: Text('admin_home_ai_open'.tr, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
          ]),
          if (l != null) ...[
            row('w3_live_sessions'.tr, l.topTitle.isEmpty ? '' : 'w3_live_newest'.tr.replaceAll('{t}', l.topTitle), supMoney(l.sessions)),
            if (l.meetings > 0) row('w3_live_meetings'.tr, '', supMoney(l.meetings)),
            if (activeToday != null) row('w3_active_today'.tr, '', supMoney(activeToday!)),
          ],
          if (h != null) ...[
            row('a2h_ai_today'.tr, answered == null ? '' : 'a2h_ai_answered'.tr.replaceAll('{n}', appNumber(answered)), supMoney(today)),
            if (l == null) row('a2h_ai_window'.tr.replaceAll('{n}', appNumber(h.days)), '', supMoney(h.questions)),
            row('admin_home_ai_p50'.tr, '', appDigits(h.p50Text)),
          ],
          if (h != null && h.questions > 0) ...[
            AppSpace.gapMd,
            _MiniBars(values: h.spark, color: gold, height: AppSpace.xxl, label: 'admin_home_ai_questions'.tr),
            AppSpace.gapXs,
            Text('a2h_ai_caption'.tr.replaceAll('{n}', appNumber(h.days)), style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
          ],
        ]),
      ),
    );
  }
}

/// Where the money came from, all time, in the main currency: courses and subscriptions.
class _SourcesCard extends StatelessWidget {
  const _SourcesCard({required this.data, this.onTap});
  final AdminHomeData data;
  final VoidCallback? onTap;

  static String? currency(AdminHomeData d) {
    final all = {for (final m in _maps(d)) ...m.keys};
    if (all.isEmpty) return null;
    final main = d.mainCurrency;
    if (main != null && all.contains(main)) return main;
    return (all.toList()
          ..sort((a, b) => _sum(d, b).compareTo(_sum(d, a))))
        .first;
  }

  static List<Map<String, double>> _maps(AdminHomeData d) =>
      [d.incomeByCurrency, d.subscriptionIncomeByCurrency, d.storeIncomeByCurrency, d.adsIncomeByCurrency];

  static double _sum(AdminHomeData d, String cur) => _maps(d).fold(0, (s, m) => s + (m[cur] ?? 0));

  static bool has(AdminHomeData d) {
    final cur = currency(d);
    return cur != null && _sum(d, cur) > 0;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cur = currency(data)!;
    final palette = appChartPalette(context);
    final parts = [
      AppChartPart('a2h_src_courses'.tr, data.incomeByCurrency[cur] ?? 0, color: c.kit.warmTone.color),
      AppChartPart('a2h_src_subs'.tr, data.subscriptionIncomeByCurrency[cur] ?? 0, color: palette.first),
      AppChartPart('w3_src_store'.tr, data.storeIncomeByCurrency[cur] ?? 0, color: c.kit.ok.color),
      AppChartPart('w3_src_ads'.tr, data.adsIncomeByCurrency[cur] ?? 0, color: c.kit.accent(AppAccent.grape).color),
    ].where((p) => p.value > 0).toList();
    final total = parts.fold<double>(0, (s, p) => s + p.value);
    final donut = AppDonut(
      parts: parts,
      legend: false,
      size: AppDashSize.ring * 1.6,
      thickness: AppSpace.md + AppSpace.xxs,
      title: 'a2h_sources'.tr,
      center: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(appCompact(total), style: AppType.figure(context).copyWith(color: c.textDark)),
          Text('a2h_all_time'.tr.replaceAll('{c}', supCurrency(cur)), style: AppType.overline(context).copyWith(color: c.textMedium)),
        ]),
      ),
    );
    final legend = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final p in parts)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          child: Row(children: [
            Container(
              width: AppSpace.xs + AppSpace.xxs / 2,
              height: AppSpace.xs + AppSpace.xxs / 2,
              decoration: BoxDecoration(color: p.color ?? palette.first, shape: BoxShape.circle),
            ),
            AppSpace.gapXs,
            Expanded(child: Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark))),
            Text(appPercent((p.value / total * 100).round()), style: AppType.meta(context)),
          ]),
        ),
    ]);
    return AppSectionCard(
      title: 'a2h_sources_c'.tr.replaceAll('{c}', supCurrency(cur)),
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < AppWidth.chip * 1.8) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Center(child: donut), AppSpace.gapSm, legend]);
        }
        return Row(children: [donut, AppSpace.gapMd, Expanded(child: legend)]);
      }),
    );
  }
}

/// Users by role: a bar per role against the platform's total, then the active students and the published courses.
class _RolesCard extends StatelessWidget {
  const _RolesCard({required this.data, this.onAnalytics});
  final AdminHomeData data;
  final VoidCallback? onAnalytics;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final roles = <(String, int, Color)>[
      ('a2h_role_students'.tr, data.students, kit.warmTone.color),
      ('a2h_role_teachers'.tr, data.teachers, kit.ok.color),
      if ((data.parents ?? 0) > 0) ('w3_role_parents'.tr, data.parents!, kit.accent(AppAccent.sky).color),
      if (data.admins > 0) ('a2h_role_admins'.tr, data.admins, kit.live.color),
    ];
    final total = roles.fold<int>(0, (s, r) => s + r.$2);
    Widget bar(String label, int n, Color color) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(label, style: AppType.tileTitle(context).copyWith(color: c.textDark))),
              _fig(Text(supMoney(n), style: AppType.figure(context).copyWith(color: c.textDark))),
            ]),
            AppSpace.gapXs,
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: SizedBox(
                height: AppSpace.xs,
                child: Stack(fit: StackFit.expand, children: [
                  ColoredBox(color: kit.accent(AppAccent.sky).tint),
                  FractionallySizedBox(
                    widthFactor: total <= 0 ? 0 : (n / total).clamp(0.02, 1.0),
                    alignment: AlignmentDirectional.centerStart,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        gradient: LinearGradient(colors: [color, color.withValues(alpha: .7)]),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ]),
        );
    return AppSectionCard(
      title: 'a2h_users_by_role'.tr,
      actions: [
        if (onAnalytics != null)
          _act(TextButton(
            onPressed: onAnalytics,
            style: TextButton.styleFrom(foregroundColor: appInk(context, kit.warmTone.color)),
            child: Text('a1_analytics'.tr),
          )),
      ],
      child: LayoutBuilder(builder: (context, box) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final r in roles) bar(r.$1, r.$2, r.$3),
          AppSpace.gapXs,
          _pair(
            context,
            box.maxWidth,
            _MiniFigure(value: supMoney(data.activeStudents), label: 'a2h_active_students'.tr),
            _MiniFigure(value: supMoney(data.publishedCourses), label: 'a2h_published_courses'.tr),
            min: AppWidth.chip * 1.6,
          ),
        ]);
      }),
    );
  }
}

/// Shortcuts: the pages opened last on this device (chips) and the quick commands (invite an admin, build a
/// version, message everyone).
class _ShortcutsCard extends StatefulWidget {
  const _ShortcutsCard({required this.actions});
  const _ShortcutsCard.recentsOnly() : actions = const AdminHomeActions();
  final AdminHomeActions actions;

  static bool has(AdminHomeActions a) => a.inviteAdmin != null || a.buildRelease != null || a.sendMessage != null;

  @override
  State<_ShortcutsCard> createState() => _ShortcutsCardState();
}

class _ShortcutsCardState extends State<_ShortcutsCard> {
  @override
  void initState() {
    super.initState();
    AdminRecents.instance.addListener(_changed);
    String? uid;
    try {
      uid = context.read<MyAuthProvider>().currentUser?.id.toString();
    } catch (_) {}
    AdminRecents.instance.use(uid);
  }

  @override
  void dispose() {
    AdminRecents.instance.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  List<AdminService> _recents() {
    final keys = AdminRecents.instance.keys;
    if (keys.isEmpty) return const [];
    List<AdminServiceGroup> groups;
    try {
      groups = adminServiceGroups(context, watch: false);
    } catch (_) {
      return const [];
    }
    final byKey = <String, AdminService>{};
    for (final g in groups) {
      for (final s in g.visibleServices) {
        if (s.featureKey != null && AppConfig.disableList.contains(s.featureKey)) continue;
        byKey.putIfAbsent(s.labelKey, () => s);
      }
    }
    return [for (final k in keys) if (byKey[k] != null) byKey[k]!].take(AdminRecents.shown).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = widget.actions;
    final recents = _recents();
    final commands = <Widget>[
      if (a.inviteAdmin != null) AppButton.primary(label: 'a2h_invite_admin'.tr, icon: Icons.add_rounded, size: AppButtonSize.sm, onPressed: a.inviteAdmin),
      if (a.buildRelease != null)
        AppButton.secondary(label: 'a2h_build_release'.tr, icon: Icons.rocket_launch_outlined, size: AppButtonSize.sm, onPressed: a.buildRelease),
      if (a.sendMessage != null)
        AppButton.secondary(label: 'a2h_message_all'.tr, icon: Icons.send_outlined, size: AppButtonSize.sm, onPressed: a.sendMessage),
    ];
    if (recents.isEmpty && commands.isEmpty) return const SizedBox.shrink();
    final sub = AppType.meta(context).copyWith(color: c.textMedium);
    return AppSectionCard(
      title: 'a1_shortcuts'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (recents.isNotEmpty) ...[
          Text(t2('فُتحت مؤخرًا', 'Recently opened'), style: sub),
          AppSpace.gapSm,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final s in recents)
              _RecentChip(
                icon: s.icon,
                label: s.labelText,
                onTap: () {
                  AdminRecents.instance.record(s.labelKey);
                  s.onTap();
                },
              ),
          ]),
          if (commands.isNotEmpty) AppSpace.gapMd,
        ],
        if (commands.isNotEmpty) ...[
          Text('a2h_quick_commands'.tr, style: sub),
          AppSpace.gapSm,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: commands),
        ],
      ]),
    );
  }
}

class _RecentChip extends StatelessWidget {
  const _RecentChip({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.pill);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.divider, width: AppBorder.hairline)),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: AppIconSize.sm, color: c.textMedium),
                AppSpace.gapXs,
                Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Jobs that failed in the last 24 hours" (the reference's SupHome `sheet=jobs`): one card per failed job with its
/// reason and Try again / Details when the server lists them ([jobs]), else one per job kind with its count.
class SupJobsSheetView extends StatefulWidget {
  const SupJobsSheetView({super.key, required this.byKind, required this.total, this.jobs = const [], this.onRetry, this.onClose});

  final Map<String, int> byKind;
  final int total;

  /// `{id, kind, title, reason, failed_at, count, can_retry}`.
  final List<Map<String, dynamic>> jobs;
  final Future<void> Function(List<Object> ids)? onRetry;
  final VoidCallback? onClose;

  @override
  State<SupJobsSheetView> createState() => _SupJobsSheetViewState();
}

class _SupJobsSheetViewState extends State<SupJobsSheetView> {
  final _open = <Object?>{};

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows = widget.byKind.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    final sky = c.kit.accent(AppAccent.sky);
    final retry = widget.onRetry;
    final retryable = [
      for (final j in widget.jobs)
        if (j['can_retry'] == true && j['id'] != null) j['id'] as Object,
    ];

    Widget card(String title, int n, {String detail = '', List<Widget> actions = const [], String more = ''}) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: Container(
            padding: const EdgeInsets.all(AppSpace.md - AppSpace.hair),
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: c.divider, width: AppBorder.hairline),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
                AppSpace.gapSm,
                AppStatusBadge(label: 'a2h_jobs_n_failed'.tr.replaceAll('{n}', appNumber(n)), tone: AppTone.danger, dense: true),
              ]),
              if (detail.isNotEmpty) ...[AppSpace.gapXs, Text(detail, style: AppType.meta(context))],
              if (more.isNotEmpty) ...[AppSpace.gapXs, SelectableText(more, style: AppType.meta(context).copyWith(color: c.textDark))],
              if (actions.isNotEmpty) ...[AppSpace.gapSm, Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, alignment: WrapAlignment.start, children: actions)],
            ]),
          ),
        );

    Widget job(Map<String, dynamic> j) {
      final at = DateTime.tryParse(asStr(j['failed_at']));
      final detail = asStr(j['detail']);
      final open = _open.contains(j['id']);
      return card(
        asStr(j['title']).isEmpty ? adminJobKindKey(asStr(j['kind'])).tr : asStr(j['title']),
        asInt(j['count']) == 0 ? 1 : asInt(j['count']),
        detail: [
          if (at != null) t('آخر محاولة ${AppTime.friendly(at)}', 'Last tried ${AppTime.friendly(at)}'),
          if (asStr(j['reason']).isNotEmpty) asStr(j['reason']),
        ].join(t('، ', ', ')),
        more: open ? detail : '',
        actions: [
          if (retry != null && j['can_retry'] == true && j['id'] != null)
            AppButton.primary(label: t('إعادة المحاولة', 'Try again'), size: AppButtonSize.sm, onPressed: () => retry([j['id'] as Object])),
          if (detail.isNotEmpty)
            AppButton.secondary(
              label: open ? t('إخفاء التفاصيل', 'Hide details') : t('التفاصيل', 'Details'),
              size: AppButtonSize.sm,
              onPressed: () => setState(() => open ? _open.remove(j['id']) : _open.add(j['id'])),
            ),
        ],
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppSheetHeader('a2h_jobs_24h'.tr),
      Flexible(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.lg),
          children: [
            if (widget.jobs.isNotEmpty)
              for (final j in widget.jobs) job(j)
            else if (rows.isEmpty)
              card('a2h_jobs_24h'.tr, widget.total)
            else
              for (final e in rows) card(adminJobKindKey(e.key).tr, e.value),
            Container(
              padding: const EdgeInsets.all(AppSpace.md - AppSpace.hair),
              decoration: BoxDecoration(
                color: sky.tint.withValues(alpha: .6),
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: sky.color.withValues(alpha: .3), width: AppBorder.hairline),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                KitLineIcon('help', size: AppIconSize.md, color: sky.ink),
                AppSpace.gapXs,
                Text(
                    retryable.isEmpty
                        ? 'admin_alert_jobs_hint'.tr
                        : t('إعادة المحاولة ترسل المهمة نفسها مرة ثانية، ولا تكرر ما نجح من قبل.', 'Trying again sends the same job once more; what already worked is not repeated.'),
                    style: AppType.body(context).copyWith(color: sky.ink, height: 1.6)),
              ]),
            ),
          ],
        ),
      ),
      if (widget.onClose != null)
        DecoratedBox(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.md),
            child: Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
              if (retry != null && retryable.isNotEmpty)
                AppButton.primary(label: t('أعد الكل', 'Try them all again'), glyph: 'refresh', onPressed: () => retry(retryable)),
              AppButton.secondary(label: 'close'.tr, onPressed: widget.onClose),
            ]),
          ),
        ),
    ]);
  }
}

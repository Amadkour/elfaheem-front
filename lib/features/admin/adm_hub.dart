// lib/features/admin/adm_hub.dart
//
// What an admin hub (AdminServicesHub) shows around its service tiles: the hero's four figures, the sentence under the
// headline and the cards under the grid. ONE optional call, `GET /api/v1/admin/hub/{group}`:
//
//   {"figures": [{"key": "parents", "value": 6204}, …],          up to four, drawn in this order
//    "facts":   {"last_reach": 312, "complaints_urgent": 1},     numbers only the sentence uses
//    "panels":  {"broadcasts": [{"id","title","line","value","at","kind","status"}, …], "link_requests": […]}}
//
// A server without the route, or an answer without a part, leaves that part out. A new figure needs the text
// `ad6_fig_<key>`; a new panel an entry in [admHubPanels]: that is all the finance and settings hubs need.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/design/stu_home_tokens.dart' show StuHome;

import 'adm_kit.dart';

/// One line of a hub panel. Every text comes from the server in the request's language.
class AdmHubItem {
  const AdmHubItem({required this.id, required this.title, this.line, this.value, this.at, this.kind, this.status});

  final String id, title;
  final String? line, value, kind, status;

  /// UTC.
  final DateTime? at;

  static AdmHubItem of(Map m) {
    final at = DateTime.tryParse('${m['at'] ?? ''}');
    String? s(String k) => m[k] == null || '${m[k]}'.isEmpty ? null : '${m[k]}';
    return AdmHubItem(
      id: '${m['id'] ?? ''}',
      title: '${m['title'] ?? ''}',
      line: s('line'),
      value: s('value'),
      kind: s('kind'),
      status: s('status'),
      at: at == null ? null : (at.isUtc ? at : DateTime.utc(at.year, at.month, at.day, at.hour, at.minute, at.second)),
    );
  }
}

class AdmHubData {
  const AdmHubData({this.figures = const [], this.facts = const {}, this.panels = const {}});

  final List<(String key, num value)> figures;
  final Map<String, num> facts;
  final Map<String, List<AdmHubItem>> panels;

  static AdmHubData parse(dynamic raw) {
    if (raw is! Map) return const AdmHubData();
    final f = raw['figures'], x = raw['facts'], p = raw['panels'];
    return AdmHubData(
      figures: [
        if (f is List)
          for (final e in f)
            if (e is Map && e['value'] is num) ('${e['key']}', e['value'] as num),
      ],
      facts: {
        if (x is Map)
          for (final e in x.entries)
            if (e.value is num) '${e.key}': e.value as num,
      },
      panels: {
        if (p is Map)
          for (final e in p.entries)
            if (e.value is List) '${e.key}': [for (final i in e.value as List) if (i is Map) AdmHubItem.of(i)],
      },
    );
  }

  /// Null when the server has no hub route or refuses it: the hub then keeps its tiles alone.
  static Future<AdmHubData?> fetch(String group) async {
    try {
      return parse(await ApiClient().get('/api/v1/admin/hub/$group'));
    } catch (_) {
      return null;
    }
  }

  num? figure(String key) {
    for (final f in figures) {
      if (f.$1 == key) return f.$2;
    }
    return facts[key];
  }

  List<AppHeroStat> stats() => [
        for (final f in figures.take(4))
          AppHeroStat(value: appNumber(f.$2), label: 'ad6_fig_${f.$1}'.tr),
      ];
}

/// The sentence under the hub's headline, from the figures; null: the hub's fixed line stays.
String? admHubLine(String group, AdmHubData d) {
  int n(String k) => (d.figure(k) ?? 0).toInt();
  final parts = <String>[];
  switch (group) {
    case 'people':
      final links = n('link_requests'), reach = n('last_reach');
      if (links > 0) {
        parts.add(countText(links,
            ar1: 'طلب ربط واحد بانتظارك',
            ar2: 'طلبا ربط بانتظارك',
            arFew: '{n} طلبات ربط بانتظارك',
            arMany: '{n} طلب ربط بانتظارك',
            en1: 'One link request waits for you',
            en: '{n} link requests wait for you'));
      }
      if (reach > 0) parts.add(appDigits('ad6_last_reach'.tr.replaceAll('{n}', '$reach')));
    case 'support':
      final open = n('complaints_open'), urgent = n('complaints_urgent'), alerts = n('security_alerts');
      if (open > 0) {
        parts.add(countText(open,
            ar1: 'شكوى واحدة مفتوحة',
            ar2: 'شكويان مفتوحتان',
            arFew: '{n} شكاوى مفتوحة',
            arMany: '{n} شكوى مفتوحة',
            en1: 'One open complaint',
            en: '{n} open complaints'));
        if (urgent > 0) {
          parts.add(countText(urgent,
              ar1: 'واحدة منها عاجلة',
              ar2: 'اثنتان منها عاجلتان',
              arFew: '{n} منها عاجلة',
              arMany: '{n} منها عاجلة',
              en1: 'one of them urgent',
              en: '{n} of them urgent'));
        }
      }
      if (alerts > 0) {
        parts.add(countText(alerts,
            ar1: 'تنبيه أمني واحد يحتاج إلى مراجعة',
            ar2: 'تنبيهان أمنيان يحتاجان إلى مراجعة',
            arFew: '{n} تنبيهات أمنية تحتاج إلى مراجعة',
            arMany: '{n} تنبيهًا أمنيًا يحتاج إلى مراجعة',
            en1: 'one security alert to review',
            en: '{n} security alerts to review'));
      }
  }
  if (parts.isEmpty) return null;
  return '${AppConfig.lang == 'ar' ? parts.join('، ') : parts.join(', ')}.';
}

/// A time span of [minutes] in its largest unit ("40 minutes", "4 hours", "2 days").
String admDuration(num minutes) {
  final m = minutes.round();
  if (m < 60) {
    return countText(m, ar1: 'دقيقة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes');
  }
  if (m < 60 * 24 * 2) {
    return countText((m / 60).round(), ar1: 'ساعة', ar2: 'ساعتان', arFew: '{n} ساعات', arMany: '{n} ساعة', en1: '1 hour', en: '{n} hours');
  }
  return countText((m / 1440).round(), ar1: 'يوم', ar2: 'يومان', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days');
}

/// How one panel is drawn: its title, the link at its head and the service (by `labelKey`) the link opens.
class AdmHubPanelSpec {
  const AdmHubPanelSpec({required this.titleKey, required this.linkKey, required this.service, this.style = AdmHubPanelStyle.lines});

  final String titleKey, linkKey, service;
  final AdmHubPanelStyle style;
}

enum AdmHubPanelStyle {
  /// Hairline rows with a glyph by the item's kind, the value and the time at the end.
  lines,

  /// Bordered tiles with an avatar and a status tag.
  tiles,

  /// Red rows with a Review button.
  alerts,
}

const admHubPanels = <String, AdmHubPanelSpec>{
  'broadcasts': AdmHubPanelSpec(titleKey: 'ad6_pn_broadcasts', linkKey: 'a1_new_message', service: 'send_message'),
  'link_requests': AdmHubPanelSpec(
      titleKey: 'ad6_pn_links', linkKey: 'ad6_all', service: 'pl_requests_title', style: AdmHubPanelStyle.tiles),
  'edits': AdmHubPanelSpec(titleKey: 'ad6_pn_edits', linkKey: 'ow_al_title', service: 'ow_al_title'),
  'alerts': AdmHubPanelSpec(
      titleKey: 'ad6_pn_alerts', linkKey: 'ad6_sessions_short', service: 'ad6_sessions', style: AdmHubPanelStyle.alerts),
};

(IconData, KitTone) _kindMark(BuildContext context, String? kind) {
  final kit = context.colors.kit;
  return switch (kind) {
    'game' => (Icons.sports_esports_outlined, kit.accent(AppAccent.sky)),
    'category' => (Icons.sell_outlined, kit.accent(AppAccent.grape)),
    'quran' => (Icons.menu_book_rounded, kit.ok),
    'store' => (Icons.shopping_bag_outlined, kit.warmTone),
    'help' => (Icons.help_outline_rounded, kit.accent(AppAccent.mint)),
    'course' => (Icons.book_outlined, kit.error),
    'parents' => (Icons.family_restroom_rounded, kit.accent(AppAccent.mint)),
    'teachers' => (Icons.school_outlined, kit.accent(AppAccent.grape)),
    'notice' => (Icons.notifications_none_rounded, kit.warmTone),
    _ => (Icons.campaign_outlined, kit.accent(AppAccent.sky)),
  };
}

/// One card under the hub's grid.
class AdmHubPanel extends StatelessWidget {
  const AdmHubPanel({super.key, required this.spec, required this.items, this.onOpen});

  final AdmHubPanelSpec spec;
  final List<AdmHubItem> items;

  /// Null: the reader has no access to the service; the link and the buttons are left out.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final rows = items.take(spec.style == AdmHubPanelStyle.alerts ? 3 : 4).toList();
    return AppCard(
      title: spec.titleKey.tr,
      action: onOpen == null
          ? null
          : Align(alignment: AlignmentDirectional.centerEnd, heightFactor: 1, child: AdmLink(label: spec.linkKey.tr, onTap: onOpen!)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0 && spec.style != AdmHubPanelStyle.lines) AppSpace.gapSm,
          switch (spec.style) {
            AdmHubPanelStyle.lines => _line(context, rows[i], i == rows.length - 1),
            AdmHubPanelStyle.tiles => AdmPickRow(
                leading: AdmAvatar(name: rows[i].title, size: AppDashSize.glyph),
                title: rows[i].title,
                line: [?rows[i].line, if (rows[i].at != null) mdAgo(rows[i].at)].join(' · '),
                end: AppStatusBadge(
                  label: rows[i].status == 'needs_docs' ? 'ad6_needs_docs'.tr : 'ad6_waiting'.tr,
                  tone: rows[i].status == 'needs_docs' ? AppTone.info : AppTone.warning,
                  dense: true,
                ),
                onTap: onOpen,
              ),
            AdmHubPanelStyle.alerts => AdmAlertRow(
                title: rows[i].title,
                line: [?rows[i].line, if (rows[i].at != null) mdAgo(rows[i].at)].join(' · '),
                action: onOpen == null ? null : AppButton.secondary(label: 'ad6_review'.tr, size: AppButtonSize.sm, onPressed: onOpen),
              ),
          },
        ],
      ]),
    );
  }

  Widget _line(BuildContext context, AdmHubItem i, bool last) {
    final (icon, tone) = _kindMark(context, i.kind);
    final v = i.value;
    return AdmListLine(
      title: i.title,
      line: i.line,
      icon: icon,
      tone: tone,
      last: last,
      trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        if (v != null) Text(appDigits(v), style: AppType.label(context).copyWith(color: context.colors.textDark)),
        if (i.at != null) Text(mdAgo(i.at), style: AppType.meta(context)),
      ]),
    );
  }
}

/// A red row that asks for a look (`.su-alert`).
class AdmAlertRow extends StatelessWidget {
  const AdmAlertRow({super.key, required this.title, this.line, this.action});

  final String title;
  final String? line;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = c.kit.error;
    final l = line;
    return Container(
      padding: const EdgeInsets.all(StuHome.cardInnerGap),
      decoration: BoxDecoration(
        color: Color.alphaBlend(t.tint.withValues(alpha: .6), c.cardBg),
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: t.color.withValues(alpha: .3), width: AppBorder.strong),
      ),
      child: Row(children: [
        AdmGlyph(Icons.warning_amber_rounded, t),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: AppType.bodyStrong(context)),
            if (l != null && l.isNotEmpty) Text(l, style: AppType.meta(context)),
          ]),
        ),
        if (action != null) ...[AppSpace.gapXs, action!],
      ]),
    );
  }
}

/// The tiles the design puts first on each hub, by `labelKey`, whichever group owns them. The group's other services
/// follow. They are borrowed for the hub only: search, More and the badges keep each service in its own group.
const admHubOrder = <String, List<String>>{
  'people': [
    'svc_parents', 'pl_requests_title', 'send_message', 'svc_requirements', //
    'svc_pending_accounts', 'svc_datacenter', 'help_center', 'students',
  ],
  'learning': [
    'categories', 'admin_quran', 'admin_games', 'ad6_st_title', 'admin_store', //
    'a1_help_admin', 'ow_pq_title', 'required_documents_title', 'admin_teacher_review',
  ],
  'support': ['help_center', 'ad6_sessions', 'ow_al_title', 'a1_device_requests', 'mfa', 'exs_center_title'],
};

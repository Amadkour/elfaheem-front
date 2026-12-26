// lib/features/parent/parent_alerts_page.dart — the "Alerts" tab (Pa2Alerts `screen=alerts|empty`, phase 4): flags
// about the children that need attention.
//   hero   n alerts in the last 30 days, how many urgent, how many unread; three priority figures that filter
//   body   priority / newest (the kit's pill), "Show dismissed", "Mark all read"; the alerts grouped by priority
//          (or newest first), each a card: the type's icon, title, unread dot, the sentence, the child, when, the
//          priority, mark read / dismiss and "View the report". Swipe dismisses too (undo in the notice).
// The child picked in the top bar's switcher filters the list (ParentAlertsProvider.setChild).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/course_access.dart' show parseUtc;
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import 'pa_kit.dart';
import 'parent_link_providers.dart';
import 'parent_reports_page.dart';
import 'parent_widgets.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show ErrorRetry;
import 'package:flutter_education_app/design/app_kit.dart';

const _prios = ['high', 'medium', 'low'];

KitTone _prioTone(BuildContext context, String p) {
  final kit = context.colors.kit;
  return p == 'high' ? kit.live : (p == 'medium' ? kit.warn : kit.ok);
}

IconData _typeIcon(String t) {
  switch (t) {
    case 'failed_exam':
      return Icons.close_rounded;
    case 'score_drop':
      return Icons.trending_down_rounded;
    case 'missed_session':
      return Icons.schedule_rounded;
    case 'missing_homework':
    case 'late_homework':
      return Icons.assignment_late_outlined;
    case 'homework_due_soon':
      return Icons.alarm_rounded;
    case 'low_attendance':
      return Icons.person_off_outlined;
    case 'late_arrival':
      return Icons.schedule_rounded;
    case 'left_early':
      return Icons.directions_run_rounded;
    case 'inactive':
    case 'inactive_long':
      return Icons.pause_circle_outline_rounded;
    case 'course_expiring':
    case 'subscription_ending':
      return Icons.hourglass_bottom_rounded;
    default:
      return Icons.bookmark_outline_rounded; // weak_backlog
  }
}

/// "3 days ago", "in 5 hours" …
String paAlertAgo(dynamic iso, {DateTime? now}) {
  final d = parseUtc(iso?.toString());
  if (d == null) return '';
  final diff = (now ?? DateTime.now().toUtc()).difference(d);
  final ahead = d.difference(now ?? DateTime.now().toUtc());
  if (ahead.inMinutes >= 1) {
    if (ahead.inMinutes < 60) return paT('بعد دقايق', 'in a few minutes');
    final h = (ahead.inMinutes / 60).round();
    if (h < 24) return countText(h, ar1: 'بعد ساعة', ar2: 'بعد ساعتين', arFew: 'بعد {n} ساعات', arMany: 'بعد {n} ساعة', en1: 'in 1 hour', en: 'in {n} hours');
    return countText((h / 24).round(), ar1: 'بعد يوم', ar2: 'بعد يومين', arFew: 'بعد {n} أيام', arMany: 'بعد {n} يوم', en1: 'in 1 day', en: 'in {n} days');
  }
  if (diff.inMinutes < 60) return 'pl_just_now'.tr;
  if (diff.inHours < 24) return countText(diff.inHours, ar1: 'قبل ساعة', ar2: 'قبل ساعتين', arFew: 'قبل {n} ساعات', arMany: 'قبل {n} ساعة', en1: '1 hour ago', en: '{n} hours ago');
  if (diff.inDays == 1) return 'pl_yesterday'.tr;
  return countText(diff.inDays, ar1: 'قبل يوم', ar2: 'قبل يومين', arFew: 'قبل {n} أيام', arMany: 'قبل {n} يوم', en1: '1 day ago', en: '{n} days ago');
}

/// "3 alerts in the last 30 days, 1 of them urgent", each count with its noun.
String paAlertsTitle(int n, int urgent, int days) {
  final window = countText(days, ar1: 'في آخر يوم', ar2: 'في آخر يومين', arFew: 'في آخر {n} أيام', arMany: 'في آخر {n} يوم', en1: 'in the last day', en: 'in the last {n} days');
  if (n == 1 && urgent == 1) return '${paT('تنبيه واحد عاجل', '1 urgent alert')} $window';
  final head = countText(n, ar1: 'تنبيه واحد', ar2: 'تنبيهين', arFew: '{n} تنبيهات', arMany: '{n} تنبيه', en1: '1 alert', en: '{n} alerts');
  if (urgent == 0) return '$head $window';
  return '$head $window${paT('، ', ', ')}'
      '${countText(urgent, ar1: 'واحد منها عاجل', ar2: 'اثنين منها عاجلة', arFew: '{n} منها عاجلة', arMany: '{n} منها عاجلة', en1: '1 of them urgent', en: '{n} of them urgent')}';
}

class ParentAlertsPage extends StatefulWidget {
  const ParentAlertsPage({super.key});

  @override
  State<ParentAlertsPage> createState() => _ParentAlertsPageState();
}

class _ParentAlertsPageState extends State<ParentAlertsPage> {
  static const double _tabsWidth = 244;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ParentAlertsProvider>().load(silent: true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the top bar's child switcher is the filter
    final kids = PaKids.maybeOf(context);
    if (kids == null) return;
    final p = context.read<ParentAlertsProvider>();
    if (p.childId != kids.selected) WidgetsBinding.instance.addPostFrameCallback((_) => p.setChild(kids.selected));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ParentAlertsProvider>();
    final list = p.visible;
    final live = [for (final a in p.items) if (a['status'] != 'dismissed' && (p.childId == null || (a['child'] as Map?)?['id'] == p.childId)) a];
    final high = live.where((a) => a['priority'] == 'high').length;
    final unread = live.where((a) => a['unread'] == true).length;
    final counts = {for (final k in _prios) k: live.where((a) => a['priority'] == k).length};
    final kit = context.colors.kit;

    final hero = PaHero(
      kicker: 'pl_tab_alerts'.tr,
      title: live.isEmpty
          ? paFmt('pa_alerts_none_title', {'d': appDigits('${p.days}')})
          : paAlertsTitle(live.length, high, p.days),
      subtitle: unread == 0
          ? 'pa_alerts_all_read'.tr
          : countText(unread, ar1: 'واحد ما قريته للحين.', ar2: 'اثنين ما قريتها للحين.', arFew: '{n} ما قريتها للحين.', arMany: '{n} ما قريتها للحين.', en1: '1 not read yet.', en: '{n} not read yet.'),
      statsOnPhone: true,
      statColumns: 4,
      stats: [
        for (final k in _prios)
          PaHeroStat(
            key: ValueKey('pa.alerts.prio.$k'),
            dot: _prioTone(context, k).color,
            valueFirst: true,
            label: 'pl_prio_$k'.tr + (p.priority == k ? ' ✓' : ''),
            value: appDigits('${counts[k]}'),
            onTap: () => p.setPriority(k),
          ),
      ],
    );

    final tabs = AppTabs(
      expand: true,
      items: [AppTabItem('pa_sort_priority'.tr), AppTabItem('pa_sort_newest'.tr)],
      index: p.sort == 'priority' ? 0 : 1,
      onChanged: (i) => p.setSort(i == 0 ? 'priority' : 'date'),
    );
    Widget dismissed({bool expand = true}) => Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: [
          AppSwitch(value: p.showDismissed, onChanged: (_) => p.toggleDismissed(), semanticLabel: 'pa_show_dismissed'.tr),
          const SizedBox(width: AppSpace.xs),
          expand
              ? Expanded(child: Text('pa_show_dismissed'.tr, style: AppType.row(context)))
              : Flexible(child: Text('pa_show_dismissed'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w700))),
        ]);
    final readAll = AppButton.secondary(
      key: const ValueKey('pa.alerts.read_all'),
      label: 'pa_mark_all_read'.tr,
      glyph: 'tick',
      size: AppButtonSize.sm,
      onPressed: unread == 0 ? null : p.readAll,
    );
    // Pa2Alerts: the sort at the start, "show dismissed" and "mark all read" at the end, one row on a wide screen
    final controls = LayoutBuilder(builder: (context, box) {
      if (box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= Breakpoints.mobile) {
        return Row(children: [
          SizedBox(width: _tabsWidth, child: tabs),
          const SizedBox(width: AppSpace.md),
          Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: dismissed(expand: false))),
          const SizedBox(width: AppSpace.sm),
          readAll,
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        tabs,
        const SizedBox(height: AppSpace.sm),
        // side by side like the design; under each other when the words need it
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          dismissed(expand: false),
          readAll,
        ]),
      ]);
    });

    final first = PaKids.maybeOf(context)?.current?.firstName;
    final Widget content = !p.loaded && p.isLoading
        ? const AppListSkeleton(items: 4, padding: EdgeInsets.zero)
        : !p.loaded && p.hasError
            ? ErrorRetry(message: p.errorMessage ?? '', onRetry: p.load)
            : list.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
                    child: Column(children: [
                      AppIconBox(glyph: 'tick', size: AppDashSize.disc, tone: kit.ok),
                      const SizedBox(height: AppSpace.sm),
                      Text(p.items.isEmpty || p.priority.isEmpty ? 'pa_alerts_empty'.tr : 'pl_alerts_empty_filter'.tr,
                          textAlign: TextAlign.center, style: AppType.section(context)),
                      const SizedBox(height: AppSpace.xxs),
                      Text(
                        first == null
                            ? paFmt('pa_alerts_empty_sub', {'d': appDigits('${p.days}')})
                            : paFmt('pa_alerts_empty_sub_name', {'name': first, 'd': appDigits('${p.days}')}),
                        textAlign: TextAlign.center,
                        style: AppType.meta(context),
                      ),
                    ]),
                  )
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _rows(context, p, list));

    return PaHeroPage(
      onRefresh: p.load,
      hero: hero,
      body: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [controls, content])),
    );
  }

  List<Widget> _rows(BuildContext context, ParentAlertsProvider p, List<Map<String, dynamic>> list) {
    final out = <Widget>[];
    if (p.sort == 'priority') {
      for (final k in _prios) {
        final group = list.where((a) => a['priority'] == k).toList();
        if (group.isEmpty) continue;
        out.add(Padding(
          padding: EdgeInsets.only(top: out.isEmpty ? AppSpace.md : AppSpace.xs, bottom: AppSpace.sm),
          child: Row(children: [
            Icon(Icons.circle, size: AppSpace.sm, color: _prioTone(context, k).color),
            const SizedBox(width: AppSpace.xs),
            Flexible(child: Text('pl_prio_$k'.tr, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: AppSpace.xs),
            Text(appDigits('${group.length}'), style: AppType.meta(context)),
          ]),
        ));
        out.addAll(group.map((a) => _AlertCard(alert: a, showPriority: true)));
      }
    } else {
      out.add(const SizedBox(height: AppSpace.md));
      out.addAll(list.map((a) => _AlertCard(alert: a, showPriority: true)));
    }
    return out;
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert, required this.showPriority});

  final Map<String, dynamic> alert;
  final bool showPriority;

  String _text() {
    final params = Map<String, dynamic>.from(alert['params'] as Map);
    for (final k in params.keys.toList()) {
      if (k.endsWith('_ar')) {
        final base = k.substring(0, k.length - 3);
        params[base] = (plIsAr ? params['${base}_ar'] : params['${base}_en']) ?? params['${base}_en'] ?? '';
      }
    }
    return appDigits(plFmt('pl_alert_text_${alert['type']}', plCounted(params)));
  }

  /// Everything under the title starts where the title does.
  static Widget _under(Widget child) => Padding(padding: const EdgeInsetsDirectional.only(start: AppDashSize.glyph + AppSpace.sm), child: child);

  @override
  Widget build(BuildContext context) {
    final p = context.read<ParentAlertsProvider>();
    final c = context.colors;
    final prio = '${alert['priority']}';
    final tone = _prioTone(context, prio);
    final unread = alert['unread'] == true;
    final dismissed = alert['status'] == 'dismissed';
    final child = alert['child'] as Map;
    final childId = (child['id'] as num).toInt();
    final key = '${alert['key']}';
    final set = AppAreaScope.of(context);

    final card = Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        gradient: unread
            ? LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: [Color.lerp(c.cardBg, set.tint, .5)!, c.cardBg],
                stops: const [0, .5],
              )
            : null,
        color: unread ? null : c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: unread ? Color.lerp(c.kit.line, set.a, .25)! : c.kit.line, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          paIconBox(_typeIcon('${alert['type']}'), tone: tone),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (unread) ...[
                  Icon(Icons.circle, size: AppSpace.xs, color: set.a, semanticLabel: 'pa_unread'.tr),
                  const SizedBox(width: AppSpace.xs),
                ],
                Flexible(child: Text('pl_alert_title_${alert['type']}'.tr, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700))),
              ]),
            ]),
          ),
          _AlertAct(
            icon: unread ? Icons.done_rounded : Icons.mark_email_unread_outlined,
            tooltip: unread ? 'pl_mark_read'.tr : 'pl_mark_unread'.tr,
            onPressed: () => p.setStatus([key], unread ? 'read' : 'unread'),
          ),
          if (!dismissed)
            _AlertAct(icon: Icons.close_rounded, tooltip: 'pl_dismiss'.tr, onPressed: () => p.setStatus([key], 'dismissed')),
        ]),
        _under(Text(_text(), style: AppType.body(context).copyWith(color: c.textMedium))),
        const SizedBox(height: AppSpace.xs),
        // the child · when · priority, and View the report: at the end of that row on a wide card, under it on a phone
        _under(LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= Breakpoints.mobile * .7;
          final meta = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            _KidTag(id: childId, name: '${child['name']}'),
            Text(paAlertAgo(alert['at']), style: AppType.meta(context)),
            if (showPriority) AppStatusBadge(label: 'pl_prio_$prio'.tr, tone: prio == 'high' ? AppTone.danger : (prio == 'medium' ? AppTone.warning : AppTone.success)),
          ]);
          final report = AppButton.secondary(
            label: 'pa_view_report'.tr,
            expand: !wide,
            size: AppButtonSize.sm,
            onPressed: () => paPush<void>(context, ParentChildReportScreen(studentId: childId, studentName: '${child['name']}')),
          );
          if (wide) {
            return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [Expanded(child: meta), const SizedBox(width: AppSpace.sm), report]);
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [meta, const SizedBox(height: AppSpace.sm), report]);
        })),
      ]),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Dismissible(
        key: ValueKey(key),
        direction: dismissed ? DismissDirection.none : DismissDirection.horizontal,
        onDismissed: (_) {
          p.setStatus([key], 'dismissed');
          showAppNotice('pl_alert_dismissed'.tr, actionLabel: 'pl_undo'.tr, onAction: () => p.setStatus([key], 'unread'));
        },
        child: Opacity(opacity: dismissed ? .5 : 1, child: card),
      ),
    );
  }
}

/// A round quiet action on an alert (Pa2Alerts `.al-act`): 32 on the well, 48 to touch.
class _AlertAct extends StatelessWidget {
  const _AlertAct({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
          child: InkResponse(
            radius: AppTouch.min / 2,
            onTap: onPressed,
            child: SizedBox(
              width: AppTouch.min - AppSpace.xs,
              height: AppTouch.min,
              child: Center(
                child: Container(
                  width: AppSpace.xl,
                  height: AppSpace.xl,
                  decoration: BoxDecoration(color: context.colors.kit.well, shape: BoxShape.circle),
                  child: Icon(icon, size: AppIconSize.sm, color: context.colors.textDark),
                ),
              ),
            ),
          ),
        ),
      );
}

/// The child an alert is about: initial and first name in the child's own tone.
class _KidTag extends StatelessWidget {
  const _KidTag({required this.id, required this.name});

  final int id;
  final String name;

  @override
  Widget build(BuildContext context) {
    final tone = paKidTone(context, id);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.xxs, AppBorder.focus, AppSpace.xs + AppBorder.focus, AppBorder.focus),
      decoration: BoxDecoration(
        color: tone.tint,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: tone.color, width: AppBorder.hairline),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        PaKidAvatar(id: id, name: name, size: AppSpace.lg - AppBorder.focus),
        const SizedBox(width: AppSpace.xxs + AppBorder.focus),
        Text(name.split(' ').first, style: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

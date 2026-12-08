import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/courses/student/stu_bits.dart';
import 'package:flutter_education_app/design/app_notice.dart' show showAppNotice;
import 'package:flutter_education_app/design/app_refresh.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/design/app_kit.dart'
    show AppAccent, AppAreaScope, AppCard, AppListSkeleton, AppEmpty, KitTone, appInk, appText;
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppReveal;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/master_detail/entity_chip.dart';
import 'package:flutter_education_app/design/master_detail/entity_panel_controller.dart';
import 'package:flutter_education_app/design/master_detail/master_detail_scaffold.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show ErrorRetry;
import 'package:provider/provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart';
import 'package:flutter_education_app/features/parent/pa_kit.dart' show PaKid, PaKidTag, PaKids, PaTextLink, paT;
import 'package:flutter_education_app/features/messaging/inbox/inbox_page.dart' show InboxPage, InboxTab;
import 'package:flutter_education_app/features/messaging/notification/notifications_provider.dart';

/// The notifications list is the Notifications tab of the inbox page (InboxPage): this opens that page on it
/// ('/notifications' and every caller that still names this screen).
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) => const InboxPage(initial: InboxTab.notifications);
}

/// The Notifications tab of the inbox page: the list grouped Today / Yesterday, the page's one "Mark all read"
/// (N12), pull to refresh and the next page near the end. It asks for the list when it is first built (the tab's
/// first visit) — the same one GET /notifications the old screen made on open; marking read is unchanged.
class NotificationsTab extends StatefulWidget {
  const NotificationsTab({super.key, this.boxed = false, this.side, this.framed = false});

  /// The parent's inbox (Pa2Shared `screen=notifs`): the page is already one card, so "All notifications" and the flat
  /// rows stand in it directly; each row names the child it is about, and a picked child leaves the others' out.
  final bool framed;

  /// Boxed only: what stands beside the list (under it on a phone).
  final Widget? side;

  /// The student's inbox (Stu1Comm tab=notif): the day groups in ONE card titled "Notifications" with "Mark all read"
  /// at its head, the rows flat (an unread one on the area's tint, its time and dot on the end).
  final bool boxed;

  @override
  State<NotificationsTab> createState() => _NotificationsTabState();
}

class _NotificationsTabState extends State<NotificationsTab> {
  final _panel = EntityPanelController(); // a chip opens the course or teacher beside the list (a sheet on a phone)

  @override
  void dispose() {
    _panel.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await context.read<NotificationsProvider>().fetchNotifications();
    });
  }

  static const int _enough = 6;

  Widget _family(BuildContext context, NotificationsProvider provider) {
    final kids = PaKids.maybeOf(context);
    final picked = kids?.selected;
    List<NotificationModel> mine(List<NotificationModel> all) => picked == null
        ? all
        : [for (final n in all) if (notificationChildId(n) == null || notificationChildId(n) == picked) n];
    final today = mine(provider.todayNotifs), before = mine(provider.yesterdayNotifs);
    if (picked != null && today.length + before.length < _enough && provider.hasMore && !provider.isLoading && !provider.hasError) {
      WidgetsBinding.instance.addPostFrameCallback((_) => provider.loadMore());
    }
    return NotificationsStateBody(
      loading: provider.isLoading,
      empty: today.isEmpty && before.isEmpty,
      error: provider.hasError ? (provider.errorMessage ?? '') : null,
      onRefresh: provider.fetchNotifications,
      onLoadMore: provider.hasMore ? () => provider.loadMore() : null,
      gap: 0,
      children: [
        Row(children: [
          Expanded(child: Semantics(header: true, child: Text(paT('كل الإشعارات', 'All notifications'), style: AppType.section(context)))),
          if (provider.unreadCount > 0 && !AppConfig.disableList.contains('notifications.mark_all_read'))
            PaTextLink(label: 'sc_notif_mark_all'.tr, onTap: () => context.read<NotificationsProvider>().markAllAsRead()),
        ]),
        AppSpace.gapXs,
        if (!AppConfig.disableList.contains('notifications.today'))
          ...notificationGroupRows(today, title: 'today'.tr, reveal: true, boxed: true, kids: kids?.kids ?? const []),
        if (!AppConfig.disableList.contains('notifications.yesterday'))
          ...notificationGroupRows(before, title: 'yesterday'.tr, boxed: true, kids: kids?.kids ?? const []),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationsProvider>();
    if (widget.boxed) {
      final canMarkAll = provider.unreadCount > 0 && !AppConfig.disableList.contains('notifications.mark_all_read');
      return NotificationsStateBody(
        loading: provider.isLoading,
        empty: provider.allNotifs.isEmpty,
        error: provider.hasError ? (provider.errorMessage ?? '') : null,
        onRefresh: provider.fetchNotifications,
        onLoadMore: provider.hasMore ? () => provider.loadMore() : null,
        gap: 0,
        children: [
          StuTwoColumns(side: [?widget.side], main: [
          AppCard(
            title: 'notifications'.tr,
            action: canMarkAll
                ? Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: StuLink('sc_notif_mark_all'.tr, onTap: () => context.read<NotificationsProvider>().markAllAsRead()),
                  )
                : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!AppConfig.disableList.contains('notifications.today'))
                ...notificationGroupRows(provider.todayNotifs, title: 'today'.tr, reveal: true, boxed: true),
              if (!AppConfig.disableList.contains('notifications.yesterday'))
                ...notificationGroupRows(provider.yesterdayNotifs, title: 'yesterday'.tr, boxed: true),
            ]),
          ),
          ]),
        ],
      );
    }
    if (widget.framed) return _family(context, provider);
    return MasterDetailScaffold(
      controller: _panel,
      rootLabel: 'notifications'.tr,
      // the width decides one or two tiles a row; the rows themselves are built lazily (a long list never lays out
      // every tile, UX v3 phase 5)
      list: LayoutBuilder(builder: (context, box) => NotificationsStateBody(
      loading: provider.isLoading,
      empty: provider.allNotifs.isEmpty,
      error: provider.hasError ? (provider.errorMessage ?? '') : null,
      onRefresh: provider.fetchNotifications,
      onLoadMore: provider.hasMore ? () => provider.loadMore() : null,
      gap: 0,
      children: [
        if (provider.unreadCount > 0)
          ParentComponent(featureKey: 'notifications.mark_all_read', child: NotificationsMarkAllBar(
            // ONE action for the whole page (N12), not one per day group; one PUT /read-all.
            onPressed: () => context.read<NotificationsProvider>().markAllAsRead(),
          )),
        if (!AppConfig.disableList.contains('notifications.today'))
          ...notificationGroupRows(provider.todayNotifs, title: 'today'.tr, reveal: true, twoUp: box.maxWidth >= 900),
        if (!AppConfig.disableList.contains('notifications.yesterday'))
          ...notificationGroupRows(provider.yesterdayNotifs, title: 'yesterday'.tr, twoUp: box.maxWidth >= 900),
      ],
      )),
    );
  }
}

/// The child a notification is about (`related_type: parent_child`), null when it is about none.
int? notificationChildId(NotificationModel n) => n.relatedType == 'parent_child' && n.sourceId != 0 ? n.sourceId : null;

/// The list area of the notifications page over plain values: skeleton on the first load, the server's error with
/// a retry, a real empty state, else the groups with pull-to-refresh and the next page fetched near the end.
class NotificationsStateBody extends StatelessWidget {
  const NotificationsStateBody({
    super.key,
    required this.loading,
    required this.empty,
    required this.error,
    required this.onRefresh,
    required this.children,
    this.onLoadMore,
    this.gap = AppSpace.lg,
  });

  /// The space after each of [children] (0 when they carry their own, the tab's flat rows).
  final double gap;

  final bool loading;
  final bool empty;
  final String? error;
  final Future<void> Function() onRefresh;
  final VoidCallback? onLoadMore;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (empty && loading) return const AppListSkeleton();
    if (empty && error != null) {
      return AppRefresh(
        onRefresh: onRefresh,
        scrollable: false,
        child: ErrorRetry(message: error!.isEmpty ? (AppConfig.lang == 'ar' ? 'تعذّر تحميل الإشعارات' : 'Could not load notifications') : error!, onRetry: onRefresh),
      );
    }
    if (empty) {
      return AppRefresh(
        onRefresh: onRefresh,
        scrollable: false,
        child: AppEmpty(
          icon: Icons.notifications_none_rounded,
          title: AppConfig.lang == 'ar' ? 'لا توجد إشعارات' : 'No notifications yet',
          message: AppConfig.lang == 'ar' ? 'ستظهر هنا رسائل المنصة والدورات' : 'Platform and course messages will appear here',
        ),
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (onLoadMore != null && !loading && n.metrics.extentAfter < 300) onLoadMore!();
        return false;
      },
      child: AppRefresh(
        onRefresh: onRefresh,
        // lazy: only the rows on screen are built
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xxs),
          physics: const BouncingScrollPhysics(),
          itemCount: children.length + (loading ? 1 : 0),
          itemBuilder: (context, i) {
            if (i >= children.length) return const AppListSkeleton(items: 2, padding: EdgeInsets.zero);
            return gap == 0 ? children[i] : Padding(padding: EdgeInsets.only(bottom: gap), child: children[i]);
          },
        ),
      ),
    );
  }
}

// ── Notification Group ────────────────────────────────────────────────────────

/// One day group as flat rows for the lazy list: its header, then one row per tile — two tiles a row when [twoUp]
/// (the list has the room; the panel beside it takes that room back) — and the group's closing space. Nothing for an
/// empty group. ONE entrance: [reveal] (today) lets the first rows rise in once; yesterday is simply there.
List<Widget> notificationGroupRows(List<NotificationModel> notifs,
    {required String title, bool reveal = false, bool twoUp = false, bool boxed = false, List<PaKid>? kids}) {
  if (notifs.isEmpty) return const [];
  Widget tile(int i) {
    final t = NotificationTile(key: ValueKey('notif.${notifs[i].id}'), notif: notifs[i], boxed: boxed, kids: kids);
    return reveal ? AppReveal(index: i, group: 'notifs', cap: 5, child: t) : t;
  }

  const row = EdgeInsets.only(bottom: AppSpace.sm);
  return [
    // Group header (the page's single "Mark all read" sits above the groups, N12)
    Builder(builder: (context) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: Semantics(
              header: true,
              child: Text(title, style: boxed ? AppType.meta(context).copyWith(fontWeight: FontWeight.w600) : AppType.section(context))),
        )),
    if (!twoUp)
      for (var i = 0; i < notifs.length; i++) Padding(padding: row, child: tile(i))
    else
      for (var i = 0; i < notifs.length; i += 2)
        Padding(
          padding: row,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: tile(i)),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: i + 1 < notifs.length ? tile(i + 1) : const SizedBox.shrink()),
          ]),
        ),
    const SizedBox(height: AppSpace.lg - AppSpace.sm),
  ];
}

/// The page's one "Mark all read", above the day groups (end-aligned, 48 px target).
class NotificationsMarkAllBar extends StatelessWidget {
  const NotificationsMarkAllBar({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: TextButton.icon(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: onPressed,
        icon: Icon(Icons.done_all_rounded, size: AppIconSize.sm + 2, color: appInk(context, context.colors.primary)),
        label: Text('mark_all_read'.tr, style: context.colors.label.copyWith(color: appInk(context, context.colors.primary))),
      ),
    );
  }
}

/// What a notification is about, for its icon (N12): read from the server's `type` first, then `related_type`.
enum NotifKind { live, recording, schedule, exam, course, payment, certificate, complaint, announcement, request, organization, person, general }

NotifKind notificationKind(String type, String relatedType) {
  final t = type.toLowerCase();
  final r = relatedType.toLowerCase();
  bool any(List<String> keys) => keys.any((k) => t.contains(k) || r.contains(k));
  if (t.contains('record') || r.contains('record')) return NotifKind.recording;
  if (t.contains('session_started') || t.contains('live') || any(['meeting'])) return NotifKind.live;
  if (any(['exam', 'quiz'])) return NotifKind.exam;
  if (any(['payment', 'topup', 'subscription', 'fee', 'transfer', 'points'])) return NotifKind.payment;
  if (any(['certificate', 'badge', 'graduation', 'premium'])) return NotifKind.certificate;
  if (any(['complain'])) return NotifKind.complaint;
  if (any(['announcement'])) return NotifKind.announcement;
  if (any(['schedule', 'timetable', 'session', 'availability', 'calendar'])) return NotifKind.schedule;
  if (any(['course', 'material', 'learning', 'module', 'lesson', 'enroll'])) return NotifKind.course;
  if (any(['work_item', 'decision', 'council', 'form', 'request', 'consent', 'review', 'delegation', 'registrar', 'registration', 'program_choice'])) {
    return NotifKind.request;
  }
  if (any(['parent', 'username', 'mention', 'user', 'profile'])) return NotifKind.person;
  if (t.startsWith('org') || r.startsWith('org')) return NotifKind.organization;
  return NotifKind.general;
}

IconData notificationIcon(NotifKind kind) => switch (kind) {
  NotifKind.live => Icons.videocam_rounded,
  NotifKind.recording => Icons.play_circle_outline_rounded,
  NotifKind.schedule => Icons.event_note_rounded,
  NotifKind.exam => Icons.quiz_outlined,
  NotifKind.course => Icons.menu_book_rounded,
  NotifKind.payment => Icons.credit_card_rounded,
  NotifKind.certificate => Icons.workspace_premium_rounded,
  NotifKind.complaint => Icons.support_agent_rounded,
  NotifKind.announcement => Icons.campaign_outlined,
  NotifKind.request => Icons.assignment_outlined,
  NotifKind.organization => Icons.apartment_rounded,
  NotifKind.person => Icons.person_outline_rounded,
  NotifKind.general => Icons.notifications_none_rounded,
};

// ── Notification Tile ─────────────────────────────────────────────────────────

/// One notification row (calm: an unread one adds a dot and a w600 title, M2).
class NotificationTile extends StatelessWidget {
  final NotificationModel notif;

  /// Inside the student's notifications card: no border, the unread row on the area's tint, the time on the end.
  final bool boxed;

  /// The parent's children (the parent's card): the row wears a thin edge and the tag of the child it is about.
  final List<PaKid>? kids;

  const NotificationTile({super.key, required this.notif, this.boxed = false, this.kids});

  /// The tone of a kind's icon box in the boxed row (live in the live tone, a result in ok, money in grape, …).
  static KitTone boxedTone(BuildContext context, NotifKind kind) {
    final k = context.colors.kit;
    return switch (kind) {
      NotifKind.live => k.live,
      NotifKind.exam || NotifKind.certificate => k.ok,
      NotifKind.course || NotifKind.recording => k.accent(AppAccent.sun),
      NotifKind.payment => k.accent(AppAccent.grape),
      NotifKind.announcement || NotifKind.organization => k.accent(AppAccent.sky),
      NotifKind.complaint => k.accent(AppAccent.pink),
      _ => AppAreaScope.of(context).tone,
    };
  }

  Widget _buildIcon(String asset, BuildContext context) {
    final kind = notificationKind(notif.type, notif.relatedType);
    final c = context.colors;
    // The icon well carries the colour as a block tone (D-613): gold for an achievement, emerald for money that
    // went through, sky for news and information; the icon is the tone's own ink, at AA.
    _IconBadge well(IconData icon, Color block, Color accent) => _IconBadge(icon: icon, bg: block, iconColor: c.blockAccentInk(accent, block));
    if (kind != NotifKind.general) {
      return kind == NotifKind.certificate
          ? well(notificationIcon(kind), c.blockGold, c.accent2)
          : well(notificationIcon(kind), c.blockSky, c.primary);
    }
    return switch (asset) {
      'payment' => well(Icons.credit_card_rounded, c.blockEmerald, c.primary),
      'badge' => well(Icons.workspace_premium_rounded, c.blockGold, c.accent2),
      'new' => well(Icons.campaign_outlined, c.blockSky, c.primary),
      _ => _IconBadge(icon: Icons.notifications_rounded, bg: c.inputBg, iconColor: c.textMedium),
    };
  }

  @override
  Widget build(BuildContext context) {
    final isRead = notif.isRead;
    final c = context.colors;
    final title = notificationPlainText(notif.title);
    final body = notificationPlainText(notif.body);
    final about = notificationChildId(notif);
    final kid = about == null ? null : kids?.where((k) => k.id == about).firstOrNull;

    // Calm rows (M2): every row looks the same; an unread one only adds a dot and a w600 title.
    return Semantics(
      button: true,
      label: isRead ? null : (AppConfig.lang == 'ar' ? 'غير مقروء' : 'Unread'),
      child: Material(
        color: c.cardBg,
        borderRadius: AppRadius.cardAll,
        child: InkWell(
          borderRadius: AppRadius.cardAll,
          onTap: () {
            final provider = context.read<NotificationsProvider>();
            if (!notif.isRead) {
              // optimistic (UX v3 phase 5): the dot goes at once and the target opens without waiting for the PUT;
              // a failed PUT puts the dot back and says so
              unawaited(provider.markAsRead(notif.id).then((ok) {
                if (!ok) showAppNotice(AppConfig.lang == 'ar' ? 'تعذّر تعليم الإشعار كمقروء' : 'Could not mark the notification as read', error: true);
              }));
            }
            // Opens the course profile (student or teacher version) / profile / etc. — resolved by the server.
            unawaited(AppNavigator.openNotification(notif.id, type: notif.relatedType, relatedId: notif.sourceId == 0 ? null : notif.sourceId));
          },
          child: Container(
            padding: const EdgeInsets.all(AppSpace.md),
            decoration: boxed
                ? BoxDecoration(borderRadius: AppRadius.cardAll, color: isRead ? null : AppAreaScope.of(context).tint.withValues(alpha: 0.5),
                    border: kids == null ? null : Border.all(color: isRead ? c.kit.line : AppAreaScope.of(context).tone.color.withValues(alpha: 0.3), width: AppBorder.hairline))
                : BoxDecoration(
                    borderRadius: AppRadius.cardAll,
                    border: Border.all(color: c.divider, width: AppBorder.hairline),
                  ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (boxed)
                  Builder(builder: (context) {
                    final kind = notificationKind(notif.type, notif.relatedType);
                    final tone = boxedTone(context, kind);
                    return _IconBadge(icon: notificationIcon(kind), bg: tone.tint, iconColor: tone.ink);
                  })
                else
                  _buildIcon(notif.iconAsset, context),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: appText(15, w: boxed ? FontWeight.w700 : (isRead ? FontWeight.w500 : FontWeight.w600), c: c.textDark),
                      ),
                      if (body.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.xxs),
                        Text(
                          boxed ? appDigits(body) : body,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: appText(13, w: FontWeight.w400, c: c.textMedium, h: 1.45),
                        ),
                      ],
                      if (notif.entities.isNotEmpty)
                        Wrap(spacing: AppSpace.xxs, children: [
                          for (final m in notif.entities) EntityChip(m.ref, enabled: m.canOpen, maxWidth: 200),
                        ]),
                    ],
                  ),
                ),
                if (boxed) ...[
                  const SizedBox(width: AppSpace.xs),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    if (notif.createdAt != null) Text(AppTime.time(notif.createdAt!), style: AppType.meta(context)),
                    if (kid != null) ...[const SizedBox(height: AppSpace.xxs), PaKidTag(id: kid.id, name: kid.name)],
                    // the parent's unread rows are the tinted ones (Pa2Shared); the student's add a dot
                    if (!isRead && kids == null) ...[
                      AppSpace.gapXs,
                      Container(
                        width: AppSpace.xs,
                        height: AppSpace.xs,
                        decoration: BoxDecoration(color: AppAreaScope.of(context).tone.color, shape: BoxShape.circle),
                      ),
                    ],
                  ]),
                ] else if (!isRead) ...[
                  const SizedBox(width: AppSpace.xs),
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.xxs + 2),
                    child: Container(
                      width: AppSpace.xs,
                      height: AppSpace.xs,
                      decoration: BoxDecoration(color: c.primaryFill, shape: BoxShape.circle),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A notification's text without emoji / pictographs (the server writes "⏹" / "🎥" into some titles; most fonts
/// draw them as empty boxes, M2), with the spaces they leave tidied.
String notificationPlainText(String s) => s
    .replaceAll(_emoji, '')
    .replaceAll(RegExp(r' {2,}'), ' ')
    .trim();

final RegExp _emoji = RegExp(
  r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2300}-\u{23FF}\u{2B00}-\u{2BFF}\u{FE0F}\u{200D}\u{20E3}]',
  unicode: true,
);

// ── Icon Badges ───────────────────────────────────────────────────────────────

class _IconBadge extends StatelessWidget {
  final IconData icon;
  final Color bg;
  final Color iconColor;

  const _IconBadge({
    required this.icon,
    required this.bg,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppTouch.min - AppSpace.xxs,
      height: AppTouch.min - AppSpace.xxs,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Icon(icon, color: iconColor, size: AppIconSize.lg - 2),
    );
  }
}

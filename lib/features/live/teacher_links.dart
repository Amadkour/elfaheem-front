// lib/features/live/teacher_links.dart — the teacher's meeting links (Tea1Home?screen=meetings), plain values:
//   TeacherLinkRow     one room as a row: its glyph, the title, when and what the guest link asks for, Copy / Share and
//                      the way in; the running room is tinted, the picked one wears the role's edge
//   TeacherShareCard   "Share the link" of the picked room: its QR code, the link with Copy, the guest link, Share
library;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import 'meeting_links.dart';
import 'meeting_links_parts.dart';
import 'live_room.dart' show liveLinkUsesText;

String _comma() => t('، ', ', ');

/// "Guest link, with a PIN" (null without one).
String? teacherGuestLine(MeetingGuestLink? g) => g == null
    ? null
    : [
        g.active ? t('رابط ضيوف', 'Guest link') : t('رابط الضيوف منتهٍ', 'Guest link ended'),
        if (g.hasPin) t('برمز PIN', 'with a PIN'),
        if (g.direct) t('دخول مباشر', 'direct entry'),
        if (g.active) ?liveLinkUsesText(g.uses, null), // one line: the count only
      ].join(_comma());

/// "Today, 4:00 – 4:50".
String teacherLinkWhen(MeetingLinkItem i, DateTime now) => appDigits([
      if (i.startsAt != null) meetingLinkDayLabel(i.startsAt!, now),
      meetingLinkTimeRange(i),
      ?i.subtitle,
    ].where((s) => s.isNotEmpty).join(_comma()));

class TeacherLinkRow extends StatelessWidget {
  const TeacherLinkRow({
    super.key,
    required this.item,
    required this.now,
    required this.onPick,
    required this.onOpen,
    required this.onCopy,
    required this.onShare,
    this.onJoin,
    this.picked = false,
    this.wide = false,
  });

  final MeetingLinkItem item;
  final DateTime now;

  /// The row itself: its link in the share card.
  final VoidCallback onPick;
  final VoidCallback onOpen, onCopy, onShare;
  final VoidCallback? onJoin;
  final bool picked, wide;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final set = AppAreaScope.of(context);
    final i = item;
    final live = i.status == MeetingLinkStatus.live, ended = i.status == MeetingLinkStatus.ended;
    final tone = live ? kit.live : (ended ? null : (i.isHost ? set.tone : kit.accent(AppAccent.sky)));
    final guest = teacherGuestLine(i.guest);
    final startsIn = meetingLinkStartsIn(i, now);
    final go = live && onJoin != null
        ? AppButton.live(key: ValueKey('links.join.${i.key}'), label: t('ادخل', 'Enter'), size: AppButtonSize.sm, onPressed: onJoin)
        : onJoin != null && !ended
            ? AppButton.secondary(key: ValueKey('links.join.${i.key}'), label: t('انضم', 'Join'), size: AppButtonSize.sm, onPressed: onJoin)
            : AppButton.secondary(
                key: ValueKey('links.open.${i.key}'),
                label: i.isMeeting ? t('التفاصيل', 'Details') : t('افتح الدورة', 'Open the course'),
                size: AppButtonSize.sm,
                onPressed: onOpen,
              );
    Widget round(String key, IconData icon, String tip, VoidCallback onTap) => IconButton.outlined(
          key: ValueKey('$key.${i.key}'),
          tooltip: tip,
          onPressed: onTap,
          style: IconButton.styleFrom(side: BorderSide(color: kit.line, width: AppBorder.strong), backgroundColor: c.cardBg),
          icon: Icon(icon, size: AppIconSize.sm, color: c.textMedium),
        );
    final actions = Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      round('links.copy', Icons.copy_rounded, t('نسخ الرابط', 'Copy link'), onCopy),
      round('links.share', Icons.share_outlined, t('مشاركة · رمز QR', 'Share · QR code'), onShare),
      const SizedBox(width: AppSpace.xxs),
      go,
    ]);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(i.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700, color: ended ? c.textMedium : null)),
      Text(teacherLinkWhen(i, now), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      const SizedBox(height: AppSpace.xxs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        AppStatusBadge(
          label: i.isHost ? t('أستضيفه', 'I host') : t('مدعو', 'Invited'),
          tone: ended ? AppTone.neutral : (i.isHost ? AppTone.brand : AppTone.info),
        ),
        if (startsIn != null) AppStatusBadge(label: appDigits(startsIn), tone: AppTone.warning),
        if (i.recurring) AppStatusBadge(label: t('أسبوعي', 'Weekly'), tone: AppTone.neutral),
        if (i.myStatus == 'pending') AppStatusBadge(label: t('بانتظار ردّك', 'Awaiting your answer'), tone: AppTone.warning),
        if (guest != null)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.link_rounded, size: AppIconSize.xs, color: ended ? c.textMedium : set.ink),
            const SizedBox(width: AppSpace.xxs),
            Flexible(
              child: Text(guest,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.meta(context).copyWith(color: ended ? c.textMedium : set.ink, fontWeight: FontWeight.w600)),
            ),
          ]),
      ]),
    ]);
    final glyph = AppIconBox(icon: live ? Icons.sensors_rounded : (i.isMeeting && !i.isHost ? Icons.people_outline_rounded : Icons.videocam_outlined), tone: tone);
    return Semantics(
      selected: picked,
      child: Material(
        color: live ? Color.lerp(c.cardBg, kit.live.tint, .6) : c.cardBg,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: picked
              ? BorderSide(color: set.mark, width: AppBorder.focus)
              : BorderSide(color: live ? kit.live.color.withValues(alpha: .3) : kit.line, width: AppBorder.strong),
        ),
        child: InkWell(
          onTap: onPick,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: wide
                ? Row(children: [glyph, const SizedBox(width: AppSpace.sm), Expanded(child: text), const SizedBox(width: AppSpace.sm), actions])
                : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    glyph,
                    const SizedBox(width: AppSpace.sm),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [text, const SizedBox(height: AppSpace.xs), actions])),
                  ]),
          ),
        ),
      ),
    );
  }
}

class TeacherShareCard extends StatelessWidget {
  const TeacherShareCard({super.key, required this.item, required this.url, required this.now, required this.onCopy, required this.onShare});

  final MeetingLinkItem item;

  /// The link handed out: the guest link while it works, else the room's own.
  final String url;
  final DateTime now;
  final VoidCallback onCopy, onShare;

  static const double _qr = 190;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final set = AppAreaScope.of(context);
    final g = item.guest;
    return AppCard(
      title: t('شارك الرابط', 'Share the link'),
      action: item.isHost ? AppStatusBadge(label: t('أستضيفه', 'I host'), tone: AppTone.brand) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
        Text(teacherLinkWhen(item, now), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        const SizedBox(height: AppSpace.md),
        Center(
          child: Container(
            key: const ValueKey('links.qr'),
            padding: const EdgeInsets.all(AppSpace.xs),
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [set.a, kit.deep]),
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Container(
              padding: const EdgeInsets.all(AppSpace.xs),
              // the quiet zone stays pure white in both themes: phone scanners need the contrast
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(AppRadius.chip)),
              child: QrImageView(data: url, version: QrVersions.auto, size: _qr, padding: EdgeInsets.zero, backgroundColor: Colors.white),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        Container(
          padding: const EdgeInsetsDirectional.only(start: AppSpace.xxs, end: AppSpace.sm),
          decoration: BoxDecoration(
            color: kit.well,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: kit.line, width: AppBorder.hairline),
          ),
          child: Row(children: [
            IconButton(
              key: const ValueKey('links.share_card.copy'),
              tooltip: t('نسخ الرابط', 'Copy link'),
              onPressed: onCopy,
              icon: Icon(Icons.copy_rounded, size: AppIconSize.sm, color: c.textMedium),
            ),
            Expanded(
              child: Text(url.replaceFirst(RegExp(r'^https?://'), ''),
                  textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
            ),
          ]),
        ),
        if (g != null) ...[
          const SizedBox(height: AppSpace.sm),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('رابط الضيوف', 'Guest link'), style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
                Text(
                  g.hasPin
                      ? t('يدخل الضيف بلا حساب، برمز PIN.', 'A guest joins without an account, with a PIN.')
                      : t('يدخل الضيف بلا حساب.', 'A guest joins without an account.'),
                  style: AppType.meta(context),
                ),
              ]),
            ),
            const SizedBox(width: AppSpace.xs),
            AppStatusBadge(label: g.active ? t('مفعّل', 'On') : t('منتهٍ', 'Ended'), tone: g.active ? AppTone.success : AppTone.neutral),
          ]),
        ],
        const SizedBox(height: AppSpace.md),
        AppButton.primary(key: const ValueKey('links.share_card.share'), label: t('مشاركة', 'Share'), icon: Icons.share_outlined, expand: true, onPressed: onShare),
      ]),
    );
  }
}

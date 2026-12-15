// lib/features/records/records_guests_parts.dart — the plain-values widgets of guests by e-mail (D-315): no
// API, no player, no provider, so test/ui/records_guests_layout_test.dart pumps them with the layout harness.
//
//   RecordGuestRow        a guest in the Share sheet's people list: a mail avatar, the address (LTR), a Guest badge,
//                         opened / views / e-mail state / expiry, Copy link, and ⋯ (Resend · Revoke)
//   RecordGuestsInvite    "Guests by e-mail": the addresses slot, the message slot, how long the link works
//                         (7 days · 30 days · never), Invite; the server-can't-send banner; "Guest link" — the
//                         record's ONE open link, no address, no account (D-842)
//   GuestRecordView       the guest's own page (no account): loading · not available · the card (title, the course
//                         of a lesson video, who shared it, length, message, expiry, "view only") with the player
//                         slot or Play (a recording's guest link, D-315, and a course video's, D-841); the card's
//                         watermark drifts over the playing video
//   GuestWatermark        the teacher's name (and the site) drifting slowly over the picture, parked under Reduce
//                         motion — a screen recording in a browser still carries who shared it (teacher-home C3)
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_display.dart' show syncMotionLoop;
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/records/records_api.dart' show mmss;
import 'package:flutter_education_app/features/records/records_guests_api.dart';

/// The small "Guest" badge next to a guest's address.
class RecordGuestBadge extends StatelessWidget {
  const RecordGuestBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: 2),
      decoration: BoxDecoration(color: c.warning.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(AppRadius.chip)),
      child: Text(t('ضيف', 'Guest'), style: AppType.overline(context).copyWith(color: appInk(context, c.warning), letterSpacing: 0)),
    );
  }
}

enum RecordGuestAction { resend, revoke }

class RecordGuestRow extends StatelessWidget {
  const RecordGuestRow({super.key, required this.guest, this.busy = false, this.onCopy, this.onResend, this.onRevoke});

  final RecordGuest guest;
  final bool busy;
  final VoidCallback? onCopy;
  final VoidCallback? onResend;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final g = guest;
    final status = g.status();
    final until = g.expiresAt == null || g.expired ? null : t('حتى ${AppTime.date(g.expiresAt!)}', 'Until ${AppTime.date(g.expiresAt!)}');
    return ConstrainedBox(
      key: ValueKey('records.share.guest.${g.id}'),
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: c.warning.withValues(alpha: 0.14), shape: BoxShape.circle),
            child: Icon(g.openLink ? Icons.link_rounded : Icons.mail_outline_rounded,
                size: AppIconSize.md, color: appInk(context, c.warning)),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Flexible(
                  child: Text(g.openLink ? t('أي شخص معه الرابط', 'Anyone with this link') : g.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: g.openLink ? null : TextDirection.ltr,
                      style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: AppSpace.xxs),
                const RecordGuestBadge(),
              ]),
              Text([status, ?until].where((s) => s.isNotEmpty).join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.meta(context).copyWith(color: g.expired || g.emailStatus == 'failed' ? c.danger : c.textMedium)),
            ]),
          ),
          IconButton(
            key: ValueKey('records.share.guest.copy.${g.id}'),
            tooltip: t('نسخ الرابط', 'Copy link'),
            constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
            icon: Icon(Icons.copy_rounded, color: c.textMedium, size: AppIconSize.md),
            onPressed: busy || g.link == null ? null : onCopy,
          ),
          PopupMenuButton<RecordGuestAction>(
            key: ValueKey('records.share.guest.more.${g.id}'),
            tooltip: t('المزيد', 'More'),
            enabled: !busy,
            icon: Icon(Icons.more_vert_rounded, color: c.textMedium),
            onSelected: (a) => (a == RecordGuestAction.resend ? onResend : onRevoke)?.call(),
            itemBuilder: (_) => [
              if (!g.expired && !g.openLink)
                PopupMenuItem(
                  value: RecordGuestAction.resend,
                  child: Text(t('إعادة إرسال البريد', 'Resend the e-mail')),
                ),
              PopupMenuItem(
                value: RecordGuestAction.revoke,
                child: Text(g.openLink ? t('إلغاء رابط الضيوف', 'Revoke the guest link') : t('إلغاء رابط هذا الضيف', "Revoke this guest's link"),
                    style: TextStyle(color: c.danger)),
              ),
            ],
          ),
        ]),
      ),
    );
  }
}

class RecordGuestsInvite extends StatelessWidget {
  const RecordGuestsInvite({
    super.key,
    required this.emails,
    required this.message,
    this.expiresDays = 30,
    this.problem,
    this.busy = false,
    this.mailUnavailable = false,
    this.onExpiry,
    this.onInvite,
    this.hasOpenLink = false,
    this.onOpenLink,
  });

  /// The record already has its open guest link (the button then sets its expiry).
  final bool hasOpenLink;

  /// Makes (or re-times) the record's ONE open guest link (D-842).
  final VoidCallback? onOpenLink;

  /// The addresses field (the sheet owns its controller).
  final Widget emails;

  /// The optional message field.
  final Widget message;
  final int? expiresDays;

  /// Why the typed addresses cannot be sent (null: they can, or nothing typed yet).
  final String? problem;
  final bool busy;

  /// The server said it cannot send e-mail: the links must be copied by hand.
  final bool mailUnavailable;
  final ValueChanged<int?>? onExpiry;
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(t('ضيوف بالبريد', 'Guests by e-mail'), style: AppType.section(context)),
      const SizedBox(height: 2),
      Text(
        t('لمن ليس لديه حساب: يصله بريد برابط شخصي يشغّل التسجيل في المتصفح دون تسجيل دخول.',
            'For people without an account: each gets an e-mail with a personal link that plays it in the browser, no sign-in.'),
        style: AppType.meta(context).copyWith(color: c.textMedium),
      ),
      const SizedBox(height: AppSpace.xs),
      emails,
      if (problem != null) ...[
        const SizedBox(height: 2),
        Text(problem!, key: const ValueKey('records.share.guests.problem'), style: AppType.meta(context).copyWith(color: c.danger)),
      ],
      const SizedBox(height: AppSpace.xs),
      message,
      const SizedBox(height: AppSpace.xs),
      Text(t('صلاحية الرابط', 'The link works for'), style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
      const SizedBox(height: AppSpace.xxs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final d in recordGuestExpiries)
          AppChoiceChip(
            key: ValueKey('records.share.guests.expiry.${d ?? 'never'}'),
            label: recordGuestExpiryLabel(d),
            selected: d == expiresDays,
            onTap: () => busy ? null : onExpiry?.call(d),
          ),
      ]),
      if (mailUnavailable) ...[
        const SizedBox(height: AppSpace.xs),
        AppBanner(
          key: const ValueKey('records.share.guests.unavailable'),
          icon: Icons.mark_email_unread_outlined,
          color: c.warning,
          text: t('إرسال البريد غير متاح على الخادم الآن — انسخ رابط كل ضيف وأرسله بنفسك.',
              "This server can't send e-mail right now — copy each guest's link and send it yourself."),
        ),
      ],
      const SizedBox(height: AppSpace.sm),
      AppButton(
        key: const ValueKey('records.share.guests.invite'),
        label: t('دعوة', 'Invite'),
        icon: Icons.forward_to_inbox_rounded,
        variant: AppButtonVariant.tonal,
        busy: busy,
        expand: true,
        onPressed: busy || problem != null ? null : onInvite,
      ),
      if (onOpenLink != null) ...[
        const SizedBox(height: AppSpace.md),
        Text(t('رابط للضيوف', 'Guest link'), style: AppType.section(context)),
        const SizedBox(height: 2),
        Text(
          t('رابط واحد يشغّل التسجيل لأي شخص يفتحه دون حساب، للمشاهدة فقط، بالمدة التي اخترتها أعلاه. يمكنك إلغاؤه من القائمة.',
              'One link that plays it for anyone who opens it, no account, view only, for the time picked above. Revoke it from the list.'),
          style: AppType.meta(context).copyWith(color: c.textMedium),
        ),
        const SizedBox(height: AppSpace.xs),
        AppButton(
          key: const ValueKey('records.share.guests.open_link'),
          label: hasOpenLink ? t('تحديث صلاحية رابط الضيوف', 'Update the guest link') : t('إنشاء رابط للضيوف', 'Create a guest link'),
          icon: Icons.add_link_rounded,
          variant: AppButtonVariant.secondary,
          busy: busy,
          expand: true,
          onPressed: busy ? null : onOpenLink,
        ),
      ],
    ]);
  }
}

/// The guest's page body. [player] is the video slot once Play was pressed (the page owns the controller).
class GuestRecordView extends StatelessWidget {
  const GuestRecordView({
    super.key,
    this.card,
    this.error,
    this.player,
    this.starting = false,
    this.onPlay,
    this.onRetry,
    this.showImage = true,
    this.footer,
    this.below,
  });

  /// Between the card and the footer: the lesson's course and the next courses, or the teacher's link (D-2329).
  final Widget? below;

  /// Under the card: the soft "create an account / sign in" invitation for a signed-out guest (D-844).
  final Widget? footer;

  final GuestRecordCard? card;
  final String? error;
  final Widget? player;
  final bool starting;
  final VoidCallback? onPlay;
  final VoidCallback? onRetry;
  final bool showImage;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = card;
    final Widget body;
    if (error != null) {
      body = AppEmpty(
        icon: Icons.link_off_rounded,
        title: t('الرابط غير متاح', 'Link not available'),
        message: error,
        actionLabel: onRetry == null ? null : t('إعادة المحاولة', 'Try again'),
        onAction: onRetry,
      );
    } else if (r == null) {
      body = const AppListSkeleton(items: 2);
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: ColoredBox(
              color: c.heroShade,
              child: player != null
                  ? Stack(fit: StackFit.expand, children: [
                      player!,
                      if ((r.watermark ?? '').isNotEmpty) GuestWatermark(text: r.watermark!, site: guestWatermarkSite()),
                    ])
                  : Stack(fit: StackFit.expand, children: [
                    if (showImage && r.coverUrl != null)
                      Image.network(r.coverUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
                    Center(
                      child: starting
                          ? CircularProgressIndicator(color: c.onHero)
                          : Semantics(
                              button: true,
                              label: t('تشغيل', 'Play'),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  key: const ValueKey('records.guest.play'),
                                  customBorder: const CircleBorder(),
                                  onTap: onPlay,
                                  child: Container(
                                    width: 72,
                                    height: 72,
                                    decoration: BoxDecoration(color: c.heroGlass, shape: BoxShape.circle, border: Border.all(color: c.heroGlassBorder)),
                                    child: Icon(r.audio ? Icons.graphic_eq_rounded : Icons.play_arrow_rounded, color: c.onHero, size: AppIconSize.hero),
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ]),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        Text(r.title, style: AppType.section(context).copyWith(color: c.textDark)),
        if (r.subtitle != null) ...[
          const SizedBox(height: 2),
          Text(r.subtitle!, style: AppType.bodyStrong(context).copyWith(color: c.textMedium)),
        ],
        const SizedBox(height: AppSpace.xxs),
        Text(
          [
            if (r.ownerName.isNotEmpty)
              r.video ? t('المعلم: ${r.ownerName}', 'Teacher: ${r.ownerName}') : t('شاركه معك ${r.ownerName}', 'Shared with you by ${r.ownerName}'),
            if (r.durationSeconds > 0) mmss(r.durationSeconds),
          ].join(' · '),
          style: AppType.body(context).copyWith(color: c.textMedium),
        ),
        if (r.message != null) ...[
          const SizedBox(height: AppSpace.sm),
          Container(
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: c.divider),
            ),
            child: Text(r.message!, style: AppType.body(context).copyWith(color: c.textDark)),
          ),
        ],
        const SizedBox(height: AppSpace.sm),
        Text(
          !r.personal
              ? [
                  t('للمشاهدة فقط.', 'View only.'),
                  if (r.expiresAt != null) t('الرابط صالح حتى ${AppTime.date(r.expiresAt!)}.', 'The link works until ${AppTime.date(r.expiresAt!)}.'),
                ].join(' ')
              : r.expiresAt == null
                  ? t('هذا الرابط شخصي لك — لا تشاركه.', "This link is personal — please don't forward it.")
                  : t('الرابط شخصي لك وصالح حتى ${AppTime.date(r.expiresAt!)}.', 'This personal link works until ${AppTime.date(r.expiresAt!)}.'),
          style: AppType.meta(context).copyWith(color: c.textLight),
        ),
        if (below != null) ...[
          const SizedBox(height: AppSpace.md),
          below!,
        ],
        if (footer != null) ...[
          const SizedBox(height: AppSpace.md),
          footer!,
        ],
      ]);
    }
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: AppWidth.reading.max),
        child: Padding(padding: const EdgeInsets.all(AppSpace.md), child: body),
      ),
    );
  }
}

/// The site the page is served from (the web), shown after the name; '' in the phone apps.
String guestWatermarkSite() {
  final h = Uri.base.host;
  return Uri.base.scheme.startsWith('http') && h.isNotEmpty ? h : '';
}

/// [text] (and [site]) drifting slowly over a playing video, never in the way of a tap. One slow loop: a closed path
/// over the picture in [period], parked at one place under Reduce motion and while another page is on top.
class GuestWatermark extends StatefulWidget {
  const GuestWatermark({super.key, required this.text, this.site = '', this.period = const Duration(seconds: 48)});

  final String text;
  final String site;
  final Duration period;

  @override
  State<GuestWatermark> createState() => _GuestWatermarkState();
}

class _GuestWatermarkState extends State<GuestWatermark> with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncMotionLoop(context, _drift, rest: 0.125);
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  /// A closed figure (2 : 3) over the picture, kept off the edges and the control bar.
  static Alignment _at(double v) {
    final a = 2 * math.pi * v;
    return Alignment(0.72 * math.sin(2 * a), -0.15 + 0.55 * math.sin(3 * a + 0.9));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = widget.site.isEmpty ? widget.text : '${widget.text} · ${widget.site}';
    final style = AppType.meta(context).copyWith(
      color: c.onHero.withValues(alpha: 0.38),
      fontWeight: FontWeight.w700,
      shadows: [Shadow(color: c.heroShade.withValues(alpha: 0.5), blurRadius: AppSpace.xxs)],
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _drift,
            builder: (context, child) => Align(alignment: _at(_drift.value), child: child),
            child: Transform.rotate(
              key: const ValueKey('records.guest.watermark'),
              angle: -0.18,
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.sm),
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: Directionality.of(context), style: style),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

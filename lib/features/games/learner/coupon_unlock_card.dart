// lib/features/games/learner/coupon_unlock_card.dart — the daily winner's coupon that waits for friends (Games v4 T74,
// CONTRACT §11).
//
//   CouponUnlockCard   locked: a progress bar "1 of 3 friends joined", the Share-my-link button and a live countdown
//                      to the deadline. Unlocked: the code, a countdown to the expiry and "Choose your course"
//                      (any course, or one of the allowed list). Plain values in, callbacks out (no provider)
//   unlockCountdownText  "6 days 22 hours" / "3 hours 12 min" / "12 min 05 s", the units through countText
//   UnlockRing         the progress ring (a painter; a full ring with a tick when done)
//
// The countdown is the only moving part: ONE 1-second ticker that rebuilds the countdown line alone, only while the
// card is mounted. Times of day go through AppTime; Reduce motion keeps the ring still (no sweep).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart' show pageDirection;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show appMotionOff;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/rewards/rewards_models.dart';

String _daysUnit(int n) => countText(n, ar1: 'يوم', ar2: 'يومان', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days');
String _hoursUnit(int n) => countText(n, ar1: 'ساعة', ar2: 'ساعتان', arFew: '{n} ساعات', arMany: '{n} ساعة', en1: '1 hour', en: '{n} hours');
String _minutesUnit(int n) => countText(n, ar1: 'دقيقة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 min', en: '{n} min');
String _secondsUnit(int n) => countText(n, ar1: 'ثانية', ar2: 'ثانيتان', arFew: '{n} ثوانٍ', arMany: '{n} ثانية', en1: '1 s', en: '{n} s');

/// A time left in its two biggest units; "now" at zero or below.
String unlockCountdownText(Duration d) {
  if (d <= Duration.zero) return t('انتهى الوقت', 'Time is up');
  final days = d.inDays, hours = d.inHours % 24, mins = d.inMinutes % 60, secs = d.inSeconds % 60;
  final parts = days > 0
      ? [_daysUnit(days), if (hours > 0) _hoursUnit(hours)]
      : d.inHours > 0
          ? [_hoursUnit(hours), if (mins > 0) _minutesUnit(mins)]
          : [if (d.inMinutes > 0) _minutesUnit(mins), _secondsUnit(secs)];
  return parts.join(t(' و', ' '));
}

/// "1 of 3 friends joined".
String unlockProgressText(int have, int need) => t(
      'انضم ${countText(have, ar1: 'صديق واحد', ar2: 'صديقان', arFew: '${appNumber(have)} أصدقاء', arMany: '${appNumber(have)} صديقًا', en1: '1 friend', en: '$have friends', ar0: 'لم ينضم أحد بعد', en0: 'No friends yet')} من ${appNumber(need)}',
      '$have of $need friends joined',
    );

class CouponUnlockCard extends StatefulWidget {
  const CouponUnlockCard({
    super.key,
    required this.coupon,
    this.now,
    this.courseTitles = const {},
    this.onShare,
    this.onChooseCourse,
  });

  final Coupon coupon;

  /// A fixed clock for tests and goldens (UTC); null = the real clock, ticking.
  final DateTime? now;

  /// Titles of the allowed courses (id → title), when the page has them.
  final Map<int, String> courseTitles;

  /// Share my invite link; null hides the button (referral switched off).
  final VoidCallback? onShare;

  /// "Choose your course": the page opens the list or the course catalogue.
  final VoidCallback? onChooseCourse;

  @override
  State<CouponUnlockCard> createState() => _CouponUnlockCardState();
}

class _CouponUnlockCardState extends State<CouponUnlockCard> {
  Timer? _timer;
  late final ValueNotifier<DateTime> _clock = ValueNotifier(widget.now ?? DateTime.now().toUtc());

  @override
  void initState() {
    super.initState();
    if (widget.now == null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _clock.value = DateTime.now().toUtc());
    }
  }

  @override
  void didUpdateWidget(CouponUnlockCard old) {
    super.didUpdateWidget(old);
    if (widget.now != null) _clock.value = widget.now!;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = widget.coupon;
    final need = k.unlockNeed ?? 0;
    final locked = k.status == 'locked';
    final have = locked ? k.unlockHave.clamp(0, need) : need;
    final gold = AppBlockColors.of(context, AppBlockTone.gold);
    final end = locked ? k.unlockDeadline : k.expiresAt;
    final content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(locked ? k.sourceText : k.valueText, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
        const SizedBox(height: AppSpace.xxs),
        if (locked) ...[
          // Stu2Money `.mn-lock`: what opens it, the bar, how far and how long
          Text(
            t('تنفتح حين يسجّل ${countText(need, ar1: 'صديق واحد', ar2: 'صديقان', arFew: '{n} أصدقاء', arMany: '{n} صديقًا', en1: '', en: '')} برابطك، ${_scopeText(k)}${k.validHours == null ? '' : '، وتبقى صالحة ${_hoursUnit(k.validHours!)} بعدها'}',
                'Opens when $need friends sign up with your link. ${_scopeText(k)}${k.validHours == null ? '' : ', then valid ${_hoursUnit(k.validHours!)}'}'),
            style: AppType.meta(context),
          ),
          const SizedBox(height: AppSpace.sm),
          // not AppProgressBar: the ticket measures itself (IntrinsicHeight) and that bar cannot be measured
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: need <= 0 ? 1 : have / need,
              minHeight: AppSpace.xs,
              color: c.kit.accent(AppAccent.sun).color,
              backgroundColor: c.kit.track,
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(unlockProgressText(have, need), key: const ValueKey('unlock.progress'), style: AppType.label(context)),
        ] else ...[
          Row(children: [
            UnlockRing(key: const ValueKey('unlock.ring'), have: need, need: need, done: true),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('انفتحت قسيمتك', 'Your coupon is unlocked'), style: AppType.bodyStrong(context)),
                const SizedBox(height: AppSpace.xxs),
                Text(t('اختر الدورة التي تريدها واحصل على الخصم.', 'Choose the course you want and take the discount.'), style: AppType.meta(context)),
              ]),
            ),
          ]),
          const SizedBox(height: AppSpace.sm),
          _CodeRow(code: k.code, id: k.id),
          const SizedBox(height: AppSpace.sm),
        ],
        if (end != null) _Countdown(clock: _clock, end: end, locked: locked),
        if (!locked || widget.onShare != null) const SizedBox(height: AppSpace.xs),
        if (locked && widget.onShare != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.secondary(
              key: ValueKey('rewards.coupon.${k.id}.share'),
              label: t('شارك رابط دعوتك', 'Share my invite link'),
              icon: Icons.share_rounded,
              size: AppButtonSize.sm,
              onPressed: widget.onShare,
            ),
          ),
        if (!locked && widget.onChooseCourse != null)
          AppButton.primary(
            key: ValueKey('rewards.coupon.${k.id}.choose'),
            label: t('اختر دورتك', 'Choose your course'),
            icon: Icons.school_rounded,
            expand: true,
            onPressed: widget.onChooseCourse,
          ),
    ]);
    final stub = Container(
      width: AppTouch.primary + AppSpace.xl,
      padding: const EdgeInsets.all(AppSpace.sm),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [c.kit.accent(AppAccent.sun).color, Color.lerp(c.kit.accent(AppAccent.sun).color, c.kit.deep, .2)!],
        ),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(appDigits(k.stubValue), textDirection: pageDirection, maxLines: 1, style: AppType.display(context).copyWith(color: c.kit.accent(AppAccent.sun).ink)),
        ),
        Text(locked ? t('مقفلة', 'Locked') : t('مفتوحة', 'Unlocked'), style: AppType.label(context).copyWith(color: c.kit.accent(AppAccent.sun).ink)),
      ]),
    );
    return Container(
      key: ValueKey('rewards.coupon.${k.id}.unlock'),
      foregroundDecoration: ShapeDecoration(shape: _DashedEdge(color: locked ? c.kit.accent(AppAccent.sun).color : c.success, radius: AppRadius.tile)),
      decoration: BoxDecoration(
        color: locked ? gold.surface.withValues(alpha: .35) : c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: Padding(padding: const EdgeInsets.all(AppSpace.md), child: content)),
          stub,
        ]),
      ),
    );
  }

  String _scopeText(Coupon k) {
    final ids = k.courseIds;
    if (ids == null || ids.isEmpty) return t('لدورة واحدة تختارها', 'For one course you choose');
    if (ids.length == 1) {
      final title = widget.courseTitles[ids.first];
      return title == null ? t('لدورة محددة', 'For one set course') : t('لدورة $title', 'For $title');
    }
    return t('لدورة واحدة من ${appNumber(ids.length)}', 'For one of ${ids.length} courses');
  }
}

/// "Time left to unlock: 6 days 22 hours" with the date under it; rebuilt every second on its own.
class _Countdown extends StatelessWidget {
  const _Countdown({required this.clock, required this.end, required this.locked});

  final ValueListenable<DateTime> clock;
  final DateTime end;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gold = AppBlockColors.of(context, AppBlockTone.gold);
    return Container(
      padding: locked ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: locked ? null : BoxDecoration(color: gold.surface, borderRadius: AppRadius.controlAll),
      child: Row(children: [
        if (!locked) Icon(Icons.timer_outlined, size: AppIconSize.md, color: gold.ink),
        if (!locked) const SizedBox(width: AppSpace.xs),
        Expanded(
          child: ValueListenableBuilder<DateTime>(
            valueListenable: clock,
            builder: (context, now, _) {
              final left = end.difference(now);
              return Semantics(
                container: true,
                label: '${locked ? t('الوقت المتبقي للفتح', 'Time left to unlock') : t('الوقت المتبقي للاستخدام', 'Time left to use it')}: ${unlockCountdownText(left)}',
                excludeSemantics: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    '${locked ? t('يتبقى لفتحها', 'Time left to unlock') : t('تنتهي بعد', 'Expires in')}: ${unlockCountdownText(left)}',
                    key: const ValueKey('unlock.countdown'),
                    style: locked ? AppType.meta(context).copyWith(color: gold.ink) : AppType.bodyStrong(context).copyWith(color: gold.ink),
                  ),
                  if (!locked) Text(
                    locked ? t('الموعد النهائي ${AppTime.dateTime(end)}', 'Deadline ${AppTime.dateTime(end)}') : t('صالحة حتى ${AppTime.dateTime(end)}', 'Valid until ${AppTime.dateTime(end)}'),
                    style: AppType.meta(context).copyWith(color: c.textMedium),
                  ),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _CodeRow extends StatelessWidget {
  const _CodeRow({required this.code, required this.id});

  final String code;
  final int id;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(children: [
      Expanded(
        child: Semantics(
          label: t('رمز القسيمة $code', 'Coupon code $code'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(color: c.background, borderRadius: AppRadius.controlAll, border: Border.all(color: c.divider, width: AppBorder.hairline)),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: SelectableText(code, maxLines: 1, style: AppType.bodyStrong(context).copyWith(letterSpacing: 1.5)),
            ),
          ),
        ),
      ),
      const SizedBox(width: AppSpace.xs),
      IconButton(
        key: ValueKey('rewards.coupon.$id.copy'),
        tooltip: t('نسخ الرمز', 'Copy the code'),
        icon: const Icon(Icons.copy_rounded),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: code));
          showAppNotice(t('نُسخ الرمز', 'Code copied'));
        },
      ),
    ]);
  }
}

/// The ring: [have] of [need] as an arc from the top, the number in the middle; [done] = a full ring and a tick.
/// The arc sweeps in once (a tween), still under Reduce motion.
class UnlockRing extends StatelessWidget {
  const UnlockRing({super.key, required this.have, required this.need, this.done = false});

  final int have, need;
  final bool done;

  static double get size => AppTouch.primary * 2;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gold = AppBlockColors.of(context, AppBlockTone.gold);
    final target = need <= 0 ? 1.0 : (have / need).clamp(0.0, 1.0);
    final off = appMotionOff(context);
    final fill = done ? c.success : appToneColor(context, AppTone.gold);
    return Semantics(
      label: unlockProgressText(have, need),
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: off ? target : 0, end: target),
          duration: AppMotion.of(context).slow * 3,
          curve: AppMotion.curve,
          builder: (context, v, child) => CustomPaint(
            painter: _RingPainter(progress: v, track: gold.surface, fill: fill, width: AppSpace.xs),
            child: child,
          ),
          child: Center(
            child: done
                ? Icon(Icons.check_rounded, size: AppIconSize.xl, color: c.success)
                : Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '$have', style: AppType.headline(context)),
                        TextSpan(text: ' / $need', style: AppType.meta(context)),
                      ]),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.track, required this.fill, required this.width});

  final double progress, width;
  final Color track, fill;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, p..color = track);
    if (progress > 0) canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, p..color = fill);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.track != track || old.fill != fill;
}

/// The dashed rounded outline of the locked ticket (Stu2Money `.mn-cp.lock`).
class _DashedEdge extends ShapeBorder {
  const _DashedEdge({required this.color, required this.radius});

  final Color color;
  final double radius;

  static const double _dash = AppSpace.sm, _gap = AppSpace.xs;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect, textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    for (final m in getOuterPath(rect.deflate(AppBorder.strong / 2)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += _dash + _gap) {
        canvas.drawPath(m.extractPath(d, d + _dash), p);
      }
    }
  }

  @override
  ShapeBorder scale(double t) => this;
}

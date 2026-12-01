// lib/features/engagement/milestone_share.dart — "You reached 50 % of the course!" (V5 E4b, owner decision 10).
//
//   offerMilestoneShare   called when a student's course page loads its bookmark: the highest milestone crossed
//                         (50 or 100) that this device has not offered yet asks the server for its share
//                         (POST /courses/{id}/milestones/{m}/share, idempotent) and opens [MilestoneShareSheet] once.
//                         A milestone the server does not know / the student has not reached is remembered and
//                         dropped quietly; a network failure is tried again on the next visit. Kill switch
//                         engage.share_reward.
//   MilestoneShareSheet   confetti (AppBurst, nothing under Reduce motion), the share card, the coupon when the server
//                         gave one (409 reward_cap: none, the share still works) and Share.
//   MilestoneShareCard    plain values, drawn inside a RepaintBoundary: the picture that is shared (course, milestone,
//                         the student's first name, the app's logo and the link).
//   milestoneShareText    the text that goes with it (always carries the link).
library;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_identity.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_share_sheet.dart' show kShareLinksKey, showAppShareSheet;
import 'package:flutter_education_app/design/motion/motion_burst.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engagement_api.dart';

/// The milestones a student can cross, highest first (the server may accept fewer: owner decision 10).
const kStudentMilestones = [100, 50];

/// The highest milestone of [percent] (0-100) not in [offered], or null.
int? milestoneToOffer(int percent, Set<int> offered) {
  for (final m in kStudentMilestones) {
    if (percent >= m) return offered.contains(m) ? null : m;
  }
  return null;
}

/// The app's name on a shared card / text: the admin-set identity, else the product name.
String appShareName() => AppIdentity.instance.name.isNotEmpty ? AppIdentity.instance.name : 'NextBrain';

/// The words shared with the picture; [url] is always in it.
String milestoneShareText({required String course, required int milestone, required String url}) {
  final s = (milestone >= 100 ? 'v5_engage_ms_share_done' : 'v5_engage_ms_share_text').tr
      .replaceAll('{p}', '$milestone')
      .replaceAll('{course}', course.trim())
      .replaceAll('{app}', appShareName());
  return '$s\n$url';
}

String _firstName(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  return parts.isEmpty ? '' : parts.first;
}

/// The device's memory of offered milestones, per user and course.
class MilestoneMemory {
  MilestoneMemory._();

  static String _key(int user, int course) => 'v5_engage_ms.$user.$course';

  static Future<Set<int>> offered(int user, int course) async {
    try {
      final p = await SharedPreferences.getInstance();
      return {for (final s in p.getStringList(_key(user, course)) ?? const <String>[]) ?int.tryParse(s)};
    } catch (_) {
      return {};
    }
  }

  /// Remembers [ms] (a 100 % celebration also closes the 50 % one).
  static Future<void> remember(int user, int course, Iterable<int> ms) async {
    try {
      final p = await SharedPreferences.getInstance();
      final have = await offered(user, course);
      await p.setStringList(_key(user, course), [for (final m in {...have, ...ms}) '$m']);
    } catch (_) {
      // a device without storage asks the server again next time (idempotent there)
    }
  }
}

final Set<int> _busy = {};

/// Replaces the server call (tests, renders).
@visibleForTesting
Future<MilestoneShare> Function(int courseId, int milestone)? milestoneShareCall;

/// Offers the share of the highest milestone of [courseId] crossed at [progress] (0..1), once per device. Never throws.
Future<void> offerMilestoneShare(BuildContext context, int courseId, double progress, {required String courseTitle}) async {
  if (GuestState.active || engageOff(kEngageShareRewardKey) || _busy.contains(courseId)) return;
  UserModel? user;
  try {
    user = context.read<MyAuthProvider>().currentUser;
  } catch (_) {
    return;
  }
  if (user == null || user.role != 'student') return;
  final percent = (progress * 100).floor();
  if (percent < kStudentMilestones.last) return;
  _busy.add(courseId);
  try {
    final offered = await MilestoneMemory.offered(user.id, courseId);
    final m = milestoneToOffer(percent, offered);
    if (m == null) return;
    MilestoneShare share;
    try {
      share = await (milestoneShareCall ?? const EngagementApi().shareMilestone)(courseId, m);
    } catch (e) {
      final err = ApiException.from(e);
      // the server does not offer this one (a milestone it does not list, not reached there, not enrolled): drop it
      if (err.statusCode == 403 || err.statusCode == 404) await MilestoneMemory.remember(user.id, courseId, [m]);
      return;
    }
    if (share.shareUrl.isEmpty) return;
    await MilestoneMemory.remember(user.id, courseId, kStudentMilestones.where((x) => x <= m));
    if (!context.mounted) return;
    await showAppSheet<void>(
      context,
      (_) => MilestoneShareSheet(share: share, course: courseTitle, student: _firstName(user!.name)),
    );
  } finally {
    _busy.remove(courseId);
  }
}

class MilestoneShareSheet extends StatefulWidget {
  const MilestoneShareSheet({super.key, required this.share, required this.course, this.student = ''});

  final MilestoneShare share;
  final String course, student;

  @override
  State<MilestoneShareSheet> createState() => _MilestoneShareSheetState();
}

class _MilestoneShareSheetState extends State<MilestoneShareSheet> {
  final _card = GlobalKey();
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppBurst.fire(context, BurstMoment.levelUp, anchor: _card);
    });
  }

  Future<Uint8List?> _png() async {
    try {
      final b = _card.currentContext?.findRenderObject();
      if (b is! RenderRepaintBoundary) return null;
      final img = await b.toImage(pixelRatio: 2);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<void> _share() async {
    final s = widget.share;
    final text = milestoneShareText(course: widget.course, milestone: s.milestone, url: s.shareUrl);
    setState(() => _sharing = true);
    try {
      if (kIsWeb) {
        await showAppShareSheet(context, url: s.shareUrl, title: widget.course);
        return;
      }
      final png = await _png();
      await SharePlus.instance.share(ShareParams(
        text: text,
        subject: widget.course,
        files: png == null ? null : [XFile.fromData(png, name: 'nextbrain-${s.milestone}.png', mimeType: 'image/png')],
      ));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      showAppNotice('v5_engage_ms_copied'.tr);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.share;
    final coupon = s.coupon;
    return AppSheetContent(
      tone: AppTone.brand,
      icon: Icons.celebration_rounded,
      title: (s.milestone >= 100 ? 'v5_engage_ms_title_done' : 'v5_engage_ms_title').tr.replaceAll('{p}', '${s.milestone}'),
      subtitle: 'v5_engage_ms_sub'.tr,
      children: [
        RepaintBoundary(
          key: _card,
          child: MilestoneShareCard(course: widget.course, milestone: s.milestone, student: widget.student, url: s.shareUrl),
        ),
        const SizedBox(height: AppSpace.md),
        if (coupon != null)
          MilestoneCouponView(coupon: coupon)
        else if (s.capped)
          AppBanner(icon: Icons.info_outline_rounded, text: 'v5_engage_ms_capped'.tr),
        const SizedBox(height: AppSpace.md),
        if (!AppConfig.disableList.contains(kShareLinksKey))
          AppButton.primary(
            key: const ValueKey('v5.engage.ms.share'),
            label: 'v5_engage_ms_share'.tr,
            icon: Icons.share_rounded,
            busy: _sharing,
            expand: true,
            onPressed: _sharing ? null : _share,
          ),
        const SizedBox(height: AppSpace.xs),
        AppButton.ghost(
          key: const ValueKey('v5.engage.ms.close'),
          label: 'v5_engage_ms_later'.tr,
          expand: true,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}

/// The shared picture (plain values): a brand block with the milestone, the course, who reached it, the logo and
/// the link.
class MilestoneShareCard extends StatelessWidget {
  const MilestoneShareCard({super.key, required this.course, required this.milestone, this.student = '', this.url = '', this.logoUrl, this.appName});

  final String course, student, url;
  final int milestone;

  /// Default: the admin-set identity (AppIdentity).
  final String? logoUrl, appName;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final id = AppIdentity.instance;
    final logo = logoUrl ?? id.logoUrl;
    final name = appName ?? appShareName();
    final ink = c.onHero;
    final who = student.trim().isEmpty
        ? (milestone >= 100 ? 'v5_engage_ms_card_done_anon' : 'v5_engage_ms_card_anon').tr
        : (milestone >= 100 ? 'v5_engage_ms_card_done' : 'v5_engage_ms_card').tr.replaceAll('{name}', student.trim());
    return Semantics(
      label: '$who ${course.trim()} $milestone%',
      child: Container(
        key: const ValueKey('v5.engage.ms.card'),
        padding: const EdgeInsets.all(AppSpace.lg),
        decoration: BoxDecoration(color: c.primary, borderRadius: AppRadius.blockAll),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Container(
              width: AppTouch.min,
              height: AppTouch.min,
              decoration: BoxDecoration(color: c.heroGlass, borderRadius: AppRadius.cardAll, border: Border.all(color: c.heroGlassBorder)),
              clipBehavior: Clip.antiAlias,
              child: logo == null || logo.isEmpty
                  ? Icon(Icons.school_rounded, color: ink, size: AppIconSize.lg)
                  : AppNetworkImage(url: logo, width: AppTouch.min, height: AppTouch.min, fit: BoxFit.contain),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: ink)),
            ),
          ]),
          const SizedBox(height: AppSpace.lg),
          Text('$milestone%', style: AppType.figureLarge(context).copyWith(color: ink)),
          const SizedBox(height: AppSpace.xxs),
          Text(who, style: AppType.body(context).copyWith(color: c.onHeroMuted)),
          const SizedBox(height: AppSpace.xxs),
          Text(course.trim(), maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.headline(context).copyWith(color: ink)),
          if (url.isNotEmpty) ...[
            const SizedBox(height: AppSpace.md),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(url, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
            ),
          ],
        ]),
      ),
    );
  }
}

/// The coupon the share earned: its value, code (copy) and when it ends.
class MilestoneCouponView extends StatelessWidget {
  const MilestoneCouponView({super.key, required this.coupon});

  final MilestoneCoupon coupon;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: coupon.code));
    showAppNotice('v5_engage_ms_code_copied'.tr);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final value = (coupon.percent ? 'v5_engage_ms_off_pct' : 'v5_engage_ms_off').tr.replaceAll('{v}', coupon.valueText);
    final ends = coupon.expiresAt;
    return AppCard(
      key: const ValueKey('v5.engage.ms.coupon'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.local_offer_rounded, color: c.primary, size: AppIconSize.lg),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(value, style: AppType.section(context))),
        ]),
        const SizedBox(height: AppSpace.xs),
        Row(children: [
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              alignment: AlignmentDirectional.centerStart,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
              decoration: BoxDecoration(color: c.inputBg, borderRadius: AppRadius.controlAll, border: Border.all(color: c.divider)),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: SelectableText(coupon.code, key: const ValueKey('v5.engage.ms.code'), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          AppButton.tonal(
            key: const ValueKey('v5.engage.ms.copy'),
            label: 'v5_engage_ms_copy'.tr,
            icon: Icons.copy_rounded,
            onPressed: _copy,
          ),
        ]),
        if (ends != null) ...[
          const SizedBox(height: AppSpace.xs),
          Text('v5_engage_ms_ends'.tr.replaceAll('{when}', AppTime.dateTime(ends)),
              key: const ValueKey('v5.engage.ms.ends'), style: AppType.meta(context)),
        ],
      ]),
    );
  }
}

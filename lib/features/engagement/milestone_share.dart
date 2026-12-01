// lib/features/engagement/milestone_share.dart — "You reached 50 % of the course!" (V5 E4b, owner decision 10).
//
//   offerMilestoneShare   called when a student's course page loads its bookmark: the highest milestone crossed
//                         (the server's list, default 50 / 100) that this device has not offered yet asks the server
//                         for its share (POST /courses/{id}/milestones/{m}/share, idempotent) and opens
//                         [MilestoneShareSheet] once, only when the server made it now and the page is on top. A
//                         milestone the server does not know / the student has not reached is remembered and the
//                         next lower one tried; a network failure is tried again on the next visit. Kill switch
//                         engage.share_reward.
//   MilestoneShareSheet   confetti (AppBurst, nothing under Reduce motion), the share card, the coupon when the server
//                         gave one (by kind: percent / fixed / points, locked, used; 409 reward_cap: none, the share
//                         still works) and Share.
//   MilestoneShareCard    plain values, drawn inside a RepaintBoundary: the picture that is shared (course, milestone,
//                         the student's first name, the app's logo and the link).
//   milestoneShareText    the text that goes with it (always carries the link).
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_identity.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_share_sheet.dart' show kShareLinksKey, showAppShareSheet;
import 'package:flutter_education_app/design/motion/motion_burst.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/rewards/rewards_models.dart' show rewardsMoney;
import 'package:flutter_education_app/utils/widget/app_network_image.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engagement_api.dart';

/// The milestones the server offers when it has not said otherwise (owner decision 10). The 404 milestone_unknown
/// answer names the configured ones (`milestones`), kept for the app's run in [milestoneList].
const kStudentMilestones = [50, 100];

List<int> _serverMilestones = kStudentMilestones;

/// The milestones asked for now: the server's list once a 404 named it, else [kStudentMilestones].
List<int> get milestoneList => _serverMilestones;

/// Forgets the server's list (tests).
@visibleForTesting
void resetMilestoneList() => _serverMilestones = kStudentMilestones;

/// The highest milestone of [ms] (default [milestoneList]) that [percent] (0-100) reached and [offered] does not hold,
/// or null. A remembered (refused or celebrated) one never blocks a lower one.
int? milestoneToOffer(int percent, Set<int> offered, [List<int>? ms]) {
  final list = [...(ms ?? milestoneList)]..sort((x, y) => y.compareTo(x));
  for (final m in list) {
    if (percent >= m && !offered.contains(m)) return m;
  }
  return null;
}

/// The `milestones` of a 404 milestone_unknown body (a list or "25,50"), sorted; null when it names none.
List<int>? milestonesFromError(ApiException err) {
  final body = ApiException.asMap(err.body);
  final detail = body?['detail'];
  final raw = (detail is Map ? detail['milestones'] : null) ?? body?['milestones'];
  final parts = raw is List ? raw : (raw is String ? raw.split(',') : const []);
  final out = <int>{
    for (final p in parts)
      if ((p is num ? p.toInt() : int.tryParse('$p'.trim())) case final int v when v > 0 && v <= 100) v,
  }.toList()
    ..sort();
  return out.isEmpty ? null : out;
}

/// The app's name on a shared card / text: the admin-set identity, else the product name.
String appShareName() => AppIdentity.instance.name.isNotEmpty ? AppIdentity.instance.name : 'NextBrain';

/// The shared picture's file name: the app's share name as a slug, then the milestone ("nextbrain-50.png").
String milestoneShareFileName(int milestone) {
  final slug = appShareName()
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return '${slug.isEmpty ? 'share' : slug}-$milestone.png';
}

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

/// The device's memory of offered milestones, per user and course, and of the celebrations whose coupon may be
/// asked for ONE more time (the share came without one).
class MilestoneMemory {
  MilestoneMemory._();

  static String _key(int user, int course) => 'v5_engage_ms.$user.$course';
  static String _retryKey(int user, int course) => 'v5_engage_ms_cp.$user.$course';

  static Future<Set<int>> _read(String key) async {
    try {
      final p = await SharedPreferences.getInstance();
      return {for (final s in p.getStringList(key) ?? const <String>[]) ?int.tryParse(s)};
    } catch (_) {
      return {};
    }
  }

  static Future<void> _write(String key, Set<int> v) async {
    try {
      final p = await SharedPreferences.getInstance();
      if (v.isEmpty) {
        await p.remove(key);
      } else {
        await p.setStringList(key, [for (final m in v) '$m']);
      }
    } catch (_) {
      // a device without storage asks the server again next time (idempotent there)
    }
  }

  static Future<Set<int>> offered(int user, int course) => _read(_key(user, course));

  /// Remembers [ms] (a 100 % celebration also closes the lower ones).
  static Future<void> remember(int user, int course, Iterable<int> ms) async =>
      _write(_key(user, course), {...await offered(user, course), ...ms});

  /// The celebrations that came without a coupon and may ask for it once more.
  static Future<Set<int>> couponRetry(int user, int course) => _read(_retryKey(user, course));

  static Future<void> setCouponRetry(int user, int course, Set<int> ms) => _write(_retryKey(user, course), ms);
}

final Set<int> _busy = {};

/// Replaces the server call (tests, renders).
@visibleForTesting
Future<MilestoneShare> Function(int courseId, int milestone)? milestoneShareCall;

/// The milestones a celebration of [m] closes: every known one up to it.
Iterable<int> _upTo(int m) => {...milestoneList, ...kStudentMilestones, m}.where((x) => x <= m);

/// Offers the share of the highest milestone of [courseId] crossed at [progress] (0..1), once per device. Never throws.
///
///   * the milestones asked for are the server's (a 404 names them); a refused one (403 / 404) is remembered and
///     the next lower one is tried at once;
///   * the sheet opens only when the server made the share now (`created`; an old server does not say: it opens)
///     and the course page is still the top route; a covered page remembers nothing, the next visit asks again;
///   * 409 reward_cap opens the sheet without a coupon and remembers nothing (a later month may pay);
///   * a share without a coupon is remembered, and its coupon is asked for ONE more time on a later visit, quietly.
Future<void> offerMilestoneShare(BuildContext context, int courseId, double progress, {required String courseTitle}) async {
  if (GuestState.active || engageOff(kEngageShareRewardKey) || _busy.contains(courseId)) return;
  UserModel? user;
  try {
    user = context.read<MyAuthProvider>().currentUser;
  } catch (_) {
    return;
  }
  if (user == null || user.role != 'student') return;
  final uid = user.id;
  final percent = (progress * 100).floor();
  final call = milestoneShareCall ?? const EngagementApi().shareMilestone;
  _busy.add(courseId);
  try {
    final offered = await MilestoneMemory.offered(uid, courseId);
    MilestoneShare? share;
    var asked = 0;
    for (var tries = 0; tries < 4 && share == null; tries++) {
      final m = milestoneToOffer(percent, offered);
      if (m == null) break;
      asked = m;
      try {
        share = await call(courseId, m);
      } catch (e) {
        final err = ApiException.from(e);
        if (err.statusCode != 403 && err.statusCode != 404) return; // a network failure: the next visit asks again
        // the server does not offer this one (a milestone it does not list, not reached there): drop it, try lower
        if (err.statusCode == 404) {
          final list = milestonesFromError(err);
          if (list != null) _serverMilestones = list;
        }
        offered.add(m);
        await MilestoneMemory.remember(uid, courseId, [m]);
      }
    }
    if (share == null) {
      await _retryCoupon(uid, courseId, call);
      return;
    }
    if (share.shareUrl.isEmpty) return;
    final m = share.milestone > 0 ? share.milestone : asked;
    if (share.created == false) {
      // made before (another device, or a visit whose sheet never opened): remembered, no sheet
      await MilestoneMemory.remember(uid, courseId, _upTo(m));
      return;
    }
    if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return; // covered: the next visit offers it
    // the celebration is shown once; a capped share or one with no coupon (rule off then) gets ONE quiet coupon retry
    await MilestoneMemory.remember(uid, courseId, _upTo(m));
    if (share.coupon == null || share.capped) {
      await MilestoneMemory.setCouponRetry(uid, courseId, {...await MilestoneMemory.couponRetry(uid, courseId), m});
    }
    if (!context.mounted) return;
    final shown = share;
    // not awaited: the course is free again while the sheet is open (all is remembered already)
    unawaited(showAppSheet<void>(
      context,
      (_) => MilestoneShareSheet(share: shown, course: courseTitle, student: _firstName(user!.name)),
    ));
  } finally {
    _busy.remove(courseId);
  }
}

/// The one later ask for a celebration's coupon: no sheet (the server sends its own coupon notice). Never throws.
Future<void> _retryCoupon(int uid, int courseId, Future<MilestoneShare> Function(int, int) call) async {
  final retry = await MilestoneMemory.couponRetry(uid, courseId);
  if (retry.isEmpty) return;
  await MilestoneMemory.setCouponRetry(uid, courseId, {}); // once, whatever the answer
  try {
    await call(courseId, retry.reduce((a, b) => a > b ? a : b));
  } catch (_) {
    // quiet: the celebration already happened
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
  final _card = GlobalKey(), _shareButton = GlobalKey();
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

  Rect? _origin() {
    final b = _shareButton.currentContext?.findRenderObject();
    if (b is! RenderBox || !b.hasSize) return null;
    return b.localToGlobal(Offset.zero) & b.size;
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
        files: png == null ? null : [XFile.fromData(png, name: milestoneShareFileName(s.milestone), mimeType: 'image/png')],
        sharePositionOrigin: _origin(), // the iPad's share popover points at the button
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
          KeyedSubtree(
            key: _shareButton,
            child: AppButton.primary(
              key: const ValueKey('v5.engage.ms.share'),
              label: 'v5_engage_ms_share'.tr,
              icon: Icons.share_rounded,
              busy: _sharing,
              expand: true,
              onPressed: _sharing ? null : _share,
            ),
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

/// The reward the share earned, by kind: money off (percent, with its cap; fixed, in its currency) with the code to
/// copy and when it ends; points added to the balance (no code); a locked coupon waits for friends (no code yet); a
/// used one says so. The code is shown only with an end date ([MilestoneCoupon.copyable]).
class MilestoneCouponView extends StatelessWidget {
  const MilestoneCouponView({super.key, required this.coupon});

  final MilestoneCoupon coupon;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: coupon.code));
    showAppNotice('v5_engage_ms_code_copied'.tr);
  }

  String get _valueLine {
    if (coupon.points) return 'v5_engage_ms_points'.tr.replaceAll('{v}', rewardsMoney(coupon.value));
    if (coupon.percent) {
      final max = coupon.maxDiscount;
      return max == null
          ? 'v5_engage_ms_off_pct'.tr.replaceAll('{v}', coupon.valueText)
          : 'v5_engage_ms_off_pct_max'.tr.replaceAll('{v}', coupon.valueText).replaceAll('{max}', rewardsMoney(max, coupon.currency));
    }
    return 'v5_engage_ms_off'.tr.replaceAll('{v}', rewardsMoney(coupon.value, coupon.currency));
  }

  String? get _stateLine {
    if (coupon.points) return null;
    if (coupon.locked) {
      final n = coupon.unlockNeed;
      if (n == null || n <= 0) return 'v5_engage_ms_locked'.tr;
      return 'v5_engage_ms_locked_n'.tr.replaceAll(
          '{friends}', countText(n, ar1: 'صديق واحد', ar2: 'صديقين', arFew: '{n} أصدقاء', arMany: '{n} صديقًا', en1: '1 friend', en: '{n} friends'));
    }
    if (coupon.redeemed) return 'v5_engage_ms_redeemed'.tr;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ends = coupon.expiresAt;
    final state = _stateLine;
    final icon = coupon.points
        ? Icons.stars_rounded
        : coupon.locked
            ? Icons.lock_outline_rounded
            : Icons.local_offer_rounded;
    return AppCard(
      key: const ValueKey('v5.engage.ms.coupon'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: c.primary, size: AppIconSize.lg),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(_valueLine, key: const ValueKey('v5.engage.ms.value'), style: AppType.section(context))),
        ]),
        if (state != null) ...[
          const SizedBox(height: AppSpace.xs),
          Text(state, key: const ValueKey('v5.engage.ms.state'), style: AppType.body(context)),
        ],
        if (coupon.copyable && ends != null) ...[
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
          const SizedBox(height: AppSpace.xs),
          Text('v5_engage_ms_ends'.tr.replaceAll('{when}', AppTime.dateTime(ends)), key: const ValueKey('v5.engage.ms.ends'), style: AppType.meta(context)),
        ],
      ]),
    );
  }
}

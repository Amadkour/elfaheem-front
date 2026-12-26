// lib/features/records/guest_video_parts.dart — the plain-values parts of the guest video page (D-2328 … D-2330):
// no VideoPlayerController, no ApiClient, no provider, no listen session, so test/ui/guest_video_parts_test.dart
// pumps them with the layout harness. record_guest_page.dart (G2) feeds them.
//
//   GuestCourse          the card's optional `course` / `next_courses[]` block (public fields only, D-2329)
//   GuestPlayerControls  the player's bar: play / pause (reload on a stream error), ±10 s, the scrub slot, Audio
//                        only, Full screen — a null callback hides its button; media bar LTR (D-312); under 360 px
//                        the ±10 s go first, then the scrub shrinks
//   GuestAudioCover      "Audio only" over the SAME picture: a petrol + orange audio stage and the drifting
//                        watermark (no second stream, no background session)
//   GuestCourseCard      "This lesson is from a course": cover, name, teacher, price, "See the whole course"
//   GuestNextCourses     "Courses that come after this one": a sideways row, nothing when empty
//   GuestEndCard         over the player at the end: ONE filled "Subscribe to the course", up to two next courses,
//                        "Watch again"; the teacher's page or Watch again alone without a course; below 300 high
//                        the next rows go, below 240 the cover too
//   GuestTeacherLink     the teacher's public page when there is no course to show
//   GuestCodeGate        a coded link (D-2331): lock mark, heading, the video, ONE code field, "Open the video"
library;

import 'package:flutter_education_app/core/app_market.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency, AppCurrencyX;
import 'package:flutter_education_app/features/records/records_guests_parts.dart' show GuestWatermark;
import 'package:flutter_education_app/features/sessions/video/vod_player_parts.dart' show VodInk, vodText;
import 'package:flutter_education_app/utils/widget/app_network_image.dart' show AppNetworkImage;

/// The kill switch of the course card, the next courses and the end card's offers (D-2329).
const kGuestRecommendFeatureKey = 'materials.guest_recommend';

bool get guestRecommendOn => !AppConfig.disableList.contains(kGuestRecommendFeatureKey);

double _num(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

String? _str(Object? v) {
  final s = v is String ? v.trim() : null;
  return s == null || s.isEmpty ? null : s;
}

/// A course as the guest card carries it: `id`, `name_ar`, `name_en`, `image_url`, `is_free`, `price`,
/// `final_price`, `currency`, `teacher: {name, image_url, username}`.
class GuestCourse {
  GuestCourse({
    required this.id,
    required this.name,
    this.imageUrl,
    this.teacherName,
    this.teacherImage,
    this.teacherUsername,
    this.isFree = false,
    this.price = 0,
    this.finalPrice = 0,
    this.currency = AppMarket.fallbackCurrency,
  });

  final int id;
  final String name;
  final String? imageUrl, teacherName, teacherImage, teacherUsername;
  final bool isFree;
  final double price, finalPrice;
  final String currency;

  /// Null for anything that is not a course with an id and a name.
  static GuestCourse? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'] is num ? (j['id'] as num).toInt() : int.tryParse('${j['id']}');
    if (id == null || id <= 0) return null;
    final ar = _str(j['name_ar']), en = _str(j['name_en']), plain = _str(j['name']);
    final name = (AppConfig.lang == 'ar' ? (ar ?? en) : (en ?? ar)) ?? plain;
    if (name == null) return null;
    final teacher = j['teacher'] is Map ? j['teacher'] as Map : const {};
    final price = _num(j['price']);
    final finalPrice = j['final_price'] == null ? price : _num(j['final_price']);
    return GuestCourse(
      id: id,
      name: name,
      imageUrl: _str(j['image_url']),
      teacherName: _str(teacher['name']),
      teacherImage: _str(teacher['image_url']),
      teacherUsername: _str(teacher['username']),
      isFree: j['is_free'] == true || (price <= 0 && finalPrice <= 0),
      price: price,
      finalPrice: finalPrice,
      currency: _str(j['currency']) ?? AppMarket.currencyCode,
    );
  }

  /// Every course of [j] (a list) that parses, in order.
  static List<GuestCourse> listFrom(Object? j) =>
      j is List ? [for (final e in j) ?fromJson(e)] : const [];

  AppCurrency get _currency => AppCurrencyX.fromCode(currency);

  /// The price to pay, as every price in the app reads (`coursePriceLabel`).
  String priceLabel() => coursePriceLabel(_currency, isFree ? 0 : finalPrice);

  /// The price before a discount, null without one.
  String? get wasLabel => !isFree && price > finalPrice && finalPrice > 0 ? coursePriceLabel(_currency, price) : null;

  /// "Free" (a course is feminine in Arabic) or the price.
  String get shownPrice => isFree ? 'gv_free'.tr : priceLabel();
}

// ── The player's bar ─────────────────────────────────────────────────────────

/// The guest player's bar (today's look: the hero shade at 0.72, the on-hero ink). [scrub] is the progress slot (G2:
/// the controller's VideoProgressIndicator). A null [onReload] / [onAudioOnly] / [onFullscreen] hides its button.
class GuestPlayerControls extends StatelessWidget {
  const GuestPlayerControls({
    super.key,
    required this.playing,
    required this.hasError,
    required this.scrub,
    required this.onPlayPause,
    required this.onBack10,
    required this.onForward10,
    this.onReload,
    this.audioOnly = false,
    this.onAudioOnly,
    this.onFullscreen,
  });

  final bool playing;
  final bool hasError;
  final Widget scrub;
  final VoidCallback onPlayPause;
  final VoidCallback onBack10;
  final VoidCallback onForward10;
  final VoidCallback? onReload;
  final bool audioOnly;
  final VoidCallback? onAudioOnly;
  final VoidCallback? onFullscreen;

  /// Below this the ±10 s buttons give their room to the scrub.
  static const double skipMinWidth = 360;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget button(Key key, IconData icon, String tip, VoidCallback onTap) => IconButton(
          key: key,
          tooltip: tip,
          constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
          icon: Icon(icon, color: c.onHero),
          onPressed: onTap,
        );
    final reload = hasError ? onReload : null;
    return Directionality(
      textDirection: TextDirection.ltr, // media controls run left → right in every language (D-312)
      child: ColoredBox(
        color: c.heroShade.withValues(alpha: 0.72),
        child: LayoutBuilder(builder: (context, box) {
          final skips = box.maxWidth >= skipMinWidth;
          return Row(children: [
            if (reload != null)
              button(const ValueKey('gv.reload'), Icons.refresh_rounded, t('إعادة التحميل', 'Reload'), reload)
            else
              button(
                const ValueKey('gv.play'),
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                playing ? t('إيقاف مؤقت', 'Pause') : t('تشغيل', 'Play'),
                onPlayPause,
              ),
            if (skips) ...[
              button(const ValueKey('gv.back10'), Icons.replay_10_rounded, t('رجوع 10 ثوانٍ', 'Back 10 s'), onBack10),
              button(const ValueKey('gv.fwd10'), Icons.forward_10_rounded, t('تقديم 10 ثوانٍ', 'Forward 10 s'), onForward10),
            ],
            Expanded(
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs), child: scrub),
            ),
            if (onAudioOnly != null)
              button(
                const ValueKey('gv.audio'),
                audioOnly ? Icons.videocam_rounded : Icons.headphones_rounded,
                audioOnly ? 'gv_audio_back'.tr : 'gv_audio_only'.tr,
                onAudioOnly!,
              ),
            if (onFullscreen != null)
              button(const ValueKey('gv.fullscreen'), Icons.fullscreen_rounded, 'fullscreen'.tr, onFullscreen!),
          ]);
        }),
      ),
    );
  }
}

/// "Audio only": a petrol + orange audio stage over the picture, with the drifting [watermark] (and [site]).
class GuestAudioCover extends StatelessWidget {
  const GuestAudioCover({super.key, this.watermark, this.site = ''});

  final String? watermark;
  final String site;

  @override
  Widget build(BuildContext context) {
    final w = watermark ?? '';
    return Stack(key: const ValueKey('gv.audioCover'), fit: StackFit.expand, children: [
      const _GuestAudioStage(),
      if (w.isNotEmpty) GuestWatermark(text: w, site: site),
    ]);
  }
}

/// The course player's audio stage in the brand's two colours only (petrol + orange, no kit accents): a deep petrol
/// glow, a petrol / orange disc with a dark hole, orange equaliser bars and "listening to the sound only". On a short
/// or narrow stage the disc shrinks and the line goes.
class _GuestAudioStage extends StatelessWidget {
  const _GuestAudioStage();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final petrol = c.primary;
    final orange = c.accent2Base;
    return LayoutBuilder(builder: (context, box) {
      final small = box.maxHeight < 300 || box.maxWidth < 420;
      final disc = small ? AppDashSize.disc : AppDashSize.ring * 2 + AppSpace.md + AppBorder.focus;
      final hole = disc * 0.32;
      final light = Color.lerp(petrol, VodInk.textHigh, 0.35)!;
      const bars = [0.35, 0.8, 0.5, 1.0, 0.45, 0.7, 0.3, 0.9, 0.55, 0.4, 0.75, 0.3];
      final barH = small ? AppIconSize.md : AppSpace.xl - AppSpace.xxs;
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.2),
            radius: 0.9,
            colors: [Color.lerp(petrol, VodInk.letterbox, 0.45)!, VodInk.letterbox],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                key: const ValueKey('gv.audioDisc'),
                width: disc,
                height: disc,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(colors: [petrol, orange, light, orange, petrol]),
                  boxShadow: [BoxShadow(color: orange.withValues(alpha: 0.30), blurRadius: AppSpace.xxxl - AppSpace.xxs)],
                ),
                child: Center(
                  child: Container(
                    width: hole,
                    height: hole,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: VodInk.letterbox,
                      border: Border.all(color: VodInk.ink(0.2), width: small ? AppBorder.line : AppSpace.xs - AppBorder.focus),
                    ),
                  ),
                ),
              ),
              SizedBox(height: small ? AppSpace.xs : AppSpace.md + AppBorder.focus),
              ExcludeSemantics(
                child: SizedBox(
                  height: barH,
                  child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (final (i, h) in bars.indexed) ...[
                      if (i > 0) const SizedBox(width: AppSpace.xxs),
                      Container(
                        width: AppSpace.xxs,
                        height: barH * h,
                        decoration: BoxDecoration(color: orange, borderRadius: BorderRadius.circular(AppBorder.focus)),
                      ),
                    ],
                  ]),
                ),
              ),
              if (!small) ...[
                const SizedBox(height: AppSpace.md + AppBorder.focus),
                Text('sb_learn_player_audio_line'.tr,
                    textAlign: TextAlign.center, style: vodText(AppType.section(context)).copyWith(fontWeight: FontWeight.w700)),
              ],
            ]),
          ),
        ),
      );
    });
  }
}

// ── The course ───────────────────────────────────────────────────────────────

/// A course's cover: the picture, or the book mark on the primary tint.
class _Cover extends StatelessWidget {
  const _Cover({required this.url, required this.width});

  final String? url;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final h = width * 9 / 16;
    final mark = Container(
      width: width,
      height: h,
      color: c.primaryTint,
      alignment: Alignment.center,
      child: Icon(Icons.menu_book_rounded, color: c.primary, size: AppIconSize.lg),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: url == null
          ? mark
          : AppNetworkImage(url: url!, width: width, height: h, heroTag: Object(), fallback: mark),
    );
  }
}

/// The price: the orange mark, the old price struck through after a discount.
class _Price extends StatelessWidget {
  const _Price({required this.course, this.onDark = false});

  final GuestCourse course;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mark = onDark ? (c.kit.cta ?? c.kit.warm) : (c.kit.spark?.color ?? c.primary);
    final was = course.wasLabel;
    return Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Text(course.shownPrice, style: AppType.bodyStrong(context).copyWith(color: mark, fontWeight: FontWeight.w800)),
      if (was != null)
        Text(was,
            style: AppType.meta(context).copyWith(
              color: onDark ? VodInk.textSoft : c.textLight,
              decoration: TextDecoration.lineThrough,
            )),
    ]);
  }
}

/// "This lesson is from a course" under the player: cover, name, teacher, price and "See the whole course".
/// [compact]: one tappable row (the next-courses strip).
class GuestCourseCard extends StatelessWidget {
  const GuestCourseCard({super.key, required this.course, required this.onOpen, this.compact = false});

  final GuestCourse course;
  final VoidCallback onOpen;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = Text(course.name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: (compact ? AppType.bodyStrong(context) : AppType.section(context)).copyWith(color: c.textDark));
    final teacher = course.teacherName == null
        ? null
        : Text(course.teacherName!,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium));
    if (compact) {
      return AppCard(
        key: ValueKey('gv.next.${course.id}'),
        onTap: onOpen,
        padding: const EdgeInsets.all(AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          LayoutBuilder(builder: (context, box) => _Cover(url: course.imageUrl, width: box.maxWidth)),
          const SizedBox(height: AppSpace.xs),
          name,
          ?teacher,
          const SizedBox(height: AppSpace.xxs),
          _Price(course: course),
        ]),
      );
    }
    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('gv_course_kicker'.tr, style: AppType.label(context).copyWith(color: c.primary, fontWeight: FontWeight.w700)),
      const SizedBox(height: AppSpace.xxs),
      name,
      if (teacher != null) ...[const SizedBox(height: AppSpace.hair), teacher],
      const SizedBox(height: AppSpace.xs),
      _Price(course: course),
      const SizedBox(height: AppSpace.sm),
      AppButton.primary(
        key: const ValueKey('gv.course.open'),
        label: 'gv_course_open'.tr,
        trailingIcon: Icons.arrow_forward_rounded,
        onPressed: onOpen,
      ),
    ]);
    return AppCard(
      key: const ValueKey('gv.course'),
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < 420) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            _Cover(url: course.imageUrl, width: box.maxWidth),
            const SizedBox(height: AppSpace.sm),
            body,
          ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Cover(url: course.imageUrl, width: AppDashSize.courseTile),
          const SizedBox(width: AppSpace.md),
          Expanded(child: body),
        ]);
      }),
    );
  }
}

/// "Courses that come after this one": a sideways row of compact cards; nothing when [courses] is empty.
class GuestNextCourses extends StatelessWidget {
  const GuestNextCourses({super.key, required this.courses, required this.onOpen});

  final List<GuestCourse> courses;
  final void Function(GuestCourse course) onOpen;

  @override
  Widget build(BuildContext context) {
    if (courses.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    return Column(
      key: const ValueKey('gv.next'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('gv_next_title'.tr, style: AppType.section(context).copyWith(color: c.textDark)),
        const SizedBox(height: AppSpace.xs),
        AppHScroll(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, course) in courses.indexed) ...[
              if (i > 0) const SizedBox(width: AppSpace.sm),
              SizedBox(
                width: AppDashSize.courseTile,
                child: GuestCourseCard(course: course, compact: true, onOpen: () => onOpen(course)),
              ),
            ],
          ]),
        ),
      ],
    );
  }
}

/// The teacher's public page (no course to show): the avatar, the name and "The teacher's page".
class GuestTeacherLink extends StatelessWidget {
  const GuestTeacherLink({super.key, required this.name, this.imageUrl, required this.onOpen});

  final String name;
  final String? imageUrl;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const side = AppDashSize.ringSm;
    final initial = Container(
      width: side,
      height: side,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.primaryTint, shape: BoxShape.circle),
      child: Text(name.isEmpty ? '?' : name.characters.first,
          style: AppType.bodyStrong(context).copyWith(color: c.primary)),
    );
    return Semantics(
      button: true,
      label: '${'gv_teacher_open'.tr}، $name',
      excludeSemantics: true,
      onTap: onOpen,
      child: AppCard(
        key: const ValueKey('gv.teacher'),
        onTap: onOpen,
        padding: const EdgeInsets.all(AppSpace.sm),
        child: Row(children: [
          imageUrl == null
              ? initial
              : AppNetworkImage(
                  url: imageUrl!,
                  width: side,
                  height: side,
                  heroTag: Object(),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  fallback: initial,
                ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
              Text('gv_teacher_open'.tr, style: AppType.meta(context).copyWith(color: c.primary)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: c.textLight, size: AppIconSize.md),
        ]),
      ),
    );
  }
}

// ── The end of the video ─────────────────────────────────────────────────────

/// Over the player when the video ends: a dark scrim; with a [course]: the cover, "Did you like this lesson?", the
/// name, the price, ONE filled "Subscribe to the course", up to two of [next], then the ghost "Watch again". Without
/// one: the teacher's page ([teacherName] + [onTeacher]) or Watch again alone. As the box gets shorter the next rows
/// go first ([twoNextHeight], [oneNextHeight]), then the cover ([coverHeight]); below [fullHeight] (a phone's player)
/// the card is one line: the name, the price, Subscribe and a round Watch again.
class GuestEndCard extends StatelessWidget {
  const GuestEndCard({
    super.key,
    this.course,
    this.next = const [],
    required this.onOpen,
    required this.onReplay,
    this.teacherName,
    this.onTeacher,
  });

  final GuestCourse? course;
  final List<GuestCourse> next;
  final void Function(GuestCourse course) onOpen;
  final VoidCallback onReplay;
  final String? teacherName;
  final VoidCallback? onTeacher;

  static const double twoNextHeight = 440;
  static const double oneNextHeight = 380;
  static const double coverHeight = 330;
  static const double fullHeight = 300;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Opaque: the last frame never shows through behind the offer (a deep petrol to black, like the audio stage).
    return DecoratedBox(
      key: const ValueKey('gv.end'),
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.3),
          radius: 1.1,
          colors: [Color.lerp(c.primary, VodInk.letterbox, 0.7)!, VodInk.letterbox],
        ),
      ),
      child: LayoutBuilder(builder: (context, box) {
        final h = box.maxHeight;
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.md),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: AppWidth.control),
              child: _content(context, h),
            ),
          ),
        );
      }),
    );
  }

  Widget _content(BuildContext context, double h) {
    final co = course;
    final replay = AppButton.onHero(
      key: const ValueKey('gv.end.replay'),
      label: 'gv_end_replay'.tr,
      icon: Icons.replay_rounded,
      expand: true,
      onPressed: onReplay,
    );
    final teacher = teacherName ?? '';
    if (co == null) {
      if (teacher.isNotEmpty && onTeacher != null) {
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(teacher,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: vodText(AppType.section(context)).copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.sm),
          AppButton.primary(
            key: const ValueKey('gv.end.teacher'),
            label: 'gv_teacher_open'.tr,
            expand: true,
            onPressed: onTeacher,
          ),
          const SizedBox(height: AppSpace.xs),
          replay,
        ]);
      }
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppButton.primary(
          key: const ValueKey('gv.end.replay'),
          label: 'gv_end_replay'.tr,
          icon: Icons.replay_rounded,
          expand: true,
          onPressed: onReplay,
        ),
      ]);
    }
    final subscribe = AppButton.primary(
      key: const ValueKey('gv.end.subscribe'),
      label: 'gv_course_subscribe'.tr,
      expand: true,
      onPressed: () => onOpen(co),
    );
    final title = Text(co.name,
        textAlign: TextAlign.center,
        maxLines: h < fullHeight ? 1 : 2,
        overflow: TextOverflow.ellipsis,
        style: vodText(AppType.section(context)).copyWith(fontWeight: FontWeight.w700));
    if (h < fullHeight) {
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        title,
        Center(child: _Price(course: co, onDark: true)),
        const SizedBox(height: AppSpace.xs),
        Row(children: [
          Expanded(child: subscribe),
          const SizedBox(width: AppSpace.xs),
          IconButton(
            key: const ValueKey('gv.end.replay'),
            tooltip: 'gv_end_replay'.tr,
            constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
            style: IconButton.styleFrom(backgroundColor: VodInk.glass, side: const BorderSide(color: VodInk.glassBorder)),
            icon: const Icon(Icons.replay_rounded, color: VodInk.textHigh),
            onPressed: onReplay,
          ),
        ]),
      ]);
    }
    final rows = next.take(h >= twoNextHeight ? 2 : (h >= oneNextHeight ? 1 : 0)).toList();
    final cover = h >= coverHeight;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (cover) ...[
        Center(child: _Cover(url: co.imageUrl, width: AppDashSize.courseTile / 2)),
        const SizedBox(height: AppSpace.sm),
      ],
      Text('gv_end_line'.tr,
          textAlign: TextAlign.center, style: vodText(AppType.meta(context), VodInk.textMid)),
      const SizedBox(height: AppSpace.xxs),
      title,
      const SizedBox(height: AppSpace.xxs),
      Center(child: _Price(course: co, onDark: true)),
      const SizedBox(height: AppSpace.sm),
      subscribe,
      for (final n in rows) ...[
        const SizedBox(height: AppSpace.xs),
        _EndNextRow(course: n, onTap: () => onOpen(n)),
      ],
      const SizedBox(height: AppSpace.xs),
      replay,
    ]);
  }
}

/// A next course on the end card: a glass row, the name and the price, 48 px high at least.
class _EndNextRow extends StatelessWidget {
  const _EndNextRow({required this.course, required this.onTap});

  final GuestCourse course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${course.name}، ${course.shownPrice}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('gv.end.next.${course.id}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.control),
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(
              color: VodInk.glass,
              borderRadius: BorderRadius.circular(AppRadius.control),
              border: Border.all(color: VodInk.glassBorder, width: AppBorder.hairline),
            ),
            child: Row(children: [
              Icon(Icons.school_rounded, color: VodInk.textMid, size: AppIconSize.md),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                flex: 3,
                child: Text(course.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: vodText(AppType.label(context)).copyWith(fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: AppSpace.xs),
              Flexible(flex: 2, child: _Price(course: course, onDark: true)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ── The access code ──────────────────────────────────────────────────────────

/// A coded link: the lock mark, "This video needs an access code", the video's [title] (and [teacherName]), the hint,
/// ONE code field (left to right, no autofill, visible text, Enter submits) and the filled "Open the video". [error]
/// sits under the field; [locked] (too many tries) disables the field and the button and says to wait.
class GuestCodeGate extends StatelessWidget {
  const GuestCodeGate({
    super.key,
    required this.title,
    this.teacherName,
    required this.controller,
    required this.onSubmit,
    this.busy = false,
    this.error,
    this.locked = false,
  });

  final String title;
  final String? teacherName;
  final TextEditingController controller;
  final VoidCallback onSubmit;
  final bool busy;
  final String? error;
  final bool locked;

  void _submit() {
    if (busy || locked) return;
    onSubmit();
  }

  @override
  Widget build(BuildContext context) {
    final teacher = teacherName ?? '';
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: AppWidth.form.max),
        child: _card(context, teacher),
      ),
    );
  }

  Widget _card(BuildContext context, String teacher) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('gv.code'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Center(
          child: Container(
            width: AppDashSize.disc,
            height: AppDashSize.disc,
            decoration: BoxDecoration(color: c.primaryTint, shape: BoxShape.circle),
            child: Icon(Icons.lock_rounded, color: c.primary, size: AppIconSize.xl),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Text('gv_code_title'.tr,
            textAlign: TextAlign.center, style: AppType.section(context).copyWith(color: c.textDark)),
        const SizedBox(height: AppSpace.xxs),
        Text(teacher.isEmpty ? title : '$title · $teacher',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppType.bodyStrong(context).copyWith(color: c.textMedium)),
        const SizedBox(height: AppSpace.xs),
        Text('gv_code_hint'.tr, textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
        const SizedBox(height: AppSpace.md),
        AppField(
          key: const ValueKey('gv.code.field'),
          controller: controller,
          label: 'gv_code_field'.tr,
          ltr: true,
          keyboard: TextInputType.visiblePassword,
          autofillHints: const <String>[],
          textInputAction: TextInputAction.done,
          enabled: !locked,
          errorText: locked ? null : error,
          onSubmitted: (_) => _submit(),
        ),
        if (locked) ...[
          Text('gv_code_locked'.tr,
              key: const ValueKey('gv.code.locked'), style: AppType.meta(context).copyWith(color: c.textMedium)),
          const SizedBox(height: AppSpace.sm),
        ],
        AppButton.primary(
          key: const ValueKey('gv.code.open'),
          label: 'gv_code_open'.tr,
          icon: Icons.lock_open_rounded,
          expand: true,
          busy: busy,
          onPressed: locked ? null : _submit,
        ),
      ]),
    );
  }
}

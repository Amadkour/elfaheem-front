// lib/features/ads/ads_pages.dart
//
//   HomeAdsSlider    top of the student / teacher home: auto-playing, image / video / link, tap → URL / course / page
//   AdminAdsPage     super admin: all ads, create / edit, approve or reject teacher ads (paid?), teacher-ads settings
//   TeacherAdsPage   teachers (when the platform allows it): own ads for their students, cost = days × price
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/downloads_availability.dart' show linkAvailableHere;
import 'package:flutter_education_app/design/app_image_cropper.dart';
import 'package:flutter_education_app/features/courses/student/details/course_detail_screen.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/core/share/external_link.dart';

import '../admin/admin_common.dart';
import '../admin/admin_labels.dart' show disposeAfterRoute;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart';
import '../org/org_providers.dart';
import '../org/org_ui.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/features/profile/teacher/t2b_parts.dart' show T2bDropZone;
import 'package:flutter_education_app/features/admin/sup/sup_kit.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_e.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_e_ads.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_f.dart' show supGrid;
import 'admin_ad_editor_page.dart';
import 'package:flutter_education_app/core/startup_gate.dart';

// ═════════════════════════════════════════════════════════════════════════════
//  Home slider
// ═════════════════════════════════════════════════════════════════════════════

/// App pages an ad can open (named routes).
Map<String, String> adPages() => {
      '/subscription': t('الاشتراكات والباقات', 'Subscription plans'),
      '/notifications': t('الإشعارات', 'Notifications'),
      '/downloads': t('التنزيلات (التطبيق فقط)', 'Downloads (app only)'), // no Downloads page on the web
      '/profile': t('حسابي', 'My account'),
      '/home': t('الرئيسية', 'Home'),
    };

/// Home "featured" slider — sits after the greeting / search / next class, before the organization block:
/// personal content first, ads second. Auto-plays, pauses while the finger is on it, a like / dislike per ad.
///
/// Editorial (D-613): a picture ad is the picture under a reading scrim, a text ad is a tinted block (peach / sky,
/// stable per ad) with its title in the editorial headline. The page marks sit under the banner on the canvas, so
/// they read on every ad. The slider arrives once (it loads after the home), and the picture drifts a few pixels
/// against the swipe (parallax).
class HomeAdsSlider extends StatefulWidget {
  const HomeAdsSlider({super.key, this.padding = const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.sm)});
  final EdgeInsetsGeometry padding;

  @override
  State<HomeAdsSlider> createState() => _HomeAdsSliderState();
}

class _HomeAdsSliderState extends State<HomeAdsSlider> {
  List<Map<String, dynamic>> _ads = const [];
  final _pc = PageController();
  Timer? _timer;
  int _page = 0;
  bool _hold = false;

  /// How long one page turn of the auto-play takes.
  static const _turn = Duration(milliseconds: 500);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pc.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    // The feed is per account (audience, impressions): a signed-out guest has none, and asking would only
    // answer 401 (QA: guest home).
    if (!ApiClient().hasSession) return;
    try {
      await StartupGate.ready; // the home first (D-1930)
      final r = await ApiClient().get('/api/v1/ads/feed');
      if (!mounted || r is! Map) return;
      setState(() => _ads = asMapList(r['items']));
      _timer?.cancel();
      if (_ads.length > 1) {
        _timer = Timer.periodic(const Duration(seconds: 6), (_) {
          if (_hold || !_pc.hasClients || !mounted) return;
          final next = (_page + 1) % _ads.length;
          // Reduce motion: the page changes in place instead of sliding.
          if (appMotionOff(context)) {
            _pc.jumpToPage(next);
          } else {
            _pc.animateToPage(next, duration: _turn, curve: AppEase.out);
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _react(int i, int value) async {
    final ad = _ads[i];
    final next = ad['my_reaction'] == value ? 0 : value;          // tap again = undo
    try {
      final r = await ApiClient().post('/api/v1/ads/${ad['id']}/react', body: {'value': next});
      if (r is Map && mounted) setState(() => _ads[i] = {...ad, ...Map<String, dynamic>.from(r)});
    } catch (_) {}
  }

  Future<void> _open(Map<String, dynamic> ad) async {
    Map<String, dynamic> target = {'target_type': ad['target_type'], 'target_value': ad['target_value']};
    try {
      final r = await ApiClient().post('/api/v1/ads/${ad['id']}/click');
      if (r is Map) target = Map<String, dynamic>.from(r);
    } catch (_) {}
    if (!mounted) return;
    final type = '${target['target_type']}', value = '${target['target_value'] ?? ''}';
    if (type == 'url' && value.isNotEmpty) {
      await openExternalLink(value);
    } else if (type == 'course' && int.tryParse(value) != null) {
      try {
        final r = await ApiClient().get('/api/v1/courses/$value');
        if (r is Map && mounted) {
          final course = CourseModel.fromJson(Map<String, dynamic>.from(r));
          Navigator.of(context).push(MaterialPageRoute(settings: RouteSettings(name: '/course-detail', arguments: course), builder: (_) => CourseDetailScreen(course: course)));
        }
      } catch (_) {
        toast(t('تعذّر فتح الكورس', 'Could not open the course'), error: true);
      }
    } else if (type == 'page' && value.startsWith('/')) {
      // an ad pointing to Downloads is for the app: on the web it opens nothing
      if (linkAvailableHere(value)) Navigator.of(context).pushNamed(value);
    } else if (ad['media_type'] == 'video' && '${ad['media_url'] ?? ''}'.isNotEmpty) {
      await openExternalLink(orgFileUrl('${ad['media_url']}'));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ads.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: widget.padding,
      child: AppWidthBox(
        width: AppWidth.content,
        gutters: false,
        child: AppReveal(
          index: 0,
          group: 'home-ads',
          child: LayoutBuilder(builder: (context, box) {
            final ratio = box.maxWidth > 700 ? 16 / 5.6 : 16 / 8.5;      // calmer, wider banner on tablets / web
            return Column(mainAxisSize: MainAxisSize.min, children: [
              Listener(
                onPointerDown: (_) => _hold = true,
                onPointerUp: (_) => _hold = false,
                child: AspectRatio(
                  aspectRatio: ratio,
                  child: PageView.builder(
                    controller: _pc,
                    itemCount: _ads.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) => AdCard(ad: _ads[i], onTap: () => _open(_ads[i]), onReact: (v) => _react(i, v)),
                  ),
                ),
              ),
              if (_ads.length > 1) ...[
                AppSpace.gapXs,
                _AdPageMarks(count: _ads.length, page: _page),
              ],
            ]);
          }),
        ),
      ),
    );
  }
}

/// The page marks under the slider: the open ad a short emerald bar, the others quiet dots on the canvas.
class _AdPageMarks extends StatelessWidget {
  const _AdPageMarks({required this.count, required this.page});
  final int count, page;

  /// The mark's thickness, a dot's width and the open bar's width.
  static const double _dot = 6, _bar = 18;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = AppMotion.of(context);
    return ExcludeSemantics(
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: motion.base,
            curve: AppEase.out,
            margin: const EdgeInsets.symmetric(horizontal: AppSpace.xxs / 2),
            width: i == page ? _bar : _dot,
            height: _dot,
            decoration: BoxDecoration(
              color: i == page ? c.primaryFill : c.textLight.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
      ]),
    );
  }
}

/// One ad. A picture ad: the picture full bleed under a reading scrim, the title and text in on-hero ink. A text,
/// link or video ad without a picture: a tinted block (peach / sky, the same for the same ad everywhere) with the
/// title in the editorial headline. Like / dislike and the discreet "Ad" tag sit on top as small plates; [compact]
/// (a list thumbnail) keeps only the picture or the block and the kind's mark.
class AdCard extends StatelessWidget {
  const AdCard({super.key, required this.ad, this.onTap, this.onReact, this.compact = false});
  final Map<String, dynamic> ad;
  final VoidCallback? onTap;
  final ValueChanged<int>? onReact;
  final bool compact;

  /// Wider than this the ad is a banner on a tablet or the web: a display title and the large kind mark.
  static const double _wideAd = 700;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final media = '${ad['media_url'] ?? ''}';
    final isVideo = ad['media_type'] == 'video';
    final showImage = media.isNotEmpty && ad['media_type'] == 'image';
    final hasTarget = '${ad['target_type'] ?? 'none'}' != 'none' || isVideo;
    final mine = asInt(ad['my_reaction']);
    final block = AppBlockColors.of(context, AppBlockTone.forKey('ad-${ad['id'] ?? ad['title']}'));
    // The inks of this card: on-hero over a picture, the block's inks on a tint.
    final ink = showImage ? c.onHero : block.ink;
    final muted = showImage ? c.onHeroMuted : block.muted;
    final radius = BorderRadius.circular(compact ? AppRadius.chip : AppRadius.block);

    // A small plate on the card: dark glass over a picture, paper over a tint.
    Widget plate(Widget child) => DecoratedBox(
          decoration: BoxDecoration(
            color: showImage ? c.heroShade.withValues(alpha: 0.32) : c.cardBg.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: showImage ? c.onHero.withValues(alpha: 0.2) : c.divider, width: AppBorder.hairline),
          ),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppSpace.xxs / 2, vertical: AppSpace.xxs), child: child),
        );
    // Like / dislike: the plate is small, its target is the full 48 px.
    Widget react(IconData on, IconData off, int v, int n, String label) => Semantics(
          button: true,
          selected: mine == v,
          label: label,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onReact == null ? null : () => onReact!(v),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
              child: Center(
                widthFactor: 1,
                child: plate(Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(mine == v ? on : off, size: AppIconSize.sm, color: ink),
                  if (n > 0) ...[
                    const SizedBox(width: AppSpace.xxs),
                    Text('$n', style: AppType.meta(context).copyWith(color: ink, fontFeatures: const [FontFeature.tabularFigures()])),
                  ],
                ])),
              ),
            ),
          ),
        );

    final Widget surface = showImage
        ? AppParallaxImage(
            axis: Axis.horizontal,
            image: Image.network(orgFileUrl(media), fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: block.surface)),
          )
        : ColoredBox(color: block.surface);

    final kindIcon = isVideo
        ? Icons.play_arrow_rounded
        : ad['media_type'] == 'link'
            ? Icons.link_rounded
            : Icons.campaign_rounded;

    List<Widget> layers(bool wide) => <Widget>[
      surface,
      // The reading scrim: only under the text at the bottom of a picture, never a wash over the whole ad.
      if (showImage && !compact)
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [c.heroShade.withValues(alpha: 0.18), c.heroShade.withValues(alpha: 0), c.heroShade.withValues(alpha: 0.78)],
              stops: const [0, 0.32, 1],
            ),
          ),
        ),
      if (compact && !showImage)
        Center(child: Icon(kindIcon, size: AppIconSize.lg, color: block.muted))
      else if (isVideo && (compact || showImage))
        Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: showImage ? c.heroShade.withValues(alpha: 0.35) : c.cardBg,
              shape: BoxShape.circle,
              border: Border.all(color: showImage ? c.onHero.withValues(alpha: 0.6) : c.divider, width: AppBorder.strong),
            ),
            child: Padding(
              padding: EdgeInsets.all(compact ? AppSpace.xxs : AppSpace.sm),
              child: Icon(Icons.play_arrow_rounded, color: ink, size: compact ? AppIconSize.md : AppIconSize.xl),
            ),
          ),
        ),
      // A wide text ad: its kind's mark drawn large and quiet at the end, so the block reads as a poster, not an
      // empty box (phones keep the room for the title).
      if (wide && !compact && !showImage)
        PositionedDirectional(
          end: AppSpace.xxl,
          top: 0,
          bottom: 0,
          child: Center(child: Icon(kindIcon, size: AppIconSize.hero * 3, color: block.muted.withValues(alpha: 0.16))),
        ),
      if (!compact) ...[
        if (onReact != null)
          PositionedDirectional(
            top: AppSpace.xxs,
            start: AppSpace.xxs,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              react(Icons.thumb_up_alt_rounded, Icons.thumb_up_alt_outlined, 1, asInt(ad['likes']), t('أعجبني', 'Like')),
              react(Icons.thumb_down_alt_rounded, Icons.thumb_down_alt_outlined, -1, asInt(ad['dislikes']), t('لم يعجبني', 'Dislike')),
            ]),
          ),
        PositionedDirectional(
          top: AppSpace.sm,
          end: AppSpace.sm,
          child: plate(Text(t('إعلان', 'Ad'), style: AppType.meta(context).copyWith(color: muted))),
        ),
        PositionedDirectional(
          start: AppSpace.lg,
          end: AppSpace.lg,
          bottom: AppSpace.md,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('${ad['title']}',
                maxLines: showImage ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: (showImage ? AppType.section(context) : wide ? AppType.display(context) : AppType.headline(context)).copyWith(color: ink, height: 1.1)),
            if ('${ad['body'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xxs),
              Text('${ad['body']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: muted)),
            ],
            if (hasTarget) ...[
              AppSpace.gapXs,
              Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: Text(isVideo && '${ad['target_type']}' == 'none' ? t('شاهد الآن', 'Watch now') : t('اكتشف', 'Discover'),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: AppType.label(context).copyWith(color: showImage ? ink : block.accentInk(c.primary), fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: AppSpace.xxs),
                Icon(isVideo ? Icons.play_circle_rounded : Icons.arrow_forward_rounded, size: AppIconSize.sm, color: showImage ? ink : block.accentInk(c.primary)),
              ]),
            ],
          ]),
        ),
      ],
    ];

    return Material(
      color: block.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: showImage || block.border == null ? BorderSide.none : BorderSide(color: block.border!, width: AppBorder.hairline),
      ),
      child: InkWell(
        onTap: onTap,
        child: LayoutBuilder(builder: (context, box) => Stack(fit: StackFit.expand, children: layers(box.maxWidth > _wideAd))),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Editor (platform & teachers)
// ═════════════════════════════════════════════════════════════════════════════

Future<bool> showAdEditor(BuildContext context, {required String base, Map<String, dynamic>? edit, bool teacher = false}) async {
  final title = TextEditingController(text: '${edit?['title'] ?? ''}');
  final body = TextEditingController(text: '${edit?['body'] ?? ''}');
  final media = TextEditingController(text: '${edit?['media_url'] ?? ''}');
  final target = TextEditingController(text: '${edit?['target_value'] ?? ''}');
  String mediaType = '${edit?['media_type'] ?? 'image'}', targetType = '${edit?['target_type'] ?? 'none'}';
  final roles = {...((asMap(edit?['audience'])['roles'] as List?) ?? const []).map((e) => '$e')};
  DateTime? start = DateTime.tryParse('${edit?['starts_at'] ?? ''}'), end = DateTime.tryParse('${edit?['ends_at'] ?? ''}');
  bool active = edit?['is_active'] != false, busy = false, saved = false;
  Map<String, dynamic>? quote;
  bool uploading = false, quoting = false;
  var days = 14;
  if (teacher && edit == null) {
    start = DateTime.now();
    end = start.add(Duration(days: days));
  } else if (start != null && end != null) {
    days = end.difference(start).inDays.clamp(1, 365);
  }
  // every course the ad may open: published courses (platform) / own courses (teacher)
  List<Map<String, dynamic>> courses = const [];
  try {
    final r = await ApiClient().get('/api/v1/ads/course-options');
    if (r is Map) courses = asMapList(r['items']);
  } catch (_) {}
  if (!context.mounted) return false;
  await showAdminSheet<void>(context, (ctx) => StatefulBuilder(builder: (ctx, set) {
        final c = ctx.colors;
        Future<void> requote() async {
          if (!teacher || start == null || end == null) return;
          final days = end!.difference(start!).inHours / 24;
          final r = await OrgApi.i.getMap('/api/v1/teacher/ads/quote', {'days': days.ceil().clamp(1, 365)});
          set(() => quote = r);
        }

        Future<void> pickDate(bool isStart) async {
          final d = await showDatePicker(context: ctx, firstDate: DateTime.now().subtract(const Duration(days: 1)),
              lastDate: DateTime.now().add(const Duration(days: 365)), initialDate: (isStart ? start : end) ?? DateTime.now());
          if (d != null) set(() => isStart ? start = d : end = d);
          await requote();
        }

        if (teacher && quote == null && !quoting && start != null && end != null) {
          quoting = true;
          Future.microtask(requote);
        }
        final kinds = ['image', 'video', 'link'];
        final sheet = AppSheetContent(
          title: edit == null ? t('إعلان جديد', 'New ad') : t('تعديل الإعلان', 'Edit ad'),
          icon: Icons.campaign_outlined,
          tone: AppTone.warning,
          children: [
            AppFieldLabel(t('نوع الإعلان', 'Ad type')),
            AppTabs(
              expand: true,
              items: [AppTabItem(t('صورة', 'Image')), AppTabItem(t('فيديو', 'Video')), AppTabItem(t('نص ورابط', 'Text and link'))],
              index: kinds.indexOf(mediaType).clamp(0, 2),
              onChanged: (i) => set(() => mediaType = kinds[i]),
            ),
            AppSpace.gapSm,
            AppField(controller: title, label: t('العنوان', 'Title')),
            AppSpace.gapSm,
            AppField(controller: body, label: t('وصف قصير', 'Short text'), maxLines: 2),
            AppSpace.gapSm,
            if (teacher)
              ListenableBuilder(
                listenable: Listenable.merge([title, body]),
                builder: (context, _) => _AdPreview(title: title.text, body: body.text),
              ),
            if (mediaType == 'image')
              T2bDropZone(
                onTap: () async {
                  final r = await orgPickAndUpload('/api/v1/ads/media', extensions: const ['png', 'jpg', 'jpeg', 'webp'],
                      context: ctx, cropShape: CropShape.wide, allowTransparent: false); // the server stores a JPEG
                  if (r != null) set(() => media.text = '${r['url']}');
                },
                icon: media.text.isEmpty ? Icons.image_outlined : Icons.check_circle_rounded,
                label: media.text.isEmpty ? t('رفع صورة الإعلان', 'Upload the ad image') : t('تغيير الصورة', 'Change image'),
                line: t('JPG أو PNG', 'JPG or PNG'),
              ),
            if (mediaType == 'video') ...[
              // a link (YouTube / Vimeo / file URL) OR a video from this device (mp4 / webm / mov, up to 60 MB)
              Field(controller: media, label: t('رابط الفيديو', 'Video link'), ltr: true),
              AppSpace.gapXs,
              AppButton.secondary(
                busy: uploading,
                onPressed: () async {
                  set(() => uploading = true);
                  final r = await orgPickAndUpload('/api/v1/ads/media', extensions: const ['mp4', 'webm', 'mov']);
                  set(() {
                    uploading = false;
                    if (r != null) media.text = '${r['url']}';
                  });
                },
                icon: Icons.video_library_rounded,
                label: t('أو اختر فيديو من جهازك', 'or choose a video from your device'),
              ),
            ],
            AppSpace.gapXs,
            AppFieldLabel(t('عند الضغط', 'On tap')),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
              for (final e in {'course': t('يفتح دورة', 'Opens a course'), 'page': t('صفحة في التطبيق', 'App page'), 'url': t('رابط خارجي', 'External link'), 'none': t('لا شيء', 'Nothing')}.entries)
                AppChoiceChip(
                  label: e.value,
                  selected: targetType == e.key,
                  onTap: () => set(() {
                    targetType = e.key;
                    target.clear();
                  }),
                ),
            ]),
            AppSpace.gapSm,
            if (targetType == 'url') Field(controller: target, label: 'https://…', ltr: true),
            if (targetType == 'course')
              OrgPickField<String>(
                label: t('الكورس', 'Course'),
                icon: Icons.menu_book_rounded,
                value: target.text.isEmpty ? null : target.text,
                options: {for (final co in courses) '${co['id']}': '${co['title']}'},
                onChanged: (v) => set(() => target.text = v ?? ''),
              ),
            if (targetType == 'page')
              OrgPickField<String>(
                label: t('الصفحة', 'Page'),
                icon: Icons.web_rounded,
                value: target.text.isEmpty ? null : target.text,
                options: adPages(),
                onChanged: (v) => set(() => target.text = v ?? ''),
              ),
            if (!teacher) ...[
              AppFieldLabel(t('يظهر لـ', 'Shown to')),
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                for (final e in {'student': t('الطلاب', 'Students'), 'teacher': t('المعلمين', 'Teachers'), 'parent': t('أولياء الأمور', 'Parents')}.entries)
                  AppChoiceChip(label: e.value, selected: roles.contains(e.key),
                      onTap: () => set(() => roles.contains(e.key) ? roles.remove(e.key) : roles.add(e.key))),
              ]),
            ] else
              Text(t('يظهر لطلاب كورساتك فقط', 'Shown to the students of your courses only'), style: AppType.meta(ctx).copyWith(color: c.textMedium)),
            AppSpace.gapSm,
            if (teacher) ...[
              AppFieldLabel('ads_dur'.tr),
              _AdDuration(
                days: days,
                onChanged: (d) {
                  set(() {
                    days = d;
                    start = DateTime.now();
                    end = start!.add(Duration(days: d));
                    quote = null;
                    quoting = false;
                  });
                },
              ),
              AppSpace.gapSm,
              _AdCost(cost: quote?['cost'], days: days, currency: quote?['currency']),
            ] else
            Row(children: [
              Expanded(
                  child: AppButton.secondary(
                      icon: Icons.event_rounded,
                      onPressed: () => pickDate(true),
                      label: start == null ? t('يبدأ', 'Starts') : shortDate(start!.toIso8601String()))),
              AppSpace.gapXs,
              Expanded(
                  child: AppButton.secondary(
                      icon: Icons.event_busy_rounded,
                      onPressed: () => pickDate(false),
                      label: end == null ? t('ينتهي', 'Ends') : shortDate(end!.toIso8601String()))),
            ]),
            if (!teacher) AppSwitchTile(title: t('مفعّل', 'Active'), value: active, onChanged: (v) => set(() => active = v)),
          ],
          footer: Row(children: [
              Expanded(
                child: AppButton.primary(
              expand: true,
              busy: busy,
              icon: teacher && edit == null ? Icons.send_outlined : null,
              label: teacher && edit == null ? t('إرسال للمراجعة', 'Send for review') : t('حفظ', 'Save'),
              onPressed: () async {
                set(() => busy = true);
                final b = {
                  'title': title.text.trim(), 'body': body.text.trim(), 'media_type': mediaType,
                  'media_url': media.text.trim().isEmpty ? null : media.text.trim(),
                  'target_type': targetType, 'target_value': target.text.trim().isEmpty ? null : target.text.trim(),
                  'audience': {'roles': roles.toList()}, 'is_active': active,
                  'starts_at': start?.toIso8601String(), 'ends_at': end?.toIso8601String(),
                };
                final r = edit == null ? await OrgApi.i.post(base, b, t('تم الحفظ', 'Saved')) : await OrgApi.i.put('$base/${edit['id']}', b, t('تم الحفظ', 'Saved'));
                if (!ctx.mounted) return;
                set(() => busy = false);
                if (r != null) {
                  saved = true;
                  Navigator.pop(ctx);
                }
              },
                ),
              ),
              AppSpace.gapSm,
              AppButton.secondary(label: 'cancel'.tr, onPressed: () => Navigator.pop(ctx)),
            ]),
        );
        return teacher ? T2Scope(child: sheet) : sheet;
      }));
  return saved;
}

/// An ad without a picture in a list row: a gradient of the ad's own accent with its title (Tea2Money ads).
class _AdThumb extends StatelessWidget {
  const _AdThumb({required this.ad});

  final Map<String, dynamic> ad;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accents = AppAccent.values;
    final fill = c.kit.accent(accents[asInt(ad['id']).abs() % accents.length]).color;
    final ink = appInkOnFill(context, fill);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [fill, Color.lerp(fill, c.kit.deep, .3)!]),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xs),
          child: Align(
            alignment: AlignmentDirectional.bottomStart,
            child: Text('${ad['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }
}

/// The live preview of a new ad (Tea2Money adnew): the title and the line on the brand field.
class _AdPreview extends StatelessWidget {
  const _AdPreview({required this.title, required this.body});

  final String title, body;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final ink = c.onHero;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [set.a, c.kit.deep]),
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
          decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Text('ads_preview'.tr, style: AppType.overline(context).copyWith(color: ink)),
        ),
        const SizedBox(height: AppSpace.xs),
        Text(title.trim().isEmpty ? t('عنوان الإعلان', 'Ad title') : title,
            maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: ink)),
        if (body.trim().isNotEmpty)
          Text(body, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
      ]),
    );
  }
}

/// How long the ad runs: a stepper in days (1 to 90).
class _AdDuration extends StatelessWidget {
  const _AdDuration({required this.days, required this.onChanged});

  final int days;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Row(children: [
        AppIconButton(icon: Icons.remove_rounded, tooltip: 'ads_dur_less'.tr, onPressed: days > 1 ? () => onChanged(days - 1) : null),
        Expanded(
          child: Text('${appNumber(days)} ${countText(days, ar1: 'يوم', ar2: 'يومان', arFew: 'أيام', arMany: 'يومًا', en1: 'day', en: 'days')}',
              textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
        ),
        AppIconButton(glyph: 'addline', tooltip: 'ads_dur_more'.tr, onPressed: days < 90 ? () => onChanged(days + 1) : null),
      ]),
    );
  }
}

/// The cost of the run, from the server's quote (null while it is on its way).
class _AdCost extends StatelessWidget {
  const _AdCost({required this.cost, required this.days, this.currency});

  final Object? cost, currency;
  final int days;

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.kit.primaryTone;
    final n = cost is num ? cost as num : null;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('ads_cost'.tr, style: AppType.meta(context).copyWith(color: tone.ink)),
            if (n != null && days > 0)
              Text(trp('ads_cost_line', {'days': appNumber(days), 'price': supAdMoney(n / days, currency)}), style: AppType.meta(context)),
          ]),
        ),
        Text(n == null ? '…' : supAdMoney(n, currency), style: AppType.figure(context).copyWith(color: tone.ink)),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Super admin
// ═════════════════════════════════════════════════════════════════════════════

class AdminAdsPage extends StatelessWidget {
  const AdminAdsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => OrgPaged(kAdminAdsBase)..refresh(),
      child: const _AdminAdsView(),
    );
  }
}

/// The super admin's ads API base.
const String kAdminAdsBase = '/api/v1/admin/ads';

/// Approve a waiting ad: an ad with a cost asks whether the teacher paid (two options, no default, SupAds 092), one
/// without a cost asks once. True when the server approved it.
Future<bool> adminApproveAd(BuildContext context, Map<String, dynamic> a) async {
  final cost = a['cost'];
  bool? paid;
  if (cost is num && cost > 0) {
    final ok = await showAppSheet<bool>(
      context,
      (ctx) => StatefulBuilder(
        builder: (ctx, set) => SingleChildScrollView(
          child: SupAdApproveView(
            ad: a,
            paid: paid,
            onPaid: (v) => set(() => paid = v),
            onCancel: () => Navigator.pop(ctx),
            onConfirm: () => Navigator.pop(ctx, true),
          ),
        ),
      ),
      width: AppConfirmDialog.maxWidth + AppSpace.xxl,
    );
    if (ok != true || paid == null) return false;
  } else {
    final ok = await showSupConfirm(
      context,
      icon: Icons.campaign_outlined,
      title: 'a2e_ads_publish_q'.tr,
      message: '«${a['title'] ?? ''}»',
      confirmLabel: 'a2e_ads_approve_publish'.tr,
    );
    if (ok == null) return false;
  }
  final r = await OrgApi.i.post('$kAdminAdsBase/${a['id']}/approve', {'paid': ?paid}, t('تمت الموافقة', 'Approved'));
  return r != null;
}

/// Reject a waiting ad with a reason (the server needs one). True when it did.
Future<bool> adminRejectAd(BuildContext context, Map<String, dynamic> a) async {
  final note = await askText(context, title: t('سبب الرفض', 'Reason'), multiline: true);
  if (note == null) return false;
  return await OrgApi.i.post('$kAdminAdsBase/${a['id']}/reject', {'note': note}, t('تم', 'Done')) != null;
}

/// The list's views (SupAds 091): all · waiting · live · ended · rejected. Live and ended both read the server's
/// `approved`; an ended ad is an approved one whose end has passed.
const _adViews = <String?>[null, 'pending', 'approved', 'approved', 'rejected'];

class _AdminAdsView extends StatefulWidget {
  const _AdminAdsView();

  @override
  State<_AdminAdsView> createState() => _AdminAdsViewState();
}

class _AdminAdsViewState extends State<_AdminAdsView> {
  static const _base = kAdminAdsBase;
  DateTime? _loadedAt;
  final Set<Object> _busy = {};
  int _view = 0;

  Future<void> _refresh(OrgPaged p) async {
    await p.refresh();
    if (mounted) setState(() => _loadedAt = DateTime.now());
  }

  Future<void> _approve(OrgPaged p, Map<String, dynamic> a) => _run(a, () async {
        if (await adminApproveAd(context, a)) p.refresh();
      });

  Future<void> _reject(OrgPaged p, Map<String, dynamic> a) => _run(a, () async {
        if (await adminRejectAd(context, a)) p.refresh();
      });

  Future<void> _delete(OrgPaged p, Map<String, dynamic> a) async {
    if (!await appConfirm(context, message: t('حذف الإعلان «${a['title']}»؟', 'Delete the ad "${a['title']}"?'), danger: true) || !mounted) return;
    await _run(a, () async {
      if (await OrgApi.i.del('$_base/${a['id']}', t('تم الحذف', 'Deleted')) != null) p.refresh();
    });
  }

  /// One action at a time per ad (no double tap).
  Future<void> _run(Map<String, dynamic> a, Future<void> Function() fn) async {
    final id = a['id'] as Object;
    if (!_busy.add(id)) return;
    setState(() {});
    try {
      await fn();
    } finally {
      _busy.remove(id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _edit(OrgPaged p, [Map<String, dynamic>? a]) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => AdminAdEditorPage(ad: a)));
    if (changed == true) p.refresh();
  }

  void _setView(OrgPaged p, int i) {
    final before = _adViews[_view];
    setState(() => _view = i);
    if (before != _adViews[i] || i == 0) p.setFilter('status', _adViews[i]);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<OrgPaged>();
    final first = p.rows.isEmpty;
    final rows = switch (_view) {
      2 => p.rows.where((a) => a['status'] == 'approved' && !supAdEnded(a)).toList(),
      3 => p.rows.where((a) => a['status'] == 'approved' && supAdEnded(a)).toList(),
      _ => p.rows,
    };
    final waiting = p.rows.where((a) => a['status'] == 'pending').toList();
    final waitingPaid = waiting.where((a) => a['paid'] == true && a['cost'] is num && (a['cost'] as num) > 0).length;
    final live = p.rows.where((a) => a['status'] == 'approved' && a['is_active'] != false && !supAdEnded(a)).length;
    final views = p.rows.fold<num>(0, (n, a) => n + (a['impressions'] is num ? a['impressions'] as num : 0));
    final income = p.rows
        .where((a) => a['owner_kind'] == 'teacher' && a['paid'] == true)
        .fold<num>(0, (n, a) => n + (a['cost'] is num ? a['cost'] as num : 0));
    return SupPage(
      helpPageId: 'admin.ads',
      title: t('الإعلانات', 'Ads'),
      kicker: 'a2e_ads_kicker'.tr,
      headline: 'a2e_ads_head'.tr,
      line: 'a2e_ads_line'.tr,
      ride: true,
      onRefresh: p.isLoading ? null : () => _refresh(p),
      updatedAt: _loadedAt,
      actions: [
        SupHeroButton(
          key: const ValueKey('sup_ads.settings'),
          label: 'a2e_ads_tset'.tr,
          icon: Icons.tune_rounded,
          onTap: () => _settings(context),
        ),
        AppButton.primary(
          key: const ValueKey('sup_ads.new'),
          label: t('إعلان جديد', 'New ad'),
          glyph: 'addline',
          onPressed: () => _edit(p),
        ),
      ],
      stats: first
          ? const []
          : [
              AppHeroStat(value: appCompactNumber(live), label: 'a2e_ads_s_live'.tr),
              AppHeroStat(
                value: appCompactNumber(waiting.length),
                label: 'a2e_ads_s_wait'.tr,
                delta: waitingPaid > 0 ? 'a2e_ads_s_paid'.tr.replaceAll('{n}', appCompactNumber(waitingPaid)) : null,
              ),
              AppHeroStat(value: appNumber(views), label: 'a2e_ads_s_views'.tr),
              AppHeroStat(value: supAdMoney(income, p.rows.map((a) => a['currency']).nonNulls.firstOrNull), label: 'a2e_ads_s_income'.tr),
            ],
      tabs: [
        supTab('a2e_ads_t_all'.tr),
        supTab('a2e_ads_t_wait'.tr, count: waiting.length),
        supTab('a2e_ads_t_live'.tr),
        supTab('a2e_ads_t_ended'.tr),
        supTab('a2e_ads_t_rejected'.tr),
      ],
      tab: _view,
      onTab: (i) => _setView(p, i),
      body: Builder(builder: (context) {
        if (p.isLoading && first) {
          return ListView(padding: SupPage.bodyPadding(context), children: const [AppListSkeleton(items: 4, padding: EdgeInsets.zero)]);
        }
        if (p.error != null && first) return AppErrorState(message: p.error, onRetry: p.refresh);
        if (rows.isEmpty) {
          return ListView(padding: SupPage.bodyPadding(context), children: [
            AppEmpty(
              icon: Icons.campaign_outlined,
              title: t('لا إعلانات بعد', 'No ads yet'),
              actionLabel: t('إعلان جديد', 'New ad'),
              onAction: () => _edit(p),
            ),
          ]);
        }
        return ListView(padding: SupPage.bodyPadding(context), children: [
          LayoutBuilder(
            builder: (context, box) => supGrid(
              box.maxWidth,
              [
                for (final a in rows)
                  SupAdCard(
                    ad: a,
                    busy: _busy.contains(a['id']),
                    onOpen: () => _edit(p, a),
                    onApprove: () => _approve(p, a),
                    onReject: () => _reject(p, a),
                    onDelete: () => _delete(p, a),
                  ),
              ],
              cell: AppWidth.chip * 1.5,
              max: 4,
            ),
          ),
          if (p.hasMore) ...[
            AppSpace.gapMd,
            Center(
              child: AppButton.secondary(
                label: t('عرض المزيد', 'Show more'),
                busy: p.loadingMore,
                onPressed: p.loadingMore ? null : p.loadMore,
              ),
            ),
          ],
        ]);
      }),
    );
  }

  Future<void> _settings(BuildContext context) async {
    final s = await OrgApi.i.getMap('$_base/settings');
    if (s == null || !context.mounted) return;
    bool enabled = s['teacher_ads_enabled'] == true, approval = s['requires_approval'] != false, busy = false;
    final price = TextEditingController(text: supAdNum(s['price_per_day'] ?? 0));
    final days = TextEditingController(text: '${s['max_days'] ?? 30}');
    String? priceErr, daysErr;
    await showAppSheet<void>(
      context,
      (ctx) => StatefulBuilder(builder: (ctx, set) {
        Future<void> save() async {
          if (busy) return;
          final pr = double.tryParse(price.text.trim());
          final dy = int.tryParse(days.text.trim());
          set(() {
            priceErr = pr == null || pr < 0 ? t('أدخل سعرًا صحيحًا (0 = مجاني)', 'Enter a valid price (0 = free)') : null;
            daysErr = dy == null || dy < 1 || dy > 365 ? t('أدخل عددًا من 1 إلى 365', 'Enter a number from 1 to 365') : null;
          });
          if (priceErr != null || daysErr != null) return;
          set(() => busy = true);
          final r = await OrgApi.i.put('$_base/settings', {
            'teacher_ads_enabled': enabled, 'requires_approval': approval,
            'price_per_day': pr, 'max_days': dy,
          }, t('تم الحفظ', 'Saved'));
          if (!ctx.mounted) return;
          if (r != null) {
            Navigator.pop(ctx);
          } else {
            set(() => busy = false);
          }
        }

        return SingleChildScrollView(
          child: SupAdSettingsView(
            currency: s['currency'] as String?,
            enabled: enabled,
            approval: approval,
            price: price,
            days: days,
            priceError: priceErr,
            daysError: daysErr,
            busy: busy,
            onEnabled: (v) => set(() => enabled = v),
            onApproval: (v) => set(() => approval = v),
            onChanged: () => set(() {}),
            onSave: save,
            onCancel: () => Navigator.pop(ctx),
          ),
        );
      }),
      mode: AppSheetMode.side,
    );
    disposeAfterRoute([price, days]);
  }
}

AppTone _adTone(String s) => switch (s) {
      'approved' => AppTone.success,
      'rejected' => AppTone.danger,
      'pending' => AppTone.warning,
      _ => AppTone.neutral,
    };

String _adStatusLabel(String s) => switch (s) {
      'approved' => t('نشط', 'Live'),
      'pending' => t('بانتظار المراجعة', 'Waiting'),
      'rejected' => t('مرفوض', 'Rejected'),
      _ => statusLabel(s),
    };

// ═════════════════════════════════════════════════════════════════════════════
//  Teachers
// ═════════════════════════════════════════════════════════════════════════════

class TeacherAdsPage extends StatefulWidget {
  const TeacherAdsPage({super.key});

  @override
  State<TeacherAdsPage> createState() => _TeacherAdsPageState();
}

class _TeacherAdsPageState extends State<TeacherAdsPage> {
  List<Map<String, dynamic>>? _items;
  Map<String, dynamic>? _settings;
  String? _blocked;
  int _filter = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final r = await ApiClient().get('/api/v1/teacher/ads');
      if (!mounted) return;
      setState(() {
        _items = asMapList((r as Map)['items']);
        _settings = asMap(r['settings']);
        _blocked = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _blocked = e.message);
    }
  }

  Future<void> _create() async {
    if (await showAdEditor(context, base: '/api/v1/teacher/ads', teacher: true)) _load();
  }

  Future<void> _edit(Map<String, dynamic> ad) async {
    if (await showAdEditor(context, base: '/api/v1/teacher/ads', edit: ad, teacher: true)) _load();
  }

  Future<void> _delete(Map<String, dynamic> ad) async {
    if (await confirm(context, message: t('حذف الإعلان؟', 'Delete this ad?'), danger: true) &&
        await OrgApi.i.del('/api/v1/teacher/ads/${ad['id']}', t('تم الحذف', 'Deleted')) != null) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items ?? const <Map<String, dynamic>>[];
    num sum(String k) => items.fold<num>(0, (s, a) => s + (a[k] is num ? a[k] as num : 0));
    final views = sum('impressions'), clicks = sum('clicks');
    bool live(Map<String, dynamic> a) => a['is_active'] != false && '${a['status']}' == 'approved';
    final active = items.where(live).length;
    final ready = _blocked == null && _items != null;
    bool shown(Map<String, dynamic> a) => switch (_filter) {
          1 => live(a),
          2 => '${a['status']}' == 'pending',
          3 => '${a['status']}' == 'rejected',
          _ => true,
        };
    final rows = items.where(shown).toList();
    int count(int f) => items.where((a) => switch (f) {
          1 => live(a),
          2 => '${a['status']}' == 'pending',
          3 => '${a['status']}' == 'rejected',
          _ => true,
        }).length;

    final newAd = ready && items.isNotEmpty
        ? AppButton.hot(key: const ValueKey('teacher_ads.new'), label: t('إعلان جديد', 'New ad'), glyph: 'addline', onPressed: _create)
        : null;
    // the states sit beside "All ads" on a wide page (Tea2Money ads)
    final wide = context.isDesktop;
    final chips = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      for (final (i, label) in [(0, 'a2e_ads_t_all'.tr), (1, 'a2e_ads_t_live'.tr), (2, 'a2e_ads_t_wait'.tr), (3, 'a2e_ads_t_rejected'.tr)])
        AppChip(
          key: ValueKey('teacher_ads.filter.$i'),
          label: label,
          count: count(i),
          selected: _filter == i,
          onTap: () => setState(() => _filter = i),
        ),
    ]);

    final List<Widget> body;
    if (_blocked != null) {
      body = [
        AppCard(child: AppEmpty(icon: Icons.campaign_rounded, title: t('الإعلانات غير متاحة حالياً', 'Ads are not available right now'), message: _blocked)),
      ];
    } else if (_items == null) {
      body = [const AppListSkeleton(items: 3, withAvatar: false)];
    } else {
      body = [
        // the terms of advertising, one quiet line
        if (_settings != null) _AdTerms(settings: _settings!),
        if (items.isEmpty)
          AppCard(
            child: AppEmpty(
                icon: Icons.campaign_rounded,
                title: t('أعلن عن دوراتك لطلابك', 'Promote your courses to your students'),
                actionLabel: t('إعلان جديد', 'New ad'),
                onAction: _create),
          )
        else
          AppCard(
            title: 'ads_t_list'.tr,
            action: wide ? chips : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!wide) ...[chips, const SizedBox(height: AppSpace.sm)],
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpace.sm),
                AppReveal(
                  index: i,
                  group: 'teacher-ads',
                  child: _TeacherAdTile(ad: rows[i], onEdit: () => _edit(rows[i]), onDelete: () => _delete(rows[i])),
                ),
              ],
            ]),
          ),
      ];
    }

    return T2HeroPage(
      title: t('إعلاناتي', 'My ads'),
      onRefresh: _load,
      hero: AppHero(
        kicker: t('إعلاناتي', 'My ads'),
        title: t('أعلن عن دوراتك لطلابك', 'Promote your courses to your students'),
        subtitle: 'ads_hero_sub'.tr,
        headAction: wide ? newAd : null,
        actions: [if (!wide) ?newAd],
        stats: ready && items.isNotEmpty
            ? [
                AppHeroStat(value: appNumber(active), label: t('نشطة الآن', 'Running now')),
                AppHeroStat(value: appNumber(views), label: t('مشاهدة', 'Views')),
                AppHeroStat(value: appNumber(clicks), label: t('نقرة', 'Clicks')),
                AppHeroStat(value: views > 0 ? appPercent(clicks / views * 100, decimals: 1) : '—', label: t('نسبة النقر', 'Click rate')),
              ]
            : const [],
      ),
      children: body,
    );
  }
}

/// The price per day and whether the platform reviews each ad.
class _AdTerms extends StatelessWidget {
  const _AdTerms({required this.settings});

  final Map<String, dynamic> settings;

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.kit.primaryTone;
    final price = settings['price_per_day'];
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Row(children: [
        Icon(Icons.payments_outlined, size: AppIconSize.md, color: tone.ink),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Text(
              t('السعر ${price is num ? supAdMoney(price, settings['currency']) : price} لليوم${settings['requires_approval'] == true ? '، ويراجع فريق المنصة كل إعلان' : ''}',
                  'Price ${price is num ? supAdMoney(price, settings['currency']) : price} per day${settings['requires_approval'] == true ? ', every ad is reviewed' : ''}'),
              style: AppType.label(context).copyWith(color: tone.ink)),
        ),
      ]),
    );
  }
}

/// One of the teacher's ads as a row: the banner on the start side, the status and kind chips, the title and its
/// line, the figures, then edit and delete. On a phone the figures and the buttons drop under the text.
class _TeacherAdTile extends StatelessWidget {
  const _TeacherAdTile({required this.ad, required this.onEdit, required this.onDelete});

  final Map<String, dynamic> ad;
  final VoidCallback onEdit, onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final st = '${ad['status']}';
    final cost = ad['cost'];
    final kind = switch ('${ad['media_type']}') {
      'video' => t('فيديو', 'Video'),
      'link' => t('نص ورابط', 'Text and link'),
      _ => t('صورة', 'Image'),
    };
    final ctr = ad['ctr'];
    final noData = st == 'pending' || st == 'rejected';
    Widget figure(String value, String label) => Column(crossAxisAlignment: CrossAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
          Text(noData ? '—' : value,
              style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark, fontFeatures: const [FontFeature.tabularFigures()])),
          Text(label, style: AppType.meta(context)),
        ]);
    final figures = Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xs, children: [
      figure(appNumber(asInt(ad['impressions'])), t('مشاهدة', 'Views')),
      figure(appNumber(asInt(ad['clicks'])), t('نقرة', 'Clicks')),
      figure(ctr is num ? appPercent(ctr, decimals: 1) : '—', t('نسبة النقر', 'Click rate')),
    ]);
    final actions = Row(mainAxisSize: MainAxisSize.min, children: [
      AppIconButton(glyph: 'edit', tooltip: t('تعديل', 'Edit'), onPressed: onEdit),
      AppIconButton(glyph: 'trash', danger: true, tooltip: t('حذف', 'Delete'), onPressed: onDelete),
    ]);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
        AppStatusBadge(label: _adStatusLabel(st), tone: _adTone(st), dense: true),
        if (ad['is_active'] == false && st != 'rejected') AppStatusBadge(label: t('متوقف', 'Off'), tone: AppTone.neutral, dense: true),
        AppStatusBadge(label: kind, tone: AppTone.neutral, dense: true),
        if (cost is num && cost > 0)
          AppStatusBadge(
              label: supAdMoney(cost, ad['currency']),
              icon: ad['paid'] == true ? Icons.check_circle_rounded : Icons.payments_rounded,
              tone: ad['paid'] == true ? AppTone.success : AppTone.warning,
              dense: true),
      ]),
      const SizedBox(height: AppSpace.xs),
      Text('${ad['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
      if ('${ad['body'] ?? ''}'.isNotEmpty) Text('${ad['body']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      if (st == 'rejected' && '${ad['review_note'] ?? ''}'.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xxs),
          child: Text('${'ads_reject_reason'.tr} ${ad['review_note']}', style: AppType.meta(context).copyWith(color: c.danger)),
        ),
    ]);
    Widget face(double width, double height) => InkWell(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: SizedBox(
        width: width,
        height: height,
        child: '${ad['media_url'] ?? ''}'.isNotEmpty && ad['media_type'] == 'image' ? AdCard(ad: ad, compact: true) : _AdThumb(ad: ad),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < 560) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            face(double.infinity, AppWidth.chip * .6),
            const SizedBox(height: AppSpace.sm),
            text,
            const SizedBox(height: AppSpace.sm),
            Row(children: [Expanded(child: figures), actions]),
          ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          face(AppWidth.chip * .8, AppWidth.chip * .5),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: text),
          const SizedBox(width: AppSpace.md),
          figures,
          const SizedBox(width: AppSpace.md),
          actions,
        ]);
      }),
    );
  }
}

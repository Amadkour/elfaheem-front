// lib/features/sessions/material/material_guest_links_sheet.dart — "Share with guests" for a course video
// (D-841): the session's staff make a link that plays THIS video for anyone who opens it, no account, view only.
//
//   showMaterialGuestLinksSheet(context, sessionId:, materialId:, title:)   the sheet (list · create · copy · share ·
//                                                                          revoke), over material_guest_links_api
//   MaterialGuestLinksBody                                                  its plain-values body
//                                                                          (test/ui/guest_share_layout_test.dart)
//
// Kill switch `materials.guest_link` (the caller hides the option; the server refuses a create too).
library;

import 'package:dio/dio.dart' show Dio, Options, ResponseType;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart' show WebVTTCaptionFile;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart' show AppAccent;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/courses/student/security/device_id_service.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_share_sheet.dart' show showAppShareSheet;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/features/sessions/material/material_guest_links_api.dart';

Future<void> showMaterialGuestLinksSheet(BuildContext context,
        {required int sessionId, required int materialId, required String title, MaterialGuestLinksApi? api, VoidCallback? onManage}) =>
    showAppSheet<void>(
        context,
        (sheet) => _MaterialGuestLinksSheet(
            sessionId: sessionId,
            materialId: materialId,
            title: title,
            api: api ?? RemoteMaterialGuestLinksApi(),
            // the foot row closes the sheet first, then opens the course's «فيديوهات مُشاركة» (D-2332)
            onManage: onManage == null
                ? null
                : () {
                    Navigator.of(sheet).pop();
                    onManage();
                  }));

class _MaterialGuestLinksSheet extends StatefulWidget {
  const _MaterialGuestLinksSheet({required this.sessionId, required this.materialId, required this.title, required this.api, this.captions, this.subtitle, this.onManage});
  final int sessionId, materialId;
  final String title;
  final String? subtitle;

  /// Captions on top of the sharing (the video's CC button); null: the sharing alone.
  final Widget? captions;
  final MaterialGuestLinksApi api;

  /// The foot row: the course's «فيديوهات مُشاركة»; null hides it.
  final VoidCallback? onManage;

  @override
  State<_MaterialGuestLinksSheet> createState() => _MaterialGuestLinksSheetState();
}

class _MaterialGuestLinksSheetState extends State<_MaterialGuestLinksSheet> {
  List<MaterialGuestLink> _links = const [];
  bool _loading = true, _busy = false;
  String? _error;
  int? _expiry = 7;

  @override
  void initState() {
    super.initState();
    _run(() => widget.api.list(widget.sessionId, widget.materialId), first: true);
  }

  Future<MaterialGuestLinks?> _run(Future<MaterialGuestLinks> Function() call, {bool first = false}) async {
    setState(() => first ? _loading = true : _busy = true);
    try {
      final r = await call();
      if (!mounted) return null;
      setState(() {
        _links = r.links;
        _loading = _busy = false;
        _error = null;
      });
      return r;
    } catch (e) {
      if (!mounted) return null;
      setState(() {
        _loading = _busy = false;
        if (first) _error = materialGuestErrorText(e);
      });
      if (!first) showAppNotice(materialGuestErrorText(e), error: true);
      return null;
    }
  }

  Future<void> _create() async {
    final r = await _run(() => widget.api.create(widget.sessionId, widget.materialId, expiresDays: _expiry));
    final made = r?.created;
    if (made == null || !mounted) return;
    await Clipboard.setData(ClipboardData(text: made.link));
    showAppNotice(t('الرابط جاهز ونُسخ — من يفتحه يشاهد الفيديو دون حساب', 'Link ready and copied — whoever opens it watches the video without an account'));
  }

  Future<void> _copy(MaterialGuestLink l) async {
    await Clipboard.setData(ClipboardData(text: l.link));
    showAppNotice(t('تم نسخ الرابط', 'Link copied'));
  }

  void _share(MaterialGuestLink l) => showAppShareSheet(context,
      url: l.link,
      title: widget.title,
      kind: t('فيديو للضيوف', 'Video for guests'),
      icon: Icons.smart_display_rounded,
      hint: t('يفتحه أي شخص دون حساب، للمشاهدة فقط.', 'Anyone can open it without an account, view only.'));

  Future<void> _revoke(MaterialGuestLink l) async {
    if (!await appConfirm(context,
        message: t('سيتوقف هذا الرابط فوراً، حتى لمن يشاهد الآن. متابعة؟', 'This link stops at once, even for someone watching now. Continue?'),
        danger: true,
        confirmLabel: t('إلغاء الرابط', 'Revoke'))) {
      return;
    }
    if (!mounted) return;
    await _run(() => widget.api.revoke(widget.sessionId, widget.materialId, l.id));
  }

  @override
  Widget build(BuildContext context) {
    final share = !AppConfig.disableList.contains('materials.guest_link');
    final body = _loading
        ? const AppListSkeleton(items: 2)
        : MaterialGuestLinksBody(
            links: _links,
            error: _error,
            expiresDays: _expiry,
            busy: _busy,
            onExpiry: (d) => setState(() => _expiry = d),
            onCreate: _create,
            onCopy: _copy,
            onShare: kIsWeb ? null : _share,
            onRevoke: _revoke,
            onManage: widget.onManage,
          );
    return T2Scope(
      child: ClSheet(
        title: widget.captions == null ? t('مشاركة مع ضيوف', 'Share with guests') : widget.title,
        subtitle: widget.captions == null ? widget.title : widget.subtitle,
        footer: const [],
        children: [
          ?widget.captions,
          if (widget.captions != null && share) ...[
            AppSpace.gapMd,
            const ClDashRule(),
            AppSpace.gapMd,
            MaterialSheetHead(icon: Icons.link_rounded, title: t('مشاركة مع ضيوف', 'Share with guests')),
            AppSpace.gapXs,
          ],
          if (widget.captions == null || share) body,
        ],
      ),
    );
  }
}

/// A part's title in the video's sheet: the icon, the name, and what stands at the end.
class MaterialSheetHead extends StatelessWidget {
  const MaterialSheetHead({super.key, required this.icon, required this.title, this.trailing});

  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, size: AppIconSize.md, color: context.colors.textDark),
        AppSpace.gapXs,
        Expanded(child: Text(title, style: AppType.section(context))),
        ?trailing,
      ]);
}

/// Where a video's captions stand.
enum MaterialCaptionsState { none, pending, failed, ready }

/// One line of a captions file.
typedef MaterialCue = ({Duration from, Duration to, String text});

/// The first lines of a captions file (WebVTT), fetched the way the player does. Throws when it can't be read.
Future<List<MaterialCue>> loadMaterialCues(String url, {int count = 2}) async {
  final headers = kIsWeb ? const <String, String>{} : await DeviceIdService.instance.headers();
  final r = await Dio().get<String>(url, options: Options(responseType: ResponseType.plain, headers: headers));
  return [for (final c in WebVTTCaptionFile(r.data ?? '').captions.take(count)) (from: c.start, to: c.end, text: c.text)];
}

/// The captions part of the video's sheet (Tea1Course "captions"): a state chip, the file's first lines, the actions
/// (upload a .vtt, generate automatically, delete) and one note about the automatic job. Plain values.
class MaterialCaptionsPanel extends StatelessWidget {
  const MaterialCaptionsPanel({super.key, required this.state, this.cues = const [], this.onUpload, this.onGenerate, this.onRemove});

  final MaterialCaptionsState state;
  final List<MaterialCue> cues;
  final VoidCallback? onUpload, onGenerate, onRemove;

  /// Below this width (at text size 1) the three actions wrap.
  static const double _rowFrom = 330;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    Widget action(String key, String text, IconData icon, VoidCallback? on, bool expand) => AppButton.secondary(
          key: ValueKey(key),
          label: text,
          icon: icon,
          size: AppButtonSize.sm,
          expand: expand,
          onPressed: on,
        );
    Widget upload(bool expand) => action('captions.upload', t('رفع ‎.vtt', 'Upload .vtt'), Icons.upload_rounded, onUpload, expand);
    Widget? generate(bool expand) => state == MaterialCaptionsState.pending
        ? null
        : action('captions.generate', state == MaterialCaptionsState.failed ? 'captions_retry'.tr : t('إنشاء تلقائي', 'Generate'),
            Icons.auto_awesome_rounded, onGenerate, expand);
    final remove = state == MaterialCaptionsState.ready && onRemove != null
        ? ClDangerPill(key: const ValueKey('captions.remove'), label: t('حذف', 'Delete'), icon: Icons.delete_outline_rounded, onPressed: onRemove)
        : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      MaterialSheetHead(
        icon: Icons.closed_caption_outlined,
        title: t('الترجمة النصية', 'Captions'),
        trailing: switch (state) {
          MaterialCaptionsState.ready => ClTag(t('جاهزة', 'Ready'), kit.ok),
          MaterialCaptionsState.pending => ClTag(t('قيد الإنشاء', 'Being made'), kit.accent(AppAccent.sky)),
          MaterialCaptionsState.failed => ClTag(t('تعذّر الإنشاء', 'Failed'), kit.error),
          MaterialCaptionsState.none => ClQuietTag(t('لا توجد', 'None yet')),
        },
      ),
      AppSpace.gapSm,
      if (state == MaterialCaptionsState.ready) ...[
        if (cues.isNotEmpty) ...[_CuePreview(cues), AppSpace.gapSm],
      ] else ...[
        Text(
          state == MaterialCaptionsState.failed ? 'captions_status_failed'.tr : 'captions_none'.tr,
          style: AppType.body(context).copyWith(color: c.textMedium),
        ),
        AppSpace.gapSm,
      ],
      LayoutBuilder(builder: (context, box) {
        if (box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < _rowFrom) {
          return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [upload(false), ?generate(false), ?remove]);
        }
        return Row(children: [
          Expanded(child: upload(true)),
          if (generate(true) case final g?) ...[AppSpace.gapXs, Expanded(child: g)],
          if (remove != null) ...[AppSpace.gapXs, remove],
        ]);
      }),
      AppSpace.gapSm,
      ClCallout(
        icon: Icons.info_outline_rounded,
        text: t('الإنشاء التلقائي يدخل قائمة انتظار، ويصلك إشعار عندما يجهز. إن تعطّل فيمكنك إعادته من هنا.',
            'Automatic captions join a queue and you get a notice when they are ready. If it stalls you can run it again from here.'),
      ),
    ]);
  }
}

/// The captions' first lines, as they look over the video.
class _CuePreview extends StatelessWidget {
  const _CuePreview(this.cues);

  final List<MaterialCue> cues;

  static String _clock(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return appDigits('${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      key: const ValueKey('captions.preview'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
      decoration: BoxDecoration(color: AppAreaScope.of(context).heroStops.last, borderRadius: AppRadius.controlAll),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, q) in cues.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.xs - 2),
          Text('${_clock(q.from)} – ${_clock(q.to)}',
              textDirection: TextDirection.ltr,
              textAlign: Directionality.of(context) == TextDirection.rtl ? TextAlign.right : TextAlign.left,
              style: AppType.meta(context).copyWith(color: c.onHero.withValues(alpha: .7))),
          Text(q.text, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.onHero)),
        ],
      ]),
    );
  }
}

/// [MaterialCaptionsPanel] with the file's first lines once they are read (nothing while they are not).
class _CaptionsWithPreview extends StatefulWidget {
  const _CaptionsWithPreview({required this.state, required this.url, required this.load, this.onUpload, this.onGenerate, this.onRemove});

  final MaterialCaptionsState state;
  final String? url;
  final Future<List<MaterialCue>> Function(String url) load;
  final VoidCallback? onUpload, onGenerate, onRemove;

  @override
  State<_CaptionsWithPreview> createState() => _CaptionsWithPreviewState();
}

class _CaptionsWithPreviewState extends State<_CaptionsWithPreview> {
  List<MaterialCue> _cues = const [];

  @override
  void initState() {
    super.initState();
    final url = widget.url;
    if (url == null) return;
    widget.load(url).then((v) {
      if (mounted) setState(() => _cues = v);
    }).catchError((Object _) {}); // no preview: the panel stands without it
  }

  @override
  Widget build(BuildContext context) => MaterialCaptionsPanel(
      state: widget.state, cues: _cues, onUpload: widget.onUpload, onGenerate: widget.onGenerate, onRemove: widget.onRemove);
}

/// A video's sheet: its captions on top, then "Share with guests" (unless the kill switch `materials.guest_link` is
/// off). Each captions action closes the sheet and runs its callback.
Future<void> showMaterialCaptionsSheet(BuildContext context,
        {required int sessionId,
        required int materialId,
        required String title,
        String? subtitle,
        required MaterialCaptionsState state,
        String? captionsUrl,
        Future<List<MaterialCue>> Function(String url) loadCues = loadMaterialCues,
        VoidCallback? onUpload,
        VoidCallback? onGenerate,
        VoidCallback? onRemove,
        MaterialGuestLinksApi? api}) =>
    showAppSheet<void>(context, (sheet) {
      VoidCallback? run(VoidCallback? f) => f == null
          ? null
          : () {
              Navigator.of(sheet).pop();
              f();
            };
      return _MaterialGuestLinksSheet(
        sessionId: sessionId,
        materialId: materialId,
        title: title,
        subtitle: subtitle,
        api: api ?? RemoteMaterialGuestLinksApi(),
        captions: _CaptionsWithPreview(
          state: state,
          url: captionsUrl,
          load: loadCues,
          onUpload: run(onUpload),
          onGenerate: run(onGenerate),
          onRemove: run(onRemove),
        ),
      );
    });

/// The sheet's body from plain values: what a guest link is, how long a new one works, Create link, the live links
/// (views, expiry) with Copy · Share · Revoke.
class MaterialGuestLinksBody extends StatelessWidget {
  const MaterialGuestLinksBody({
    super.key,
    this.links = const [],
    this.error,
    this.expiresDays = 7,
    this.busy = false,
    this.onExpiry,
    this.onCreate,
    this.onCopy,
    this.onShare,
    this.onRevoke,
    this.onManage,
  });

  /// The foot row's tap: the course's «فيديوهات مُشاركة»; null hides the row.
  final VoidCallback? onManage;
  final List<MaterialGuestLink> links;
  final String? error;
  final int? expiresDays;
  final bool busy;
  final ValueChanged<int?>? onExpiry;
  final VoidCallback? onCreate;
  final ValueChanged<MaterialGuestLink>? onCopy, onShare, onRevoke;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final live = [for (final l in links) if (!l.expired) l];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(
        t('رابط يفتح هذا الفيديو فقط، لولي أمر أو معلم آخر، دون حساب: للمشاهدة فقط وبلا تنزيل.',
            'A link that opens only this video, for a parent or another teacher, without an account: view only, no download.'),
        style: AppType.body(context).copyWith(color: c.textMedium),
      ),
      if (error != null) ...[
        const SizedBox(height: AppSpace.sm),
        AppBanner(icon: Icons.error_outline_rounded, text: error!, color: c.danger),
      ],
      AppSpace.gapSm,
      ClLabel(t('صلاحية الرابط الجديد', 'A new link works for')),
      Wrap(spacing: AppSpace.xs, children: [
        for (final d in materialGuestExpiries)
          ClFilterChip(
            key: ValueKey('material_guest.expiry.${d ?? 'never'}'),
            label: materialGuestExpiryLabel(d),
            selected: d == expiresDays,
            onTap: busy ? null : () => onExpiry?.call(d),
          ),
      ]),
      const SizedBox(height: AppSpace.sm),
      AppButton(
        key: const ValueKey('material_guest.create'),
        label: t('إنشاء رابط', 'Create link'),
        icon: Icons.add_rounded,
        size: AppButtonSize.lg,
        busy: busy,
        expand: true,
        onPressed: busy || error != null ? null : onCreate,
      ),
      if (live.isNotEmpty) ...[
        AppSpace.gapMd,
        ClLabel(t('الروابط النشطة (${appNumber(live.length)})', 'Active links (${live.length})')),
        for (final (i, l) in live.indexed) ...[
          if (i > 0) AppSpace.gapSm,
          _LinkRow(link: l, busy: busy, onCopy: onCopy, onShare: onShare, onRevoke: onRevoke),
        ],
      ],
      if (onManage != null) ...[
        AppSpace.gapSm,
        AppButton.ghost(
          key: const ValueKey('material_guest.manage'),
          label: t('إدارة المدة ورمز الدخول في «فيديوهات مُشاركة»', 'Manage time and access code in Shared videos'),
          icon: Icons.link_rounded,
          size: AppButtonSize.sm,
          expand: true,
          onPressed: onManage,
        ),
      ],
    ]);
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.link, this.busy = false, this.onCopy, this.onShare, this.onRevoke});
  final MaterialGuestLink link;
  final bool busy;
  final ValueChanged<MaterialGuestLink>? onCopy, onShare, onRevoke;

  String get _expiry {
    final e = link.expiresAt;
    if (e == null) return t('بلا انتهاء', 'never expires');
    final days = e.difference(DateTime.now().toUtc()).inDays;
    if (days < 1) return t('ينتهي خلال يوم', 'ends within a day');
    return '${t('ينتهي بعد', 'ends in')} ${countText(days, ar1: 'يوم', ar2: 'يومين', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days')}';
  }

  @override
  Widget build(BuildContext context) {
    final l = link;
    final views = l.openedAt == null
        ? t('لم يُفتح بعد', 'Not opened yet')
        : countText(l.views, ar1: 'مشاهدة واحدة', ar2: 'مشاهدتان', arFew: '{n} مشاهدات', arMany: '{n} مشاهدة', en1: '1 view', en: '{n} views');
    ClBoxButton action(String key, String tip, IconData icon, ValueChanged<MaterialGuestLink>? on, {bool danger = false}) => ClBoxButton(
          key: ValueKey('material_guest.$key.${l.id}'),
          tooltip: tip,
          icon: icon,
          danger: danger,
          onTap: busy || on == null ? null : () => on(l),
        );
    return ClBoxRow(
      key: ValueKey('material_guest.link.${l.id}'),
      lead: const ClLead(icon: Icons.link_rounded),
      title: l.link.replaceFirst(RegExp('^https?://'), ''),
      ltrTitle: true,
      subtitle: '$views${t('، ', ', ')}$_expiry',
      trailing: [
        action('copy', t('نسخ الرابط', 'Copy link'), Icons.copy_rounded, onCopy),
        if (onShare != null) action('share', t('مشاركة', 'Share'), Icons.share_outlined, onShare),
        action('revoke', t('إلغاء الرابط', 'Revoke'), Icons.close_rounded, onRevoke, danger: true),
      ],
    );
  }
}

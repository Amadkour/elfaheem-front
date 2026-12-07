// lib/features/ads/admin_ad_editor_page.dart
//
// The super admin's ad editor (SupAds 094), pushed from the ads list: a new ad, or an existing one (a teacher's ad
// waiting for review gets Reject · Approve and publish on the hero; an edit made before approving reaches the teacher
// with it).
//
//   hero      محرر الإعلان · the ad's title · who, how long, its status · Reject / Approve and publish (waiting) or
//             Save · a "more" menu with Delete
//   content   type (image · video · link and text) · title · short text · the picture / video (upload, or a link)
//   showing   on tap (nothing · link · course · app page) · shown to (roles; a teacher's ad: their students) ·
//             starts · ends · active
//   preview   the home's slider in a phone, with this ad (AdCard, the very card members see)
//
// Server: POST /api/v1/admin/ads · PUT /api/v1/admin/ads/{id} · DELETE · POST …/{id}/approve|reject;
// GET /api/v1/ads/course-options (the courses an ad may open), POST /api/v1/ads/media (uploads).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_image_cropper.dart' show CropShape;
import 'package:flutter_education_app/design/app_kit.dart';

import '../admin/admin_common.dart';
import '../admin/sup/sup_kit.dart';
import '../admin/sup/sup_parts_e.dart';
import '../admin/sup/sup_parts_e_ads.dart';
import '../courses/teacher/wizard/wizard_kit.dart' show WzDashedBox;
import '../org/org_providers.dart';
import '../org/org_ui.dart' show orgPickAndUpload;
import 'ads_pages.dart' show AdCard, adPages, adminApproveAd, adminRejectAd, kAdminAdsBase;

class AdminAdEditorPage extends StatefulWidget {
  const AdminAdEditorPage({super.key, this.ad, this.courses});

  /// The ad being edited; null for a new one.
  final Map<String, dynamic>? ad;

  /// Tests hand the course options in (else GET /api/v1/ads/course-options).
  final List<Map<String, dynamic>>? courses;

  @override
  State<AdminAdEditorPage> createState() => _AdminAdEditorPageState();
}

class _AdminAdEditorPageState extends State<AdminAdEditorPage> {
  Map<String, dynamic>? get _ad => widget.ad;
  late final _title = TextEditingController(text: '${_ad?['title'] ?? ''}');
  late final _body = TextEditingController(text: '${_ad?['body'] ?? ''}');
  late final _media = TextEditingController(text: '${_ad?['media_url'] ?? ''}');
  late final _target = TextEditingController(text: '${_ad?['target_value'] ?? ''}');
  late String _mediaType = '${_ad?['media_type'] ?? 'image'}';
  late String _targetType = '${_ad?['target_type'] ?? 'none'}';
  late final Map<String, dynamic> _audience = asMap(_ad?['audience']);
  late final Set<String> _roles = {...((_audience['roles'] as List?) ?? const []).map((e) => '$e')};
  late DateTime? _start = DateTime.tryParse('${_ad?['starts_at'] ?? ''}');
  late DateTime? _end = DateTime.tryParse('${_ad?['ends_at'] ?? ''}');
  late bool _active = _ad?['is_active'] != false;
  bool _busy = false, _uploading = false, _dirty = false;
  late List<Map<String, dynamic>> _courses = widget.courses ?? const [];

  bool get _pending => _ad?['status'] == 'pending';
  bool get _teacherAd => _ad?['owner_kind'] == 'teacher';

  @override
  void initState() {
    super.initState();
    for (final c in [_title, _body, _media, _target]) {
      c.addListener(_touch);
    }
    if (widget.courses == null) _loadCourses();
  }

  void _touch() {
    if (!_dirty && mounted) setState(() => _dirty = true);
  }

  Future<void> _loadCourses() async {
    try {
      final r = await ApiClient().get('/api/v1/ads/course-options');
      if (r is Map && mounted) setState(() => _courses = asMapList(r['items']));
    } catch (_) {}
  }

  @override
  void dispose() {
    for (final c in [_title, _body, _media, _target]) {
      c.dispose();
    }
    super.dispose();
  }

  void _set(VoidCallback fn) => setState(() {
        fn();
        _dirty = true;
      });

  Map<String, dynamic> get _draft => {
        'id': _ad?['id'] ?? 'new',
        'title': _title.text.trim().isEmpty ? 'a2e_ads_untitled'.tr : _title.text.trim(),
        'body': _body.text.trim(),
        'media_type': _mediaType,
        'media_url': _media.text.trim().isEmpty ? null : _media.text.trim(),
        'target_type': _targetType,
        'target_value': _target.text.trim().isEmpty ? null : _target.text.trim(),
      };

  /// PUT / POST the form; true when the server took it.
  Future<bool> _save({bool close = true}) async {
    if (_busy) return false;
    setState(() => _busy = true);
    final b = {
      'title': _title.text.trim(), 'body': _body.text.trim(), 'media_type': _mediaType,
      'media_url': _media.text.trim().isEmpty ? null : _media.text.trim(),
      'target_type': _targetType, 'target_value': _target.text.trim().isEmpty ? null : _target.text.trim(),
      // a teacher's ad keeps its courses (its students); the roles are the part this form edits
      'audience': {..._audience, 'roles': _roles.toList()}, 'is_active': _active,
      'starts_at': _start?.toIso8601String(), 'ends_at': _end?.toIso8601String(),
    };
    final r = _ad == null
        ? await OrgApi.i.post(kAdminAdsBase, b, t('تم الحفظ', 'Saved'))
        : await OrgApi.i.put('$kAdminAdsBase/${_ad!['id']}', b, close ? t('تم الحفظ', 'Saved') : null);
    if (!mounted) return false;
    setState(() => _busy = false);
    if (r == null) return false;
    _dirty = false;
    if (close) Navigator.of(context).pop(true);
    return true;
  }

  Future<void> _approve() async {
    if (_dirty && !await _save(close: false)) return;
    if (!mounted) return;
    if (await adminApproveAd(context, _ad!) && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _reject() async {
    if (await adminRejectAd(context, _ad!) && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    if (!await appConfirm(context, message: t('حذف الإعلان «${_ad!['title']}»؟', 'Delete the ad "${_ad!['title']}"?'), danger: true)) return;
    if (await OrgApi.i.del('$kAdminAdsBase/${_ad!['id']}', t('تم الحذف', 'Deleted')) != null && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _pickDate(bool isStart) async {
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDate: (isStart ? _start : _end) ?? DateTime.now(),
    );
    if (d != null) _set(() => isStart ? _start = d : _end = d);
  }

  Future<void> _upload() async {
    setState(() => _uploading = true);
    final r = _mediaType == 'image'
        ? await orgPickAndUpload('/api/v1/ads/media',
            extensions: const ['png', 'jpg', 'jpeg', 'webp'], context: context, cropShape: CropShape.wide, allowTransparent: false)
        : await orgPickAndUpload('/api/v1/ads/media', extensions: const ['mp4', 'webm', 'mov']);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      if (r != null) {
        _media.text = '${r['url']}';
        _dirty = true;
      }
    });
  }

  String _headLine() {
    final ad = _ad;
    if (ad == null) return 'a2e_ads_ed_new_line'.tr;
    final days = supAdDays(ad);
    final parts = [
      supAdOwner(ad),
      if (days != null) supAdDaysText(days),
      supAdStatus(ad).$1,
    ].join('a2e_ads_comma'.tr);
    return _pending && _teacherAd ? '$parts. ${'a2e_ads_ed_reach'.tr}' : parts;
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    return SupPage(
      title: 'a2e_ads_ed_title'.tr,
      kicker: 'a2e_ads_ed_title'.tr,
      headline: ad == null ? t('إعلان جديد', 'New ad') : '${ad['title'] ?? ''}',
      line: _headLine(),
      dirty: _dirty && !_busy,
      helpPageId: 'admin.ads',
      ride: true,
      actions: [
        if (_pending) ...[
          SupHeroButton(key: const ValueKey('sup_ad_editor.reject'), label: 'a2e_ads_reject'.tr, icon: Icons.close_rounded, onTap: _busy ? null : _reject),
          AppButton.primary(
            key: const ValueKey('sup_ad_editor.approve'),
            label: 'a2e_ads_approve_publish'.tr,
            icon: Icons.check_rounded,
            busy: _busy,
            onPressed: _busy ? null : _approve,
          ),
        ] else
          AppButton.primary(
            key: const ValueKey('sup_ad_editor.save'),
            label: _ad == null ? 'a2e_ads_publish'.tr : 'save'.tr,
            icon: Icons.check_rounded,
            busy: _busy,
            onPressed: _busy ? null : _save,
          ),
        if (ad != null) SupMoreButton(items: [SupMenuItem(label: 'a2e_ads_delete'.tr, icon: Icons.delete_outline_rounded, onTap: _delete)]),
      ],
      body: ListView(padding: SupPage.bodyPadding(context), children: [
        SupSplit(
          sideWidth: AppWidth.control * .95,
          main: [_content(context), _showing(context), if (_pending && _dirty) _saveRow()],
          side: [_preview(context)],
        ),
      ]),
    );
  }

  Widget _saveRow() => Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppButton.secondary(
          key: const ValueKey('sup_ad_editor.save'),
          label: 'a2e_ads_save_only'.tr,
          icon: Icons.save_outlined,
          busy: _busy,
          onPressed: _busy || !_dirty ? null : _save,
        ),
      );

  Widget _content(BuildContext context) {
    final c = context.colors;
    const kinds = ['image', 'video', 'link'];
    final hasMedia = _media.text.trim().isNotEmpty;
    final file = hasMedia ? Uri.tryParse(_media.text.trim())?.pathSegments.lastOrNull ?? _media.text.trim() : null;
    return SupBox(title: 'a2e_ads_ed_content'.tr, children: [
      AppFieldLabel('a2e_ads_ed_type'.tr),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppTabs(
          items: [
            AppTabItem('a2e_ads_kind_image'.tr),
            AppTabItem('a2e_ads_kind_video'.tr),
            AppTabItem('a2e_ads_kind_link'.tr),
          ],
          index: kinds.indexOf(_mediaType).clamp(0, 2),
          onChanged: (i) => _set(() => _mediaType = kinds[i]),
          hug: true,
        ),
      ),
      AppSpace.gapMd,
      AppField(controller: _title, label: t('العنوان', 'Title')),
      AppField(controller: _body, label: 'a2e_ads_ed_short'.tr),
      if (_mediaType == 'video') AppField(controller: _media, label: t('رابط الفيديو', 'Video link'), ltr: true),
      if (_mediaType != 'link')
        WzDashedBox(
          radius: AppRadius.tile,
          child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const ValueKey('sup_ad_editor.upload'),
            onTap: _uploading ? null : _upload,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Column(children: [
                SupGlyph(_mediaType == 'video' ? Icons.videocam_outlined : Icons.image_outlined, tone: AppTone.gold),
                AppSpace.gapXs,
                Text(
                  file ?? (_mediaType == 'video' ? 'a2e_ads_ed_pick_video'.tr : 'a2e_ads_ed_pick_image'.tr),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppType.bodyStrong(context).copyWith(color: c.textDark),
                ),
                Text(
                  _uploading
                      ? 'a2e_ads_ed_uploading'.tr
                      : hasMedia
                          ? 'a2e_ads_ed_change'.tr
                          : (_mediaType == 'video' ? 'a2e_ads_ed_video_m'.tr : 'a2e_ads_ed_image_m'.tr),
                  textAlign: TextAlign.center,
                  style: AppType.meta(context),
                ),
              ]),
            ),
          ),
        ),
        ),
    ]);
  }

  Widget _showing(BuildContext context) {
    String date(DateTime? d, String empty) => d == null ? empty : AppTime.wall(d, pattern: d.year == DateTime.now().year ? 'd MMMM' : 'd MMMM y');
    final target = AppPicker<String>(
      label: 'a2e_ads_ed_on_tap'.tr,
      value: _targetType,
      options: {
        'none': t('لا شيء', 'Nothing'),
        'url': t('رابط خارجي', 'External link'),
        'course': 'a2e_ads_ed_course_page'.tr,
        'page': t('صفحة في التطبيق', 'App page'),
      },
      onChanged: (v) => _set(() {
        _targetType = v ?? 'none';
        _target.clear();
      }),
    );
    final Widget? targetValue = switch (_targetType) {
      'url' => AppField(controller: _target, label: 'https://…', ltr: true),
      'course' => AppPicker<String>(
          label: 'a2e_ads_ed_course'.tr,
          icon: Icons.menu_book_rounded,
          value: _target.text.isEmpty ? null : _target.text,
          options: {for (final co in _courses) '${co['id']}': '${co['title']}'},
          onChanged: (v) => _set(() => _target.text = v ?? ''),
        ),
      'page' => AppPicker<String>(
          label: t('الصفحة', 'Page'),
          icon: Icons.web_rounded,
          value: _target.text.isEmpty ? null : _target.text,
          options: adPages(),
          onChanged: (v) => _set(() => _target.text = v ?? ''),
        ),
      _ => null,
    };
    final shownTo = _teacherAd
        ? SupInputBox(
            label: 'a2e_ads_ed_shown_to'.tr,
            value: 'a2e_ads_ed_teacher_students'.tr.replaceAll('{name}', supAdOwner(_ad!)),
            icon: Icons.lock_outline_rounded,
          )
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            AppFieldLabel('a2e_ads_ed_shown_to'.tr),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final e in {'student': t('الطلاب', 'Students'), 'teacher': t('المعلمين', 'Teachers'), 'parent': t('أولياء الأمور', 'Parents')}.entries)
                AppChoiceChip(
                  label: e.value,
                  selected: _roles.contains(e.key),
                  onTap: () => _set(() => _roles.contains(e.key) ? _roles.remove(e.key) : _roles.add(e.key)),
                ),
            ]),
            if (_roles.isEmpty) ...[
              const SizedBox(height: AppSpace.xxs),
              Text('a2e_ads_ed_everyone'.tr, style: AppType.meta(context)),
            ],
          ]);
    final cells = <Widget>[
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [target, ?targetValue]),
      shownTo,
      SupInputBox(
        key: const ValueKey('sup_ad_editor.start'),
        label: 'a2e_ads_ed_starts'.tr,
        value: date(_start, 'a2e_ads_ed_now'.tr),
        placeholder: _start == null,
        icon: Icons.event_rounded,
        onTap: () => _pickDate(true),
      ),
      SupInputBox(
        key: const ValueKey('sup_ad_editor.end'),
        label: 'a2e_ads_ed_ends'.tr,
        value: date(_end, 'a2e_ads_ed_open'.tr),
        placeholder: _end == null,
        icon: Icons.event_busy_rounded,
        onTap: () => _pickDate(false),
      ),
    ];
    return SupBox(title: 'a2e_ads_ed_showing'.tr, children: [
      SupFields(cells, cols: 2),
      AppSpace.gapSm,
      AppSwitchTile(
        key: const ValueKey('sup_ad_editor.active'),
        title: 'a2e_ads_ed_active'.tr,
        subtitle: 'a2e_ads_ed_active_m'.tr,
        value: _active,
        onChanged: (v) => _set(() => _active = v),
      ),
    ]);
  }

  Widget _preview(BuildContext context) {
    final c = context.colors;
    Widget bone(double h) => Container(
          height: h,
          decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.tile)),
        );
    return SupBox(title: 'a2e_ads_ed_preview'.tr, children: [
      SupPhoneFrame(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: AppSpace.xs),
          Container(
            padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xs, AppSpace.sm, AppSpace.lg),
            color: c.primaryDark,
            child: Text('a2e_ads_ed_hello'.tr, style: AppType.label(context).copyWith(color: c.onHero)),
          ),
          Transform.translate(
            offset: const Offset(0, -AppSpace.sm),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.tile),
                child: SizedBox(
                  height: AppSpace.xxl * 3.2,
                  child: _draft['media_type'] == 'image' && '${_draft['media_url'] ?? ''}'.isNotEmpty
                      ? IgnorePointer(child: AdCard(ad: _draft))
                      : _PreviewSlide(ad: _draft),
                ),
              ),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < 3; i++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: AppSpace.hair),
                width: i == 0 ? AppSpace.md : AppSpace.xs,
                height: AppSpace.xxs + AppSpace.hair,
                decoration: BoxDecoration(
                  color: i == 0 ? c.primary : c.divider,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Column(children: [bone(AppSpace.xxl + AppSpace.sm), AppSpace.gapXs, bone(AppSpace.xxxl + AppSpace.md)]),
          ),
        ]),
      ),
    ]);
  }
}

/// The ad's slide inside the preview's phone: its gradient, the "Ad" mark, the title and the line.
class _PreviewSlide extends StatelessWidget {
  const _PreviewSlide({required this.ad});

  final Map<String, dynamic> ad;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: supAdGradient(context, ad),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Align(
            alignment: AlignmentDirectional.topEnd,
            child: DecoratedBox(
              decoration: BoxDecoration(color: c.heroShade.withValues(alpha: .3), borderRadius: BorderRadius.circular(AppRadius.pill)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
                child: Text(t('إعلان', 'Ad'), style: AppType.meta(context).copyWith(color: c.onHero)),
              ),
            ),
          ),
          const Spacer(),
          Text('${ad['title'] ?? ''}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.onHero)),
          if ('${ad['body'] ?? ''}'.isNotEmpty)
            Text('${ad['body']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
        ]),
      ),
    );
  }
}

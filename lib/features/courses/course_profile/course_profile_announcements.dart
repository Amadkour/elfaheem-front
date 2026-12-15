// lib/features/courses/course_profile/course_profile_announcements.dart
//
// Course announcements (Tea1Class.dc.html?screen=announce): the teaching team posts to all students, lecture students
// or sections/labs (a TA posts to sections/labs unless granted lecture editing). One-way: students read them and
// reply privately to the teacher in the chat (privacy WP3); posting notifies them. Teacher pages use the restrained
// motion only (M9 presses): a wide page shows the list beside an inline composer, a phone opens the same composer
// as a sheet.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/org/org_v3.dart' show orgParseUtc;
import 'package:flutter_education_app/features/courses/course_profile/course_profile_models.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_screen.dart' show cpCall, cpErrorMessage;
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';

Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

class CpAnnouncementsTab extends StatefulWidget {
  const CpAnnouncementsTab({super.key, required this.profile, required this.onChanged, this.load = true});
  final CourseProfile profile;
  final Future<void> Function() onChanged;

  /// False in tests: show the profile's preview only.
  final bool load;

  @override
  State<CpAnnouncementsTab> createState() => _CpAnnouncementsTabState();
}

class _CpAnnouncementsTabState extends State<CpAnnouncementsTab> {
  late List<Map<String, dynamic>> _items = widget.profile.announcements;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.load) _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final r = await ApiClient().get('/api/v1/course-profile/${widget.profile.id}/announcements');
      if (!mounted) return;
      setState(() => _items = [for (final e in (_map(r)['items'] as List? ?? const [])) _map(e)]);
    } catch (e) {
      if (mounted) setState(() => _error = cpErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _compose() async {
    final posted = await showAppSheet<bool>(context, (_) => _Composer(profile: widget.profile));
    if (posted == true) await _posted();
  }

  Future<void> _posted() async {
    await _fetch();
    await widget.onChanged();
  }

  Future<void> _delete(Map<String, dynamic> a) async {
    if (!await appConfirm(context, message: t('حذف هذا الإعلان؟', 'Delete this announcement?'), danger: true)) return;
    final r = await cpCall(() => ApiClient().delete('/api/v1/course-profile/${widget.profile.id}/announcements/${a['id']}'),
        ok: t('تم الحذف', 'Deleted'));
    if (r != null) await _fetch();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final canPost = p.caps.announce && !p.readOnly;
    final Widget body;
    if (_loading) {
      body = const AppListSkeleton(items: 3);
    } else if (_error != null && _items.isEmpty) {
      body = AppEmpty(icon: Icons.cloud_off_rounded, title: _error!, actionLabel: t('إعادة المحاولة', 'Retry'), onAction: _fetch);
    } else if (_items.isEmpty) {
      body = AppEmpty(
        icon: Icons.campaign_outlined,
        title: t('لا إعلانات بعد', 'No announcements yet'),
        message: canPost ? t('انشر أول إعلان لطلابك', 'Post the first announcement to your students') : null,
        actionLabel: canPost ? t('إعلان جديد', 'New announcement') : null,
        onAction: canPost ? _compose : null,
      );
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, a) in _items.indexed) ...[
          if (i > 0) AppSpace.gapSm,
          CpAnnouncementCard(item: a, onDelete: a['can_delete'] == true && !p.readOnly ? () => _delete(a) : null),
        ],
      ]);
    }
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 860 && canPost;
      final list = AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClHead(
            title: t('الإعلانات', 'Announcements'),
            count: _items.isEmpty ? null : appNumber(_items.length),
            trailing: wide || !canPost
                ? null
                : AppButton.primary(
                    key: const ValueKey('announcements.new'),
                    size: AppButtonSize.sm,
                    icon: Icons.add_rounded,
                    label: t('إعلان جديد', 'New announcement'),
                    onPressed: _compose,
                  ),
          ),
          AppSpace.gapSm,
          body,
        ]),
      );
      return ClColumns(main: [
        list,
      ], side: [
        if (wide)
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ClHead(
                title: t('إعلان جديد', 'New announcement'),
                trailing: Icon(Icons.campaign_outlined, size: AppIconSize.lg, color: context.colors.textDark),
              ),
              AppSpace.gapSm,
              _Composer(profile: p, onPosted: _posted),
            ]),
          ),
      ]);
    });
  }
}

/// One announcement. `compact` = title + one body line (overview / side rail).
class CpAnnouncementCard extends StatelessWidget {
  const CpAnnouncementCard({super.key, required this.item, this.onDelete, this.compact = false});
  final Map<String, dynamic> item;
  final VoidCallback? onDelete;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final when = orgParseUtc(item['created_at']);
    final author = _map(item['author'])['name'];
    final body = '${item['body'] ?? ''}'.trim();
    final aud = cpAudienceLabel('${item['track'] ?? 'all'}');
    final pinned = item['pinned'] == true;
    final seen = item['seen_count'] is num ? (item['seen_count'] as num).toInt() : null;
    final total = item['audience_count'] is num ? (item['audience_count'] as num).toInt() : null;
    final meta = AppType.meta(context).copyWith(color: c.textLight);
    // a very narrow phone (or large text): the time goes under the text
    final tight = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) < 340;
    return Container(
      padding: EdgeInsets.all(compact ? AppSpace.sm : AppSpace.md),
      decoration: BoxDecoration(
        color: c.cardBg,
        gradient: pinned
            ? LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [Color.alphaBlend(set.tint.withValues(alpha: .45), c.cardBg), c.cardBg],
              )
            : null,
        borderRadius: BorderRadius.circular(AppRadius.nav),
        border: Border.all(color: pinned ? Color.lerp(set.tint, set.mark, .3)! : c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (pinned) ClTag(t('مثبّت', 'Pinned'), set.tone, icon: Icons.push_pin_outlined),
              ClQuietTag(t(aud.$1, aud.$2)),
            ]),
          ),
          if (when != null && !tight) ...[AppSpace.gapXs, Tooltip(message: AppTime.dateTime(when), child: Text(clAgo(when), style: meta))],
          if (onDelete != null)
            AppIconButton(icon: Icons.delete_outline_rounded, tooltip: t('حذف', 'Delete'), onPressed: onDelete),
        ]),
        AppSpace.gapXs,
        Text('${item['title'] ?? ''}', maxLines: compact ? 1 : 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
        if (body.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(body, maxLines: compact ? 2 : 8, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textMedium)),
        ],
        if ((tight && when != null) || !compact && (author != null || seen != null)) ...[
          AppSpace.gapXs,
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (tight && when != null) Text(clAgo(when), style: meta),
            if (!compact && seen != null && total != null)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.visibility_outlined, size: AppIconSize.sm, color: c.textLight),
                const SizedBox(width: AppSpace.xxs),
                Flexible(child: Text(t('شاهده ${appNumber(seen)} من ${appNumber(total)}', 'Seen by $seen of $total'), style: meta)),
              ]),
            if (!compact && author != null) Text('$author', maxLines: 1, overflow: TextOverflow.ellipsis, style: meta),
          ]),
        ],
      ]),
    );
  }
}

/// The composer: a sheet on a phone (no [onPosted]: it pops with true), inline on a wide page ([onPosted] runs and
/// the form clears).
class _Composer extends StatefulWidget {
  const _Composer({required this.profile, this.onPosted});
  final CourseProfile profile;
  final Future<void> Function()? onPosted;

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  late final bool _taOnly = widget.profile.role == 'ta' && !widget.profile.caps.manageLecture;
  late String _track = _taOnly ? 'section' : 'all';
  bool _pinned = false, _notify = true, _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_title.text.trim().isEmpty) {
      showAppNotice(t('اكتب عنوانًا للإعلان', 'Write a title'), error: true);
      return;
    }
    setState(() => _busy = true);
    final r = await cpCall(
        () => ApiClient().post('/api/v1/course-profile/${widget.profile.id}/announcements', body: {
              'track': _track,
              'title': _title.text.trim(),
              'body': _body.text.trim(),
              'pinned': _pinned,
              'notify': _notify,
            }),
        ok: t('تم نشر الإعلان', 'Announcement posted'));
    if (!mounted) return;
    setState(() => _busy = false);
    if (r == null) return;
    final after = widget.onPosted;
    if (after == null) {
      Navigator.of(context).pop(true);
      return;
    }
    _title.clear();
    _body.clear();
    await after();
  }

  @override
  Widget build(BuildContext context) {
    final tracks = _taOnly ? const ['section'] : const ['all', 'lecture', 'section'];
    final c = context.colors;
    final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppField(controller: _title, label: t('العنوان', 'Title')),
      AppSpace.gapSm,
      AppField(controller: _body, label: t('النص', 'Message'), maxLines: 5),
      AppSpace.gapSm,
      Text(t('الجمهور', 'Audience'), style: AppType.label(context)),
      AppSpace.gapXs,
      AppDropdown<String>(
        key: const ValueKey('announcements.audience'),
        value: _track,
        enabled: tracks.length > 1,
        items: [for (final k in tracks) DropdownMenuItem(value: k, child: Text(t(cpAudienceLabel(k).$1, cpAudienceLabel(k).$2)))],
        onChanged: (v) => setState(() => _track = v ?? _track),
      ),
      if (_taOnly) ...[
        AppSpace.gapXs,
        Text(t('صلاحيتك تشمل طلاب السكاشن والمعامل', 'Your rights cover section & lab students'), style: AppType.meta(context).copyWith(color: c.textLight)),
      ],
      AppSpace.gapXs,
      AppSwitchTile(
        title: t('إرسال إشعار إلى الطلاب', 'Notify the students'),
        value: _notify,
        onChanged: (v) => setState(() => _notify = v),
      ),
      if (widget.profile.role != 'ta') const ClDashRule(),
      if (widget.profile.role != 'ta')
        AppSwitchTile(
          title: t('تثبيته في الأعلى', 'Pin it on top'),
          value: _pinned,
          onChanged: (v) => setState(() => _pinned = v),
        ),
      AppSpace.gapMd,
      AppButton.primary(expand: true, icon: Icons.send_rounded, label: t('نشر', 'Post'), busy: _busy, onPressed: _busy ? null : _send),
    ]);
    if (widget.onPosted != null) return form;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppSheetHeader(t('إعلان جديد', 'New announcement')),
      Flexible(
        child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.md), child: form),
      ),
    ]);
  }
}

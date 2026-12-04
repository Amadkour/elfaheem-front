/// lib/features/downloads/downloads_screen.dart
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart' show HelpInfoButton;
import 'package:flutter_education_app/design/app_kit.dart'
    show AppListSkeleton, AppRefresh, AppTabs, AppTabItem, AppEmpty, AppStatusBadge, AppTone, AppButton, AppWidth, AppWidthBox,
        AppCard, AppHero, AppHeroStat, AppIconButton, AppAccent, AppArea, AppButtonSize, appInkOnFill;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppDeal;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/course_access.dart';
import 'package:flutter_education_app/core/offline/app_connectivity.dart';
import 'package:flutter_education_app/core/offline/offline_video_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/sessions/material/session_material_model.dart';
import 'package:flutter_education_app/features/sessions/video/video_player_screen.dart';
import 'package:flutter_education_app/utils/helpers.dart';

import 'package:flutter_education_app/core/offline/offline_strings.dart';
import 'package:flutter_education_app/features/attendance/attendance_strings.dart';
import 'package:flutter_education_app/features/attendance/offline_attendance_tab.dart';
import 'package:flutter_education_app/features/exams/offline/offline_exam_screen.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/design/app_header.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart';

// ════════════════════════════════════════════════════════════════════════════
// DownloadsScreen — every encrypted video saved on this device.
//   • Opened from Profile → Downloads
//   • Opened automatically at app start when the device is offline
//     (see main.dart), so the student can keep watching.
// Works without any network call.
// ════════════════════════════════════════════════════════════════════════════

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key, this.debugItems});

  /// Test seam (review renders): these rows instead of the device's saved videos.
  @visibleForTesting
  final List<OfflineItem>? debugItems;

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  final OfflineVideoService _svc = OfflineVideoService.instance;
  List<OfflineItem> _items = const [];
  bool _loading = true;
  final Set<int> _endedCourses = {}; // courses whose plan ended / was withdrawn (server answer, online only)
  int _tab = 0; // 0 = Downloads, 1 = Attendance (works offline, courses stored locally)

  @override
  void initState() {
    super.initState();
    _svc.downloadedIds.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _svc.downloadedIds.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final items = widget.debugItems ?? await _svc.listItems();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
    _refreshAccess(items);
  }

  /// Online: ONE bulk call for every downloaded course; a definite "no access" marks its videos "Access ended".
  /// A network error, a timeout or no connection changes nothing (fail open).
  Future<void> _refreshAccess(List<OfflineItem> items) async {
    if (!AppConnectivity.instance.isOnline) return;
    final ids = {for (final i in items) ?i.courseId};
    if (ids.isEmpty) return;
    try {
      final map = await CourseAccessApi().many(ids).timeout(const Duration(seconds: 8));
      if (!mounted) return;
      setState(() {
        _endedCourses
          ..clear()
          ..addAll([
            for (final e in map.entries)
              if (offlineVerdict(online: true, courseKnown: true, access: e.value) == OfflineVerdict.refuse) e.key,
          ]);
      });
    } catch (_) {}
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  SessionMaterialModel _asMaterial(OfflineItem it) => SessionMaterialModel(
        id: it.materialId,
        sessionId: it.sessionId,
        name: it.title,
        description: it.description,
        type: SessionMaterialType.video,
        order: 0,
        createdAt: it.createdAt,
        completed: false,
      );

  void _open(OfflineItem it) {
    HapticFeedback.selectionClick();
    // VideoPlayerScreen sees the local copy and plays it without any API call.
    // The other downloads of the same session are the lecture list / "up next".
    final same = _items.where((o) => o.sessionId == it.sessionId).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(
          material: _asMaterial(it),
          playlist: same.map(_asMaterial).toList(),
        ),
      ),
    );
  }

  Future<void> _delete(OfflineItem it) async {
    final ok = await Helpers.confirmDialog(
      context,
      title: offlineT('dl_delete_title'),
      confirm: 'delete'.tr,
    );
    if (ok == true) await _svc.deleteById(it.id);
  }

  Future<void> _deleteAll() async {
    final ok = await Helpers.confirmDialog(
      context,
      title: offlineT('dl_delete_all_title'),
      confirm: 'delete'.tr,
    );
    if (ok == true) await _svc.deleteAll();
  }

  void _goHome() {
    Navigator.of(context)
        .pushReplacementNamed(context.read<MyAuthProvider>().homeRoute);
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  /// "620 MB" / "٦٢٠ م.ب", "5.3 GB" / "٥٫٣ جيجا".
  String _fmtSize(int bytes) {
    if (bytes <= 0) return '—';
    const mb = 1024 * 1024;
    if (bytes >= 1024 * mb) return appDigits('${(bytes / (1024 * mb)).toStringAsFixed(1)} ${'s7f_unit_gb'.tr}');
    return appDigits('${(bytes / mb).toStringAsFixed(bytes >= 10 * mb ? 0 : 1)} ${'s7f_unit_mb'.tr}');
  }

  /// The time left on a saved lesson ("25 days left").
  String _fmtExpiry(DateTime expiresAt) {
    final days = expiresAt.difference(DateTime.now()).inDays;
    if (days <= 0) return offlineT('dl_expires_today');
    return appDigits(countText(days,
        ar1: 'يبقى يوم', ar2: 'يبقى يومين', arFew: 'يبقى {n} أيام', arMany: 'يبقى {n} يوم', en1: '1 day left', en: '{n} days left'));
  }

  /// The empty page's "Open my courses": back to the dashboard, on the courses tab.
  void _openMyCourses() {
    Navigator.of(context).popUntil((r) => r.isFirst);
    AppNavigator.requestedTab.value = null;
    AppNavigator.requestedTab.value = 'my_courses';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tc = context.watch<ThemeConfigProvider>();
    final canPop = Navigator.of(context).canPop();
    final totalBytes = _items.fold<int>(0, (s, e) => s + e.sizeBytes);
    final wide = MediaQuery.sizeOf(context).width >= 600;

    final tabs = AppTabs(
      expand: !wide,
      index: _tab,
      onChanged: (v) => setState(() => _tab = v),
      // phones: the three labels alone (with their icons they no longer fit 360 px)
      items: [
        AppTabItem('s7f_dl_tab_lessons'.tr, icon: wide ? Icons.download_done_rounded : null, count: _items.isEmpty ? null : _items.length),
        AppTabItem(attT('att_tab_attendance'), icon: wide ? Icons.how_to_reg_rounded : null),
        AppTabItem(t('الاختبارات', 'Exams'), icon: wide ? Icons.offline_pin_rounded : null),
      ],
    );
    // the connection line: offline, or back online on the start page
    final Widget? status = tc.serverUnreachable
        ? _StatusCard(
            icon: Icons.wifi_off_rounded,
            danger: true,
            text: 's7f_dl_offline'.tr,
            actionLabel: offlineT('dl_retry_connection'),
            loading: tc.isRetrying,
            onAction: () => context.read<ThemeConfigProvider>().reload(),
          )
        : !canPop
            ? _StatusCard(
                icon: Icons.wifi_rounded,
                text: offlineT('dl_back_online'),
                actionLabel: offlineT('dl_go_home'),
                actionIcon: Icons.home_rounded,
                onAction: _goHome,
              )
            : null;

    final Widget body;
    if (_tab != 0) {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, 0),
          child: AppWidthBox(width: AppWidth.reading, child: tabs),
        ),
        Expanded(child: _tab == 2 ? const OfflineExamsList() : const OfflineAttendanceTab()),
      ]);
    } else {
      final empty = !_loading && _items.isEmpty;
      final soon = _items.where((it) => it.expiresAt.difference(DateTime.now()).inDays <= 3).length;
      final card = AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Stu2Profile: the lessons / attendance switch at the head of the card, its own width on a wide page
          Align(alignment: AlignmentDirectional.centerStart, child: tabs),
          const SizedBox(height: AppSpace.md),
          if (_loading)
            const AppListSkeleton(items: 3, padding: EdgeInsets.zero)
          else if (empty)
            _EmptyState(onOpenCourses: canPop ? _openMyCourses : null)
          else ...[
            Row(children: [
              Expanded(child: Text('s7f_dl_space'.tr, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700))),
              Text(_fmtSize(totalBytes), style: AppType.meta(context)),
            ]),
            const SizedBox(height: AppSpace.sm),
            for (final (i, it) in _items.indexed)
              AppDeal(
                index: i,
                group: 'downloads',
                child: _DownloadTile(
                  item: it,
                  index: i,
                  sizeLabel: _fmtSize(it.sizeBytes),
                  expiryLabel: _fmtExpiry(it.expiresAt),
                  expiringSoon: it.expiresAt.difference(DateTime.now()).inDays <= 3,
                  accessEnded: it.courseId != null && _endedCourses.contains(it.courseId),
                  onTap: () => _open(it),
                  onDelete: () => _delete(it),
                ),
              ),
          ],
        ]),
      );
      body = AppRefresh(
        onRefresh: _load,
        child: SdHeroList(
          width: AppWidth.content,
          hero: AppHero(
            title: empty ? 'sd_dl_empty_title'.tr : 's7f_dl_title'.tr,
            subtitle: empty ? 'sd_dl_empty_sub'.tr : 'sd_dl_sub'.tr,
            wipe: false, // the rows are dealt in (M5)
            // wide: what is saved, from the device's own list (no request)
            stats: empty || _loading
                ? const []
                : [
                    AppHeroStat(
                      value: appDigits('${_items.length}'),
                      label: countText(_items.length, ar1: 'درس', arFew: 'دروس', arMany: 'درس', en1: 'lesson', en: 'lessons'),
                    ),
                    AppHeroStat(value: _fmtSize(totalBytes), label: 's7f_dl_space'.tr),
                    if (soon > 0) AppHeroStat(value: appDigits('$soon'), label: 's7f_dl_soon'.tr),
                  ],
          ),
          children: [
            ?status,
            card,
          ],
        ),
      );
    }

    return Directionality(
      textDirection: Helpers.pageDirection,
      child: SdArea(
        area: AppArea.me,
        child: BasePage(
          appBar: AppHeader(
            title: 's7f_dl_title'.tr,
            // Opened as the start page (nothing to go back to) → home button.
            leading: canPop
                ? null
                : AppIconButton(tooltip: offlineT('dl_go_home'), icon: Icons.home_rounded, onHero: true, onPressed: _goHome),
            actions: [
              const HelpInfoButton(pageId: 'downloads'),
              if (_items.isNotEmpty && _tab == 0)
                AppIconButton(
                  tooltip: offlineT('dl_delete_all'),
                  icon: Icons.delete_sweep_outlined,
                  onHero: true,
                  onPressed: _deleteAll,
                ),
            ],
          ),
          child: ColoredBox(color: c.background, child: body),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Widgets
// ════════════════════════════════════════════════════════════════════════════

/// The connection line on top (Stu2Profile state=offline): a sun note with the icon and the words, the action as a
/// small text button at its end (offline: try again; back online on the start page: go home).
class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.icon,
    required this.text,
    required this.actionLabel,
    required this.onAction,
    this.actionIcon = Icons.refresh_rounded,
    this.danger = false,
    this.loading = false,
  });

  final IconData icon;
  final IconData actionIcon;
  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  /// No connection: the sun note; otherwise the mint one.
  final bool danger;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = danger ? c.kit.warn : c.kit.ok;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.xxs, AppSpace.xxs, AppSpace.xxs),
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
        child: LayoutBuilder(builder: (context, box) {
          final note = Row(children: [
            Icon(icon, color: tone.ink, size: AppIconSize.sm),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                child: Text(text, style: AppType.label(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700)),
              ),
            ),
          ]);
          final action = AppButton.ghost(
            label: actionLabel,
            icon: actionIcon,
            size: AppButtonSize.sm,
            busy: loading,
            onPressed: loading ? null : onAction,
          );
          // a narrow note puts its action under the words
          if (box.maxWidth < 420) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              note,
              Align(alignment: AlignmentDirectional.centerEnd, child: action),
            ]);
          }
          return Row(children: [Expanded(child: note), action]);
        }),
      ),
    );
  }
}

/// One saved lesson (Stu2Profile `screen=downloads`): a soft bordered row with a coloured video thumbnail and its
/// play mark, the title, its facts (subject, size), the time left as a tag (sky; sun when ≤ 3 days; coral when the
/// plan ended) and a round delete at the end.
class _DownloadTile extends StatelessWidget {
  const _DownloadTile({
    required this.item,
    required this.index,
    required this.sizeLabel,
    required this.expiryLabel,
    this.expiringSoon = false,
    this.accessEnded = false,
    required this.onTap,
    required this.onDelete,
  });

  final OfflineItem item;
  final int index;
  final String sizeLabel;
  final String expiryLabel;
  final bool expiringSoon, accessEnded;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  static const _thumbs = [AppAccent.sun, AppAccent.grape, AppAccent.sky, AppAccent.mint, AppAccent.pink, AppAccent.lime];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.accent(_thumbs[index % _thumbs.length]);
    final facts = [
      if ((item.description ?? '').isNotEmpty) item.description!,
      sizeLabel,
    ].join(AppConfig.lang == 'ar' ? '، ' : ', ');
    final radius = BorderRadius.circular(AppRadius.tile);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Material(
        color: c.background,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.divider, width: AppBorder.strong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Row(children: [
              // the video: a 16:10 coloured plate with the play mark
              ExcludeSemantics(
                child: Container(
                  width: AppDashSize.avatar + AppSpace.ml,
                  height: AppDashSize.disc - AppBorder.strong * 4,
                  decoration: BoxDecoration(color: tone.color, borderRadius: BorderRadius.circular(AppRadius.chip)),
                  child: Icon(Icons.play_arrow_rounded, color: appInkOnFill(context, tone.color), size: AppIconSize.lg),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                  const SizedBox(height: AppSpace.xxs / 2),
                  Text(appDigits(facts), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  const SizedBox(height: AppSpace.xxs),
                  if (accessEnded)
                    AppStatusBadge(label: 's7f_dl_ended'.tr, tone: AppTone.danger, dense: true)
                  else
                    AppStatusBadge(label: expiryLabel, tone: expiringSoon ? AppTone.warning : AppTone.info, dense: true),
                ]),
              ),
              const SizedBox(width: AppSpace.xs),
              _RoundDelete(label: 'delete'.tr, onPressed: onDelete),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The row's round outlined delete (44, a hairline ring on the card colour).
class _RoundDelete extends StatelessWidget {
  const _RoundDelete({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: label,
      child: Material(
        color: c.cardBg,
        shape: CircleBorder(side: BorderSide(color: c.divider, width: AppBorder.strong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox.square(
            dimension: AppTouch.min,
            child: Icon(Icons.delete_outline_rounded, size: AppIconSize.sm, color: c.textDark, semanticLabel: label),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({this.onOpenCourses});

  /// "Open my courses" (left out when the page is the offline start page).
  final VoidCallback? onOpenCourses;

  @override
  Widget build(BuildContext context) => AppEmpty(
        icon: Icons.download_rounded,
        title: 'sd_dl_empty_how'.tr,
        message: 'sd_dl_empty_later'.tr,
        actionLabel: onOpenCourses == null ? null : 's7f_dl_open_courses'.tr,
        onAction: onOpenCourses,
      );
}

// lib/features/exports/exports_center_page.dart
//
// The Export Studio's hub (D-130 / D-134) and the small pieces every export page shares.
//
//   ExportsCenterPage({admin})   tabs: Export log (admin.export_log, admins only) · Scheduled (export.schedules) ·
//                                Shared links (export.share_links); each tab keeps its feature key
//   ExportFormatChip / ExportTintPill   the tinted format / status pills (text kept at WCAG AA over its tint)
//   ExportActionButton           an icon + text action with a 48 px target
//   ExportsLoadError             "needs a server update" banner, or a calm error with Try again
//   exportFormatLabel / exportFormatIcon / exportFormatColor / exportFormatOf / exportMimeOf / exportsListPadding
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_contrast.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/export/table_export_model.dart' show tx;
import 'package:flutter_education_app/features/admin/adm_kit.dart' show admRoleAny;
import 'package:flutter_education_app/features/admin/sup/sup_kit.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_f.dart' show supNumber;
import 'package:flutter_education_app/config/app_config.dart' show AppConfig;
import 'package:flutter_education_app/design/export/export_studio_api.dart';

import 'package:flutter_education_app/features/exports/export_links_page.dart';
import 'package:flutter_education_app/features/exports/export_log_page.dart';
import 'package:flutter_education_app/features/exports/export_schedules_page.dart';

const kExportSchedulesKey = 'export.schedules';
const kExportLinksKey = 'export.share_links';
const kExportLogKey = 'admin.export_log';

/// The widest the export pages' content grows on desktop.
const double kExportsMaxWidth = 880;

/// List padding that keeps the content at most [kExportsMaxWidth] wide, centred, with the page gutter.
EdgeInsets exportsListPadding(double width, {double top = AppSpace.sm, double bottom = AppSpace.xl}) {
  final g = AppSpace.gutter(width);
  final side = math.max(g, (width - kExportsMaxWidth) / 2);
  return EdgeInsets.fromLTRB(side, top, side, bottom);
}

String exportFormatLabel(String format) => switch (format.toLowerCase()) {
      'xlsx' => 'Excel',
      'docx' => 'Word',
      'pdf' => 'PDF',
      'csv' => 'CSV',
      '' => tx('exs_format_file', 'File', 'ملف'),
      _ => format.toUpperCase(),
    };

IconData exportFormatIcon(String format) => switch (format.toLowerCase()) {
      'xlsx' => Icons.table_chart_rounded,
      'docx' => Icons.description_rounded,
      'pdf' => Icons.picture_as_pdf_rounded,
      'csv' => Icons.grid_on_rounded,
      _ => Icons.insert_drive_file_rounded,
    };

Color exportFormatColor(BuildContext context, String format) {
  final c = context.colors;
  return switch (format.toLowerCase()) {
    'xlsx' => c.success,
    'docx' => c.charcoal,
    'pdf' => c.danger,
    'csv' => c.accent2,
    _ => c.primary,
  };
}

/// The format of a file name, from its extension ('' when it has none).
String exportFormatOf(String? fileName) {
  final n = (fileName ?? '').trim();
  final dot = n.lastIndexOf('.');
  return dot < 0 || dot == n.length - 1 ? '' : n.substring(dot + 1).toLowerCase();
}

String exportMimeOf(String fileName) => switch (exportFormatOf(fileName)) {
      'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'pdf' => 'application/pdf',
      'csv' => 'text/csv',
      _ => 'application/octet-stream',
    };

/// A tinted pill: icon + label in [color], the label darkened / lightened until it reads (WCAG AA) on its tint.
class ExportTintPill extends StatelessWidget {
  const ExportTintPill(this.label, {super.key, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = color.withValues(alpha: 0.12);
    final ink = ensureContrast(color, [Color.alphaBlend(tint, c.cardBg)]);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
      decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: AppIconSize.xs, color: ink), const SizedBox(width: AppSpace.xxs)],
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

/// The format of a file as a pill: "Excel" with the sheet icon, "PDF" with the PDF icon …
class ExportFormatChip extends StatelessWidget {
  const ExportFormatChip(this.format, {super.key});
  final String format;

  @override
  Widget build(BuildContext context) =>
      ExportTintPill(exportFormatLabel(format), color: exportFormatColor(context, format), icon: exportFormatIcon(format));
}

/// An action with an icon AND a text label, at least 48 × 48.
class ExportActionButton extends StatelessWidget {
  const ExportActionButton({super.key, required this.icon, required this.label, required this.onPressed, this.color, this.busy = false});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final col = ensureContrast(color ?? c.primary, [c.cardBg]);
    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: col,
        minimumSize: const Size(AppTouch.min, AppTouch.min),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.controlAll),
      ),
      onPressed: busy ? null : onPressed,
      icon: busy
          ? SizedBox(width: AppIconSize.sm, height: AppIconSize.sm, child: CircularProgressIndicator(strokeWidth: AppBorder.focus, color: col))
          : Icon(icon, size: AppIconSize.md),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: col, fontWeight: FontWeight.w600)),
    );
  }
}

/// What a page shows when its load failed: [missing] → the "needs a server update" banner; otherwise the error and
/// a Try again button.
class ExportsLoadError extends StatelessWidget {
  const ExportsLoadError({super.key, required this.message, this.missing = false, this.onRetry});

  final String message;
  final bool missing;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (missing) {
      return AppBanner(
        icon: Icons.system_update_rounded,
        color: c.warning,
        text: tx('exs_needs_update_long', 'This needs a server update. Ask your administrator to update the server.',
            'هذه الميزة تحتاج تحديث الخادم. اطلب من المسؤول تحديثه.'),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      AppEmpty(icon: Icons.cloud_off_rounded, title: tx('exs_load_failed', 'Could not load this page', 'تعذّر تحميل الصفحة'), message: message),
      if (onRetry != null)
        AppButton.secondary(label: tx('exs_retry', 'Try again', 'أعد المحاولة'), icon: Icons.refresh_rounded, onPressed: onRetry),
    ]);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  The hub
// ═════════════════════════════════════════════════════════════════════════════

String exportsCenterTitle() => tx('exs_center_title', 'Exports', 'التصدير');

class ExportsCenterPage extends StatefulWidget {
  const ExportsCenterPage({super.key, this.admin = false});

  /// Shows the Export log tab (platform / organization admins).
  final bool admin;

  @override
  State<ExportsCenterPage> createState() => _ExportsCenterPageState();
}

/// The exports page (the reference's SupData exports, super 099-101): a hero with the month's figures and the two
/// "make" buttons, then the log, the scheduled reports and the shared links as tabs. Each tab keeps its kill switch
/// (a switched-off tab is not offered); the full pages stay for the deep links.
class _ExportsCenterPageState extends State<ExportsCenterPage> {
  final _sch = GlobalKey<ExportSchedulesPageState>();
  final _links = GlobalKey<ExportLinksPageState>();
  int _tab = 0;
  List<ExportScheduleInfo>? _schedules;
  List<ExportLinkInfo>? _linkItems;
  int? _month;

  bool _on(String key) => !AppConfig.disableList.contains(key);

  @override
  void initState() {
    super.initState();
    if (widget.admin && _on(kExportLogKey)) _loadMonth();
  }

  Future<void> _loadMonth() async {
    final now = DateTime.now().toUtc();
    final r = await ExportStudioApi.instance.readLog(from: DateTime.utc(now.year, now.month), page: 1, size: 1);
    if (mounted && r.ok) setState(() => _month = r.data!.total);
  }

  void _later(VoidCallback f) => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(f);
      });

  @override
  Widget build(BuildContext context) {
    final log = widget.admin && _on(kExportLogKey);
    final sch = _on(kExportSchedulesKey);
    final links = _on(kExportLinksKey);
    final tabs = <(AppTabItem, Widget)>[
      if (log) (supTab(tx('a2f_tab_log', 'Log', 'السجل')), const ExportLogPage(embedded: true)),
      if (sch)
        (
          supTab(tx('a2f_tab_sch', 'Scheduled', 'المجدولة')),
          ExportSchedulesPage(key: _sch, embedded: true, onItems: (v) => _later(() => _schedules = v)),
        ),
      if (links)
        (
          supTab(tx('a2f_tab_links', 'Shared links', 'روابط المشاركة')),
          ExportLinksPage(key: _links, embedded: true, onItems: (v) => _later(() => _linkItems = v)),
        ),
    ];
    final now = DateTime.now().toUtc();
    final schedules = _schedules, linkItems = _linkItems;
    return SupPage(
      role: admRoleAny(context),
      title: exportsCenterTitle(),
      kicker: exportsCenterTitle(),
      headline: log
          ? tx('a2f_exs_head', 'Who exported what and when, and reports that reach you on their own', 'من صدّر ماذا ومتى، وتقارير تصلك تلقائيًا')
          : tx('a1_exs_center_head', 'Your scheduled files and shared links', 'ملفاتك المجدولة وروابط المشاركة'),
      line: log
          ? tx('a2f_exs_line', 'The log keeps every export from anywhere: from the app, through a shared link or on a schedule.',
              'السجل يحفظ كل تصدير من أي مكان: من التطبيق أو برابط مشاركة أو مجدول.')
          : tx('a2f_exs_line_user', 'Schedule reports that reach you by e-mail, and share a file with a link that expires.',
              'جدول تقارير تصلك بالبريد الإلكتروني، وشارك ملفًا برابط ينتهي.'),
      width: AppWidth.wide,
      ride: true,
      actions: [
        if (sch)
          SupHeroButton(
            label: tx('a2f_exs_schedule', 'Schedule a report', 'جدولة تقرير'),
            icon: Icons.event_repeat_rounded,
            onTap: () => _sch.currentState?.create(),
          ),
        if (links)
          AppButton.primary(
            label: tx('a2f_exs_link', 'Share link', 'رابط مشاركة'),
            icon: Icons.add_link_rounded,
            onPressed: () => _links.currentState?.create(),
          ),
      ],
      stats: [
        if (_month != null) AppHeroStat(value: supNumber(_month!), label: tx('a2f_dc_month_exports', 'Exports this month', 'تصدير هذا الشهر')),
        if (schedules != null) AppHeroStat(value: supNumber(schedules.length), label: tx('a2f_exs_scheduled', 'Scheduled reports', 'تقارير مجدولة')),
        if (linkItems != null)
          AppHeroStat(value: supNumber(linkItems.where((l) => l.activeAt(now)).length), label: tx('a2f_exs_active_links', 'Active links', 'رابط نشط')),
        if (schedules != null)
          AppHeroStat(value: supNumber(schedules.where((s) => s.paused).length), label: tx('a2f_exs_paused', 'Stopped schedules', 'جدولة متوقفة')),
      ],
      tabs: tabs.length > 1 ? [for (final t in tabs) t.$1] : null,
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      body: tabs.isEmpty
          ? AppEmpty(icon: Icons.file_download_off_rounded, title: tx('a2f_exs_off', 'Exports are switched off', 'التصدير متوقف'))
          : SupTabStack(index: _tab, children: [for (final t in tabs) t.$2]),
    );
  }
}

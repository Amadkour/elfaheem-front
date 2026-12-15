// lib/features/admin/data/admin_exports_page.dart
//
// The admin's exports on ONE page (AdmData exports, reference 052): three shortcuts to the full pages, the scheduled
// exports and the shared links side by side, then the log. The full pages (edit, delete, revoke, the log's filters)
// stay in lib/features/exports and open from the shortcuts; the sheets that make a schedule or a link are theirs too.
// Each part keeps its own kill switch.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/export/export_studio_api.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/features/exports/export_links_page.dart';
import 'package:flutter_education_app/features/exports/export_log_page.dart';
import 'package:flutter_education_app/features/exports/export_schedules_page.dart';
import 'package:flutter_education_app/features/exports/exports_center_page.dart';

import '../adm_kit.dart';
import '../sup/sup_parts_f.dart' show supGrid, supPair;

/// What was exported, in words: a page key the app knows, else the key itself.
String admExportPageLabel(ExportLogEntry e) {
  final raw = (e.dataset ?? '').isNotEmpty ? e.dataset! : e.pageKey;
  final key = 'ad6_xp_${raw.split('.').last}';
  return key.tr == key ? raw : key.tr;
}

AppTone admExportFormatTone(String format) => switch (format.toLowerCase()) {
      'xlsx' || 'csv' => AppTone.success,
      'pdf' => AppTone.warning,
      'docx' => AppTone.info,
      _ => AppTone.neutral,
    };

/// One scheduled export: what, when and how it arrives, its state, pause / resume and "run it now".
class AdmScheduleRow extends StatelessWidget {
  const AdmScheduleRow({super.key, required this.schedule, this.busy = false, this.onToggle, this.onRun, this.onTap});

  final ExportScheduleInfo schedule;
  final bool busy;
  final VoidCallback? onToggle, onRun, onTap;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final s = schedule;
    final next = s.nextRunAt;
    final tone = s.paused ? kit.accent(AppAccent.sky) : (s.format == 'pdf' ? kit.error : kit.accent(AppAccent.sky));
    final note = s.paused ? exportPauseReasonText(s.pauseReason) : (next == null ? '' : 'a2f_sch_next'.tr.replaceAll('{t}', AppTime.dateTime(next)));
    return AdmPickBox(
      onTap: onTap,
      child: Row(children: [
        Opacity(opacity: s.paused ? .6 : 1, child: AdmGlyph(Icons.schedule_rounded, tone, size: AppTouch.min - AppSpace.xs)),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(s.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
            Text(
              appDigits([exportFormatLabel(s.format), exportScheduleCadence(s), if (s.delivery == 'email') 'ad6_xp_by_mail'.tr].join('، ')),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context),
            ),
            const SizedBox(height: AppSpace.hair),
            Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              AppStatusBadge(label: (s.paused ? 'a2f_sch_off' : 'a2f_sch_on').tr, tone: s.paused ? AppTone.neutral : AppTone.success, dense: true),
              if (note.isNotEmpty) Text(note, style: AppType.meta(context)),
            ]),
          ]),
        ),
        Column(mainAxisSize: MainAxisSize.min, children: [
          AdmSquare(
            key: ValueKey('adm.sch.toggle.${s.id}'),
            icon: s.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            label: (s.paused ? 'ad6_xp_resume' : 'ad6_xp_pause').tr,
            onTap: busy ? null : onToggle,
          ),
          AdmSquare(key: ValueKey('adm.sch.run.${s.id}'), icon: Icons.bolt_outlined, label: 'a2f_sch_run'.tr, onTap: busy ? null : onRun),
        ]),
      ]),
    );
  }
}

/// One shared link: the file, who may open it and until when, its state and its downloads.
class AdmShareRow extends StatelessWidget {
  const AdmShareRow({super.key, required this.link, required this.now, this.onTap});

  final ExportLinkInfo link;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = link;
    final active = l.activeAt(now);
    final name = l.fileName ?? '';
    final dot = name.lastIndexOf('.');
    return AdmPickRow(
      onTap: onTap,
      leading: AdmGlyph(Icons.link_rounded, context.colors.kit.accent(AppAccent.mint), size: AppTouch.min - AppSpace.xs),
      title: dot > 0 ? name.substring(0, dot) : name,
      line: appDigits([
        exportFormatLabel(exportFormatOf(l.fileName)),
        exportAudienceLabel(l.audience),
        if (l.revoked) 'ad6_xp_revoked'.tr.replaceAll('{ago}', mdAgo(l.revokedAt!)) else if (!active) 'ad6_xp_expired'.tr.replaceAll('{ago}', mdAgo(l.expiresAt!)) else exportLinkStateText(l, now),
      ].join('، ')),
      end: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        AppStatusBadge(
          label: active ? 'ad6_xp_active'.tr : (l.revoked ? 'a2f_link_cancelled' : 'a2f_link_ended').tr,
          tone: active ? AppTone.success : AppTone.neutral,
          dense: true,
        ),
        const SizedBox(height: AppSpace.xxs),
        Text(
          countText(l.downloadCount, ar0: 'لا تحميلات', ar1: 'تحميل واحد', ar2: 'تحميلان', arFew: '{n} تحميلات', arMany: '{n} تحميلًا', en0: 'no downloads', en1: '1 download', en: '{n} downloads'),
          style: AppType.meta(context),
        ),
      ]),
    );
  }
}

/// The log's newest rows.
class AdmExportLogTable extends StatelessWidget {
  const AdmExportLogTable({super.key, required this.rows});

  final List<ExportLogEntry> rows;

  @override
  Widget build(BuildContext context) {
    Text cell(BuildContext context, String s) =>
        Text(s, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w400));
    Widget tag(String s, AppTone tone) => Align(alignment: AlignmentDirectional.centerStart, child: AppStatusBadge(label: s, tone: tone, dense: true));
    return AdmTable<ExportLogEntry>(
      rows: rows,
      columns: [
        AdmCol(label: 'ad6_xp_page'.tr, flex: 3, cell: (context, e) => Text(admExportPageLabel(e), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context))),
        AdmCol(label: 'ad6_xp_format'.tr, cell: (_, e) => tag(exportFormatLabel(e.format), admExportFormatTone(e.format))),
        AdmCol(label: 'ad6_xp_rows'.tr, phone: false, cell: (context, e) => cell(context, e.rows == null ? '—' : appNumber(e.rows!))),
        AdmCol(label: 'ad6_xp_channel'.tr, phone: false, cell: (_, e) => tag(exportChannelLabel(e.channel), AppTone.neutral)),
        AdmCol(
          label: 'ad6_xp_by'.tr,
          phone: false,
          flex: 3,
          cell: (context, e) => cell(context, (e.userName ?? '').trim().isNotEmpty ? e.userName! : (e.userId == null ? 'ad6_xp_system'.tr : '#${e.userId}')),
        ),
        AdmCol(label: 'ad6_al_time'.tr, cell: (context, e) => Text(mdAgo(e.createdAt), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
      ],
    );
  }
}

/// A shortcut card: the glyph, the name, one line.
class AdmShortcut extends StatelessWidget {
  const AdmShortcut({super.key, required this.icon, required this.tone, required this.title, required this.line, required this.onTap});

  final IconData icon;
  final KitTone tone;
  final String title, line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          AdmGlyph(icon, tone, size: AppTouch.min - AppSpace.hair),
          AppSpace.gapSm,
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
          const SizedBox(height: AppSpace.xxs),
          Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ]),
      );
}

class AdminExportsPage extends StatefulWidget {
  const AdminExportsPage({super.key, this.api});

  final ExportStudioApi? api;

  @override
  State<AdminExportsPage> createState() => _AdminExportsPageState();
}

class _AdminExportsPageState extends State<AdminExportsPage> {
  ExportStudioApi get _api => widget.api ?? ExportStudioApi.instance;

  /// The links page makes the new link (its sheets are its own); it stands off the stage for that and feeds the list.
  final _linksPage = GlobalKey<ExportLinksPageState>();
  int _gen = 0;

  List<ExportScheduleInfo>? _schedules;
  List<ExportLinkInfo>? _links;
  List<ExportLogEntry>? _log;
  String? _schError, _logError;
  int? _week, _weekRows, _busy;

  bool _on(String key) => !AppConfig.disableList.contains(key);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await Future.wait([if (_on(kExportSchedulesKey)) _loadSchedules(), if (_on(kExportLogKey)) _loadLog()]);
  }

  Future<void> _refresh() async {
    setState(() => _gen++);
    await _load();
  }

  Future<void> _loadSchedules() async {
    final r = await _api.schedules();
    if (!mounted) return;
    setState(() {
      _schError = r.ok ? null : r.error;
      if (r.ok) _schedules = r.data!;
    });
  }

  Future<void> _loadLog() async {
    final r = await _api.readLog(page: 1, size: 8);
    if (!mounted) return;
    setState(() {
      _logError = r.ok ? null : r.error;
      if (r.ok) _log = r.data!.items;
    });
    if (!r.ok) return;
    final w = await _api.readLog(from: DateTime.now().toUtc().subtract(const Duration(days: 7)), page: 1, size: 100);
    if (!mounted || !w.ok) return;
    setState(() {
      _week = w.data!.total;
      // the rows only when the whole week is here: never a part passed off as the total
      _weekRows = w.data!.total <= w.data!.items.length ? w.data!.items.fold<int>(0, (s, e) => s + (e.rows ?? 0)) : null;
    });
  }

  Future<void> _toggle(ExportScheduleInfo s) async {
    setState(() => _busy = s.id);
    final r = s.paused ? await _api.resumeSchedule(s.id) : await _api.pauseSchedule(s.id);
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (r.ok) _schedules = [for (final x in _schedules ?? const <ExportScheduleInfo>[]) x.id == s.id ? r.data! : x];
    });
    showAppNotice(r.ok ? (r.data!.paused ? 'ad6_xp_paused' : 'ad6_xp_resumed').tr : r.error!, error: !r.ok);
  }

  Future<void> _run(ExportScheduleInfo s) async {
    showAppNotice('ad6_xp_preparing'.tr);
    final r = await _api.runScheduleNow(s.id);
    if (!r.ok) showAppNotice(r.error!, error: true);
  }

  Future<void> _newSchedule([ExportScheduleInfo? edit]) async {
    if (await showScheduleExportSheet(context, edit: edit, api: widget.api) && mounted) await _loadSchedules();
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final sch = _on(kExportSchedulesKey), links = _on(kExportLinksKey), log = _on(kExportLogKey);
    final now = DateTime.now().toUtc();
    final schedules = _schedules, linkItems = _links, logRows = _log;

    final shortcuts = [
      if (sch)
        AdmShortcut(
          icon: Icons.schedule_rounded,
          tone: kit.accent(AppAccent.sky),
          title: exportSchedulesTitle(),
          line: 'ad6_xp_sch_line'.tr,
          onTap: () => _push(ExportSchedulesPage(api: widget.api)),
        ),
      if (links)
        AdmShortcut(
          icon: Icons.link_rounded,
          tone: kit.accent(AppAccent.mint),
          title: exportLinksTitle(),
          line: 'ad6_xp_links_line'.tr,
          onTap: () => _push(ExportLinksPage(api: widget.api)),
        ),
      if (log)
        AdmShortcut(
          icon: Icons.history_rounded,
          tone: kit.accent(AppAccent.grape),
          title: exportLogTitle(),
          line: 'ad6_xp_log_line'.tr,
          onTap: () => _push(const ExportLogPage()),
        ),
    ];

    Widget list(String title, Widget action, List<Widget> rows) => AdmListCard(title: title, action: action, children: rows);

    final schCard = !sch
        ? null
        : list(exportSchedulesTitle(), AdmLink(key: const ValueKey('adm.sch.new'), label: '+ ${'ad6_xp_sch_new'.tr}', onTap: _newSchedule), [
            if (_schError != null)
              ExportsLoadError(message: _schError!, onRetry: _loadSchedules)
            else if (schedules == null)
              const AppListSkeleton(items: 2, padding: EdgeInsets.zero)
            else if (schedules.isEmpty)
              AppEmpty(icon: Icons.event_repeat_rounded, title: 'ad6_xp_sch_none'.tr)
            else
              for (final s in schedules)
                AdmScheduleRow(schedule: s, busy: _busy == s.id, onToggle: () => _toggle(s), onRun: () => _run(s), onTap: () => _newSchedule(s)),
          ]);
    final linkCard = !links
        ? null
        : list(exportLinksTitle(), AdmLink(key: const ValueKey('adm.link.new'), label: '+ ${'ad6_xp_link_new'.tr}', onTap: () => _linksPage.currentState?.create()), [
            if (linkItems == null)
              const AppListSkeleton(items: 2, padding: EdgeInsets.zero)
            else if (linkItems.isEmpty)
              AppEmpty(icon: Icons.link_off_rounded, title: 'ad6_xp_links_none'.tr)
            else
              for (final l in linkItems.take(6)) AdmShareRow(link: l, now: now, onTap: () => _push(ExportLinksPage(api: widget.api))),
          ]);

    return AdmPage(
      width: AppWidth.full,
      ride: true,
      title: exportsCenterTitle(),
      kicker: exportsCenterTitle(),
      headline: 'ad6_xp_head'.tr,
      subtitle: 'ad6_xp_line'.tr,
      onRefresh: _refresh,
      stats: [
        if (schedules != null) AppHeroStat(value: appNumber(schedules.length), label: 'ad6_xp_st_sch'.tr),
        if (linkItems != null) AppHeroStat(value: appNumber(linkItems.where((l) => l.activeAt(now)).length), label: 'ad6_xp_st_links'.tr),
        if (_week != null) AppHeroStat(value: appNumber(_week!), label: 'ad6_xp_st_week'.tr),
        if (_weekRows != null) AppHeroStat(value: appNumber(_weekRows!), label: 'ad6_xp_st_rows'.tr),
      ],
      body: Stack(children: [
        if (links)
          Offstage(
            child: KeyedSubtree(
              key: ValueKey(_gen),
              child: ExportLinksPage(
                key: _linksPage,
                api: widget.api,
                embedded: true,
                onItems: (v) => WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? setState(() => _links = v) : null),
              ),
            ),
          ),
        AdmSplit(
        children: (context, _) => [
          if (shortcuts.isEmpty) AppCard(child: AppEmpty(icon: Icons.file_download_off_rounded, title: 'a2f_exs_off'.tr)),
          if (shortcuts.isNotEmpty) LayoutBuilder(builder: (context, box) => supGrid(box.maxWidth, shortcuts, cell: AppWidth.chip * 1.4)),
          if (schCard != null || linkCard != null)
            LayoutBuilder(builder: (context, box) {
              // the two lists keep their own heights
              if (schCard == null || linkCard == null) return schCard ?? linkCard!;
              if (box.maxWidth < AppWidth.strip * 1.5) return supPair(box.maxWidth, schCard, linkCard);
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: schCard),
                const SizedBox(width: AdmSplit.gap),
                Expanded(child: linkCard),
              ]);
            }),
          if (log)
            AdmListCard(
              title: exportLogTitle(),
              action: AdmLink(key: const ValueKey('adm.log.all'), label: 'ad6_xp_log_all'.tr, onTap: () => _push(const ExportLogPage())),
              children: [
                if (_logError != null)
                  ExportsLoadError(message: _logError!, onRetry: _loadLog)
                else if (logRows == null)
                  const AppListSkeleton(items: 3, padding: EdgeInsets.zero)
                else if (logRows.isEmpty)
                  AppEmpty(icon: Icons.history_rounded, title: 'ad6_xp_log_none'.tr)
                else
                  AdmExportLogTable(rows: logRows),
              ],
            ),
        ],
      ),
      ]),
    );
  }
}

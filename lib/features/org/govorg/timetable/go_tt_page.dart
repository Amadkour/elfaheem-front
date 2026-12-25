// lib/features/org/govorg/timetable/go_tt_page.dart — «الجدول الدراسي», the ONE timetable page (plan §4, T11 wiring).
// Top to bottom: the landing card (one sentence, one button; the wizard and the build open under it), one row of
// tools («الملاحظات», «المراجعة والنشر», «مقارنة النسخ», «تصدير»), then the week grid. One controller feeds the card, the
// grid, the drawer and the review page, so a change anywhere shows everywhere without a second request or a timer.
// Opened from the versions list of the planning unit (GoVersionsPage). «جدولي» is `openGoTtMyWeek`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../../core/api_client.dart';
import '../../../../core/live/event_wait.dart' show JobWatch;
import '../../org_page_header.dart' show OrgPushedPage;
import '../../org_v3.dart' show orgCall, orgErrorText;
import '../go_common.dart' show goPush;
import '../go_space_api.dart' show GoSpaceApi;
import '../go_space_pages.dart' show GoLoadsPage, GoSpacesPage;
import 'go_tt_api.dart';
import 'go_tt_build.dart';
import 'go_tt_compare.dart';
import 'go_tt_controller.dart';
import 'go_tt_findings.dart';
import 'go_tt_grid.dart';
import 'go_tt_groups.dart';
import 'go_tt_home.dart';
import 'go_tt_models.dart';
import 'go_tt_my_week.dart';
import 'go_tt_publish.dart';
import 'go_tt_tools.dart';
import 'go_tt_wizard.dart';

/// «جدولي»: the signed-in person's own week (an instructor or a student), read only.
Future<void> openGoTtMyWeek(BuildContext context, int orgId) => goPush(
      context,
      OrgPushedPage(title: goTtS('gov_tt_my_title', 'جدولي', 'My timetable'), helpPageId: goTtHelpId, child: GoTtMyWeekPage(orgId: orgId)),
    );

class GoTtPage extends StatefulWidget {
  const GoTtPage({super.key, required this.orgId, required this.versionId, this.termName = '', this.api});

  final int orgId;
  final int versionId;
  final String termName;

  /// Tests pass a fake; the page builds every other API on [orgId].
  final GoTtApi? api;

  @override
  State<GoTtPage> createState() => _GoTtPageState();
}

class _GoTtPageState extends State<GoTtPage> {
  late final GoTtApi _api = widget.api ?? GoTtApi(widget.orgId);
  late final GoTtController _c = GoTtController(_api, widget.versionId);
  late final GoTtBuildApi _build = GoTtBuildApi(widget.orgId);
  final _gridKey = GlobalKey();
  int _recheck = 0;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<GoTtBoard> _loadBoard() async {
    await _c.load();
    final b = _c.board;
    if (b == null) throw ApiException(statusCode: 0, message: _c.notice ?? '');
    return b;
  }

  void _toGrid() {
    final ctx = _gridKey.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: AppMotion.of(context).base, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
  }

  /// «أصلح الكل تلقائيًا»: the build in `repair` mode, watched like any build (JobWatch inside the runner's API).
  Future<void> _repairAll() async {
    final b = _c.board;
    if (b == null) return;
    try {
      var j = await _build.start(widget.versionId, b.revision, mode: 'repair');
      final w = JobWatch(id: j.id);          // the live event; a slow poll only while the stream is down
      try {
        while (j.running && mounted && !w.disposed) {
          await w.next(const Duration(seconds: 2), fallbackEvery: const Duration(seconds: 8));
          j = await _build.job(widget.versionId, j.id);
        }
      } finally {
        w.dispose();
      }
      showAppNotice(j.failed ? (j.errorText.isEmpty ? goTtS('gov_tt_build_failed', 'تعذّر بناء الجدول، ولم يتغير شيء.', 'The build failed; nothing changed.') : j.errorText) : goTtS('gov_tt_repaired', 'أُصلح ما أمكن إصلاحه.', 'Everything that could be fixed was fixed.'), error: j.failed);
    } on Object catch (e) {
      showAppNotice(orgErrorText(ApiException.from(e)), error: true);
    }
    await _c.load();
  }

  Future<void> _findings({GoTtFinding? focus}) => showGoTtFindingsDrawer(context, _c, onRepairAll: _repairAll, onLocate: (_) {
        Navigator.of(context).maybePop();
        _toGrid();
      });

  Future<bool> _action(String action, Map<String, dynamic> body) async =>
      (await orgCall(() => GoSpaceApi(widget.orgId).versionAction(widget.versionId, action, body), ok: goTtS('gov_tt_done', 'تم.', 'Done.'))).ok;

  Future<void> _review() => goPush(
        context,
        GoTtPublishPage(
          api: GoTtPublishApi(widget.orgId),
          controller: _c,
          onAction: _action,
          onOpenFinding: (f) {
            Navigator.of(context).maybePop();
            _findings(focus: f);
          },
          onCompare: _compare,
          onExport: _export,
          onEditGroups: (id) => _editGroups(courseId: id),
        ),
      );

  Future<void> _compare() {
    final b = _c.board;
    return goPush(
      context,
      GoTtComparePage(
        api: GoTtCompareApi(widget.orgId),
        versionId: widget.versionId,
        termId: b?.termId,
        periods: b?.periods ?? const [],
        roomNames: {for (final p in b?.places ?? const <GoTtPlace>[]) if (p.roomId != null && p.room != null) p.roomId!: p.room!},
      ),
    );
  }

  Future<void> _export() async {
    final b = _c.board;
    if (b != null) await exportGoTtBoard(context, b, title: widget.termName.isEmpty ? null : '${goTtS('gov_tt_exp_title', 'الجدول الدراسي', 'Timetable')} — ${widget.termName}');
  }

  /// The group-size editor (a `split_mismatch` notice's fix); afterwards the board and the data check reload.
  Future<void> _editGroups({int? courseId}) => showGoTtGroupSizes(context, orgId: widget.orgId, versionId: widget.versionId, courseId: courseId, onSaved: () async {
        await _c.load();
        if (mounted) setState(() => _recheck++);
      });

  /// A preflight line's ONE fix: the screen that owns the missing data.
  void _openFix(GoTtPreflightLine l) {
    switch (l.fixKind) {
      case 'open_loads':
        goPush(context, GoLoadsPage(orgId: widget.orgId, versionId: widget.versionId));
      case 'open_course' when l.code == 'split_mismatch':
        _editGroups(courseId: l.courseId);
      case 'merge_groups':
        _editGroups(courseId: l.courseId);
      case 'add_room' || 'lab':
        goPush(context, GoSpacesPage(orgId: widget.orgId));
      default:
        showAppNotice(l.text);
    }
  }

  Future<void> _parity(bool on) async {
    try {
      await _api.setWeekParity(on);
    } on Object catch (e) {
      showAppNotice(orgErrorText(ApiException.from(e)), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: goTtS('gov_tt_title', 'الجدول الدراسي', 'Timetable'),
        subtitle: widget.termName.isEmpty ? null : widget.termName,
        helpPageId: goTtHelpId,
        child: ListenableBuilder(
          listenable: _c,
          builder: (context, _) {
            final b = _c.board;
            return ListView(padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl), children: [
              GoTtHome(
                orgId: widget.orgId,
                versionId: widget.versionId,
                board: b,
                loadBoard: _loadBoard,
                loadPreflight: () => goTtPreflight(widget.orgId, widget.versionId),
                buildApi: _build,
                termName: widget.termName,
                refresh: _recheck,
                onOpenGrid: _toGrid,
                onOpenFix: _openFix,
                onFixRest: _findings,
                onSubmit: _review,
                onPublish: _review,
                onParity: _parity,
                onUndo: () async {
                  await _c.undo();
                },
              ),
              if (b != null) ...[
                AppSpace.gapSm,
                _tools(context, b),
                AppSpace.gapMd,
                KeyedSubtree(key: _gridKey, child: GoTtGrid(controller: _c)),
              ],
            ]);
          },
        ),
      );

  Widget _tools(BuildContext context, GoTtBoard b) {
    final n = b.findings.length;
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      AppButton.tonal(
        key: const ValueKey('tt-findings'),
        label: n == 0 ? goTtS('gov_tt_find_title', 'الملاحظات', 'Findings') : '${goTtS('gov_tt_find_title', 'الملاحظات', 'Findings')} ($n)',
        icon: b.healthHard > 0 ? Icons.error_outline_rounded : Icons.checklist_rounded,
        onPressed: _findings,
      ),
      AppButton.tonal(key: const ValueKey('tt-review'), label: goTtS('gov_tt_pub_title', 'مراجعة الجدول ونشره', 'Review and publish'), icon: Icons.verified_outlined, onPressed: _review),
      AppButton.tonal(key: const ValueKey('tt-compare'), label: goTtS('gov_tt_cmp_title', 'مقارنة النسخ', 'Compare versions'), icon: Icons.compare_arrows_rounded, onPressed: _compare),
      AppButton.tonal(key: const ValueKey('tt-export'), label: goTtS('gov_tt_exp_button', 'تصدير الجدول', 'Export the timetable'), icon: Icons.file_download_outlined, onPressed: _export),
      if (b.canEdit)
        PopupMenuButton<String>(
          key: const ValueKey('tt-more'),
          tooltip: goTtS('gov_tt_more', 'المزيد', 'More'),
          onSelected: (v) => v == 'substitute' ? showGoTtSubstitute(context, orgId: widget.orgId, versionId: widget.versionId) : openGoTtConstraints(context, widget.orgId),
          itemBuilder: (_) => [
            if (b.status == 'published') PopupMenuItem(value: 'substitute', child: Text(goTtS('gov_tt_sub_title', 'بديل ليوم واحد', 'One-day substitute'))),
            PopupMenuItem(value: 'constraints', child: Text(goTtS('gov_tt_con_title', 'الاستراحات وأيام الراحة', 'Breaks and days off'))),
          ],
        ),
    ]);
  }
}

// lib/features/org/govorg/timetable/go_tt_publish.dart — review & publish (plan §4.6, TT-F07) and the export.
// «نشر» is enabled only at zero hard findings and zero unplaced; when it is not, the reasons are listed under the button,
// each hard one linked to its finding (the drawer). The approval is the Faculty Council decision (number + date) or the
// Dean's reference when the council delegated; a 422 `council_decision_required` is drawn on the field, a 409
// `publish_blocked` shows its `reason` with the blockers. Export: Export Studio inside `bilingualExport`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/design/app_badges.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../../core/api_client.dart';
import '../../../admin/admin_common.dart' show t, asInt, asMap, asMapList, asStr;
import '../../org_page_header.dart' show OrgPushedPage;
import '../../org_providers.dart' show orgBase;
import '../../org_v3.dart' show orgErrorText;
import 'go_tt_models.dart';

String _s(String key, String ar, String en) {
  final v = translate(key);
  return v == key ? t(ar, en) : v;
}

/// What the server said when it refused to publish (409 `publish_blocked`, 422 `council_decision_required`).
class GoTtPublishRefusal {
  const GoTtPublishRefusal({this.code = '', this.reason = '', this.text = '', this.findings = const [], this.activities = const [], this.count = 0, this.deanAllowed = false, this.field});

  /// Parses an [ApiException] (body `{"detail": {code, message, reason, findings, activities, …}}`).
  factory GoTtPublishRefusal.from(Object e) {
    final ex = ApiException.from(e);
    final d = asMap(ApiException.asMap(ex.body)?['detail']);
    final code = ex.code ?? asStr(d['code']);
    return GoTtPublishRefusal(
      code: code,
      reason: asStr(d['reason']),
      text: orgErrorText(ex),
      findings: [for (final f in asMapList(d['findings'])) GoTtFinding.fromJson(f)],
      activities: asMapList(d['activities']),
      count: asInt(d['count']),
      deanAllowed: d['dean_allowed'] == true,
      field: switch (code) {
        'council_decision_required' || 'council_ref_invalid' => 'council_ref',
        'council_date_invalid' => 'council_date',
        'dean_ref_invalid' => 'dean_ref',
        _ => null,
      },
    );
  }

  final String code;

  /// hard_findings | unplaced | signoffs_missing | split_mismatch
  final String reason;
  final String text;
  final List<GoTtFinding> findings;
  final List<Map<String, dynamic>> activities;
  final int count;
  final bool deanAllowed;

  /// The form field the message belongs under (null = the blockers list).
  final String? field;

  bool get blocked => code == 'publish_blocked';
}

class GoTtPublishApi {
  GoTtPublishApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/tt';

  /// `POST /tt/versions/{vid}/publish`; the references are sent only when given.
  Future<Map<String, dynamic>> publish(int vid, {String? councilRef, String? councilDate, String? deanRef}) async => asMap(await _api.post('$base/versions/$vid/publish', body: {
        if (councilRef != null && councilRef.trim().isNotEmpty) 'council_ref': councilRef.trim(),
        if (councilDate != null && councilDate.trim().isNotEmpty) 'council_date': councilDate.trim(),
        if (deanRef != null && deanRef.trim().isNotEmpty) 'dean_ref': deanRef.trim(),
      }));
}

/// The last summary line: meetings, rooms, instructors of the board.
({int meetings, int rooms, int instructors}) goTtSummary(GoTtBoard b) => (
      meetings: b.places.length,
      rooms: {for (final p in b.places) if (p.roomId != null) p.roomId}.length,
      instructors: {for (final p in b.places) ...p.instructorIds}.length,
    );

/// The pushed page. [onOpenFinding] opens the drawer on a blocker; [onPublished] runs after success.
class GoTtPublishPage extends StatefulWidget {
  const GoTtPublishPage({super.key, required this.api, required this.board, this.onOpenFinding, this.onPublished, this.onCompare, this.onExport});

  final GoTtPublishApi api;
  final GoTtBoard board;
  final void Function(GoTtFinding? f)? onOpenFinding;
  final VoidCallback? onPublished;
  final VoidCallback? onCompare;
  final VoidCallback? onExport;

  @override
  State<GoTtPublishPage> createState() => _PublishState();
}

class _PublishState extends State<GoTtPublishPage> {
  final _ref = TextEditingController();
  final _date = TextEditingController();
  final _dean = TextEditingController();
  GoTtPublishRefusal? _refusal;
  bool _busy = false;
  bool _done = false;
  String? _failure;

  @override
  void dispose() {
    _ref.dispose();
    _date.dispose();
    _dean.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    setState(() {
      _busy = true;
      _refusal = null;
      _failure = null;
    });
    try {
      await widget.api.publish(widget.board.versionId, councilRef: _ref.text, councilDate: _date.text, deanRef: _dean.text);
      _done = true;
      widget.onPublished?.call();
    } on Object catch (e) {
      final r = GoTtPublishRefusal.from(e);
      if (r.code.isEmpty) {
        _failure = orgErrorText(ApiException.from(e));
      } else {
        _refusal = r;
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: _s('gov_tt_pub_title', 'مراجعة الجدول ونشره', 'Review and publish'),
        child: GoTtPublishBody(
          board: widget.board,
          refCtrl: _ref,
          dateCtrl: _date,
          deanCtrl: _dean,
          refusal: _refusal,
          failure: _failure,
          busy: _busy,
          published: _done,
          onPublish: _publish,
          onOpenFinding: widget.onOpenFinding,
          onCompare: widget.onCompare,
          onExport: widget.onExport,
        ),
      );
}

class GoTtPublishBody extends StatelessWidget {
  const GoTtPublishBody({
    super.key,
    required this.board,
    required this.refCtrl,
    required this.dateCtrl,
    required this.deanCtrl,
    this.refusal,
    this.failure,
    this.busy = false,
    this.published = false,
    this.onPublish,
    this.onOpenFinding,
    this.onCompare,
    this.onExport,
  });

  final GoTtBoard board;
  final TextEditingController refCtrl;
  final TextEditingController dateCtrl;
  final TextEditingController deanCtrl;
  final GoTtPublishRefusal? refusal;
  final String? failure;
  final bool busy;
  final bool published;
  final VoidCallback? onPublish;
  final void Function(GoTtFinding? f)? onOpenFinding;
  final VoidCallback? onCompare;
  final VoidCallback? onExport;

  /// The local reasons the button is off (the server's own list is shown after a 409).
  bool get _localBlocked => board.healthHard > 0 || board.hard.isNotEmpty || board.unplaced > 0;

  String? _fieldError(String f) => refusal != null && refusal!.field == f ? refusal!.text : null;

  @override
  Widget build(BuildContext context) {
    final sum = goTtSummary(board);
    final hard = board.hard;
    final r = refusal;
    final blockers = <GoTtFinding>[...hard, if (r != null && r.blocked) for (final f in r.findings) if (!hard.any((h) => h.code == f.code && h.keys.join(',') == f.keys.join(','))) f];
    final showDean = r?.deanAllowed ?? false;
    return ListView(
      padding: const EdgeInsets.all(AppSpace.md),
      children: [
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppStatusBadge(label: _s('gov_tt_pub_meetings', 'لقاءات', 'Meetings') + ': ${sum.meetings}', tone: AppTone.brand, icon: Icons.event_note_rounded),
          AppStatusBadge(label: _s('gov_tt_pub_rooms', 'قاعات', 'Rooms') + ': ${sum.rooms}', tone: AppTone.info, icon: Icons.meeting_room_outlined),
          AppStatusBadge(label: _s('gov_tt_pub_instructors', 'محاضرون', 'Instructors') + ': ${sum.instructors}', tone: AppTone.info, icon: Icons.person_outline_rounded),
          AppStatusBadge(label: _s('gov_tt_pub_status', 'الحالة', 'Status') + ': ${_status(board.status)}', tone: board.status == 'published' ? AppTone.success : AppTone.neutral),
        ]),
        const SizedBox(height: AppSpace.md),
        if (published || board.status == 'published')
          AppEmpty(icon: Icons.verified_rounded, title: _s('gov_tt_pub_done', 'نُشر الجدول', 'The timetable is published'), message: _s('gov_tt_pub_done_body', 'أُبلغ المحاضرون والطلاب، وصارت النسخة السابقة «مُستبدلة».', 'Instructors and students were notified; the previous version is now superseded.'))
        else ...[
          AppCard(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(header: true, child: Text(_s('gov_tt_pub_approval', 'الاعتماد', 'Approval'), style: AppType.section(context))),
              const SizedBox(height: AppSpace.xxs),
              Text(_s('gov_tt_pub_approval_hint', 'يعتمد مجلس الكلية الجدول، أو العميد إذا فوّضه المجلس. أدخل رقم القرار وتاريخه.', 'The Faculty Council approves the timetable, or the Dean when the council delegated it. Enter the decision number and date.'), style: AppType.meta(context)),
              const SizedBox(height: AppSpace.sm),
              AppField(key: const ValueKey('gov_tt_pub_ref'), controller: refCtrl, label: _s('gov_tt_pub_ref', 'رقم قرار المجلس', 'Council decision number'), required: true, ltr: true, errorText: _fieldError('council_ref')),
              const SizedBox(height: AppSpace.sm),
              AppField(key: const ValueKey('gov_tt_pub_date'), controller: dateCtrl, label: _s('gov_tt_pub_date', 'تاريخ القرار', 'Decision date'), hint: 'YYYY-MM-DD', ltr: true, keyboard: TextInputType.datetime, errorText: _fieldError('council_date')),
              if (showDean) ...[
                const SizedBox(height: AppSpace.sm),
                AppField(key: const ValueKey('gov_tt_pub_dean'), controller: deanCtrl, label: _s('gov_tt_pub_dean', 'مرجع اعتماد العميد (بالتفويض)', "Dean's approval reference (delegated)"), ltr: true, errorText: _fieldError('dean_ref')),
              ],
            ]),
          ),
          const SizedBox(height: AppSpace.md),
          AppButton.primary(
            key: const ValueKey('gov_tt_pub_button'),
            label: _s('gov_tt_pub_button', 'نشر الجدول', 'Publish the timetable'),
            icon: Icons.publish_rounded,
            expand: true,
            busy: busy,
            onPressed: _localBlocked || onPublish == null ? null : () => onPublish!(),
          ),
          if (_localBlocked || (r != null && r.blocked)) ...[
            const SizedBox(height: AppSpace.sm),
            Semantics(
              container: true,
              label: _s('gov_tt_pub_why', 'أسباب تعذّر النشر', 'Why publishing is off'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(_s('gov_tt_pub_why', 'أسباب تعذّر النشر', 'Why publishing is off'), style: AppType.label(context)),
                const SizedBox(height: AppSpace.xs),
                if (r != null && r.blocked) Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: AppStatusBadge(key: const ValueKey('gov_tt_pub_blocked'), label: r.text, tone: AppTone.danger, icon: Icons.block_rounded)),
                if (board.unplaced > 0 || (r != null && r.reason == 'unplaced'))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xs),
                    child: _Blocker(text: _s('gov_tt_pub_unplaced', 'لقاءات بلا موعد: ', 'Unplaced meetings: ') + '${board.unplaced > 0 ? board.unplaced : r!.count}', onOpen: onOpenFinding == null ? null : () => onOpenFinding!(null)),
                  ),
                if (r != null && r.reason == 'signoffs_missing') Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: _Blocker(text: _s('gov_tt_pub_signoffs', 'لم توقّع كل الأقسام المالكة للمقررات بعد.', 'Not every owning department has signed.'))),
                for (final f in blockers) Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: _Blocker(text: f.text.isEmpty ? f.code : f.text, onOpen: onOpenFinding == null ? null : () => onOpenFinding!(f))),
              ]),
            ),
          ],
          if (failure != null) Padding(padding: const EdgeInsets.only(top: AppSpace.sm), child: AppStatusBadge(label: failure!, tone: AppTone.danger, icon: Icons.error_outline_rounded)),
        ],
        const SizedBox(height: AppSpace.lg),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (onCompare != null) AppButton.tonal(label: _s('gov_tt_cmp_title', 'مقارنة النسخ', 'Compare versions'), icon: Icons.compare_arrows_rounded, onPressed: onCompare),
          if (onExport != null) AppButton.tonal(label: _s('gov_tt_exp_button', 'تصدير الجدول', 'Export the timetable'), icon: Icons.file_download_outlined, onPressed: onExport),
        ]),
      ],
    );
  }

  String _status(String s) => switch (s) {
        'draft' => _s('gov_tt_st_draft', 'مسودة', 'Draft'),
        'department_review' => _s('gov_tt_st_dept', 'مراجعة الأقسام', 'Department review'),
        'committee' => _s('gov_tt_st_committee', 'لجنة الجداول', 'Committee'),
        'approved' => _s('gov_tt_st_approved', 'معتمد', 'Approved'),
        'published' => _s('gov_tt_st_published', 'منشور', 'Published'),
        _ => s,
      };
}

class _Blocker extends StatelessWidget {
  const _Blocker({required this.text, this.onOpen});

  final String text;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.circle, size: AppIconSize.xs),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: Text(text, style: AppType.body(context))),
        if (onOpen != null) TextButton(onPressed: onOpen, child: Text(_s('gov_tt_pub_fix_link', 'عالج', 'Fix'))),
      ]);
}

/// The export of the grid: one row per meeting, through the Export Studio (Excel · Word · PDF), both languages.
Future<bool> exportGoTtBoard(BuildContext context, GoTtBoard b, {String? title}) {
  String periodLabel(List<int> ids) => [for (final id in ids) b.periods.where((p) => p.id == id).map((p) => p.label).firstOrNull ?? '$id'].join('–');
  return showAppExportSheet(
    context,
    bilingualExport(() => AppTableExport(
          id: 'govorg.timetable',
          title: title ?? _s('gov_tt_exp_title', 'الجدول الدراسي', 'Timetable'),
          fileName: 'timetable',
          columns: [
            AppExportColumn('title', _s('gov_tt_exp_c_title', 'النشاط', 'Activity'), locked: true),
            AppExportColumn('kind', _s('gov_tt_exp_c_kind', 'النوع', 'Type')),
            AppExportColumn('day', _s('gov_tt_exp_c_day', 'اليوم', 'Day')),
            AppExportColumn('period', _s('gov_tt_exp_c_period', 'الفترة', 'Period')),
            AppExportColumn('room', _s('gov_tt_exp_c_room', 'القاعة', 'Room')),
            AppExportColumn('groups', _s('gov_tt_exp_c_groups', 'المجموعات', 'Groups')),
            AppExportColumn('parity', _s('gov_tt_exp_c_parity', 'الأسبوع', 'Week')),
          ],
          rows: [
            for (final p in b.places)
              {
                'title': p.title,
                'kind': p.kind,
                'day': p.day,
                'period': periodLabel(p.periodIds),
                'room': p.room ?? '',
                'groups': p.groups.join(' · '),
                'parity': p.parity == 'odd' ? _s('gov_tt_my_odd', 'أسبوع فردي', 'Odd week') : p.parity == 'even' ? _s('gov_tt_my_even', 'أسبوع زوجي', 'Even week') : '',
              },
          ],
        )),
  );
}

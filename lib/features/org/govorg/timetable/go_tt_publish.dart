// lib/features/org/govorg/timetable/go_tt_publish.dart — review & publish (plan §4.6, TT-F07) and the export.
// «نشر» is enabled only at zero hard findings and zero unplaced; when it is not, the reasons are listed under the button,
// each hard one linked to its finding (the drawer). The approval is the Faculty Council decision (number + date) or the
// Dean's reference when the council delegated; a 422 `council_decision_required` is drawn on the field, a 409
// `publish_blocked` shows its `reason` with the blockers. Export: Export Studio inside `bilingualExport`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_badges.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/core/app_digits.dart';

import '../../../../core/api_client.dart';
import '../../../admin/admin_common.dart' show t, asInt, asMap, asMapList, asStr;
import '../../org_page_header.dart' show OrgPushedPage;
import '../../org_providers.dart' show orgBase;
import '../../org_v3.dart' show orgErrorText;
import 'go_tt_controller.dart';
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
      // a blocked publish whose reasons are not listed below says it in the server's own words (T11: the generic
      // code text hid a group-split refusal)
      text: code == 'publish_blocked' && ex.message.trim().isNotEmpty && asMapList(d['lines']).isEmpty && asMapList(d['findings']).isEmpty
          ? ex.message
          : orgErrorText(ex),
      findings: [
        for (final f in asMapList(d['findings'])) GoTtFinding.fromJson(f),
        for (final l in asMapList(d['lines'])) GoTtFinding.fromJson({...l, 'fixes': const []}),   // split_mismatch
      ],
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

/// An ISO date (YYYY-MM-DD) of [d] in the user's calendar (the server reads the decision date as an ISO date).
String goTtIsoDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The review stages in order (FAC-R1): draft → departments → committee → approved → published.
const goTtStages = ['draft', 'department_review', 'committee_review', 'approved', 'published'];

/// The pushed page «المراجعة والنشر»: ONE next step per stage, chosen by the server's `review` block. [onAction] runs a
/// review step (`submit`, `signoff`, `to_committee`, `approve`) and answers true on success; the page then reloads the
/// board through [controller]. [onOpenFinding] opens the drawer on a blocker; [onPublished] runs after success.
class GoTtPublishPage extends StatefulWidget {
  const GoTtPublishPage({super.key, required this.api, required this.controller, this.onAction, this.onOpenFinding, this.onEditGroups, this.onPublished, this.onCompare, this.onExport});

  final GoTtPublishApi api;
  final GoTtController controller;
  final Future<bool> Function(String action, Map<String, dynamic> body)? onAction;
  final void Function(GoTtFinding? f)? onOpenFinding;

  /// Opens the group-size editor on a course (the `split_mismatch` blocker's button).
  final void Function(int? courseId)? onEditGroups;
  final VoidCallback? onPublished;
  final VoidCallback? onCompare;
  final VoidCallback? onExport;

  @override
  State<GoTtPublishPage> createState() => _PublishState();
}

class _PublishState extends State<GoTtPublishPage> {
  final _ref = TextEditingController();
  final _date = TextEditingController(text: goTtIsoDate(DateTime.now()));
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

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, firstDate: DateTime(now.year - 2), lastDate: DateTime(now.year + 1), initialDate: DateTime.tryParse(_date.text) ?? now);
    if (d != null) setState(() => _date.text = goTtIsoDate(d));
  }

  Future<void> _publish(GoTtBoard b) async {
    setState(() {
      _busy = true;
      _refusal = null;
      _failure = null;
    });
    try {
      final saved = b.councilRef.isNotEmpty && b.councilDate.isNotEmpty;
      await widget.api.publish(b.versionId, councilRef: saved ? null : _ref.text, councilDate: saved ? null : _date.text, deanRef: saved ? null : _dean.text);
      _done = true;
      await widget.controller.load();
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

  Future<void> _step(String action, [Map<String, dynamic> body = const {}]) async {
    final run = widget.onAction;
    if (run == null) return;
    setState(() {
      _busy = true;
      _refusal = null;
      _failure = null;
    });
    final ok = await run(action, body);
    if (ok) await widget.controller.load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _sign(GoTtDeptSign d) async {
    final ref = TextEditingController();
    final date = TextEditingController(text: goTtIsoDate(DateTime.now()));
    final ok = await showAppSheet<bool>(context, (ctx) => StatefulBuilder(
          builder: (ctx, set) => AppSheetContent(
            title: _s('gov_tt_sign_title', 'توقيع القسم: {d}', 'Department sign-off: {d}').replaceAll('{d}', d.name),
            icon: Icons.draw_rounded,
            children: [
            AppField(key: const ValueKey('gov_tt_sign_ref'), controller: ref, label: _s('gov_tt_sign_ref', 'رقم قرار مجلس القسم', 'Department council decision number'), required: true, ltr: true, autofocus: true),
            const SizedBox(height: AppSpace.sm),
            _DateField(controller: date, label: _s('gov_tt_pub_date', 'تاريخ القرار', 'Decision date'), onPick: () async {
              final now = DateTime.now();
              final x = await showDatePicker(context: ctx, firstDate: DateTime(now.year - 2), lastDate: DateTime(now.year + 1), initialDate: DateTime.tryParse(date.text) ?? now);
              if (x != null) set(() => date.text = goTtIsoDate(x));
            }),
            const SizedBox(height: AppSpace.md),
            AppButton.primary(key: const ValueKey('gov_tt_sign_ok'), label: _s('gov_tt_sign', 'وقّع عن القسم', 'Sign for the department'), expand: true, onPressed: () => Navigator.of(ctx).pop(ref.text.trim().isNotEmpty)),
          ]),
        ));
    final body = {'dept_id': d.id, 'ref': ref.text.trim(), 'date': date.text.trim()};
    ref.dispose();
    date.dispose();
    if (ok == true) await _step('signoff', body);
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: _s('gov_tt_pub_title', 'مراجعة الجدول ونشره', 'Review and publish'),
        helpPageId: goTtHelpId,
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final b = widget.controller.board;
            if (b == null) return const AppListSkeleton(items: 3, withAvatar: false);
            return GoTtPublishBody(
              board: b,
              refCtrl: _ref,
              dateCtrl: _date,
              deanCtrl: _dean,
              refusal: _refusal,
              failure: _failure ?? (widget.controller.noticeIsError ? widget.controller.notice : null),
              busy: _busy,
              published: _done,
              onPublish: () => _publish(b),
              onPickDate: _pickDate,
              onSubmit: widget.onAction == null ? null : () => _step('submit'),
              onSign: widget.onAction == null ? null : _sign,
              onToCommittee: widget.onAction == null ? null : () => _step('to_committee'),
              onApprove: widget.onAction == null
                  ? null
                  : () => _step('approve', {
                        if (_ref.text.trim().isNotEmpty) 'council_ref': _ref.text.trim(),
                        if (_date.text.trim().isNotEmpty) 'council_date': _date.text.trim(),
                        if (_dean.text.trim().isNotEmpty) 'dean_ref': _dean.text.trim(),
                      }),
              onOpenFinding: widget.onOpenFinding,
              onEditGroups: widget.onEditGroups,
              onCompare: widget.onCompare,
              onExport: widget.onExport,
            );
          },
        ),
      );
}

/// The help page of every timetable screen.
const goTtHelpId = 'org.timetable';

/// A read-only date with a calendar button (nothing to type; the server takes an ISO date).
class _DateField extends StatelessWidget {
  const _DateField({required this.controller, required this.label, this.onPick, this.errorText});

  final TextEditingController controller;
  final String label;
  final VoidCallback? onPick;
  final String? errorText;

  @override
  Widget build(BuildContext context) => AppField(
        key: const ValueKey('gov_tt_pub_date'),
        controller: controller,
        label: label,
        ltr: true,
        readOnly: true,
        required: true,
        errorText: errorText,
        suffix: onPick == null ? null : AppIconButton(icon: Icons.event_rounded, tooltip: _s('gov_tt_pick_date', 'اختر التاريخ', 'Pick the date'), onPressed: onPick),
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
    this.onPickDate,
    this.onSubmit,
    this.onSign,
    this.onToCommittee,
    this.onApprove,
    this.onOpenFinding,
    this.onEditGroups,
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
  final VoidCallback? onPickDate;
  final VoidCallback? onSubmit;
  final void Function(GoTtDeptSign d)? onSign;
  final VoidCallback? onToCommittee;
  final VoidCallback? onApprove;
  final void Function(GoTtFinding? f)? onOpenFinding;
  final void Function(int? courseId)? onEditGroups;
  final VoidCallback? onCompare;
  final VoidCallback? onExport;

  /// The local reasons the button is off (the server's own list is shown after a 409).
  bool get _localBlocked => board.healthHard > 0 || board.hard.isNotEmpty || board.unplaced > 0;

  String? _fieldError(String f) => refusal != null && refusal!.field == f ? refusal!.text : null;

  @override
  Widget build(BuildContext context) {
    final sum = goTtSummary(board);
    final r = refusal;
    final status = published ? 'published' : board.status;
    return ListView(
      padding: const EdgeInsets.all(AppSpace.md),
      children: [
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppStatusBadge(label: _s('gov_tt_pub_meetings', 'لقاءات', 'Meetings') + ': ${sum.meetings}', tone: AppTone.brand, icon: Icons.event_note_rounded),
          AppStatusBadge(label: _s('gov_tt_pub_rooms', 'قاعات', 'Rooms') + ': ${sum.rooms}', tone: AppTone.info, icon: Icons.meeting_room_outlined),
          AppStatusBadge(label: _s('gov_tt_pub_instructors', 'محاضرون', 'Instructors') + ': ${sum.instructors}', tone: AppTone.info, icon: Icons.person_outline_rounded),
        ]),
        const SizedBox(height: AppSpace.sm),
        _progress(context, status),
        const SizedBox(height: AppSpace.md),
        if (status == 'published' || status == 'superseded')
          AppEmpty(icon: Icons.verified_rounded, title: _s('gov_tt_pub_done', 'نُشر الجدول', 'The timetable is published'), message: _s('gov_tt_pub_done_body', 'أُبلغ المحاضرون والطلاب، وصارت النسخة السابقة «مُستبدلة».', 'Instructors and students were notified; the previous version is now superseded.'))
        else if (status == 'draft')
          _draft(context)
        else if (status == 'department_review')
          _departments(context)
        else if (status == 'committee_review')
          _committee(context)
        else
          _approved(context, r),
        if (failure != null) Padding(padding: const EdgeInsets.only(top: AppSpace.sm), child: AppStatusBadge(label: failure!, tone: AppTone.danger, icon: Icons.error_outline_rounded)),
        const SizedBox(height: AppSpace.lg),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (onCompare != null) AppButton.tonal(label: _s('gov_tt_cmp_title', 'مقارنة النسخ', 'Compare versions'), icon: Icons.compare_arrows_rounded, onPressed: onCompare),
          if (onExport != null) AppButton.tonal(label: _s('gov_tt_exp_button', 'تصدير الجدول', 'Export the timetable'), icon: Icons.file_download_outlined, onPressed: onExport),
        ]),
      ],
    );
  }

  /// The five stages, the current one marked (icon + text, never colour alone). On phones the five chips do not fit
  /// one line, so the current stage stands alone over a bar, with its place and the next stage in words.
  Widget _progress(BuildContext context, String status) {
    final at = goTtStages.indexOf(status == 'superseded' ? 'published' : status);
    return Semantics(
      container: true,
      label: _s('gov_tt_pub_stage', 'المرحلة', 'Stage') + ': ${_status(status)}',
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < 480) return _progressNarrow(context, at < 0 ? 0 : at);
        return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (var i = 0; i < goTtStages.length; i++)
            AppStatusBadge(
              label: _short(goTtStages[i]),
              dense: true,
              tone: i == at ? AppTone.brand : (i < at ? AppTone.success : AppTone.neutral),
              icon: i < at ? Icons.check_rounded : (i == at ? Icons.radio_button_checked_rounded : null),
            ),
        ]);
      }),
    );
  }

  /// The stage's name in the steps bar: one word each, so the five fit a line.
  String _short(String stage) => switch (stage) {
        'department_review' => t('الأقسام', 'Departments'),
        'committee_review' => t('اللجنة', 'Committee'),
        _ => _status(stage),
      };

  Widget _progressNarrow(BuildContext context, int at) {
    final n = goTtStages.length;
    final next = at + 1 < n ? _short(goTtStages[at + 1]) : null;
    final place = t('المرحلة ${at + 1} من $n', 'Stage ${at + 1} of $n');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Flexible(child: AppStatusBadge(label: _short(goTtStages[at]), dense: true, tone: AppTone.brand, icon: Icons.radio_button_checked_rounded)),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Text(appDigits(next == null ? place : '$place · ${t('التالي', 'Next')}: $next'), textAlign: TextAlign.end, style: AppType.meta(context)),
        ),
      ]),
      const SizedBox(height: AppSpace.xs),
      AppProgressBar(value: (at + 1).toDouble(), max: n.toDouble(), height: 6),
    ]);
  }

  Widget _draft(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_localBlocked) ...[_blockers(context, null), const SizedBox(height: AppSpace.sm)],
        AppButton.primary(
          key: const ValueKey('gov_tt_submit'),
          label: _s('gov_tt_b_review', 'أرسل للمراجعة', 'Send for review'),
          icon: Icons.send_rounded,
          expand: true,
          busy: busy,
          onPressed: _localBlocked || onSubmit == null || !board.review.canSubmit ? null : onSubmit,
        ),
      ]);

  Widget _departments(BuildContext context) {
    final rv = board.review;
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(header: true, child: Text(_s('gov_tt_st_dept', 'مراجعة الأقسام', 'Department review'), style: AppType.section(context))),
        const SizedBox(height: AppSpace.xxs),
        Text(
          rv.waiting.isEmpty
              ? _s('gov_tt_dept_all', 'وقّعت كل الأقسام.', 'Every department has signed.')
              : _s('gov_tt_dept_wait', 'بانتظار توقيع: {d}', 'Waiting for: {d}').replaceAll('{d}', rv.waiting.map((d) => d.name).join('، ')),
          style: AppType.meta(context),
        ),
        const SizedBox(height: AppSpace.sm),
        for (final d in rv.depts)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(d.name, style: AppType.bodyStrong(context)),
              AppStatusBadge(
                label: d.signed ? _s('gov_tt_dept_signed', 'وقّع', 'Signed') : _s('gov_tt_dept_pending', 'لم يوقّع بعد', 'Not signed yet'),
                tone: d.signed ? AppTone.success : AppTone.warning,
                icon: d.signed ? Icons.check_rounded : Icons.schedule_rounded,
                dense: true,
              ),
              if (d.canSign && !d.signed && onSign != null)
                AppButton.tonal(key: ValueKey('gov_tt_sign_${d.id}'), label: _s('gov_tt_sign', 'وقّع عن القسم', 'Sign for the department'), icon: Icons.draw_rounded, onPressed: busy ? null : () => onSign!(d)),
            ]),
          ),
        if (rv.canToCommittee) ...[
          const SizedBox(height: AppSpace.sm),
          AppButton.primary(
            key: const ValueKey('gov_tt_to_committee'),
            label: _s('gov_tt_do_to_committee', 'أرسل إلى لجنة الجداول', 'Send to the timetable committee'),
            icon: Icons.send_rounded,
            expand: true,
            busy: busy,
            onPressed: rv.waiting.isEmpty && onToCommittee != null ? onToCommittee : null,
          ),
        ],
      ]),
    );
  }

  Widget _decisionFields(BuildContext context, {bool showDean = false}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(header: true, child: Text(_s('gov_tt_pub_approval', 'الاعتماد', 'Approval'), style: AppType.section(context))),
        const SizedBox(height: AppSpace.xxs),
        Text(_s('gov_tt_pub_approval_hint', 'يعتمد مجلس الكلية الجدول، أو العميد إذا فوّضه المجلس. أدخل رقم القرار وتاريخه.', 'The Faculty Council approves the timetable, or the Dean when the council delegated it. Enter the decision number and date.'), style: AppType.meta(context)),
        const SizedBox(height: AppSpace.sm),
        AppField(key: const ValueKey('gov_tt_pub_ref'), controller: refCtrl, label: _s('gov_tt_pub_ref', 'رقم قرار المجلس', 'Council decision number'), required: true, ltr: true, errorText: _fieldError('council_ref')),
        const SizedBox(height: AppSpace.sm),
        _DateField(controller: dateCtrl, label: _s('gov_tt_pub_date', 'تاريخ القرار', 'Decision date'), onPick: onPickDate, errorText: _fieldError('council_date')),
        if (showDean) ...[
          const SizedBox(height: AppSpace.sm),
          AppField(key: const ValueKey('gov_tt_pub_dean'), controller: deanCtrl, label: _s('gov_tt_pub_dean', 'مرجع اعتماد العميد (بالتفويض)', "Dean's approval reference (delegated)"), ltr: true, errorText: _fieldError('dean_ref')),
        ],
      ]);

  Widget _committee(BuildContext context) {
    final rv = board.review;
    if (!rv.canApprove) {
      return AppBanner(icon: Icons.hourglass_top_rounded, text: _s('gov_tt_wait_approve', 'الجدول لدى لجنة الجداول بانتظار اعتماد مجلس الكلية.', 'The timetable is with the committee, waiting for the Faculty Council approval.'), color: context.colors.primary);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(padding: const EdgeInsets.all(AppSpace.md), child: _decisionFields(context, showDean: rv.deanAllowed)),
      const SizedBox(height: AppSpace.md),
      AppButton.primary(key: const ValueKey('gov_tt_approve'), label: _s('gov_tt_do_approve', 'اعتمد الجدول', 'Approve the timetable'), icon: Icons.verified_outlined, expand: true, busy: busy, onPressed: onApprove),
    ]);
  }

  Widget _approved(BuildContext context, GoTtPublishRefusal? r) {
    final saved = board.councilRef.isNotEmpty && board.councilDate.isNotEmpty;
    final showDean = (r?.deanAllowed ?? false) || board.review.deanAllowed;
    final blockedByServer = r != null && r.blocked;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (saved)
        AppBanner(
          icon: Icons.gavel_rounded,
          text: _s('gov_tt_pub_saved', 'قرار مجلس الكلية رقم {r} بتاريخ {d}.', 'Faculty Council decision {r} of {d}.').replaceAll('{r}', board.councilRef).replaceAll('{d}', '\u2066${board.councilDate}\u2069'),  // the ISO date kept left-to-right inside Arabic
          color: context.colors.success,
        )
      else
        AppCard(padding: const EdgeInsets.all(AppSpace.md), child: _decisionFields(context, showDean: showDean)),
      const SizedBox(height: AppSpace.md),
      if (_localBlocked || blockedByServer) ...[_blockers(context, r), const SizedBox(height: AppSpace.sm)],
      AppButton.primary(
        key: const ValueKey('gov_tt_pub_button'),
        label: _s('gov_tt_pub_button', 'نشر الجدول', 'Publish the timetable'),
        icon: Icons.publish_rounded,
        expand: true,
        busy: busy,
        onPressed: _localBlocked || onPublish == null ? null : () => onPublish!(),
      ),
    ]);
  }

  /// Why the step is off: each line with its fix link (the drawer).
  Widget _blockers(BuildContext context, GoTtPublishRefusal? r) {
    final hard = board.hard;
    final blockers = <GoTtFinding>[...hard, if (r != null && r.blocked) for (final f in r.findings) if (!hard.any((h) => h.code == f.code && h.keys.join(',') == f.keys.join(','))) f];
    return Semantics(
      container: true,
      label: _s('gov_tt_pub_why', 'أسباب تعذّر النشر', 'Why publishing is off'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_s('gov_tt_pub_why', 'أسباب تعذّر النشر', 'Why publishing is off'), style: AppType.label(context).copyWith(color: appInk(context, context.colors.warning))),
        const SizedBox(height: AppSpace.xs),
        if (r != null && r.blocked) Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: AppStatusBadge(key: const ValueKey('gov_tt_pub_blocked'), label: r.text, tone: AppTone.danger, icon: Icons.block_rounded)),
        if (board.unplaced > 0 || (r != null && r.reason == 'unplaced'))
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: _Blocker(text: _s('gov_tt_pub_unplaced', 'لقاءات بلا موعد: ', 'Unplaced meetings: ') + '${board.unplaced > 0 ? board.unplaced : r!.count}', onOpen: onOpenFinding == null ? null : () => onOpenFinding!(null)),
          ),
        if (r != null && r.reason == 'signoffs_missing') Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: _Blocker(text: _s('gov_tt_pub_signoffs', 'لم توقّع كل الأقسام المالكة للمقررات بعد.', 'Not every owning department has signed.'))),
        for (final f in blockers) Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: _Blocker(text: f.text.isEmpty ? f.code : f.text, onOpen: f.code == 'split_mismatch' ? (onEditGroups == null ? null : () => onEditGroups!(f.courseId)) : (onOpenFinding == null ? null : () => onOpenFinding!(f)), openLabel: f.code == 'split_mismatch' ? _s('gov_tt_gs_edit', 'عدّل الأحجام', 'Edit sizes') : null)),
      ]),
    );
  }

  String _status(String s) => switch (s) {
        'draft' => _s('gov_tt_st_draft', 'مسودة', 'Draft'),
        'department_review' => _s('gov_tt_st_dept', 'مراجعة الأقسام', 'Department review'),
        'committee_review' => _s('gov_tt_st_committee', 'لجنة الجداول', 'Committee'),
        'approved' => _s('gov_tt_st_approved', 'معتمد', 'Approved'),
        'published' => _s('gov_tt_st_published', 'منشور', 'Published'),
        'superseded' => _s('gov_tt_st_superseded', 'مُستبدل', 'Superseded'),
        _ => s,
      };
}

class _Blocker extends StatelessWidget {
  const _Blocker({required this.text, this.onOpen, this.openLabel});

  final String text;
  final String? openLabel;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.warning_amber_rounded, size: AppIconSize.sm, color: context.colors.warning),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: Text(text, style: AppType.body(context))),
        if (onOpen != null) TextButton(onPressed: onOpen, child: Text(openLabel ?? _s('gov_tt_pub_fix_link', 'عالج', 'Fix'))),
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

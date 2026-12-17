// lib/features/org/showcase/sc_mine_page.dart — «مشاريعي» (SHOWCASE_PLAN §6.5): the consent cards waiting for my
// answer, my projects with the tracker مسودة → لدى المشرف → لدى القسم → منشور, «بانتظار اعتمادي» (a supervisor's
// queue) and the projects I saved. [ScMineBody] is plain values (layout-tested); [ScMinePage] loads `GET /mine`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/design/app_kit.dart';

import '../../admin/admin_common.dart' show t;
import '../org_page_header.dart';
import '../org_v3.dart' show orgCall;
import 'sc_api.dart';
import 'sc_consent_card.dart';
import 'sc_models.dart';
import 'sc_submit_wizard.dart';
import 'sc_texts.dart';

/// The row of tracker steps of one project: done · current · problem · todo.
class ScTrackerRow extends StatelessWidget {
  const ScTrackerRow({super.key, required this.steps});

  final List<ScTrackerStep> steps;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      for (var i = 0; i < steps.length; i++) ...[
        if (i > 0) Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: c.textLight),
        AppStatusBadge(
          label: steps[i].label,
          dense: true,
          tone: switch (steps[i].state) {
            ScStepState.done => AppTone.success,
            ScStepState.current => AppTone.brand,
            ScStepState.problem => AppTone.warning,
            ScStepState.todo => AppTone.neutral,
          },
          icon: switch (steps[i].state) {
            ScStepState.done => Icons.check_rounded,
            ScStepState.problem => Icons.edit_note_rounded,
            _ => null,
          },
        ),
      ],
    ]);
  }
}

class _MineCard extends StatelessWidget {
  const _MineCard({required this.card, this.onOpen, this.onEdit, this.onEndorse});

  final ScCard card;
  final VoidCallback? onOpen;
  final VoidCallback? onEdit;
  final Future<void> Function()? onEndorse;

  @override
  Widget build(BuildContext context) {
    final editable = card.status == 'draft' || card.status == 'changes';
    return AppCard(
      onTap: onOpen == null ? null : () async => onOpen!(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(card.title.isEmpty ? t('مشروع بدون عنوان', 'Untitled project') : card.title, style: AppType.section(context), maxLines: 3, overflow: TextOverflow.ellipsis),
        if (card.teamLine.isNotEmpty) Text(card.teamLine, style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
        AppSpace.gapXs,
        ScTrackerRow(steps: scTracker(card.status, stage: card.stage, hasSupervisor: card.hasSupervisor)),
        if (card.status == 'changes' && card.decisionNote.trim().isNotEmpty) ...[
          AppSpace.gapXs,
          AppBanner(icon: Icons.edit_note_rounded, text: card.decisionNote.trim(), color: context.colors.warning),
        ],
        if (card.status == 'rejected') ...[
          AppSpace.gapXs,
          Text(
              card.decisionNote.trim().isEmpty ? scStatusLabel('rejected') : '${scStatusLabel('rejected')}: ${card.decisionNote.trim()}',
              style: AppType.meta(context),
              maxLines: 4,
              overflow: TextOverflow.ellipsis),
        ],
        if ((editable && onEdit != null) || onEndorse != null) ...[
          AppSpace.gapSm,
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
            if (editable && onEdit != null)
              AppButton.secondary(label: card.status == 'changes' ? t('عدّل وأعد الإرسال', 'Edit and resend') : t('أكمل المسودة', 'Continue the draft'), icon: Icons.edit_rounded, onPressed: () async => onEdit!()),
            if (onEndorse != null) AppButton.primary(label: t('راجع المشروع', 'Review the project'), icon: Icons.fact_check_rounded, onPressed: onEndorse),
          ]),
        ],
      ]),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.title, this.children);

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: Text(title, style: AppType.section(context))),
        for (final w in children) Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: w),
      ]),
    );
  }
}

/// The page's content from plain values.
class ScMineBody extends StatelessWidget {
  const ScMineBody({
    super.key,
    required this.mine,
    required this.onConsent,
    this.onOpen,
    this.onEdit,
    this.onReview,
    this.onAdd,
  });

  final ScMine mine;

  /// `(project id, accept, show my name)`.
  final Future<void> Function(int id, bool accept, bool showName) onConsent;
  final void Function(ScCard card)? onOpen;
  final void Function(ScCard card)? onEdit;
  final void Function(ScCard card)? onReview;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final empty = mine.projects.isEmpty && mine.consents.isEmpty && mine.toEndorse.isEmpty && mine.saved.isEmpty;
    if (empty) {
      return AppEmpty(
        icon: Icons.collections_bookmark_rounded,
        title: t('للحين ما فيه مشاريع', 'No projects yet'),
        message: t('أضف مشروعك عشان يطلع في معرض مؤسستك بعد المراجعة', 'Add your project and, once reviewed, it appears in your organization’s showcase'),
        actionLabel: onAdd == null ? null : t('أضف مشروعك', 'Add your project'),
        onAction: onAdd,
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpace.md),
      children: [
        _Group(t('موافقات مطلوبة منك', 'Waiting for your agreement'), [
          for (final r in mine.consents)
            ScConsentCard(key: ValueKey('consent-${r.card.id}'), request: r, onAnswer: (accept, show) => onConsent(r.card.id, accept, show)),
        ]),
        _Group(t('بانتظار اعتمادي', 'Waiting for my endorsement'), [
          for (final c in mine.toEndorse) _MineCard(card: c, onOpen: onOpen == null ? null : () => onOpen!(c), onEndorse: onReview == null ? null : () async => onReview!(c)),
        ]),
        _Group(t('مشاريعي', 'My projects'), [
          for (final c in mine.projects) _MineCard(card: c, onOpen: onOpen == null ? null : () => onOpen!(c), onEdit: onEdit == null ? null : () => onEdit!(c)),
        ]),
        _Group(t('المحفوظة', 'Saved'), [
          for (final c in mine.saved)
            AppCard(
              onTap: onOpen == null ? null : () async => onOpen!(c),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(c.title, style: AppType.bodyStrong(context), maxLines: 2, overflow: TextOverflow.ellipsis),
                if (c.chips.isNotEmpty) Text(c.chips.join(' · '), style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
              ]),
            ),
        ]),
      ],
    );
  }
}

class ScMinePage extends StatefulWidget {
  const ScMinePage({super.key, required this.api, this.settings = const ScSettings(), this.userId, this.onOpen, this.reload});

  final ScApi api;
  final ScSettings settings;
  final int? userId;

  /// Opens a published project's page (F2's page; the integration package wires it).
  final void Function(ScCard card)? onOpen;

  /// Fires a reload from outside (the live event `showcase_updated`, sc_routes.dart).
  final Listenable? reload;

  @override
  State<ScMinePage> createState() => _ScMinePageState();
}

class _ScMinePageState extends State<ScMinePage> {
  ScMine? _mine;
  bool _loading = true;
  Object? _error;

  /// /home's `me` and settings (the server caches it): who may add a project, and the organization's rules.
  ScHome? _home;
  bool _homeFailed = false;

  ScSettings get _settings => _home?.settings ?? widget.settings;

  /// «أضف مشروعك»: a student while submissions are open, or a teacher who nominates. Until /home answers the
  /// button waits; if it can not be read, the settings decide as before.
  bool get _canAdd {
    final h = _home;
    if (h != null) return h.me.canAdd && (h.me.canNominate || _settings.allowSubmit);
    return _homeFailed && widget.settings.allowSubmit;
  }

  @override
  void initState() {
    super.initState();
    widget.reload?.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.reload?.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final home = _home == null ? orgCall(() => widget.api.home(), quiet: true) : null;
    final r = await orgCall(widget.api.mine, quiet: true);
    final h = home == null ? null : await home;
    if (!mounted) return;
    setState(() {
      _loading = false;
      _mine = r.ok ? r.data as ScMine : _mine;
      _error = r.error;
      if (h != null) {
        if (h.ok && h.data is ScHome) {
          _home = h.data as ScHome;
        } else {
          _homeFailed = true;
        }
      }
    });
  }

  Future<void> _consent(int id, bool accept, bool showName) async {
    final r = await orgCall(() => widget.api.consent(id, accept: accept, showName: showName),
        ok: accept ? t('تمت الموافقة على النشر', 'You agreed to publication') : t('انسجّل إنك ما وافقت', 'Your refusal was recorded'));
    if (r.ok) await _load();
  }

  Future<void> _edit(ScCard c) async {
    final r = await orgCall(() => widget.api.project(c.id), quiet: true);
    if (!r.ok || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ScSubmitWizardPage(api: widget.api, settings: _settings, initial: r.data as ScProject, userId: widget.userId),
    ));
    if (mounted) await _load();
  }

  Future<void> _add() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      // a teacher who can not submit as a student nominates (the server would make it a nomination anyway)
      builder: (_) => ScSubmitWizardPage(api: widget.api, settings: _settings, userId: widget.userId,
          nominate: _home != null && _home!.me.canNominate && !_home!.me.canSubmit),
    ));
    if (mounted) await _load();
  }

  Future<void> _review(ScCard c) async {
    final r = await orgCall(() => widget.api.project(c.id), quiet: true);
    if (!r.ok || !mounted) return;
    final p = r.data as ScProject;
    final res = await showAppSheet<_Verdict>(context, (ctx) => _EndorseSheet(project: p));
    if (res == null) return;
    final done = await orgCall(() => widget.api.endorse(c.id, endorse: res.endorse, note: res.note, version: p.card.version),
        ok: res.endorse ? t('اعتُمد المشروع وانتقل إلى القسم', 'Endorsed; it moves to the department') : t('أُرسل طلب التعديل', 'Your change request was sent'));
    if (done.ok) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final canSubmit = _canAdd;
    return OrgPushedPage(
      helpPageId: 'org.showcase.submit',
      title: t('مشاريعي', 'My projects'),
      subtitle: t('معرض المشاريع', 'Projects showcase'),
      width: AppWidth.content,
      primaryAction: canSubmit ? OrgHeaderButton(icon: Icons.add_rounded, label: t('أضف مشروعك', 'Add your project'), onTap: _add) : null,
      child: _loading
          ? const AppListSkeleton()
          : (_mine == null
              ? AppErrorState(message: _error is ApiException ? (_error as ApiException).message : null, onRetry: () {
                  setState(() => _loading = true);
                  _load();
                })
              : ScMineBody(
                  mine: _mine!,
                  onConsent: _consent,
                  onOpen: widget.onOpen,
                  onEdit: _edit,
                  onReview: _review,
                  onAdd: canSubmit ? _add : null,
                )),
    );
  }
}

class _Verdict {
  const _Verdict(this.endorse, this.note);

  final bool endorse;
  final String note;
}

/// The supervisor's answer: «اعتماد» or «اطلب تعديلًا» with a note (required for a change request).
class _EndorseSheet extends StatefulWidget {
  const _EndorseSheet({required this.project});

  final ScProject project;

  @override
  State<_EndorseSheet> createState() => _EndorseSheetState();
}

class _EndorseSheetState extends State<_EndorseSheet> {
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    return AppSheetContent(
      title: t('مراجعة المشروع', 'Review the project'),
      children: [
        Text(p.card.title, style: AppType.section(context), maxLines: 3, overflow: TextOverflow.ellipsis),
        if (p.card.summary.isNotEmpty) Text(p.card.summary, style: AppType.body(context), maxLines: 6, overflow: TextOverflow.ellipsis),
        AppSpace.gapSm,
        AppField(controller: _note, label: t('ملاحظتك', 'Your note'), maxLines: 4, errorText: _error),
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
          AppButton.primary(label: t('اعتماد', 'Endorse'), icon: Icons.check_rounded, onPressed: () => Navigator.of(context).pop(_Verdict(true, _note.text.trim()))),
          AppButton.secondary(
              label: t('اطلب تعديلًا', 'Request changes'),
              onPressed: () {
                if (_note.text.trim().isEmpty) {
                  setState(() => _error = t('اكتب وش لازم يتعدّل', 'Write what needs changing'));
                  return;
                }
                Navigator.of(context).pop(_Verdict(false, _note.text.trim()));
              }),
        ]),
      ],
    );
  }
}

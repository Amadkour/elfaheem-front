// lib/features/org/showcase/sc_curation_page.dart — «تنظيم المعرض» (SHOWCASE_PLAN §6.6, staff): the curation board. Two
// tabs: the review board (columns «بانتظار المراجعة · مطلوب تعديل · مرشّحة من الأقسام · منشورة · مؤرشفة» with counts;
// cards, never tables; approve / ask for changes / decline through a sheet with a note; feature, recommend to the
// faculty, edit the data, archive and restore) and «الواجهة» (`ScFrontTab`: the ordered highlights of a scope).
// The faculty admin also opens the settings from the More menu; the list exports through the Export Studio.
// The card, the column tabs and the note / meta sheets take plain values; `ScCurationView` loads and acts and holds
// no header, so a test pumps it over `FakeScApi`. A 409 (`already_decided`, `stale_version`, `award_taken`) is
// explained in the showcase's own words and the board reloads.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_icons.dart' show DirIcons;

import '../../admin/admin_common.dart' show t, toast;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_page_kit.dart' show OrgMenuItem, OrgPageBody, OrgPrimaryAction, OrgSegmented;
import '../org_v3.dart' show orgCall;
import 'sc_api.dart';
import 'sc_highlights_editor.dart';
import 'sc_models.dart';
import 'sc_settings_sheet.dart';
import 'sc_texts.dart';

// ═════════════════════════════════════════════════════════════════════════════
//  Plain-values views
// ═════════════════════════════════════════════════════════════════════════════

/// One action under a board card.
class ScCardAction {
  const ScCardAction(this.id, this.label, this.icon, this.onTap, {this.variant = AppButtonVariant.secondary});
  final String id;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final AppButtonVariant variant;
}

/// A project on the board: a small cover, the title, the team, where it belongs, its state and its actions.
class ScBoardCard extends StatelessWidget {
  const ScBoardCard({super.key, required this.card, required this.column, this.actions = const []});

  final ScCard card;
  final String column;
  final List<ScCardAction> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cover = card.coverUrl;
    final notes = <String>[
      if (column == 'review' && card.hasSupervisor) t('اعتمده المشرف${card.supervisorName == null ? '' : ': ${card.supervisorName}'}', 'Endorsed by the supervisor${card.supervisorName == null ? '' : ': ${card.supervisorName}'}'),
      if (column == 'review' && !card.hasSupervisor) t('بدون مشرف', 'No supervisor'),
      if (card.origin == 'nominated') t('رُشّح من مشرف', 'Nominated by a supervisor'),
    ];
    return AppCard(
      key: ValueKey('sc.card.${card.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.chip),
            child: Container(
              width: 72,
              height: 54,
              color: c.primaryWash,
              child: cover == null || cover.isEmpty
                  ? Icon(Icons.image_outlined, color: c.textMedium)
                  : Image.network(cover, fit: BoxFit.cover, cacheWidth: 144, errorBuilder: (_, _, _) => Icon(Icons.image_outlined, color: c.textMedium)),
            ),
          ),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(card.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
              if (card.teamLine.isNotEmpty) Text(card.teamLine, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              if (card.chips.isNotEmpty) Text(card.chips.join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
        ]),
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppBadgePill(card.statusLabel, color: card.status == 'approved' ? c.success : (card.status == 'changes' ? c.warning : c.primary)),
          if (card.recommendedToOrg) AppBadgePill(t('مرشّح للكلية', 'Recommended to the faculty'), color: c.accent, icon: DirIcons.northEast),
          if (card.featured) AppBadgePill(scFeaturedLabel(), color: c.warning, icon: Icons.star_rounded),
          for (final a in card.awards) AppBadgePill(a.label, color: c.warning, icon: Icons.workspace_premium_rounded),
        ]),
        for (final n in notes) Padding(padding: const EdgeInsets.only(top: AppSpace.xxs), child: Text(n, style: AppType.meta(context))),
        if (card.decisionNote.isNotEmpty && column != 'published')
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Text(t('الملاحظة: ${card.decisionNote}', 'Note: ${card.decisionNote}'), maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ),
        if (actions.isNotEmpty) ...[
          AppSpace.gapSm,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final a in actions)
              AppButton(key: ValueKey('sc.action.${a.id}.${card.id}'), label: a.label, icon: a.icon, variant: a.variant, size: AppButtonSize.sm, onPressed: a.onTap),
          ]),
        ],
      ]),
    );
  }
}

/// The five columns as a row of chips that scrolls sideways (five labels do not fit a phone).
class ScColumnTabs extends StatelessWidget {
  const ScColumnTabs({super.key, required this.counts, required this.selected, required this.onChanged});

  final Map<String, int> counts;
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final k in scBoardColumns)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpace.xs),
              child: AppChoiceChip(key: ValueKey('sc.column.$k'), label: scBoardColumnLabel(k), count: counts[k], selected: k == selected, onTap: () => onChanged(k)),
            ),
        ]),
      );
}

/// A note for a decision: required for «اطلب تعديلًا» and «اعتذار».
class ScNoteSheet extends StatefulWidget {
  const ScNoteSheet({super.key, required this.title, required this.confirmLabel, this.required = false, this.danger = false, this.hint, this.icon});

  final String title;
  final String confirmLabel;
  final bool required;
  final bool danger;
  final String? hint;
  final IconData? icon;

  @override
  State<ScNoteSheet> createState() => _ScNoteSheetState();
}

class _ScNoteSheetState extends State<ScNoteSheet> {
  final _note = TextEditingController();
  bool _tried = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final empty = _note.text.trim().isEmpty;
    return AppSheetContent(
      title: widget.title,
      icon: widget.icon,
      footer: AppButton(
        key: const ValueKey('sc.note.confirm'),
        label: widget.confirmLabel,
        variant: widget.danger ? AppButtonVariant.dangerFilled : AppButtonVariant.primary,
        expand: true,
        onPressed: () {
          if (widget.required && empty) {
            setState(() => _tried = true);
            return;
          }
          Navigator.pop(context, _note.text.trim());
        },
      ),
      children: [
        AppField(
          key: const ValueKey('sc.note.field'),
          controller: _note,
          label: widget.required ? t('الملاحظة (مطلوبة)', 'Note (required)') : t('ملاحظة (اختياري)', 'Note (optional)'),
          hint: widget.hint,
          maxLines: 4,
          maxLength: 500,
          required: widget.required,
          errorText: _tried && widget.required && empty ? t('اكتب ملاحظة توصل للفريق', 'Write a note for the team') : null,
          onChanged: (_) => setState(() {}),
        ),
      ],
    );
  }
}

/// The corrected data of a project (department, year group, year, tags).
class ScMetaEdit {
  const ScMetaEdit({this.programId, this.levelKey, required this.year, this.tags = const []});
  final int? programId;
  final String? levelKey;
  final int year;
  final List<String> tags;
}

class ScMetaSheet extends StatefulWidget {
  const ScMetaSheet({super.key, required this.card, required this.programs, required this.levels, required this.years});

  final ScCard card;
  final List<ScFacet> programs;
  final List<ScFacet> levels;
  final List<int> years;

  @override
  State<ScMetaSheet> createState() => _ScMetaSheetState();
}

class _ScMetaSheetState extends State<ScMetaSheet> {
  late int? _program = widget.card.programId;
  late String _level = widget.card.levelKey;
  late int _year = widget.card.year > 0 ? widget.card.year : (widget.years.isEmpty ? scCurrentYear() : widget.years.first);
  late final _tags = TextEditingController(text: widget.card.tags.join('، '));

  @override
  void dispose() {
    _tags.dispose();
    super.dispose();
  }

  List<String> get _tagList => {
        for (final s in _tags.text.split(RegExp('[,،]'))) if (s.trim().isNotEmpty) s.trim(),
      }.take(8).toList();

  @override
  Widget build(BuildContext context) {
    final years = {...widget.years, _year}.toList()..sort();
    return AppSheetContent(
      title: t('تعديل بيانات المشروع', 'Edit project data'),
      icon: Icons.edit_rounded,
      footer: AppButton(
        key: const ValueKey('sc.meta.save'),
        label: t('حفظ', 'Save'),
        expand: true,
        onPressed: () => Navigator.pop(context, ScMetaEdit(programId: _program, levelKey: _level.isEmpty ? null : _level, year: _year, tags: _tagList)),
      ),
      children: [
        Text(widget.card.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
        AppSpace.gapMd,
        AppDropdown<int>(
          value: _program ?? 0,
          decoration: InputDecoration(labelText: t('القسم', 'Department')),
          items: [
            DropdownMenuItem(value: 0, child: Text(t('بدون قسم', 'No department'))),
            for (final p in widget.programs) if (p.id != null) DropdownMenuItem(value: p.id!, child: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _program = (v == null || v == 0) ? null : v),
        ),
        AppSpace.gapSm,
        AppDropdown<String>(
          value: widget.levels.any((l) => l.key == _level) ? _level : '',
          decoration: InputDecoration(labelText: t('الفرقة', 'Year group')),
          items: [
            DropdownMenuItem(value: '', child: Text(t('بدون فرقة', 'No year group'))),
            for (final l in widget.levels) DropdownMenuItem(value: l.key, child: Text(l.title.isEmpty ? l.key : l.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _level = v ?? ''),
        ),
        AppSpace.gapSm,
        AppDropdown<int>(
          value: _year,
          decoration: InputDecoration(labelText: t('العام الدراسي', 'Academic year')),
          items: [for (final y in years.reversed) DropdownMenuItem(value: y, child: Text(scYearLabel(y)))],
          onChanged: (v) => setState(() => _year = v ?? _year),
        ),
        AppSpace.gapSm,
        AppField(controller: _tags, label: t('الوسوم', 'Tags'), helper: t('افصل بينها بفاصلة، لين 8', 'Separate with commas, up to 8')),
      ],
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  The board
// ═════════════════════════════════════════════════════════════════════════════

/// The page: the pushed-page header around [ScCurationView].
class ScCurationPage extends StatelessWidget {
  const ScCurationPage({super.key, required this.orgId, this.api, this.canSettings = false, this.canApprove = true, this.canUpdate = true, this.reload});

  final int orgId;

  /// Tests pass a [FakeScApi].
  final ScApi? api;

  /// The faculty admin: the settings in the More menu.
  final bool canSettings;

  /// `showcase: approve` / `update` somewhere (sc_wiring.dart): a view-only staff member sees the board without them.
  final bool canApprove;
  final bool canUpdate;

  /// Fires a board reload from outside (the live event `showcase_updated`, sc_routes.dart).
  final Listenable? reload;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        helpPageId: 'org.showcase.curate',
        title: t('تنظيم المعرض', 'Organize the showcase'),
        subtitle: t('راجع المشاريع المقدّمة وميّز أحسنها في الواجهة', 'Review the submitted projects and feature the best on the front'),
        child: ScCurationView(api: api ?? RemoteScApi(orgId), canSettings: canSettings, canApprove: canApprove, canUpdate: canUpdate, reload: reload),
      );
}

class ScCurationView extends StatefulWidget {
  const ScCurationView({super.key, required this.api, this.canSettings = false, this.canApprove = true, this.canUpdate = true, this.reload});

  final ScApi api;
  final bool canSettings;

  /// Decide / feature / recommend, and edit the data / archive / restore: hidden without the right.
  final bool canApprove;
  final bool canUpdate;
  final Listenable? reload;

  @override
  State<ScCurationView> createState() => ScCurationViewState();
}

class ScCurationViewState extends State<ScCurationView> {
  final _front = GlobalKey<ScFrontTabState>();
  String _tab = 'board';
  String _column = 'review';
  List<ScCard> _items = const [];
  Map<String, int> _counts = const {};
  String? _next;
  bool _loading = true;
  bool _failed = false;
  bool _more = false;
  ScHome? _home;

  @override
  void initState() {
    super.initState();
    widget.reload?.addListener(_reload);
    _load();
  }

  @override
  void dispose() {
    widget.reload?.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (mounted && !_loading) _load();
  }

  Future<void> _load({bool more = false}) async {
    final column = _column;
    setState(() {
      if (more) {
        _more = true;
      } else {
        _loading = true;
      }
    });
    final r = await orgCall(() => widget.api.board(column, cursor: more ? _next : null), quiet: true);
    if (!mounted || column != _column) return;
    setState(() {
      _loading = false;
      _more = false;
      _failed = !r.ok;
      final b = r.data;
      if (r.ok && b is ScBoard) {
        _items = more ? [..._items, ...b.items] : b.items;
        _counts = b.counts;
        _next = b.nextCursor;
      }
    });
    if (!r.ok) scFail(r);
  }

  Future<ScHome?> _ensureHome() async {
    if (_home != null) return _home;
    final r = await orgCall(() => widget.api.home(), quiet: true);
    if (!mounted) return null;
    if (!r.ok) {
      scFail(r);
      return null;
    }
    setState(() => _home = r.data as ScHome);
    return _home;
  }

  void _setTab(String tab) {
    setState(() => _tab = tab);
    if (tab == 'front') _ensureHome();
  }

  void _setColumn(String column) {
    if (column == _column) return;
    setState(() {
      _column = column;
      _items = const [];
      _next = null;
    });
    _load();
  }

  /// Runs a write; on any failure explains it (409s in the showcase's words) and reloads the board.
  Future<bool> _run(Future<dynamic> Function() fn, {String? ok}) async {
    final r = await orgCall(fn, quiet: true);
    if (!mounted) return false;
    if (r.ok) {
      if (ok != null) toast(ok);
    } else {
      scFail(r);
    }
    await _load();
    return r.ok;
  }

  Future<void> _decide(ScCard c, String decision) async {
    if (decision == 'approve') {
      await _run(() => widget.api.decide(c.id, decision: 'approve', version: c.version), ok: t('اعتُمد المشروع للنشر', 'The project is approved for publication'));
      return;
    }
    final changes = decision == 'changes';
    final note = await showAppSheet<String>(
      context,
      (_) => ScNoteSheet(
        title: changes ? t('اطلب تعديلًا', 'Ask for changes') : t('اعتذار', 'Decline'),
        confirmLabel: changes ? t('إرسال الطلب', 'Send the request') : t('اعتذار عن المشروع', 'Decline the project'),
        required: true,
        danger: !changes,
        icon: changes ? Icons.edit_note_rounded : Icons.block_rounded,
        hint: changes ? t('وش لازم يعدّل الفريق؟', 'What should the team change?') : t('سبب الاعتذار يوصل للفريق', 'The reason reaches the team'),
      ),
    );
    if (note == null) return;
    await _run(() => widget.api.decide(c.id, decision: decision, note: note, version: c.version),
        ok: changes ? t('أُرسل طلب التعديل', 'The change request is sent') : t('سُجّل الاعتذار', 'The decline is recorded'));
  }

  Future<void> _feature(ScCard c) async {
    final home = await _ensureHome();
    if (!mounted) return;
    final settings = home?.settings ?? const ScSettings();
    final year = c.year > 0 ? c.year : scCurrentYear();
    final pick = await showAppSheet<ScAddPick>(context, (_) => ScAddHighlightSheet(api: widget.api, year: year, awards: scAwardChoices(settings), fixed: c));
    if (pick == null || !mounted) return;
    final ok = await scAddHighlight(context, widget.api, c.id, ScScope(year: year), awardKey: pick.awardKey, note: pick.note);
    if (ok) toast(t('مُيّز المشروع في واجهة الكلية', 'The project is featured on the faculty front'));
    await _load();
  }

  Future<void> _recommend(ScCard c) async {
    final note = await showAppSheet<String>(
      context,
      (_) => ScNoteSheet(title: t('رشّح للكلية', 'Recommend to the faculty'), confirmLabel: t('ترشيح', 'Recommend'), icon: DirIcons.northEast, hint: t('ليش مشروعكم يستاهل الواجهة؟', 'Why does it deserve the front?')),
    );
    if (note == null) return;
    await _run(() => widget.api.recommend(c.id, note: note), ok: t('رُشّح المشروع للكلية', 'Recommended to the faculty'));
  }

  Future<void> _editMeta(ScCard c) async {
    final home = await _ensureHome();
    final detail = await orgCall(() => widget.api.project(c.id), quiet: true);
    if (!mounted) return;
    if (!detail.ok) {
      scFail(detail);
      return;
    }
    final project = detail.data as ScProject;
    // every program of the organization, not only those with published projects (/home's facets); the facets are
    // the fallback when the list can not be read
    final all = await orgCall(() => widget.api.programs(), quiet: true);
    if (!mounted) return;
    final listed = all.ok && all.data is List<ScFacet> && (all.data as List<ScFacet>).isNotEmpty
        ? all.data as List<ScFacet>
        : (home?.programs ?? const <ScFacet>[]);
    final programs = [
      ...listed,
      if (c.programId != null && !listed.any((p) => p.id == c.programId)) ScFacet(id: c.programId, title: c.programTitle),
    ];
    final edit = await showAppSheet<ScMetaEdit>(
      context,
      (_) => ScMetaSheet(card: c, programs: programs, levels: home?.levels ?? const [], years: home?.years ?? const []),
    );
    if (edit == null) return;
    // the server replaces the four fields together: the course is sent back as it was
    await _run(() => widget.api.saveMeta(c.id, programId: edit.programId, levelKey: edit.levelKey, year: edit.year, tags: edit.tags, courseId: project.courseId),
        ok: t('حُفظت البيانات', 'Saved'));
  }

  Future<void> _archive(ScCard c) async {
    final yes = await appConfirm(context, message: t('تأرشف «${c.title}»؟ بيختفي من المعرض وتقدر ترجّعه.', 'Archive “${c.title}”? It leaves the showcase and can be restored.'), confirmLabel: t('أرشفة', 'Archive'));
    if (yes) await _run(() => widget.api.archive(c.id, version: c.version), ok: t('أُرشف المشروع', 'Archived'));
  }

  Future<void> _settings() async {
    final r = await orgCall(() => widget.api.settings(), quiet: true);
    if (!mounted) return;
    if (!r.ok) {
      scFail(r);
      return;
    }
    final saved = await showAppSheet<bool>(
      context,
      (_) => ScSettingsSheet(
        initial: r.data as ScSettings,
        onSave: (s) async {
          final w = await orgCall(() => widget.api.saveSettings(s), quiet: true);
          if (!w.ok) scFail(w);
          return w.ok;
        },
      ),
    );
    if (saved == true) {
      toast(t('حُفظت الإعدادات', 'Settings saved'));
      setState(() => _home = null);
    }
  }

  Future<void> _export() async {
    final rows = [
      for (final c in _items)
        <String, Object?>{
          'title': c.title,
          'team': c.teamLine,
          'program': c.programTitle,
          'level': c.levelLabel,
          'year': c.year > 0 ? scYearLabel(c.year) : '',
          'status': c.statusLabel,
          'likes': c.likesCount,
        },
    ];
    final title = '${t('تنظيم المعرض', 'Showcase board')} — ${scBoardColumnLabel(_column)}';
    await showAppExportSheet(
      context,
      bilingualExport(() => AppTableExport(
            id: 'org.showcase.$_column',
            title: title,
            columns: [
              AppExportColumn('title', t('المشروع', 'Project'), locked: true, total: AppTotal.count),
              AppExportColumn('team', t('الفريق', 'Team')),
              AppExportColumn('program', t('القسم', 'Department')),
              AppExportColumn('level', t('الفرقة', 'Year group')),
              AppExportColumn('year', t('العام', 'Year'), align: AppColAlign.center, width: 14),
              AppExportColumn('status', t('الحالة', 'Status'), align: AppColAlign.center, width: 16),
              AppExportColumn('likes', t('الإعجابات', 'Likes'), type: AppColType.integer, total: AppTotal.sum, width: 12),
            ],
            totalLabel: t('عدد المشاريع', 'Projects'),
            rows: rows,
          )),
    );
  }

  List<ScCardAction> _actions(ScCard c) {
    final approve = widget.canApprove;
    final update = widget.canUpdate;
    return [
      for (final a in _allActions(c))
        if (switch (a.id) { 'approve' || 'changes' || 'reject' || 'feature' || 'recommend' => approve, _ => update }) a,
    ];
  }

  List<ScCardAction> _allActions(ScCard c) => switch (_column) {
        'review' => [
            ScCardAction('approve', t('اعتماد للنشر', 'Approve'), Icons.check_rounded, () => _decide(c, 'approve'), variant: AppButtonVariant.primary),
            ScCardAction('changes', t('اطلب تعديلًا', 'Ask for changes'), Icons.edit_note_rounded, () => _decide(c, 'changes')),
            ScCardAction('reject', t('اعتذار', 'Decline'), Icons.block_rounded, () => _decide(c, 'reject'), variant: AppButtonVariant.danger),
          ],
        'changes' => [
            ScCardAction('meta', t('تعديل البيانات', 'Edit data'), Icons.edit_rounded, () => _editMeta(c)),
            ScCardAction('archive', t('أرشفة', 'Archive'), Icons.inventory_2_outlined, () => _archive(c)),
          ],
        'archived' => [
            ScCardAction('restore', t('استعادة', 'Restore'), Icons.restore_rounded, () => _run(() => widget.api.restore(c.id, version: c.version), ok: t('استُعيد المشروع', 'Restored')), variant: AppButtonVariant.primary),
          ],
        _ => [
            ScCardAction('feature', t('ميّز في الواجهة', 'Feature on the front'), Icons.star_rounded, () => _feature(c), variant: AppButtonVariant.primary),
            if (_column == 'published' && !c.recommendedToOrg) ScCardAction('recommend', t('رشّح للكلية', 'Recommend to the faculty'), DirIcons.northEast, () => _recommend(c)),
            ScCardAction('meta', t('تعديل البيانات', 'Edit data'), Icons.edit_rounded, () => _editMeta(c)),
            ScCardAction('archive', t('أرشفة', 'Archive'), Icons.inventory_2_outlined, () => _archive(c)),
          ],
      };

  Widget _empty() => AppEmpty(
        icon: Icons.collections_bookmark_outlined,
        title: switch (_column) {
          'review' => t('ما فيه مشاريع تنتظر المراجعة', 'No projects waiting for review'),
          'changes' => t('ما فيه مشاريع مطلوب تعديلها', 'No projects waiting for changes'),
          'recommended' => t('ما فيه مشاريع مرشّحة من الأقسام', 'No projects recommended by departments'),
          'published' => t('للحين ما فيه مشاريع منشورة', 'No published projects yet'),
          _ => t('ما فيه مشاريع مؤرشفة', 'No archived projects'),
        },
        message: _column == 'review'
            ? t('المشاريع اللي يعتمدها المشرفين تطلع هنا. إذا قسمك ما يطلع، يمكن ما له قسم علمي مربوط ببرنامجه.', 'Projects the supervisors endorse appear here. If your department is missing, its program may have no scientific department linked.')
            : null,
      );

  Widget _board() {
    if (_loading) return const AppListSkeleton(items: 4);
    if (_failed && _items.isEmpty) {
      return AppEmpty(icon: Icons.cloud_off_rounded, title: t('ما قدرنا نحمّل المشاريع', 'Could not load the projects'), actionLabel: t('إعادة المحاولة', 'Try again'), onAction: _load);
    }
    if (_items.isEmpty) return ListView(padding: const EdgeInsets.all(AppSpace.md), children: [_empty()]);
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth >= 900 ? 2 : 1;
      const pad = AppSpace.md;
      final w = (box.maxWidth - 2 * pad - (cols - 1) * AppSpace.sm) / cols;
      return ListView(padding: const EdgeInsets.fromLTRB(pad, AppSpace.xs, pad, AppSpace.xxl), children: [
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          for (final c in _items) SizedBox(width: w, child: ScBoardCard(card: c, column: _column, actions: _actions(c))),
        ]),
        if (_next != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.md),
            child: Center(child: AppButton(key: const ValueKey('sc.board.more'), label: t('عرض المزيد', 'Show more'), variant: AppButtonVariant.secondary, busy: _more, onPressed: _more ? null : () => _load(more: true))),
          ),
      ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final front = _tab == 'front';
    return OrgPageBody(
      top: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        OrgSegmented<String>(value: _tab, options: [('board', t('المراجعة', 'Review')), ('front', t('الواجهة', 'The front'))], onChanged: _setTab),
        if (!front) ...[
          AppSpace.gapSm,
          ScColumnTabs(counts: _counts, selected: _column, onChanged: _setColumn),
        ],
      ]),
      primary: front && widget.canApprove ? OrgPrimaryAction(id: 'sc.add', icon: Icons.add_rounded, label: t('أضف مشروعًا', 'Add a project'), onTap: () async => _front.currentState?.add()) : null,
      more: [
        if (!front && _items.isNotEmpty) OrgMenuItem(icon: Icons.ios_share_rounded, label: t('تصدير القائمة', 'Export the list'), onTap: _export),
        if (widget.canSettings) OrgMenuItem(icon: Icons.tune_rounded, label: t('إعدادات المعرض', 'Showcase settings'), onTap: _settings),
      ],
      child: front
          ? (_home == null ? const AppListSkeleton(items: 3) : ScFrontTab(key: _front, api: widget.api, home: _home!))
          : _board(),
    );
  }
}

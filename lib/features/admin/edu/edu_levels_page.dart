// lib/features/admin/edu/edu_levels_page.dart
//
// The super admin's "Education levels" page (learning hub phase 2, D-1304, kill switch `admin.edu_levels`).
//
//   Country     on the hero's menu: choose it, or add one (optionally copied from an existing one)
//   Stages      the stages beside the chosen stage's grades and the chosen grade's subjects; stacked on phones
//   Subjects    the subject list as pills (tap one to rename, move, stop or delete it)
//   Areas       level 1 as tiles (tap one to see level 2 inside it), and what each level is called in this country
//   Money       the currency and the VAT rule, with a worked example
//
// A row moves by its grip (drag it over another) or by the menu's Move up / Move down.
// [EduLevelsBody] takes plain values and an [EduActions] (the layout harness pumps it); the page owns the calls.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits, appNumber;
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_notice.dart';

import '../admin_common.dart' show t;
import 'edu_admin_api.dart';
import '../sup/sup_home_body.dart' show supMoney;
import '../sup/sup_kit.dart';
import '../sup/sup_parts_d.dart';

enum EduKind { stage, grade, subject, area }

enum EduTab { stages, subjects, areas }

/// What the body asks the page to do.
abstract class EduActions {
  void add(EduKind kind, {EduRow? parent});
  void edit(EduKind kind, EduRow row);
  void toggleActive(EduKind kind, EduRow row);
  void delete(EduKind kind, EduRow row);

  /// Moves [row] by [dir] places among its siblings.
  void move(EduKind kind, EduRow row, int dir);

  /// The sibling at [from] was dropped on [target]: it takes its place.
  void dropOn(EduKind kind, int from, EduRow target);
  void pickGradeSubjects(EduRow grade);
  void removeGradeSubject(EduRow grade, int subjectId);

  /// The names of the two area levels in the app's language.
  void saveLabels(String level1, String level2);

  /// The country's currency and VAT rule (D-1336).
  void saveTax(EduTaxValues values);
}

/// "3 grades", "11 subjects", "2 areas".
String eduGradesText(int n) => countText(n,
    ar0: 'بلا صفوف', en0: 'No grades', ar1: 'صف واحد', ar2: 'صفان', arFew: '{n} صفوف', arMany: '{n} صفًا', en1: '1 grade', en: '{n} grades');
String eduSubjectsText(int n) => countText(n,
    ar0: 'بلا مواد', en0: 'No subjects', ar1: 'مادة واحدة', ar2: 'مادتان', arFew: '{n} مواد', arMany: '{n} مادة', en1: '1 subject', en: '{n} subjects');
String eduAreasText(int n) => countText(n,
    ar0: 'لا مناطق', en0: 'No areas', ar1: 'منطقة واحدة', ar2: 'منطقتان', arFew: '{n} مناطق', arMany: '{n} منطقة', en1: '1 area', en: '{n} areas');
String eduInsideText(int n) => countText(n,
    ar0: 'لا شيء داخلها',
    en0: 'Nothing inside',
    ar1: 'منطقة فرعية واحدة',
    ar2: 'منطقتان فرعيتان',
    arFew: '{n} مناطق فرعية',
    arMany: '{n} منطقة فرعية',
    en1: '1 area inside',
    en: '{n} areas inside');

/// One tab of the page from plain values.
class EduLevelsBody extends StatefulWidget {
  const EduLevelsBody({super.key, required this.tree, required this.actions, this.tab = EduTab.stages});

  final EduTree? tree;
  final EduActions actions;
  final EduTab tab;

  @override
  State<EduLevelsBody> createState() => _EduLevelsBodyState();
}

class _EduLevelsBodyState extends State<EduLevelsBody> {
  int? _stageId, _gradeId, _areaId;

  bool get _ar => AppConfig.lang == 'ar';

  /// Side by side from here.
  static const double _wideFrom = 760;

  /// The side columns of the wide layout: the stages and the level names.
  static const double _stagesWidth = 280, _namesWidth = 330;

  @override
  Widget build(BuildContext context) {
    final tree = widget.tree;
    if (tree == null) return const AppListSkeleton(items: 4);
    return switch (widget.tab) {
      EduTab.stages => _stages(context, tree),
      EduTab.subjects => _subjects(context, tree),
      EduTab.areas => _areas(context, tree),
    };
  }

  Widget _add(String key, String label, VoidCallback onTap, {bool primary = false}) => primary
      ? AppButton.primary(
          key: ValueKey(key), label: label, icon: Icons.add_rounded, size: AppButtonSize.sm, expand: true, onPressed: onTap)
      : AppButton.secondary(
          key: ValueKey(key), label: label, icon: Icons.add_rounded, size: AppButtonSize.sm, expand: true, onPressed: onTap);

  // ── stages ────────────────────────────────────────────────────────────────
  Widget _stages(BuildContext context, EduTree tree) {
    final a = widget.actions;
    final stage = tree.stages.where((s) => s.id == _stageId).firstOrNull ?? tree.stages.firstOrNull;
    final grade = stage?.children.where((g) => g.id == _gradeId).firstOrNull ?? stage?.children.firstOrNull;
    final stages = SupPanel(title: t('المراحل', 'Stages'), children: [
      for (var i = 0; i < tree.stages.length; i++)
        _EduRowCard(
          row: tree.stages[i],
          index: i,
          ar: _ar,
          kind: EduKind.stage,
          actions: a,
          selected: tree.stages[i].id == stage?.id,
          subtitle: tree.stages[i].hasGrades ? eduGradesText(tree.stages[i].children.length) : t('مرحلة خاصة', 'A special stage'),
          onTap: () => setState(() {
            _stageId = tree.stages[i].id;
            _gradeId = null;
          }),
        ),
      _add('edu.stage.add', t('مرحلة', 'Stage'), () => a.add(EduKind.stage)),
    ]);
    final detail = <Widget>[
      if (stage != null)
        SupPanel(
          title: t('صفوف ${stage.name(_ar)}', 'Grades of ${stage.name(_ar)}'),
          trailing: _EduMenu(row: stage, kind: EduKind.stage, actions: a),
          children: [
            for (var i = 0; i < stage.children.length; i++)
              _EduRowCard(
                row: stage.children[i],
                index: i,
                ar: _ar,
                kind: EduKind.grade,
                actions: a,
                withSwitch: true,
                selected: stage.children[i].id == grade?.id,
                subtitle: eduSubjectsText(stage.children[i].subjectIds.length),
                onTap: () => setState(() => _gradeId = stage.children[i].id),
              ),
            _add('edu.grade.add', t('صف', 'Grade'), () => a.add(EduKind.grade, parent: stage)),
          ],
        ),
      if (grade != null)
        SupPanel(title: t('مواد ${grade.name(_ar)}', 'Subjects of ${grade.name(_ar)}'), children: [
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            if (grade.subjectIds.isEmpty) Text(t('لا مواد بعد', 'No subjects yet'), style: AppType.meta(context)),
            for (final x in tree.subjects)
              if (grade.subjectIds.contains(x.id))
                _SubjectPill(label: x.name(_ar), off: !x.active, onRemove: () => a.removeGradeSubject(grade, x.id)),
          ]),
          _add('edu.grade.subjects', t('أضف مادة للصف', 'Add a subject to the grade'), () => a.pickGradeSubjects(grade)),
        ]),
    ];
    Widget stack(List<Widget> cards) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < cards.length; i++) ...[if (i > 0) AppSpace.gapMd, cards[i]],
        ]);
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth < _wideFrom
          ? stack([stages, ...detail])
          : IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(width: _stagesWidth, child: stages),
                AppSpace.gapMd,
                Expanded(child: stack(detail)),
              ]),
            ),
    );
  }

  // ── subjects ──────────────────────────────────────────────────────────────
  Widget _subjects(BuildContext context, EduTree tree) {
    final a = widget.actions;
    return SupPanel(title: t('كل المواد في ${tree.country.name(_ar)}', 'Every subject in ${tree.country.name(_ar)}'), children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        if (tree.subjects.isEmpty) Text(t('لا توجد مواد بعد.', 'No subjects yet.'), style: AppType.body(context)),
        for (final x in tree.subjects)
          _EduMenu(
            row: x,
            kind: EduKind.subject,
            actions: a,
            child: _SubjectPill(label: x.name(_ar), off: !x.active, onRemove: () => a.delete(EduKind.subject, x)),
          ),
      ]),
      _add('edu.subject.add', t('مادة جديدة', 'New subject'), () => a.add(EduKind.subject), primary: true),
    ]);
  }

  // ── areas ─────────────────────────────────────────────────────────────────
  Widget _areas(BuildContext context, EduTree tree) {
    final a = widget.actions;
    final open = tree.roots.where((x) => x.id == _areaId).firstOrNull;
    final inside = open == null ? const <EduRow>[] : tree.childrenOf(open.id);
    final areas = SupPanel(title: t('المناطق', 'Areas'), children: [
      if (tree.roots.isEmpty) Text(t('لا توجد مناطق بعد.', 'No areas yet.'), style: AppType.body(context)),
      SupGrid(gap: AppSpace.sm, min: AppWidth.strip, children: [
        for (var i = 0; i < tree.roots.length; i++)
          _EduRowCard(
            row: tree.roots[i],
            index: i,
            ar: _ar,
            kind: EduKind.area,
            actions: a,
            grip: false,
            selected: tree.roots[i].id == open?.id,
            subtitle: eduInsideText(tree.childrenOf(tree.roots[i].id).length),
            onTap: () => setState(() => _areaId = tree.roots[i].id == _areaId ? null : tree.roots[i].id),
          ),
      ]),
      _add('edu.area.add', t('منطقة', 'Area'), () => a.add(EduKind.area)),
    ]);
    final names = _LevelNamesCard(country: tree.country, ar: _ar, onSave: a.saveLabels);
    final detail = open == null
        ? null
        : SupPanel(
            title: t('داخل ${open.name(_ar)}', 'Inside ${open.name(_ar)}'),
            trailing: _EduMenu(row: open, kind: EduKind.area, actions: a),
            children: [
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                if (inside.isEmpty) Text(t('لا شيء بعد', 'Nothing yet'), style: AppType.meta(context)),
                for (final x in inside)
                  _EduMenu(
                    row: x,
                    kind: EduKind.area,
                    actions: a,
                    child: _SubjectPill(label: x.name(_ar), off: !x.active, onRemove: () => a.delete(EduKind.area, x)),
                  ),
              ]),
              _add('edu.area.add_inside', t('أضف داخل ${open.name(_ar)}', 'Add inside ${open.name(_ar)}'),
                  () => a.add(EduKind.area, parent: open)),
            ],
          );
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= _wideFrom;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: areas),
            AppSpace.gapMd,
            SizedBox(width: _namesWidth, child: names),
          ])
        else
          areas,
        if (detail != null) ...[AppSpace.gapMd, detail],
        if (!wide) ...[AppSpace.gapMd, names],
      ]);
    });
  }
}

/// The two level names of a country in the app's language, saved from the card itself.
class _LevelNamesCard extends StatefulWidget {
  const _LevelNamesCard({required this.country, required this.ar, required this.onSave});

  final EduCountryRow country;
  final bool ar;
  final void Function(String level1, String level2) onSave;

  @override
  State<_LevelNamesCard> createState() => _LevelNamesCardState();
}

class _LevelNamesCardState extends State<_LevelNamesCard> {
  late final _one = TextEditingController(text: _saved('1'));
  late final _two = TextEditingController(text: _saved('2'));

  String _saved(String level) {
    final l = widget.country.labels[level];
    return l == null ? '' : (widget.ar ? l.$1 : l.$2);
  }

  @override
  void didUpdateWidget(_LevelNamesCard old) {
    super.didUpdateWidget(old);
    if (!identical(old.country, widget.country)) {
      _one.text = _saved('1');
      _two.text = _saved('2');
    }
  }

  @override
  void dispose() {
    _one.dispose();
    _two.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dirty = _one.text.trim() != _saved('1') || _two.text.trim() != _saved('2');
    final ready = _one.text.trim().isNotEmpty && _two.text.trim().isNotEmpty;
    return SupPanel(title: t('أسماء المستويات', 'Level names'), children: [
      SupGrid(stretch: false, gap: AppSpace.sm, runGap: 0, min: 260, children: [
        AppField(
            key: const ValueKey('edu.level.1'),
            controller: _one,
            label: t('المستوى الأول', 'First level'),
            onChanged: (_) => setState(() {})),
        AppField(
            key: const ValueKey('edu.level.2'),
            controller: _two,
            label: t('المستوى الثاني', 'Second level'),
            onChanged: (_) => setState(() {})),
      ]),
      if (dirty)
        AppButton.primary(
          key: const ValueKey('edu.level.save'),
          label: t('حفظ', 'Save'),
          icon: Icons.check_rounded,
          size: AppButtonSize.sm,
          expand: true,
          onPressed: ready ? () => widget.onSave(_one.text.trim(), _two.text.trim()) : null,
        ),
    ]);
  }
}

/// A subject or a small area (`.pl-sub`): its name and a remove mark.
class _SubjectPill extends StatelessWidget {
  const _SubjectPill({required this.label, required this.onRemove, this.off = false});

  final String label;
  final VoidCallback onRemove;
  final bool off;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: AppSpace.xl),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: AppRadius.controlAll,
        border: Border.all(color: c.divider, width: AppBorder.strong),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        AppSpace.gapSm,
        Flexible(
          child: Text(
            off ? '$label (${t('متوقفة', 'off')})' : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.label(context).copyWith(color: off ? c.textLight : c.textDark, fontWeight: FontWeight.w700),
          ),
        ),
        Semantics(
          button: true,
          label: t('إزالة $label', 'Remove $label'),
          excludeSemantics: true,
          child: InkResponse(
            onTap: onRemove,
            radius: AppSpace.md,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xs),
              child: Icon(Icons.close_rounded, size: AppIconSize.xs, color: c.textLight),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The menu of a row: move, rename, stop / start, delete. [child]: what opens it (default: a small bordered button).
class _EduMenu extends StatelessWidget {
  const _EduMenu({required this.row, required this.kind, required this.actions, this.child});

  final EduRow row;
  final EduKind kind;
  final EduActions actions;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopupMenuButton<String>(
      key: ValueKey('edu.menu.${kind.name}.${row.id}'),
      tooltip: t('خيارات ${row.nameAr}', 'Options of ${row.nameEn}'),
      padding: EdgeInsets.zero,
      onSelected: (v) {
        switch (v) {
          case 'up':
            actions.move(kind, row, -1);
          case 'down':
            actions.move(kind, row, 1);
          case 'edit':
            actions.edit(kind, row);
          case 'active':
            actions.toggleActive(kind, row);
          case 'delete':
            actions.delete(kind, row);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'edit', child: Text(t('تعديل الاسم', 'Rename'))),
        PopupMenuItem(value: 'up', child: Text(t('تقديم', 'Move earlier'))),
        PopupMenuItem(value: 'down', child: Text(t('تأخير', 'Move later'))),
        PopupMenuItem(value: 'active', child: Text(row.active ? t('إيقاف', 'Deactivate') : t('تفعيل', 'Activate'))),
        PopupMenuItem(value: 'delete', child: Text(t('حذف', 'Delete'))),
      ],
      child: child ??
          Container(
            width: AppTouch.min - AppSpace.sm,
            height: AppTouch.min - AppSpace.sm,
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: AppRadius.controlAll,
              border: Border.all(color: c.divider, width: AppBorder.strong),
            ),
            child: Icon(Icons.more_vert_rounded, size: AppIconSize.sm, color: c.textMedium),
          ),
    );
  }
}

/// One stage, grade or area (`.pl-grade`): the grip, the name and a count, then a chevron (it opens something) or the
/// switch and the menu. The chosen one wears the role's tint.
class _EduRowCard extends StatelessWidget {
  const _EduRowCard({
    required this.row,
    required this.index,
    required this.ar,
    required this.kind,
    required this.actions,
    required this.onTap,
    this.subtitle,
    this.selected = false,
    this.withSwitch = false,
    this.grip = true,
  });

  final EduRow row;
  final int index;
  final bool ar;
  final EduKind kind;
  final EduActions actions;
  final String? subtitle;
  final bool selected, withSwitch, grip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = supRoleTone(context);
    final sub = [?subtitle, if (!row.active && !withSwitch) t('متوقفة', 'off')].join(' · ');
    final radius = BorderRadius.circular(AppRadius.card);
    final handle = Icon(Icons.drag_indicator_rounded, size: AppIconSize.md, color: c.textLight.withValues(alpha: .6));
    Widget card(bool over) => Material(
          color: selected ? Color.alphaBlend(tone.tint.withValues(alpha: .4), c.cardBg) : c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
                color: over
                    ? tone.color
                    : selected
                        ? tone.color.withValues(alpha: .5)
                        : c.divider,
                width: AppBorder.strong),
          ),
          child: InkWell(
            key: ValueKey('edu.row.${kind.name}.${row.id}'),
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm - AppSpace.hair),
              child: Row(children: [
                if (grip) ...[
                  Draggable<(EduKind, int)>(
                    data: (kind, index),
                    feedback: Material(
                      elevation: 4,
                      borderRadius: radius,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
                        child: Text(row.name(ar), style: AppType.bodyStrong(context)),
                      ),
                    ),
                    child: MouseRegion(cursor: SystemMouseCursors.grab, child: handle),
                  ),
                  AppSpace.gapXs,
                ],
                Expanded(
                  child: Opacity(
                    opacity: row.active ? 1 : .6,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(row.name(ar), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
                      if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                    ]),
                  ),
                ),
                AppSpace.gapXs,
                if (withSwitch) ...[
                  AppSwitch(value: row.active, semanticLabel: row.name(ar), onChanged: (_) => actions.toggleActive(kind, row)),
                  AppSpace.gapXs,
                  _EduMenu(row: row, kind: kind, actions: actions),
                ] else
                  Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textDark),
              ]),
            ),
          ),
        );
    if (!grip) return card(false);
    return DragTarget<(EduKind, int)>(
      onWillAcceptWithDetails: (d) => d.data.$1 == kind && d.data.$2 != index,
      onAcceptWithDetails: (d) => actions.dropOn(kind, d.data.$2, row),
      builder: (context, over, _) => card(over.isNotEmpty),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  The page
// ═════════════════════════════════════════════════════════════════════════════

class AdminEduLevelsPage extends StatefulWidget {
  const AdminEduLevelsPage({super.key, this.initialTab = 0});

  /// 0 stages & grades, 1 subjects, 2 areas, 3 currency & VAT.
  final int initialTab;

  @override
  State<AdminEduLevelsPage> createState() => _AdminEduLevelsPageState();
}

class _AdminEduLevelsPageState extends State<AdminEduLevelsPage> implements EduActions {
  static const _api = EduAdminApi();
  List<EduCountryRow> _countries = const [];
  String _country = 'SA';
  EduTree? _tree;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool countries = true}) async {
    if (countries) {
      final cs = await _api.countries();
      if (!mounted) return;
      if (cs == null) {
        setState(() => _failed = true);
        return;
      }
      _countries = cs;
      if (cs.isNotEmpty && !cs.any((c) => c.code == _country)) _country = cs.first.code;
    }
    final tr = await _api.tree(_country);
    if (!mounted) return;
    setState(() {
      _failed = tr == null && _tree == null;
      if (tr != null) _tree = tr;
    });
  }

  static String _entity(EduKind k) => switch (k) {
        EduKind.stage => 'stages',
        EduKind.grade => 'grades',
        EduKind.subject => 'subjects',
        EduKind.area => 'areas',
      };

  static String _slug(String en) {
    final s = en.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
    final tail = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    return '${s.length > 24 ? s.substring(0, 24) : s}_$tail';
  }

  Future<void> _after(EduWrite w, {bool reloadCountries = false}) async {
    if (w.ok) await _load(countries: reloadCountries);
  }

  void _selectCountry(String code) {
    if (code == _country) return;
    setState(() {
      _country = code;
      _tree = null;
    });
    _load(countries: false);
  }

  Future<void> _pickCountry() async {
    final ar = AppConfig.lang == 'ar';
    final code = await showAppSheet<String>(
      context,
      (ctx) => SupSheet(title: t('الدولة', 'Country'), children: [
        for (final c in _countries) ...[
          SupOptionCard(
            title: c.name(ar),
            subtitle: c.active ? null : t('متوقفة', 'Off'),
            selected: c.code == _country,
            onTap: () => Navigator.of(ctx).pop(c.code),
          ),
          AppSpace.gapXs,
        ],
      ]),
    );
    if (code != null && mounted) _selectCountry(code);
  }

  Future<void> _addCountry() async {
    final ar = AppConfig.lang == 'ar';
    final r = await _showForm(context,
        title: t('إضافة دولة', 'Add country'),
        fields: [
          _F(t('رمز الدولة (حرفان)', 'Country code (2 letters)'), ltr: true, maxLength: 2),
          _F(t('الاسم بالعربية', 'Name (Arabic)')),
          _F(t('الاسم بالإنجليزية', 'Name (English)'), ltr: true),
        ],
        pick: _Pick(t('نسخ المراحل من دولة', 'Copy the levels from'), {for (final c in _countries) c.code: c.name(ar)}));
    if (r == null) return;
    final code = r.values[0].trim().toUpperCase();
    final w = await _api.addCountry({
      'code': code,
      'name_ar': r.values[1].trim(),
      'name_en': r.values[2].trim(),
      if (r.pick != null) 'copy_from': r.pick,
    }, t('أُضيفت الدولة', 'Country added'));
    if (w.ok) _country = code;
    await _after(w, reloadCountries: true);
  }

  @override
  Future<void> saveLabels(String level1, String level2) async {
    final tr = _tree;
    if (tr == null) return;
    final ar = AppConfig.lang == 'ar';
    final l1 = tr.country.labels['1'] ?? ('', ''), l2 = tr.country.labels['2'] ?? ('', '');
    // the other language keeps its own name; an empty one takes this one
    (String, String) put((String, String) l, String v) => ar ? (v, l.$2.isEmpty ? v : l.$2) : (l.$1.isEmpty ? v : l.$1, v);
    final a = put(l1, level1), b = put(l2, level2);
    await _after(await _api.editCountry(_country, {
      'geo_labels': {
        '1': {'ar': a.$1, 'en': a.$2},
        '2': {'ar': b.$1, 'en': b.$2},
      }
    }, t('حُفظت الأسماء', 'Names saved')));
  }

  Future<void> _editLabels() async {
    final tr = _tree;
    if (tr == null) return;
    final l1 = tr.country.labels['1'] ?? ('', ''), l2 = tr.country.labels['2'] ?? ('', '');
    final r = await _showForm(context, title: t('أسماء المستويين', 'Level names'), fields: [
      _F(t('المستوى ١ بالعربية', 'Level 1 (Arabic)'), initial: l1.$1),
      _F(t('المستوى ١ بالإنجليزية', 'Level 1 (English)'), initial: l1.$2, ltr: true),
      _F(t('المستوى ٢ بالعربية', 'Level 2 (Arabic)'), initial: l2.$1),
      _F(t('المستوى ٢ بالإنجليزية', 'Level 2 (English)'), initial: l2.$2, ltr: true),
    ]);
    if (r == null) return;
    final v = r.values;
    await _after(await _api.editCountry(_country, {
      'geo_labels': {
        '1': {'ar': v[0].trim(), 'en': v[1].trim()},
        '2': {'ar': v[2].trim(), 'en': v[3].trim()},
      }
    }, t('حُفظت الأسماء', 'Names saved')));
  }

  @override
  Future<void> add(EduKind kind, {EduRow? parent}) async {
    final r = await _showForm(context, title: t('إضافة', 'Add'), fields: [_F(t('الاسم بالعربية', 'Name (Arabic)')), _F(t('الاسم بالإنجليزية', 'Name (English)'), ltr: true)]);
    if (r == null) return;
    final en = r.values[1].trim();
    final body = <String, dynamic>{
      'key': _slug(en),
      'name_ar': r.values[0].trim(),
      'name_en': en,
      if (kind == EduKind.grade) 'stage_id': parent!.id else 'country_code': _country,
      if (kind == EduKind.area && parent != null) 'parent_id': parent.id,
    };
    await _after(await _api.add(_entity(kind), body, t('تمت الإضافة', 'Added')));
  }

  @override
  Future<void> edit(EduKind kind, EduRow row) async {
    final r = await _showForm(context,
        title: t('تعديل الاسم', 'Rename'), fields: [_F(t('الاسم بالعربية', 'Name (Arabic)'), initial: row.nameAr), _F(t('الاسم بالإنجليزية', 'Name (English)'), initial: row.nameEn, ltr: true)]);
    if (r == null) return;
    await _after(await _api.edit(_entity(kind), row.id, {'name_ar': r.values[0].trim(), 'name_en': r.values[1].trim()}, t('حُفظ', 'Saved')));
  }

  @override
  Future<void> toggleActive(EduKind kind, EduRow row) async {
    if (row.active &&
        !await appConfirm(context,
            danger: true, confirmLabel: t('إيقاف', 'Deactivate'), message: t('إيقاف «${row.nameAr}»؟ يختفي من الاختيارات الجديدة.', 'Deactivate "${row.nameEn}"? It disappears from new choices.'))) {
      return;
    }
    await _after(await _api.edit(_entity(kind), row.id, {'active': !row.active}, row.active ? t('أُوقف', 'Deactivated') : t('فُعّل', 'Activated')));
  }

  @override
  Future<void> delete(EduKind kind, EduRow row) async {
    if (!await appConfirm(context,
        danger: true,
        confirmLabel: t('حذف', 'Delete'),
        message: t('حذف «${row.nameAr}»؟ إن كان مستخدماً يُوقف بدل أن يُحذف.', 'Delete "${row.nameEn}"? If it is in use it is deactivated instead.'))) {
      return;
    }
    final w = await _api.remove(_entity(kind), row.id);
    if (w.ok) {
      showAppNotice(w.deactivated
          ? t('مستخدم (${w.inUse}) فأُوقف بدل الحذف', 'In use (${w.inUse}), so it was deactivated instead of deleted')
          : t('حُذف', 'Deleted'));
    }
    await _after(w);
  }

  List<int> _siblings(EduTree tr, EduKind kind, EduRow row) {
    final List<EduRow> sib = switch (kind) {
      EduKind.stage => tr.stages,
      EduKind.subject => tr.subjects,
      EduKind.grade => tr.stages.firstWhere((s) => s.children.any((g) => g.id == row.id)).children,
      EduKind.area => [for (final a in tr.areas) if (a.parentId == row.parentId) a],
    };
    return [for (final s in sib) s.id];
  }

  @override
  Future<void> dropOn(EduKind kind, int from, EduRow target) async {
    final tr = _tree;
    if (tr == null) return;
    final ids = _siblings(tr, kind, target);
    final j = ids.indexOf(target.id);
    if (j < 0 || from < 0 || from >= ids.length || from == j) return;
    ids.insert(j, ids.removeAt(from));
    await _after(await _api.reorder(_entity(kind), ids));
  }

  @override
  Future<void> move(EduKind kind, EduRow row, int dir) async {
    final tr = _tree;
    if (tr == null) return;
    final ids = _siblings(tr, kind, row);
    final i = ids.indexOf(row.id), j = i + dir;
    if (i < 0 || j < 0 || j >= ids.length) return;
    ids.insert(j, ids.removeAt(i));
    await _after(await _api.reorder(_entity(kind), ids));
  }

  @override
  Future<void> pickGradeSubjects(EduRow grade) async {
    final tr = _tree;
    if (tr == null) return;
    final ar = AppConfig.lang == 'ar';
    final r = await showAppSheet<Set<int>>(context, (ctx) => EduSubjectPicker(title: grade.name(ar), subjects: tr.subjects, selected: grade.subjectIds.toSet(), ar: ar));
    if (r == null) return;
    await _after(await _api.setGradeSubjects(grade.id, r.toList(), t('حُفظت المواد', 'Subjects saved')));
  }

  @override
  Future<void> removeGradeSubject(EduRow grade, int subjectId) async => _after(await _api.setGradeSubjects(
      grade.id, [for (final id in grade.subjectIds) if (id != subjectId) id], t('أُزيلت المادة من الصف', 'The subject was removed from the grade')));

  @override
  Future<void> saveTax(EduTaxValues r) async => _after(
      await _api.editCountry(_country, {
        'currency': r.currency,
        'vat_percent': r.vatPercent,
        'prices_include_vat': r.pricesIncludeVat,
      }, t('حُفظت إعدادات الضريبة', 'VAT settings saved')),
      reloadCountries: true);

  late int _tab = widget.initialTab;

  Widget _scroll(BuildContext context, List<Widget> children) => _failed
      ? AppEmpty(
          icon: Icons.cloud_off_rounded,
          title: t('تعذّر التحميل', 'Could not load'),
          actionLabel: t('إعادة المحاولة', 'Retry'),
          onAction: () {
            setState(() => _failed = false);
            _load();
          })
      : ListView(padding: SupPage.bodyPadding(context, edge: true), children: children);

  Widget _body(BuildContext context, EduTab tab) => _scroll(context, [
        EduLevelsBody(tree: _tree, actions: this, tab: tab),
      ]);

  @override
  Widget build(BuildContext context) {
    final tr = _tree;
    final grades = tr == null ? 0 : tr.stages.fold<int>(0, (n, s) => n + s.children.length);
    final roots = tr?.roots.length ?? 0;
    final here = tr?.country.name(AppConfig.lang == 'ar') ?? '';
    String n(int v) => tr == null ? '—' : appNumber(v);
    return SupPage(
      kicker: 'a2d_levels_kicker'.tr,
      headline: 'a2_levels_head'.tr,
      line: 'a2_levels_line'.tr,
      width: AppWidth.content,
      title: t('المراحل الدراسية', 'Education levels'),
      helpPageId: 'admin.edu_levels',
      onRefresh: _load,
      actions: [
        SupHeroButton(
          key: const ValueKey('edu.add_stage'),
          label: t('إضافة مرحلة', 'Add stage'),
          icon: Icons.add_rounded,
          onTap: tr == null ? null : () => add(EduKind.stage),
        ),
        SupMoreButton(items: [
          SupMenuItem(
              label: here.isEmpty ? t('الدولة', 'Country') : t('الدولة: $here', 'Country: $here'),
              icon: Icons.public_rounded,
              onTap: _pickCountry),
          SupMenuItem(label: t('إضافة دولة', 'Add country'), icon: Icons.add_rounded, onTap: _addCountry),
          SupMenuItem(
              label: t('أسماء المستويات باللغتين', 'Level names in both languages'),
              icon: Icons.translate_rounded,
              onTap: _editLabels),
        ]),
      ],
      stats: [
        AppHeroStat(value: n(tr?.stages.length ?? 0), label: 'a2d_lv_stat_stages'.tr),
        AppHeroStat(value: n(grades), label: 'a2d_lv_stat_grades'.tr),
        AppHeroStat(value: n(tr?.subjects.length ?? 0), label: 'a2d_lv_stat_subjects'.tr),
        AppHeroStat(value: tr == null ? '—' : eduAreasText(roots), label: tr == null ? 'a2d_lv_stat_areas'.tr : eduInsideText(tr.areas.length - roots)),
      ],
      tabs: [
        supTab(t('المراحل والصفوف', 'Stages & grades')),
        supTab(t('المواد', 'Subjects')),
        supTab(t('المناطق', 'Areas')),
        supTab(t('العملة والضريبة', 'Currency & VAT')),
      ],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      body: SupTabStack(index: _tab, children: [
        _body(context, EduTab.stages),
        _body(context, EduTab.subjects),
        _body(context, EduTab.areas),
        _scroll(context, [
          if (tr == null)
            const AppListSkeleton(items: 2)
          else
            EduTaxPanel(key: ValueKey('edu.tax.${tr.country.code}'), country: tr.country, onSave: saveTax),
        ]),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Sheets
// ═════════════════════════════════════════════════════════════════════════════

class _F {
  const _F(this.label, {this.initial = '', this.ltr = false, this.maxLength});
  final String label;
  final String initial;
  final bool ltr;
  final int? maxLength;
}

class _Pick {
  const _Pick(this.label, this.options);
  final String label;
  final Map<String, String> options;
}

class _FormResult {
  const _FormResult(this.values, this.pick);
  final List<String> values;
  final String? pick;
}

Future<_FormResult?> _showForm(BuildContext context, {required String title, required List<_F> fields, _Pick? pick}) =>
    showAppSheet<_FormResult>(context, (ctx) => _FormSheet(title: title, fields: fields, pick: pick));

class _FormSheet extends StatefulWidget {
  const _FormSheet({required this.title, required this.fields, this.pick});
  final String title;
  final List<_F> fields;
  final _Pick? pick;

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  late final _ctl = [for (final f in widget.fields) TextEditingController(text: f.initial)];
  String? _pick;

  @override
  void dispose() {
    for (final c in _ctl) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _ctl.every((c) => c.text.trim().isNotEmpty);
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.md + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.title, style: AppType.section(context)),
          AppSpace.gapMd,
          for (var i = 0; i < _ctl.length; i++) ...[
            AppField(controller: _ctl[i], label: widget.fields[i].label, ltr: widget.fields[i].ltr, maxLength: widget.fields[i].maxLength, onChanged: (_) => setState(() {})),
            AppSpace.gapSm,
          ],
          if (widget.pick != null) ...[
            Text(widget.pick!.label, style: AppType.label(context)),
            AppSpace.gapXs,
            AppDropdown<String>(
              value: _pick,
              hint: Text(t('بدون', 'None')),
              items: [for (final e in widget.pick!.options.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _pick = v),
            ),
            AppSpace.gapSm,
          ],
          Row(children: [
            Expanded(child: AppButton.secondary(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.of(context).pop())),
            AppSpace.gapSm,
            Expanded(
              child: AppButton.primary(
                label: t('حفظ', 'Save'),
                onPressed: ready ? () => Navigator.of(context).pop(_FormResult([for (final c in _ctl) c.text], _pick)) : null,
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// The multi-select of subjects for one grade (plain values: the layout harness pumps it).
class EduSubjectPicker extends StatefulWidget {
  const EduSubjectPicker({super.key, required this.title, required this.subjects, required this.selected, required this.ar});
  final String title;
  final List<EduRow> subjects;
  final Set<int> selected;
  final bool ar;

  @override
  State<EduSubjectPicker> createState() => _EduSubjectPickerState();
}

class _EduSubjectPickerState extends State<EduSubjectPicker> {
  late final Set<int> _sel = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.title, style: AppType.section(context)),
        AppSpace.gapSm,
        Flexible(
          child: ListView(shrinkWrap: true, children: [
            for (final s in widget.subjects)
              CheckboxListTile(
                value: _sel.contains(s.id),
                title: Text(s.name(widget.ar), style: AppType.row(context)),
                onChanged: (v) => setState(() => v == true ? _sel.add(s.id) : _sel.remove(s.id)),
              ),
          ]),
        ),
        AppSpace.gapSm,
        Row(children: [
          Expanded(child: AppButton.secondary(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.of(context).pop())),
          AppSpace.gapSm,
          Expanded(child: AppButton.primary(label: t('حفظ', 'Save'), onPressed: () => Navigator.of(context).pop(_sel))),
        ]),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Money: currency + VAT (learning hub phase 5, D-1336)
// ═════════════════════════════════════════════════════════════════════════════

/// The currency and the VAT rule of a country.
class EduTaxValues {
  const EduTaxValues(this.currency, this.vatPercent, this.pricesIncludeVat);
  final String? currency;
  final double vatPercent;
  final bool pricesIncludeVat;
}

/// How VAT meets the price.
enum EduVatRule { included, added, none }

/// The Currency & VAT tab (plain values): the country's currency, its rate and how it meets the price, beside a worked
/// example; the bar with Undo and Save shows once something changed.
class EduTaxPanel extends StatefulWidget {
  const EduTaxPanel({super.key, required this.country, required this.onSave});

  final EduCountryRow country;
  final ValueChanged<EduTaxValues> onSave;

  static String pct(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  State<EduTaxPanel> createState() => _EduTaxPanelState();
}

class _EduTaxPanelState extends State<EduTaxPanel> {
  late String? _cur = widget.country.currency;
  late final _vat = TextEditingController(text: EduTaxPanel.pct(widget.country.vatPercent));
  late EduVatRule _rule = _savedRule;

  EduVatRule get _savedRule => widget.country.vatPercent <= 0
      ? EduVatRule.none
      : widget.country.pricesIncludeVat
          ? EduVatRule.included
          : EduVatRule.added;

  @override
  void didUpdateWidget(EduTaxPanel old) {
    super.didUpdateWidget(old);
    final a = old.country, b = widget.country;
    if (a.currency != b.currency || a.vatPercent != b.vatPercent || a.pricesIncludeVat != b.pricesIncludeVat) _undo();
  }

  @override
  void dispose() {
    _vat.dispose();
    super.dispose();
  }

  void _undo() => setState(() {
        _cur = widget.country.currency;
        _vat.text = EduTaxPanel.pct(widget.country.vatPercent);
        _rule = _savedRule;
      });

  /// The rate in force; null while the text is no rate from 0 to 100 (or 0 with a rule that needs one).
  double? get _rate {
    if (_rule == EduVatRule.none) return 0;
    final v = double.tryParse(_vat.text.trim());
    return v == null || v <= 0 || v > 100 ? null : v;
  }

  int get _changes => [
        _cur != widget.country.currency,
        _rate != widget.country.vatPercent,
        _rule != _savedRule,
      ].where((x) => x).length;

  @override
  Widget build(BuildContext context) {
    final ar = AppConfig.lang == 'ar';
    final rate = _rate;
    final v = rate ?? 0;
    // a price that lands on 100 before VAT, the easiest one to check by eye
    final shownPrice = _rule == EduVatRule.included ? 100 + v : 100.0;
    String money(double x) => supMoney(x, _cur);
    final lines = switch (_rule) {
      EduVatRule.none => [(t('السعر المعروض', 'Price shown'), money(100)), (t('يدفع الطالب', 'The student pays'), money(100))],
      EduVatRule.included => [
          (t('السعر المعروض', 'Price shown'), money(shownPrice)),
          (t('منها ضريبة', 'Of which VAT'), money(v)),
          (t('قبل الضريبة', 'Before VAT'), money(100)),
        ],
      EduVatRule.added => [
          (t('السعر المعروض', 'Price shown'), money(100)),
          (t('تُضاف ضريبة', 'VAT added'), money(v)),
          (t('يدفع الطالب', 'The student pays'), money(100 + v)),
        ],
    };
    final changes = _changes;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SupGrid(children: [
        SupPanel(
          title: t('العملة والضريبة في ${widget.country.name(ar)}', 'Currency and VAT in ${widget.country.name(ar)}'),
          gap: AppSpace.xs,
          children: [
            SupGrid(stretch: false, gap: AppSpace.sm, runGap: 0, min: AppWidth.control, children: [
              AppPicker<String>(
                key: const ValueKey('edu.tax.currency'),
                label: t('العملة', 'Currency'),
                value: _cur,
                allowNone: true,
                noneLabel: t('بلا عملة', 'No currency'),
                options: {
                  for (final code in {...supCurrencies.keys, ?_cur}) code: supCurrencyName(code),
                },
                onChanged: (x) => setState(() => _cur = x),
              ),
              AppNumberField.plain(
                key: const ValueKey('edu.tax.vat'),
                controller: _vat,
                label: t('ضريبة القيمة المضافة', 'Value added tax'),
                unit: appDigits('%'),
                min: 0,
                max: 100,
                decimals: 2,
                enabled: _rule != EduVatRule.none,
                onChanged: (_) => setState(() {}),
              ),
            ]),
            SupSegment<EduVatRule>(
              key: const ValueKey('edu.tax.rule'),
              options: {
                EduVatRule.included: t('الأسعار تشمل الضريبة', 'Prices include VAT'),
                EduVatRule.added: t('الضريبة تُضاف إلى السعر', 'VAT is added on top'),
                EduVatRule.none: t('بلا ضريبة', 'No VAT'),
              },
              value: _rule,
              onChanged: (x) => setState(() => _rule = x),
            ),
          ],
        ),
        SupPanel(title: t('مثال', 'Example'), gap: AppSpace.xs, children: [
          for (var i = 0; i < lines.length; i++)
            Row(children: [
              Expanded(
                child: Text(lines[i].$1,
                    style: i == 0 ? AppType.label(context).copyWith(color: context.colors.textMedium) : AppType.meta(context)),
              ),
              Text(lines[i].$2, style: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w700)),
            ]),
        ]),
      ]),
      if (changes > 0) ...[
        AppSpace.gapMd,
        SupSaveBar(
          count: changes,
          note: t('تُستخدم لحساب السعر النهائي في هذه الدولة', 'Used to work out the final price in this country'),
          onUndo: _undo,
          onSave: rate == null
              ? null
              : () => widget.onSave(EduTaxValues(_cur, rate, _rule == EduVatRule.included)),
        ),
      ],
    ]);
  }
}

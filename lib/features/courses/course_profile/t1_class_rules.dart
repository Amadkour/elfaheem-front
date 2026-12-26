// lib/features/courses/course_profile/t1_class_rules.dart
//
// The teacher's "Rules and sections" tab (Tea1Class.dc.html?screen=rules): two cards edited in place.
//
//   ClassRulesCard      the absence limit and the late rule side by side · the grade breakdown (bar, one row per part,
//                       "add a part") · the written rules (⋮ moves, edits, deletes) · "add a rule". The first two parts
//                       are one PUT, so the head shows Save once something changed.
//   ClassSectionsCard   how a student gets a section · one row per section · "add a section" · who has none yet. Names,
//                       removal and who is in which stay in the sections sheet (course_page_sheets.dart), one tap away.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_page_api.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_page_models.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_page_sheets.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_screen.dart' show cpErrorMessage;
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';
import 'package:flutter_education_app/features/courses/course_space/course_overview.dart' show CourseGradeBar, courseGradeColor;

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// A typed number in either digit set; null when empty or not a number.
int? clParseInt(String raw) {
  final b = StringBuffer();
  for (final r in raw.trim().runes) {
    b.writeCharCode(r >= 0x660 && r <= 0x669 ? r - 0x660 + 0x30 : r);
  }
  return int.tryParse(b.toString());
}

/// One text asked for in a dialog; null when cancelled or empty.
Future<String?> _ask(BuildContext context, {required String title, required String label, String text = '', int maxLines = 1}) async {
  final ctrl = TextEditingController(text: text);
  final ok = await showAppDialog<bool>(
    context,
    title: title,
    body: AppField(controller: ctrl, label: label, maxLines: maxLines, autofocus: true),
    actions: [
      Builder(builder: (ctx) => AppButton(label: 'cancel'.tr, variant: AppButtonVariant.ghost, onPressed: () => Navigator.pop(ctx, false))),
      Builder(builder: (ctx) => AppButton(label: _t('حفظ', 'Save'), onPressed: () => Navigator.pop(ctx, true))),
    ],
  );
  final out = ctrl.text.trim();
  WidgetsBinding.instance.addPostFrameCallback((_) => ctrl.dispose());
  return ok == true && out.isNotEmpty ? out : null;
}

Widget _failed(String message, VoidCallback retry) =>
    AppEmpty(icon: Icons.error_outline_rounded, title: message, actionLabel: _t('إعادة المحاولة', 'Retry'), onAction: retry);

class ClassRulesCard extends StatefulWidget {
  const ClassRulesCard({super.key, required this.api, required this.onChanged});

  final CoursePageApi api;
  final VoidCallback onChanged;

  @override
  State<ClassRulesCard> createState() => _ClassRulesCardState();
}

class _ClassRulesCardState extends State<ClassRulesCard> {
  CourseRules? _r;
  String? _error;
  bool _busy = false, _dirty = false;
  final _absence = TextEditingController(), _late = TextEditingController();
  final List<(TextEditingController, TextEditingController)> _grades = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _absence.dispose();
    _late.dispose();
    _clearGrades();
    super.dispose();
  }

  void _clearGrades() {
    for (final g in _grades) {
      g.$1.dispose();
      g.$2.dispose();
    }
    _grades.clear();
  }

  Future<void> _load({bool keepForm = false}) async {
    try {
      final r = await widget.api.rules();
      if (!mounted) return;
      setState(() {
        _r = r;
        _error = null;
        if (keepForm) return;
        _dirty = false;
        _absence.text = r.absenceLimit == null ? '' : appNumber(r.absenceLimit!);
        _late.text = r.latePolicy ?? '';
        _clearGrades();
        _grades.addAll([for (final g in r.grades) (TextEditingController(text: g.label), TextEditingController(text: appNumber(g.weight)))]);
      });
    } catch (e) {
      if (mounted) setState(() => _error = cpErrorMessage(e));
    }
  }

  List<CourseGradePart> get _parts => [for (final g in _grades) CourseGradePart(g.$1.text.trim(), clParseInt(g.$2.text) ?? 0)];
  int get _total => _parts.fold(0, (s, g) => s + g.weight);

  void _touch() => setState(() => _dirty = true);

  Future<bool> _run(Future<void> Function() fn, {String? done, bool keepForm = true}) async {
    setState(() => _busy = true);
    try {
      await fn();
      if (done != null) showAppNotice(done);
      widget.onChanged();
      await _load(keepForm: keepForm);
      return true;
    } catch (e) {
      showAppNotice(cpErrorMessage(e), error: true);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final grades = [for (final g in _parts) if (g.label.isNotEmpty) g];
    if (grades.isNotEmpty && _total != 100) {
      showAppNotice(_t('يجب أن يكون مجموع توزيع الدرجات ١٠٠', 'The grade breakdown must add up to 100'), error: true);
      return;
    }
    await _run(() => widget.api.savePresets(absenceLimit: clParseInt(_absence.text), grades: grades, latePolicy: _late.text),
        done: _t('حُفظت القواعد', 'Rules saved'), keepForm: false);
  }

  Future<void> _add() async {
    final text = await _ask(context, title: _t('إضافة قاعدة', 'Add a rule'), label: _t('القاعدة', 'Rule'), maxLines: 3);
    if (text != null) await _run(() => widget.api.addRule(text));
  }

  Future<void> _rule(String action, int i) async {
    final items = [...?_r?.items];
    final it = items[i];
    switch (action) {
      case 'up' || 'down':
        items.insert(action == 'up' ? i - 1 : i + 1, items.removeAt(i));
        await _run(() => widget.api.reorderRules([for (final x in items) x.id]));
      case 'edit':
        final text = await _ask(context, title: _t('تعديل القاعدة', 'Edit the rule'), label: _t('القاعدة', 'Rule'), text: it.text, maxLines: 3);
        if (text != null && text != it.text) await _run(() => widget.api.editRule(it.id, text));
      default:
        if (await appConfirm(context, message: _t('حذف هذه القاعدة؟', 'Delete this rule?'), danger: true)) {
          await _run(() => widget.api.deleteRule(it.id));
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = _r;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClHead(
          title: _t('قواعد الدورة', 'Course rules'),
          trailing: _dirty
              ? AppButton.primary(
                  key: const ValueKey('rules.save'),
                  size: AppButtonSize.sm,
                  icon: Icons.check_rounded,
                  label: _t('حفظ القواعد', 'Save the rules'),
                  busy: _busy,
                  onPressed: _busy ? null : _save,
                )
              : Icon(Icons.balance_rounded, size: AppIconSize.lg, color: c.textDark),
        ),
        AppSpace.gapSm,
        if (_error != null && r == null)
          _failed(_error!, _load)
        else if (r == null)
          const AppListSkeleton(items: 4)
        else ...[
          LayoutBuilder(builder: (context, box) {
            final absence = AppField(
              key: const ValueKey('rules.absence'),
              controller: _absence,
              label: _t('حد الغياب (عدد المرات)', 'Absence limit (times)'),
              helper: _t('اتركه فارغًا لإيقافه', 'Leave it empty to turn it off'),
              keyboard: TextInputType.number,
              onChanged: (_) => _touch(),
            );
            final late = AppField(
              controller: _late,
              label: _t('التسليم المتأخر', 'Late work'),
              hint: _t('مثال: خصم ١٠٪ لكل يوم', 'e.g. 10% off a day'),
              onChanged: (_) => _touch(),
            );
            if (box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 320) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [absence, AppSpace.gapSm, late]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: absence), AppSpace.gapSm, Expanded(child: late)]);
          }),
          AppSpace.gapSm,
          Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(_t('توزيع الدرجات', 'Grade breakdown'), style: AppType.label(context)),
            if (_grades.isNotEmpty)
              _total == 100
                  ? ClTag(_t('المجموع ١٠٠', 'Total 100'), c.kit.ok, icon: Icons.check_rounded)
                  : ClTag(_t('المجموع ${appNumber(_total)} من ١٠٠', 'Total $_total of 100'), c.kit.error),
          ]),
          if (_grades.isNotEmpty) ...[AppSpace.gapSm, CourseGradeBar(grades: _parts)],
          for (final (i, g) in _grades.indexed) ...[AppSpace.gapSm, _partRow(context, i, g)],
          AppSpace.gapSm,
          ClDashedButton(
            label: _t('إضافة جزء', 'Add a part'),
            onTap: () {
              _grades.add((TextEditingController(), TextEditingController()));
              _touch();
            },
          ),
          AppSpace.gapMd,
          Text(_t('القواعد', 'Rules'), style: AppType.label(context)),
          for (final (i, it) in r.items.indexed) ...[AppSpace.gapXs, _ruleRow(context, i, it.text, r.items.length)],
          AppSpace.gapXs,
          ClDashedButton(key: const ValueKey('rules.add'), label: _t('إضافة قاعدة', 'Add a rule'), onTap: _busy ? null : _add),
        ],
      ]),
    );
  }

  /// A part of the grade: its colour, its name (typed in place), its share, remove.
  Widget _partRow(BuildContext context, int i, (TextEditingController, TextEditingController) g) {
    final c = context.colors;
    OutlineInputBorder edge(Color color) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.control), borderSide: BorderSide(color: color, width: AppBorder.strong));
    return Row(children: [
      Container(
        width: AppSpace.sm,
        height: AppSpace.sm,
        decoration: BoxDecoration(color: courseGradeColor(context, i), borderRadius: BorderRadius.circular(AppSpace.xxs)),
      ),
      AppSpace.gapXs,
      Expanded(
        child: TextField(
          controller: g.$1,
          onChanged: (_) => _touch(),
          style: AppType.bodyStrong(context),
          decoration: InputDecoration.collapsed(hintText: _t('اسم الجزء', 'The part’s name'), filled: false, border: InputBorder.none)
              .copyWith(enabledBorder: InputBorder.none, focusedBorder: InputBorder.none),
        ),
      ),
      AppSpace.gapXs,
      SizedBox(
        width: AppTouch.primary + AppSpace.md,
        child: TextField(
          inputFormatters: const [AppLatinDigits()], controller: AppDigitsController(g.$2),
          onChanged: (_) => _touch(),
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: AppType.bodyStrong(context),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: c.cardBg,
            semanticCounterText: '',
            contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.sm),
            enabledBorder: edge(c.kit.fieldEdge),
            focusedBorder: edge(AppAreaScope.of(context).mark),
          ),
        ),
      ),
      AppIconButton(
        icon: Icons.delete_outline_rounded,
        tooltip: _t('حذف الجزء', 'Remove the part'),
        onPressed: () {
          final x = _grades.removeAt(i);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            x.$1.dispose();
            x.$2.dispose();
          });
          _touch();
        },
      ),
    ]);
  }

  Widget _ruleRow(BuildContext context, int i, String text, int count) {
    final c = context.colors;
    PopupMenuItem<String> item(String v, IconData icon, String label, {bool on = true}) => PopupMenuItem(
          value: v,
          enabled: on,
          child: Row(children: [Icon(icon, size: AppIconSize.md), AppSpace.gapSm, Text(label)]),
        );
    return Container(
      padding: const EdgeInsetsDirectional.only(start: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Row(children: [
        ClTag(appNumber(i + 1), AppAreaScope.of(context).tone),
        AppSpace.gapSm,
        Expanded(
          child: Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.xs), child: Text(text, style: AppType.bodyStrong(context))),
        ),
        PopupMenuButton<String>(
          tooltip: _t('خيارات', 'Options'),
          enabled: !_busy,
          icon: Icon(Icons.more_vert_rounded, size: AppIconSize.md, color: c.textMedium),
          onSelected: (v) => _rule(v, i),
          itemBuilder: (_) => [
            item('edit', Icons.edit_outlined, _t('تعديل', 'Edit')),
            item('up', Icons.arrow_upward_rounded, _t('نقل لأعلى', 'Move up'), on: i > 0),
            item('down', Icons.arrow_downward_rounded, _t('نقل لأسفل', 'Move down'), on: i < count - 1),
            item('delete', Icons.delete_outline_rounded, _t('حذف', 'Delete')),
          ],
        ),
      ]),
    );
  }
}

class ClassSectionsCard extends StatefulWidget {
  const ClassSectionsCard({super.key, required this.api, required this.onChanged});

  final CoursePageApi api;
  final VoidCallback onChanged;

  @override
  State<ClassSectionsCard> createState() => _ClassSectionsCardState();
}

class _ClassSectionsCardState extends State<ClassSectionsCard> {
  CourseSections? _s;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await widget.api.sections();
      if (mounted) {
        setState(() {
          _s = s;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = cpErrorMessage(e));
    }
  }

  Future<void> _act(Future<void> Function() fn, String done) async {
    setState(() => _busy = true);
    try {
      await fn();
      showAppNotice(done);
      widget.onChanged();
      await _load();
    } catch (e) {
      showAppNotice(cpErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _manage() async {
    await showCourseSectionsSheet(context, courseId: widget.api.courseId, onChanged: widget.onChanged);
    if (mounted) await _load();
  }

  Future<void> _add() async {
    final s = _s!;
    final name = await _ask(context, title: _t('إضافة سكشن', 'Add a section'), label: _t('اسم السكشن', 'Section name'));
    if (name == null) return;
    await _act(
      () => widget.api.saveGroups([
        for (final g in s.groups) (groupNo: g.groupNo, label: g.label, taUserId: g.ta?.id),
        (groupNo: null, label: name, taUserId: null),
      ]),
      _t('أُضيف السكشن', 'Section added'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = _s;
    final ar = AppConfig.lang == 'ar';
    final body = <Widget>[];
    if (_error != null && s == null) {
      body.add(_failed(_error!, _load));
    } else if (s == null) {
      body.add(const AppListSkeleton(items: 4));
    } else {
      final editable = s.canEdit && !s.fromRegistrar;
      body.addAll([
        Text(_t('كيف يحصل الطالب على سكشن؟', 'How does a student get a section?'), style: AppType.label(context)),
        AppSpace.gapSm,
        if (s.modeSource == 'org')
          ClCallout(
            icon: Icons.account_balance_outlined,
            text: s.studentPicks
                ? _t('يختار كل طالب سكشنه مرة واحدة، وهذا ما تحدده إدارة المؤسسة.', "Each student picks once; the organization's admin sets this.")
                : _t('يوزّع المحاضر الطلاب، وهذا ما تحدده إدارة المؤسسة.', "The teacher assigns students; the organization's admin sets this."),
          )
        else
          _modes(context, s, editable),
        for (final (i, g) in s.groups.indexed) ...[AppSpace.gapSm, _group(context, i, g, ar)],
        if (editable) ...[
          AppSpace.gapSm,
          ClDashedButton(key: const ValueKey('sections.add'), label: _t('إضافة سكشن', 'Add a section'), onTap: _busy ? null : _add),
        ],
        if (s.fromRegistrar) ...[
          AppSpace.gapSm,
          ClCallout(
            icon: Icons.info_outline_rounded,
            text: _t('السكاشن وطلابها من تسجيل المؤسسة، وتُعدَّل هناك.', "Sections and their students come from the organization's registration and are edited there."),
          ),
        ],
        if (s.groups.isNotEmpty && s.students.any((x) => x.groupNo == null)) ...[
          AppSpace.gapSm,
          ClCallout(
            icon: Icons.person_search_outlined,
            accent: AppAccent.sun,
            text: countText(s.students.where((x) => x.groupNo == null).length,
                ar1: 'طالب واحد بلا سكشن', ar2: 'طالبين بلا سكشن', arFew: '{n} طلاب بلا سكشن', arMany: '{n} طالب بلا سكشن',
                en1: '1 student without a section', en: '{n} students without a section'),
            action: editable
                ? AppButton.secondary(key: const ValueKey('sections.assign'), size: AppButtonSize.sm, label: _t('توزيعهم', 'Assign them'), onPressed: _manage)
                : null,
          ),
        ],
      ]);
    }
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClHead(title: _t('السكاشن', 'Sections'), trailing: Icon(Icons.groups_outlined, size: AppIconSize.lg, color: c.textDark)),
        AppSpace.gapSm,
        ...body,
      ]),
    );
  }

  Widget _modes(BuildContext context, CourseSections s, bool editable) {
    final locked = _busy || !editable;
    final picks = ClOptionCard(
      title: _t('يختار الطالب مرة واحدة', 'Students pick once'),
      subtitle: _t('ولا يستطيع التغيير بعدها', 'And cannot change it afterwards'),
      selected: s.studentPicks,
      onTap: locked || s.studentPicks ? null : () => _act(() => widget.api.setMode('student_picks_once'), _t('تم الحفظ', 'Saved')),
    );
    final assigns = ClOptionCard(
      title: _t('أنا أوزّعهم', 'I assign them'),
      subtitle: _t('تحدد سكشن كل طالب بنفسك', 'You place each student yourself'),
      selected: !s.studentPicks,
      onTap: locked || !s.studentPicks ? null : () => _act(() => widget.api.setMode('teacher_assigns'), _t('تم الحفظ', 'Saved')),
    );
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 400) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [picks, AppSpace.gapXs, assigns]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: picks), AppSpace.gapSm, Expanded(child: assigns)]);
    });
  }

  Widget _group(BuildContext context, int i, CourseSectionGroup g, bool ar) {
    final c = context.colors;
    final label = g.labelFor(ar);
    final words = label.trim().split(RegExp(r'\s+'));
    // "السكشن أ" → "أ"; one word → its first letter after the article
    final key = words.length > 1 ? words.last.characters.first : label.replaceFirst(RegExp('^ال'), '').characters.firstOrNull ?? '';
    final tones = <KitTone?>[null, c.kit.accent(AppAccent.pink), c.kit.accent(AppAccent.sky), c.kit.accent(AppAccent.mint)];
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.nav), border: Border.all(color: c.kit.line, width: AppBorder.strong)),
      child: Row(children: [
        ClLead(letter: key, tone: tones[i % tones.length]),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
            Text(
              [
                if (g.students != null)
                  countText(g.students!, ar0: 'ما فيه طلاب للحين', ar1: 'طالب واحد', ar2: 'طالبين', arFew: '{n} طلاب', arMany: '{n} طالب', en0: 'No students yet', en1: '1 student', en: '{n} students'),
                if (g.ta != null) g.ta!.name,
              ].join(_t('، ', ', ')),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(color: c.textLight),
            ),
          ]),
        ),
        AppSpace.gapXs,
        AppButton.secondary(key: ValueKey('sections.open.${g.groupNo}'), size: AppButtonSize.sm, label: _t('توزيع', 'Assign'), onPressed: _manage),
      ]),
    );
  }
}

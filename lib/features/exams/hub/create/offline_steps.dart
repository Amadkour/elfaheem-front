// The paper exam's steps, drawn (D-697): the four answer-sheet layouts as large cards with a small schematic of each, the
// three ways to a bubble form, Copies, the attributes as chips with their coverage and a live header preview, the
// custom attribute form, the paper design card and the review. Plain values only: the layout harness pumps each one
// (test/org/offline_flow_test.dart); what loads and saves lives in the wizard and attributes_step.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/paper/exam_setup_wizard.dart' show SetupChoiceTile;
import 'package:flutter_education_app/features/exams/hub/create/exam_create_logic.dart';
import '../tea_sections.dart';

const _gap = SizedBox(height: AppSpace.sm);

// ═══════════════════════════════════════ answer sheet ══════════════════════════════════════════════════════════

/// A drawing of the page a layout prints: the question line, its bubbles (one shaded per row) and the writing lines.
class LayoutSchematic extends StatelessWidget {
  const LayoutSchematic({super.key, required this.layout, this.active = true});
  final PaperLayout layout;
  final bool active;

  static const double _page = 150, _width = 96, _bar = 4;
  static const int _rows = 3, _choices = 4;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = active ? c.kit.ink : c.textLight;
    final line = c.kit.line;
    Widget bar(double f) => FractionallySizedBox(
          widthFactor: f,
          alignment: AlignmentDirectional.centerStart,
          child: Container(height: _bar, decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(_bar))),
        );
    Widget bubbles(int shaded) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (var i = 0; i < _choices; i++)
            Container(
              width: AppIconSize.md,
              height: AppIconSize.md,
              margin: const EdgeInsets.all(AppSpace.hair),
              decoration: BoxDecoration(shape: BoxShape.circle, color: i == shaded ? ink : null, border: Border.all(color: i == shaded ? ink : c.textLight, width: AppBorder.hairline)),
            ),
        ]);
    final lines = layout != PaperLayout.questionsOnly;
    return Container(
      height: _page,
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.chip), border: Border.all(color: line, width: AppBorder.strong)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: _width,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            bar(.6),
            AppSpace.gapXs,
            if (layout.usesBubble)
              for (var i = 0; i < _rows; i++) bubbles(i)
            else
              for (var i = 0; i < _rows; i++) ...[bar(i.isEven ? .85 : .7), AppSpace.gapXs],
            if (lines) ...[
              AppSpace.gapXs,
              for (final f in const [1.0, 1.0, .8]) ...[bar(f), AppSpace.gapXs],
            ],
          ]),
        ),
      ),
    );
  }
}

/// "Answer sheet": one large card per layout, the best fit marked, a layout that does not fit the questions greyed with
/// the reason.
class CreateLayoutBody extends StatelessWidget {
  const CreateLayoutBody({super.key, required this.options, required this.value, required this.recommended, required this.mix, required this.onPick, this.lastUsed});
  final List<LayoutOption> options;
  final PaperLayout? value;
  final PaperLayout recommended;
  final PaperLayout? lastUsed;
  final QuestionMix mix;
  final ValueChanged<PaperLayout> onPick;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(_mixText(mix), key: const ValueKey('create.layout.mix'), style: AppType.meta(context)),
      _gap,
      TeaGrid(columns: 4, min: 130, children: [
        for (final o in options)
          TeaOption(
            key: ValueKey('create.layout.${paperLayoutKey(o.layout)}'),
            top: ExcludeSemantics(child: LayoutSchematic(layout: o.layout, active: o.available)),
            title: _cardTitle(o.layout),
            hint: o.available ? _cardHint(o.layout) : o.why,
            selected: value == o.layout,
            badge: !o.available
                ? null
                : o.layout == recommended
                    ? TeaTag(t('الأنسب', 'Best fit'), tone: kit.ok)
                    : (o.layout == lastUsed ? TeaTag(t('آخر اختيار', 'Last used'), tone: kit.primaryTone) : null),
            onTap: o.available ? () => onPick(o.layout) : null,
          ),
      ]),
      _gap,
      TeaNote(
        text: t('ورقة التظليل تُصحَّح من صور الهاتف أو الماسح. الأسئلة المقالية تُقترح لها درجة وأنت تعتمدها.',
            'A bubble sheet is marked from phone photos or a scanner. Written answers get a suggested mark for you to approve.'),
      ),
    ]);
  }

  static String _cardTitle(PaperLayout l) => switch (l) {
        PaperLayout.allInPaper => t('ورقة الأسئلة نفسها', 'The question paper'),
        PaperLayout.bubbleMcq => t('تظليل الاختيار', 'Bubbles: choice'),
        PaperLayout.bubbleObjective => t('تظليل الاختيار والصح والخطأ', 'Bubbles: choice, true / false'),
        PaperLayout.questionsOnly => t('الأسئلة فقط', 'Questions only'),
      };

  static String _cardHint(PaperLayout l) => switch (l) {
        PaperLayout.allInPaper => t('يجيب بجانب السؤال', 'Answered beside each question'),
        PaperLayout.bubbleMcq => t('والباقي في ورقة الأسئلة', 'The rest in the question paper'),
        PaperLayout.bubbleObjective => t('والمقالي في ورقة الأسئلة', 'Written answers in the paper'),
        PaperLayout.questionsOnly => t('بلا أماكن للإجابة', 'No answer room'),
      };

  static String _mixText(QuestionMix m) {
    if (m.isFile) return t('ملف امتحان مرفوع', 'An uploaded exam file');
    final parts = [
      if (m.mcq > 0) t('${m.mcq} اختيار من متعدد', '${m.mcq} multiple choice'),
      if (m.trueFalse > 0) t('${m.trueFalse} صح وخطأ', '${m.trueFalse} true / false'),
      if (m.written > 0) t('${m.written} كتابي', '${m.written} written'),
    ];
    return parts.isEmpty ? t('لا أسئلة بعد', 'No questions yet') : appDigits(t('أسئلتك: ${parts.join('، ')}', 'Your questions: ${parts.join(', ')}'));
  }
}

// ═══════════════════════════════════════ bubble form ═══════════════════════════════════════════════════════════

/// The two ways to a bubble form other than a ready one: a photo of an example sheet (D-340 / D-500), or a new layout
/// learned from an upload. Above the ready sheets.
class CreateBubbleWays extends StatelessWidget {
  const CreateBubbleWays({super.key, required this.onImport, required this.onDesign});
  final VoidCallback? onImport, onDesign;

  @override
  Widget build(BuildContext context) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        if (onImport != null)
          TeaPill(key: const ValueKey('create.bubble.import'), icon: Icons.photo_camera_outlined, label: t('استورد ورقة نموذجية', 'Import an example sheet'), onTap: onImport!),
        if (onDesign != null)
          TeaPill(key: const ValueKey('create.bubble.design'), icon: Icons.draw_outlined, label: t('صمّم ورقة جديدة', 'Design a new sheet'), onTap: onDesign!),
      ]);
}

// ═══════════════════════════════════════ copies ════════════════════════════════════════════════════════════════

/// One generic copy (with the versions under it) or one copy per student, and under them, plainly, what each copy holds
/// (D-716).
class CreateCopiesBody extends StatelessWidget {
  const CreateCopiesBody({
    super.key,
    required this.copies,
    required this.hasCourse,
    required this.personalAllowed,
    required this.onCopies,
    this.whyNotPersonal,
    this.lastUsed,
    this.versions,
    this.parts = const [],
  });
  final SheetCopies copies;
  final bool hasCourse, personalAllowed;
  final String? whyNotPersonal;
  final SheetCopies? lastUsed;
  final ValueChanged<SheetCopies> onCopies;

  /// What one copy of the chosen kind holds ([copyPartsOf]); empty = not said.
  final List<CopyPart> parts;

  /// The versions panel, under the generic choice while it is chosen.
  final Widget? versions;

  @override
  Widget build(BuildContext context) {
    Widget tile(SheetCopies v) {
      final off = v == SheetCopies.personal && !personalAllowed;
      return Opacity(
        opacity: off ? .6 : 1,
        child: SetupChoiceTile(
          key: ValueKey('create.copies.${sheetCopiesKey(v)}'),
          icon: v == SheetCopies.personal ? Icons.badge_outlined : Icons.copy_all_rounded,
          title: v == SheetCopies.personal ? t('نسخة لكل طالب', 'One copy per student') : t('نسخة عامة واحدة', 'One generic copy'),
          subtitle: off
              ? whyNotPersonal
              : (v == SheetCopies.personal
                  ? (hasCourse
                      ? t('باسم كل طالب وبياناته من طلاب المقرر، فتُطابق كل ورقة وحدها', 'Named for each student from the course, so each paper matches by itself')
                      : t('ترفع قائمة طلابك (Excel أو CSV) وتختار أعمدتها التي تُطبع على كل نسخة', 'Upload your student list (Excel or CSV) and pick the columns printed on each copy'))
                  : t('تُطبع بعدد الحاضرين، ويكتب الطالب اسمه ورقمه', 'Printed for those attending; students write their name and number')),
          selected: copies == v,
          badge: v == lastUsed && !off ? TeaBadge(t('آخر اختيار', 'Last used'), color: AppAreaScope.of(context).ink) : null,
          onTap: off ? null : () => onCopies(v),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      tile(SheetCopies.personal),
      _gap,
      tile(SheetCopies.generic),
      if (copies == SheetCopies.generic && versions != null) ...[const SizedBox(height: AppSpace.xs), versions!],
      if (parts.isNotEmpty) ...[const SizedBox(height: AppSpace.md), CreateCopyParts(parts: parts, personal: copies == SheetCopies.personal, fromFile: !hasCourse)],
    ]);
  }
}

/// "What each student gets": the parts of one copy, each with what it says about the student, and for a list without a
/// course the next two steps.
class CreateCopyParts extends StatelessWidget {
  const CreateCopyParts({super.key, required this.parts, required this.personal, this.fromFile = false});
  final List<CopyPart> parts;
  final bool personal;

  /// The students come from an uploaded list (no course).
  final bool fromFile;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TeaBox(
      key: const ValueKey('create.copies.parts'),
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(personal ? t('ما يأخذه كل طالب', 'What each student gets') : t('ما تحويه كل نسخة', 'What each copy holds'),
            style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
        for (final part in parts) ...[
          const SizedBox(height: AppSpace.sm),
          Row(key: ValueKey('create.copies.part.${part.kind.name}'), crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(
              part.printedByUs ? (part.named ? Icons.badge_outlined : Icons.description_outlined) : Icons.do_not_disturb_on_outlined,
              size: AppIconSize.md,
              color: part.printedByUs ? AppAreaScope.of(context).ink : c.textMedium,
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(copyPartLabel(part.kind), style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                const SizedBox(height: AppSpace.xxs),
                Text(copyPartNote(part), style: AppType.meta(context)),
              ]),
            ),
          ]),
        ],
        if (personal && fromFile) ...[
          const SizedBox(height: AppSpace.md),
          TeaBanner(
            key: const ValueKey('create.copies.next'),
            icon: Icons.upload_file_rounded,
            text: t('التالي: ارفع قائمة طلابك (Excel أو CSV)، ثم اختر أعمدتها التي تُطبع في رأس كل ورقة، ويمكنك إضافة صفة جديدة.',
                'Next: upload your student list (Excel or CSV), then pick which of its columns print in each paper\'s header; you can add a new one too.'),
          ),
        ],
      ]),
    );
  }
}

// ═══════════════════════════════════════ attributes ════════════════════════════════════════════════════════════

/// One attribute a copy can carry: its label, its coverage (unknown when [total] is 0) and a sample value.
class AttributeItem {
  const AttributeItem({required this.id, required this.label, this.filled = 0, this.total = 0, this.sample = '', this.fixed = false});
  final String id;
  final String label;
  final int filled, total;

  /// The first student's value, as it will print (masked sources show their shape).
  final String sample;

  /// Always printed (the name): cannot be taken off.
  final bool fixed;

  bool get complete => total > 0 && filled >= total;
}

/// The attributes step: the chosen attributes in their printed order (drag to reorder, tap to take off), every other one
/// to add, the coverage on each, "+ Custom attribute", and one student's header as it will print.
class CreateAttributesBody extends StatelessWidget {
  const CreateAttributesBody({
    super.key,
    required this.chosen,
    required this.available,
    required this.onToggle,
    required this.onReorder,
    required this.onCustom,
    this.studentName = '',
    this.max,
    this.saving = false,
    this.note,
  });

  final List<AttributeItem> chosen;
  final List<AttributeItem> available;
  final ValueChanged<AttributeItem> onToggle;
  final void Function(int from, int to) onReorder;
  final VoidCallback? onCustom;
  final String studentName;

  /// At most this many on a copy (null = no limit).
  final int? max;
  final bool saving;

  /// A line under the title (e.g. where the values come from).
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final full = max != null && chosen.length >= max!;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (note != null) ...[Text(note!, style: AppType.meta(context)), _gap],
      Text(t('على كل نسخة، بهذا الترتيب', 'On each copy, in this order'), style: AppType.section(context)),
      const SizedBox(height: AppSpace.xxs),
      Text(t('اسحب لتغيير الترتيب، واضغط لإزالة', 'Drag to reorder, tap to remove'), style: AppType.meta(context)),
      const SizedBox(height: AppSpace.xs),
      ReorderableListView(
        key: const ValueKey('create.attr.chosen'),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        onReorderItem: (a, b) => onReorder(a, b),
        children: [
          for (var i = 0; i < chosen.length; i++)
            Padding(
              key: ValueKey('create.attr.on.${chosen[i].id}'),
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: _AttributeRow(item: chosen[i], index: i, onRemove: chosen[i].fixed ? null : () => onToggle(chosen[i])),
            ),
        ],
      ),
      if (chosen.isEmpty) Text(t('لا شيء غير الاسم', 'Nothing but the name'), style: AppType.meta(context)),
      const SizedBox(height: AppSpace.md),
      Text(t('أضف إلى النسخة', 'Add to the copy'), style: AppType.section(context)),
      const SizedBox(height: AppSpace.xs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final a in available)
          _AttributeChip(key: ValueKey('create.attr.off.${a.id}'), item: a, onTap: full ? null : () => onToggle(a)),
        if (onCustom != null)
          TeaPill(key: const ValueKey('create.attr.custom'), icon: Icons.add_rounded, label: t('بيان مخصص', 'Custom attribute'), onTap: onCustom!),
      ]),
      if (full) ...[
        const SizedBox(height: AppSpace.xs),
        Text(teaDigits(t('وصلت إلى الحد الأقصى ($max). أزل بيانًا لتضيف غيره.', 'That is the most a copy holds ($max). Remove one to add another.')), style: AppType.meta(context).copyWith(color: c.warning)),
      ],
      const SizedBox(height: AppSpace.md),
      AttributeHeaderPreview(name: studentName, lines: [for (final a in chosen) if (!a.fixed) (a.label, a.sample)], saving: saving),
    ]);
  }
}

class _AttributeRow extends StatelessWidget {
  const _AttributeRow({required this.item, required this.index, required this.onRemove});
  final AttributeItem item;
  final int index;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cov = attributeCoverageText(item.filled, item.total);
    return Container(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      padding: const EdgeInsetsDirectional.only(start: AppSpace.xxs, end: AppSpace.xxs),
      decoration: BoxDecoration(color: AppAreaScope.of(context).tint, borderRadius: AppRadius.controlAll, border: Border.all(color: AppAreaScope.of(context).ink.withValues(alpha: .4))),
      child: Row(children: [
        ReorderableDragStartListener(
          index: index,
          child: Tooltip(
            message: t('اسحب لتغيير الترتيب', 'Drag to reorder'),
            child: SizedBox(width: AppTouch.min, height: AppTouch.min, child: Icon(Icons.drag_indicator_rounded, color: c.textLight, size: AppIconSize.md)),
          ),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(item.label, style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: c.textDark), maxLines: 2, overflow: TextOverflow.ellipsis),
            if (cov.isNotEmpty) Text(cov, style: AppType.meta(context).copyWith(color: item.complete ? c.success : c.warning)),
          ]),
        ),
        if (onRemove != null)
          IconButton(tooltip: t('إزالة', 'Remove'), onPressed: onRemove, icon: Icon(Icons.close_rounded, size: AppIconSize.md, color: c.textLight))
        else
          Padding(padding: const EdgeInsets.all(AppSpace.sm), child: Icon(Icons.lock_outline_rounded, size: AppIconSize.sm, color: c.textLight)),
      ]),
    );
  }
}

class _AttributeChip extends StatelessWidget {
  const _AttributeChip({super.key, required this.item, required this.onTap});
  final AttributeItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cov = attributeCoverageText(item.filled, item.total);
    return Semantics(
      button: true,
      label: cov.isEmpty ? item.label : '${item.label}, $cov',
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.chipAll, side: BorderSide(color: c.divider)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
              child: ExcludeSemantics(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.add_rounded, size: AppIconSize.sm, color: onTap == null ? c.textLight : AppAreaScope.of(context).ink),
                    const SizedBox(width: AppSpace.xxs),
                    Flexible(child: Text(item.label, style: AppType.label(context).copyWith(color: c.textDark), overflow: TextOverflow.ellipsis)),
                  ]),
                  if (cov.isNotEmpty) Text(cov, style: AppType.meta(context)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One student's copy header as it will print: the name, then each attribute with its value.
class AttributeHeaderPreview extends StatelessWidget {
  const AttributeHeaderPreview({super.key, required this.name, required this.lines, this.saving = false});
  final String name;
  final List<(String, String)> lines;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xxs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Flexible(child: Text(teaDigits('$label:'), style: AppType.meta(context).copyWith(color: c.textLight))),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              flex: 2,
              child: Text(value.isEmpty ? '…………' : value, style: AppType.label(context).copyWith(color: c.textDark), overflow: TextOverflow.ellipsis),
            ),
          ]),
        );
    return TeaBox(
      key: const ValueKey('create.attr.preview'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.visibility_outlined, size: AppIconSize.sm, color: c.textLight),
          const SizedBox(width: AppSpace.xxs),
          Expanded(child: Text(t('معاينة رأس نسخة طالب', 'Preview of one student\'s header'), style: AppType.meta(context))),
          if (saving) Text(t('يُحفظ ...', 'Saving ...'), style: AppType.meta(context)),
        ]),
        const SizedBox(height: AppSpace.xs),
        row(t('الاسم', 'Name'), name),
        for (final (l, v) in lines) row(l, v),
      ]),
    );
  }
}

/// How a custom attribute gets its values.
enum CustomAttributeWay { typed, fileColumn, upload }

/// The answer of the custom attribute form.
typedef CustomAttribute = ({String labelAr, String labelEn, CustomAttributeWay way});

/// "+ Custom attribute": its name in Arabic and English, and where the values come from. [ways]: the ones on offer
/// (a column of the student list only for an exam whose students came from a file).
class CustomAttributeForm extends StatefulWidget {
  const CustomAttributeForm({super.key, required this.onDone, this.ways = const [CustomAttributeWay.typed, CustomAttributeWay.upload]});
  final ValueChanged<CustomAttribute> onDone;
  final List<CustomAttributeWay> ways;

  @override
  State<CustomAttributeForm> createState() => _CustomAttributeFormState();
}

class _CustomAttributeFormState extends State<CustomAttributeForm> {
  final _ar = TextEditingController();
  final _en = TextEditingController();
  late CustomAttributeWay _way = widget.ways.first;
  bool _tried = false;

  @override
  void dispose() {
    _ar.dispose();
    _en.dispose();
    super.dispose();
  }

  void _done() {
    final ar = _ar.text.trim(), en = _en.text.trim();
    if (ar.isEmpty && en.isEmpty) return setState(() => _tried = true);
    widget.onDone((labelAr: ar.isEmpty ? en : ar, labelEn: en.isEmpty ? ar : en, way: _way));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    String label(CustomAttributeWay w) => switch (w) {
          CustomAttributeWay.typed => t('أكتب القيم', 'Type the values'),
          CustomAttributeWay.fileColumn => t('من عمود في قائمة الطلاب', 'From a column of the student list'),
          CustomAttributeWay.upload => t('من ملف Excel أو CSV', 'From an Excel or CSV file'),
        };
    IconData icon(CustomAttributeWay w) => switch (w) {
          CustomAttributeWay.typed => Icons.keyboard_outlined,
          CustomAttributeWay.fileColumn => Icons.view_column_outlined,
          CustomAttributeWay.upload => Icons.upload_file_rounded,
        };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppField(key: const ValueKey('create.attr.new.ar'), controller: _ar, label: t('الاسم بالعربية', 'Name in Arabic'), hint: t('مثال: رقم المقعد', 'e.g. رقم المقعد')),
      const SizedBox(height: AppSpace.xs),
      AppField(key: const ValueKey('create.attr.new.en'), controller: _en, label: t('الاسم بالإنجليزية', 'Name in English'), hint: t('مثال: Seat number', 'e.g. Seat number')),
      if (_tried) ...[
        const SizedBox(height: AppSpace.xxs),
        Text(t('اكتب اسمًا واحدًا على الأقل', 'Write at least one name'), style: AppType.meta(context).copyWith(color: c.danger)),
      ],
      const SizedBox(height: AppSpace.md),
      Text(t('من أين تأتي القيم؟', 'Where do the values come from?'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w600)),
      const SizedBox(height: AppSpace.xs),
      for (final w in widget.ways) ...[
        SetupChoiceTile(key: ValueKey('create.attr.way.${w.name}'), icon: icon(w), title: label(w), selected: _way == w, onTap: () => setState(() => _way = w)),
        const SizedBox(height: AppSpace.xs),
      ],
      const SizedBox(height: AppSpace.xs),
      AppButton.primary(key: const ValueKey('create.attr.new.done'), label: t('أضف البيان', 'Add the attribute'), onPressed: _done, expand: true),
    ]);
  }
}

// ═══════════════════════════════════════ paper design ══════════════════════════════════════════════════════════

/// The paper design step: what the header will carry, and the one button into the design engine.
class CreatePaperDesignBody extends StatelessWidget {
  const CreatePaperDesignBody({super.key, required this.designed, required this.attributes, required this.onDesign, this.busy = false});
  final bool designed;

  /// The labels the header prints, in order (the name first).
  final List<String> attributes;
  final VoidCallback? onDesign;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TeaBox(
        key: const ValueKey('create.design.card'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(designed ? Icons.check_circle_rounded : Icons.design_services_outlined, color: designed ? c.success : AppAreaScope.of(context).ink, size: AppIconSize.lg),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(designed ? t('صمّمت ورقة هذا الاختبار', 'This exam\'s paper is designed') : t('التصميم الافتراضي', 'The default design'),
                  style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
            ),
          ]),
          const SizedBox(height: AppSpace.xs),
          Text(
              designed
                  ? t('يمكنك تعديله الآن أو لاحقًا من صفحة الطباعة', 'You can change it now, or later from the printing page')
                  : t('الشعار والرأس وترتيب بيانات الطالب. يمكنك المتابعة بالتصميم الافتراضي', 'The logo, the header and where the student details go. You can continue with the default'),
              style: AppType.meta(context)),
          if (attributes.isNotEmpty) ...[
            const SizedBox(height: AppSpace.sm),
            Text(t('في رأس كل نسخة', 'In each copy\'s header'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpace.xxs),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [for (final a in attributes) TeaBadge(a, color: AppAreaScope.of(context).ink)]),
          ],
          const SizedBox(height: AppSpace.md),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.secondary(
              key: const ValueKey('create.design.open'),
              label: designed ? t('عدّل التصميم', 'Edit the design') : t('صمّم الورقة', 'Design the paper'),
              icon: Icons.brush_outlined,
              busy: busy,
              onPressed: onDesign,
            ),
          ),
        ]),
      ),
    ]);
  }
}

// ═══════════════════════════════════════ review ════════════════════════════════════════════════════════════════

/// One line of the review: the step it belongs to, so a tap goes back there.
typedef ReviewLine = ({CreateStep step, String label, String value});

class CreateReviewBody extends StatelessWidget {
  const CreateReviewBody({super.key, required this.lines, required this.onEdit, this.notes = const []});
  final List<ReviewLine> lines;
  final ValueChanged<CreateStep>? onEdit;

  /// What still deserves a look (e.g. students missing a value).
  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TeaBox(
        key: const ValueKey('create.review'),
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) Divider(height: AppBorder.hairline, color: c.divider),
            InkWell(
              key: ValueKey('create.review.${lines[i].step.name}'),
              onTap: onEdit == null ? null : () => onEdit!(lines[i].step),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(lines[i].label, style: AppType.meta(context)),
                        Text(lines[i].value, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                    if (onEdit != null) Icon(Icons.edit_outlined, size: AppIconSize.sm, color: c.textLight),
                  ]),
                ),
              ),
            ),
          ],
        ]),
      ),
      for (final n in notes) ...[const SizedBox(height: AppSpace.sm), TeaBanner(icon: Icons.info_outline_rounded, color: c.warning, text: n)],
    ]);
  }
}

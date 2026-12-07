// lib/features/courses/roadmap/roadmap_editor.dart
//
// The teacher's path editor (D-120): a sheet ("Edit path") or, on the course page's Path tab, the card itself
// ([RoadmapEditorSheet.inline], Tea1Class.dc.html?screen=path): next courses (add · reorder by dragging or from each row's ⋮ menu /
// the screen reader's actions — Move up · Move down, so a keyboard or a screen reader can too · remove), this course's
// prerequisites, its level and its topic words — ONE save (PUT /api/v1/roadmap/courses/{id}). The edit itself is
// the pure RoadmapDraft (roadmap_api.dart); [RoadmapEditorForm] draws it from plain values for the layout test.
library;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart';

/// Opens the editor for [roadmap]; returns the saved roadmap, null when closed without saving.
Future<Roadmap?> showRoadmapEditor(BuildContext context, {required int courseId, required Roadmap roadmap, RoadmapApi api = const RoadmapApi()}) =>
    showAppSheet<Roadmap>(context, mode: AppSheetMode.side, (_) => RoadmapEditorSheet(courseId: courseId, roadmap: roadmap, api: api));

class RoadmapEditorSheet extends StatefulWidget {
  const RoadmapEditorSheet({
    super.key,
    required this.courseId,
    required this.roadmap,
    required this.api,
    this.inline = false,
    this.onShare,
    this.onSaved,
  });

  /// The Path tab's own card: the save button in its head, no sheet to close ([onSaved] gets the saved path).
  final bool inline;
  final VoidCallback? onShare;
  final ValueChanged<Roadmap>? onSaved;

  final int courseId;
  final Roadmap roadmap;
  final RoadmapApi api;

  @override
  State<RoadmapEditorSheet> createState() => _RoadmapEditorSheetState();
}

class _RoadmapEditorSheetState extends State<RoadmapEditorSheet> {
  List<RmCourse>? _candidates;
  RoadmapDraft? _draft;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final list = await widget.api.candidates(widget.courseId);
      if (!mounted) return;
      setState(() {
        _candidates = list;
        _draft = RoadmapDraft.of(widget.roadmap, list);
      });
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    }
  }

  Future<void> _pick({required bool prereq}) async {
    final d = _draft!;
    final picked = await showAppSheet<RmCourse>(
      context,
      (_) => _CoursePicker(
        title: prereq ? t('إضافة متطلب', 'Add a requirement') : t('إضافة دورة بعدها', 'Add a course after it'),
        courses: d.available(_candidates ?? const []),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => prereq ? d.addPrereq(picked) : d.addNext(picked));
  }

  Future<void> _save() async {
    final d = _draft;
    if (d == null || _saving) return;
    setState(() => _saving = true);
    try {
      final saved = await widget.api.save(widget.courseId, d);
      if (!mounted) return;
      showAppNotice(t('تم حفظ المسار', 'Path saved'));
      if (widget.inline) {
        setState(() {
          _saving = false;
          _draft = RoadmapDraft.of(saved, _candidates ?? const []);
        });
        widget.onSaved?.call(saved);
        return;
      }
      Navigator.of(context).pop(saved);
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  Widget _inline(BuildContext context, RoadmapDraft? d) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClHead(
            title: t('مسار التعلّم', 'Learning path'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (widget.onShare != null)
                AppIconButton(
                  key: const ValueKey('roadmap.share'),
                  tooltip: t('مشاركة المسار', 'Share the path'),
                  onPressed: widget.onShare,
                  icon: Icons.ios_share_rounded,
                ),
              if (widget.onShare != null) const SizedBox(width: AppSpace.xs),
              AppButton.primary(
                key: const ValueKey('roadmap.save'),
                label: t('حفظ المسار', 'Save the path'),
                icon: Icons.check_rounded,
                size: AppButtonSize.sm,
                busy: _saving,
                onPressed: d == null || _saving ? null : _save,
              ),
            ]),
          ),
          AppSpace.gapXs,
          if (d != null)
            RoadmapEditorForm(
              inline: true,
              draft: d,
              canAdd: d.available(_candidates ?? const []).isNotEmpty,
              course: widget.roadmap.course,
              onAddNext: () => _pick(prereq: false),
              onAddPrereq: () => _pick(prereq: true),
              onChanged: () => setState(() {}),
            )
          else if (_error != null)
            AppEmpty(icon: Icons.cloud_off_rounded, title: _error!, actionLabel: t('إعادة المحاولة', 'Retry'), onAction: _load)
          else
            const SizedBox(height: 320, child: AppListSkeleton(items: 4)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final d = _draft;
    if (widget.inline) return _inline(context, d);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSheetHeader(t('مسار التعلّم', 'Learning path')),
        Flexible(
          child: d != null
              ? RoadmapEditorForm(
                  draft: d,
                  canAdd: d.available(_candidates ?? const []).isNotEmpty,
                  course: widget.roadmap.course,
                  onAddNext: () => _pick(prereq: false),
                  onAddPrereq: () => _pick(prereq: true),
                  onChanged: () => setState(() {}),
                )
              : _error != null
              ? AppEmpty(icon: Icons.cloud_off_rounded, title: _error!, actionLabel: t('إعادة المحاولة', 'Retry'), onAction: _load)
              : const Padding(padding: EdgeInsets.all(16), child: AppListSkeleton(items: 4)),
        ),
        if (d != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: AppPrimaryButton(label: t('حفظ المسار', 'Save the path'), icon: Icons.check_rounded, busy: _saving, onPressed: _save),
          ),
      ],
    );
  }
}

/// The editor's body (plain values: the draft and callbacks).
class RoadmapEditorForm extends StatefulWidget {
  const RoadmapEditorForm({
    super.key,
    required this.draft,
    required this.onAddNext,
    required this.onAddPrereq,
    required this.onChanged,
    this.canAdd = true,
    this.course,
    this.inline = false,
  });

  /// In the page's own scroll (no list, no side padding).
  final bool inline;
  final RoadmapDraft draft;
  final VoidCallback onAddNext, onAddPrereq, onChanged;
  final bool canAdd;

  /// This course: drawn between what comes before and after it (null: left out).
  final RmCourse? course;

  @override
  State<RoadmapEditorForm> createState() => _RoadmapEditorFormState();
}

class _RoadmapEditorFormState extends State<RoadmapEditorForm> {
  Widget _nextColumn(BuildContext context) {
    final d = widget.draft;
    final full = d.next.length >= RoadmapDraft.maxCourses;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Label(t('الدورات بعدها', 'Courses after it')),
      if (d.next.isEmpty)
        _Hint(t('لا دورات بعدها بعد', 'No courses after it yet'))
      else
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorderItem: (a, b) {
            d.moveNext(a, b);
            widget.onChanged();
          },
          children: [
            for (var i = 0; i < d.next.length; i++)
              _CourseRow(
                key: ValueKey('next-${d.next[i].id}'),
                index: i,
                course: d.next[i],
                accent: i.isEven ? AppAccent.pink : AppAccent.mint,
                number: i + 1,
                draggable: d.next.length > 1,
                onMoveUp: i > 0
                    ? () {
                        d.moveNext(i, i - 1);
                        widget.onChanged();
                      }
                    : null,
                onMoveDown: i < d.next.length - 1
                    ? () {
                        d.moveNext(i, i + 1);
                        widget.onChanged();
                      }
                    : null,
                onRemove: () {
                  d.next.removeAt(i);
                  widget.onChanged();
                },
              ),
          ],
        ),
      ClDashedButton(
        label: t('إضافة دورة بعدها', 'Add a course after it'),
        onTap: widget.canAdd && !full ? widget.onAddNext : null,
      ),
    ]);
  }

  Widget _prereqColumn(BuildContext context) {
    final d = widget.draft;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Label(t('المتطلبات قبلها', 'Requirements before it')),
      for (var i = 0; i < d.prereqs.length; i++)
        _CourseRow(
          key: ValueKey('pre-${d.prereqs[i].id}'),
          course: d.prereqs[i],
          accent: i.isEven ? AppAccent.sky : AppAccent.grape,
          onRemove: () {
            d.prereqs.removeAt(i);
            widget.onChanged();
          },
        ),
      if (d.prereqs.isEmpty) _Hint(t('بدون متطلبات', 'None')),
      ClDashedButton(
        label: t('إضافة متطلب', 'Add a requirement'),
        onTap: widget.canAdd && d.prereqs.length < RoadmapDraft.maxCourses ? widget.onAddPrereq : null,
      ),
    ]);
  }

  /// This course, between what comes before and after it.
  Widget _centerNode(BuildContext context) {
    final c = context.colors;
    final course = widget.course;
    if (course == null) return const SizedBox.shrink();
    final ink = c.onHero;
    final set = AppAreaScope.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.lg),
      decoration: BoxDecoration(
        gradient: clRoleGradient(context),
        borderRadius: BorderRadius.circular(AppRadius.cardWide),
        boxShadow: [BoxShadow(color: set.btnA.withValues(alpha: .35), blurRadius: AppSpace.xl, offset: const Offset(0, AppSpace.sm), spreadRadius: -AppSpace.sm)],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.fact_check_outlined, size: AppIconSize.xl, color: ink),
        AppSpace.gapXs,
        Text(course.name, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: ink)),
        Text(t('هذه الدورة', 'This course'), textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: ink.withValues(alpha: 0.85))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    final children = [
        Text(
            t('حدّد ما ينبغي أن يُنهيه الطالب قبل هذه الدورة، وما ننصحه به بعدها. يظهر المسار في صفحة الدورة ونقترحه على الطالب عندما ينتهي.',
                'Set what a student should finish before this course and what we suggest after it. The path shows on the course page and is suggested when the student finishes.'),
            style: AppType.body(context).copyWith(color: context.colors.textMedium)),
        AppSpace.gapMd,
        LayoutBuilder(builder: (context, box) {
          if (box.maxWidth < 720) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _prereqColumn(context),
              if (widget.course != null) ...[const _PathArrow(vertical: true), _centerNode(context), const _PathArrow(vertical: true)] else AppSpace.gapMd,
              _nextColumn(context),
            ]);
          }
          return Row(children: [
            Expanded(flex: 10, child: _prereqColumn(context)),
            if (widget.course != null) ...[
              const _PathArrow(),
              Expanded(flex: 11, child: _centerNode(context)),
              const _PathArrow(),
            ] else
              AppSpace.gapMd,
            Expanded(flex: 10, child: _nextColumn(context)),
          ]);
        }),
        AppSpace.gapMd,
        ClCallout(
          icon: Icons.info_outline_rounded,
          text: t('المسار متاح لدوراتك الشخصية، ولا تمنع المتطلبات الاشتراك. ويصل اقتراح «الخطوة التالية» إلى من أتمّ ٨٠٪ من الدورة.',
              'The path works for your personal courses, and requirements never block enrolling. Students who finish 80% get the "next step" suggestion.'),
        ),
        AppSpace.gapMd,
        _Head(title: t('المستوى', 'Level')),
        RoadmapLevelChips(
          value: d.level,
          onChanged: (l) {
            d.level = l;
            widget.onChanged();
          },
        ),
        AppSpace.gapMd,
        _Head(
          title: t('كلمات مفتاحية', 'Topic words'),
          subtitle: t('حتى ${appNumber(RoadmapDraft.maxTags)} كلمات تساعد على اقتراح دورتك لمن يهتم بها.', 'Up to ${RoadmapDraft.maxTags} words that help suggest your course to the right students.'),
        ),
        RoadmapTagsInput(
          tags: d.tags,
          onAdd: (s) {
            final added = d.addTag(s);
            if (added) widget.onChanged();
            return added;
          },
          onRemove: (tag) {
            d.tags.remove(tag);
            widget.onChanged();
          },
        ),
    ];
    if (widget.inline) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.xs),
      children: children,
    );
  }
}

/// The dashed way between two stops of the path; on a wide row it points to the next one.
class _PathArrow extends StatelessWidget {
  const _PathArrow({this.vertical = false});

  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    final color = Color.lerp(set.tint, set.mark, .35)!;
    final line = CustomPaint(painter: _ArrowPainter(color: color, vertical: vertical, rtl: Directionality.of(context) == TextDirection.rtl));
    return vertical
        ? Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.xs), child: SizedBox(height: AppSpace.lg + AppSpace.xxs, child: line))
        : SizedBox(width: AppSpace.xxl + AppSpace.sm, height: AppSpace.md, child: line);
  }
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter({required this.color, required this.vertical, required this.rtl});

  final Color color;
  final bool vertical, rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppBorder.focus;
    const dash = AppSpace.xs, step = AppSpace.xs + AppSpace.xxs;
    if (vertical) {
      final x = size.width / 2;
      for (var y = 0.0; y < size.height; y += step) {
        canvas.drawLine(Offset(x, y), Offset(x, (y + dash).clamp(0, size.height)), p);
      }
      return;
    }
    final y = size.height / 2;
    const head = AppSpace.xs;
    for (var x = head; x < size.width; x += step) {
      final a = rtl ? x : size.width - x, b = rtl ? (x + dash).clamp(0.0, size.width) : (size.width - x - dash).clamp(0.0, size.width);
      canvas.drawLine(Offset(a, y), Offset(b, y), p);
    }
    final tip = rtl ? 0.0 : size.width, back = rtl ? head : size.width - head;
    canvas.drawPath(
        Path()
          ..moveTo(tip, y)
          ..lineTo(back, y - head * .7)
          ..lineTo(back, y + head * .7)
          ..close(),
        p);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.color != color || old.vertical != vertical || old.rtl != rtl;
}

/// A column's small title.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: Text(text, style: AppType.label(context)));
}

/// No level · Beginner · Intermediate · Advanced (the editor and the course form).
class RoadmapLevelChips extends StatelessWidget {
  const RoadmapLevelChips({super.key, required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final l in <String?>[null, ...roadmapLevels])
        AppChoiceChip(label: roadmapLevelLabel(l), selected: value == l, onTap: () => onChanged(l)),
    ],
  );
}

/// The topic words: chips with a remove button + a field that adds one (Enter or +). [onAdd] answers whether the
/// word was taken (trimmed, unique, at most [RoadmapDraft.maxTags]).
class RoadmapTagsInput extends StatefulWidget {
  const RoadmapTagsInput({super.key, required this.tags, required this.onAdd, required this.onRemove});

  final List<String> tags;
  final bool Function(String) onAdd;
  final ValueChanged<String> onRemove;

  @override
  State<RoadmapTagsInput> createState() => _RoadmapTagsInputState();
}

class _RoadmapTagsInputState extends State<RoadmapTagsInput> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _add() {
    if (widget.onAdd(_ctrl.text)) _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.tags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in widget.tags)
                  InputChip(
                    label: Text(tag, style: AppType.label(context).copyWith(color: c.textDark)),
                    onDeleted: () => widget.onRemove(tag),
                    deleteButtonTooltipMessage: t('حذف', 'Remove'),
                  ),
              ],
            ),
          ),
        if (widget.tags.length < RoadmapDraft.maxTags)
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  maxLength: RoadmapDraft.tagLength,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _add(),
                  decoration: InputDecoration(hintText: t('مثال: بايثون', 'e.g. Python'), counterText: '', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(onPressed: _add, tooltip: t('إضافة', 'Add'), icon: const Icon(Icons.add_rounded)),
            ],
          ),
      ],
    );
  }
}

class _Head extends StatelessWidget {
  const _Head({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppType.section(context)),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!, style: AppType.meta(context)),
          ],
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(text, style: AppType.body(context)),
  );
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({
    super.key,
    required this.course,
    required this.accent,
    required this.onRemove,
    this.index,
    this.number,
    this.draggable = false,
    this.onMoveUp,
    this.onMoveDown,
  });

  final RmCourse course;
  /// The tone of its leading square.
  final AppAccent accent;

  /// A next course's place in the order (drawn in the square instead of the icon).
  final int? number;
  final VoidCallback onRemove;
  final int? index;
  final bool draggable;

  /// A next course: its ⋮ menu (and the screen reader's actions) move it; null = already first / last.
  final VoidCallback? onMoveUp, onMoveDown;

  bool get _ordered => index != null;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final draft = !course.isPublished;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(label: t('نقل لأعلى', 'Move up')): ?onMoveUp,
          CustomSemanticsAction(label: t('نقل لأسفل', 'Move down')): ?onMoveDown,
        },
        child: Container(
        padding: const EdgeInsetsDirectional.only(start: AppSpace.sm),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.kit.line, width: AppBorder.strong),
        ),
        child: Row(
          children: [
            number == null
                ? ClLead(icon: Icons.menu_book_outlined, tone: c.kit.accent(accent))
                : ClLead(letter: appNumber(number!), tone: c.kit.accent(accent)),
            AppSpace.gapXs,
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(course.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
                    if (draft || course.level != null)
                      Text(
                        [if (draft) t('مسودة', 'Draft'), if (course.level != null) roadmapLevelLabel(course.level)].join(t('، ', ', ')),
                        style: AppType.meta(context).copyWith(color: draft ? appInk(context, c.warning) : c.textMedium),
                      ),
                  ],
                ),
              ),
            ),
            if (_ordered)
              PopupMenuButton<String>(
                tooltip: t('خيارات', 'Options'),
                icon: Icon(Icons.more_vert_rounded, color: c.textMedium),
                onSelected: (v) => switch (v) {
                  'up' => onMoveUp?.call(),
                  'down' => onMoveDown?.call(),
                  _ => onRemove(),
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'up',
                    enabled: onMoveUp != null,
                    child: Row(children: [const Icon(Icons.arrow_upward_rounded, size: 18), const SizedBox(width: 10), Text(t('نقل لأعلى', 'Move up'))]),
                  ),
                  PopupMenuItem(
                    value: 'down',
                    enabled: onMoveDown != null,
                    child: Row(children: [const Icon(Icons.arrow_downward_rounded, size: 18), const SizedBox(width: 10), Text(t('نقل لأسفل', 'Move down'))]),
                  ),
                  PopupMenuItem(
                    value: 'remove',
                    child: Row(children: [const Icon(Icons.close_rounded, size: 18), const SizedBox(width: 10), Text(t('إزالة', 'Remove'))]),
                  ),
                ],
              )
            else
              IconButton(
                onPressed: onRemove,
                tooltip: t('إزالة', 'Remove'),
                icon: Icon(Icons.close_rounded, size: 20, color: c.textMedium),
              ),
            if (draggable && index != null)
              ReorderableDragStartListener(
                index: index!,
                child: Tooltip(
                  message: t('اسحب لإعادة الترتيب', 'Drag to reorder'),
                  child: SizedBox(width: 44, height: 48, child: Icon(Icons.drag_indicator_rounded, color: c.textLight)),
                ),
              )
            else
              const SizedBox(width: 4),
          ],
        ),
      ),
      ),
    );
  }
}

/// Picks one of the teacher's courses (search when the list is long).
class _CoursePicker extends StatefulWidget {
  const _CoursePicker({required this.title, required this.courses});

  final String title;
  final List<RmCourse> courses;

  @override
  State<_CoursePicker> createState() => _CoursePickerState();
}

class _CoursePickerState extends State<_CoursePicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final q = _q.trim().toLowerCase();
    final list = q.isEmpty ? widget.courses : [for (final x in widget.courses) if (x.name.toLowerCase().contains(q)) x];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSheetHeader(widget.title),
        if (widget.courses.length > 6)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: t('ابحث في دوراتك', 'Search your courses'), isDense: true),
            ),
          ),
        Flexible(
          child: list.isEmpty
              ? AppEmpty(icon: Icons.search_off_rounded, title: t('لا دورات أخرى', 'No other courses'))
              : ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [
                    for (final x in list)
                      ListTile(
                        minVerticalPadding: 12,
                        leading: Icon(Icons.menu_book_rounded, color: appInk(context, c.primary)),
                        title: Text(x.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
                        subtitle: !x.isPublished ? Text(t('مسودة', 'Draft'), style: AppType.meta(context).copyWith(color: appInk(context, c.warning))) : null,
                        onTap: () => Navigator.of(context).pop(x),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

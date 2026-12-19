// The "New exam" wizard's presentational parts, plain values only (the layout harness pumps them): the shell (a summary
// rail on a wide window, a compact progress header on a phone) and the body of each step that is not an existing kit.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_all.dart' show NewExamPlace;
import 'package:flutter_education_app/features/exams/paper/exam_setup.dart' show OmrTemplateItem, versionsBubbleText;
import 'package:flutter_education_app/features/exams/paper/exam_setup_wizard.dart' show SetupChoiceTile;
import 'package:flutter_education_app/features/exams/hub/create/exam_create_logic.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart' show ProctorLimits;
import 'package:flutter_education_app/features/exams/proctor/proctor_settings_form.dart' show ProctorPresetCards;
import '../tea_sections.dart';
import 'package:flutter_education_app/features/exams/hub/create/create_other_ways.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart' show ExamStepper;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart' show WsStep, WsStepState;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// The wizard's column: two answer cards side by side.
const _pageWidth = 988.0;

enum CreateItemState { done, current, todo }

/// One step in the summary: what it is, what was chosen, and how to go back to it.
class CreateSummaryItem {
  const CreateSummaryItem({required this.label, this.value, required this.state, this.onTap, this.locked = false});
  final String label;
  final String? value;
  final CreateItemState state;

  /// null = cannot be opened yet.
  final VoidCallback? onTap;

  /// Fixed since the draft exists (the place of an exam).
  final bool locked;
}

class ExamCreateShell extends StatelessWidget {
  const ExamCreateShell({
    super.key,
    required this.stepKey,
    required this.items,
    required this.index,
    required this.stepLabel,
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
    required this.backLabel,
    required this.onBack,
    required this.onClose,
    this.subtitle,
    this.error,
    this.hint,
    this.busy = false,
    this.primaryIcon,
    this.estimate = const [],
    this.bare = false,
  });

  /// Changes with the step: the page fades and starts at the top.
  final Object stepKey;
  final List<CreateSummaryItem> items;
  final int index;
  final String stepLabel;
  final String title;
  final String? subtitle;
  final String? error;

  /// Why the primary action is not available yet.
  final String? hint;
  final Widget body;
  final String primaryLabel;
  final IconData? primaryIcon;
  final VoidCallback? onPrimary;
  final bool busy;
  final String backLabel;
  final VoidCallback? onBack;
  final VoidCallback onClose;
  final List<(String, String)> estimate;

  /// The body brings its own cards (the first step, the review).
  final bool bare;

  /// T02: a focus page. A calm bar (close, "New exam", the step's question, "saved as a draft"), the numbered steps, the
  /// question again as the page's heading, the step's body, and one pinned footer with Back and Next. What was chosen is
  /// one tap away on the numbered steps; what the exam comes to is the footer's line.
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = AppMotion.of(context);
    return ColoredBox(
      color: c.background,
      child: LayoutBuilder(builder: (context, box) {
        final phone = box.maxWidth < AppWidth.phoneMax;
        final gutter = AppSpace.gutter(box.maxWidth);
        Widget column(Widget child) => Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: _pageWidth), child: Padding(padding: EdgeInsets.symmetric(horizontal: gutter), child: child)),
            );
        final page = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          ExamStepper(
            key: const ValueKey('create.steps'),
            steps: [
              for (final (k, x) in items.indexed)
                WsStep(
                  index: k,
                  label: x.label,
                  state: switch (x.state) {
                    CreateItemState.done => WsStepState.done,
                    CreateItemState.current => WsStepState.current,
                    CreateItemState.todo => WsStepState.todo,
                  },
                ),
            ],
            onTap: (k) => items[k].onTap?.call(),
          ),
          AppSpace.gapMd,
          Semantics(header: true, child: Text(title, style: AppType.headline(context))),
          if ((subtitle ?? '').isNotEmpty) ...[const SizedBox(height: AppSpace.xxs), Text(subtitle!, style: AppType.body(context).copyWith(color: c.textMedium))],
          AppSpace.gapMd,
          if (error != null) ...[TeaBanner(key: const ValueKey('create.error'), icon: Icons.error_outline_rounded, color: c.danger, text: error!), AppSpace.gapMd],
          if (bare) body else AppCard(child: body),
          AppSpace.gapXl,
        ]);
        return Column(children: [
          _bar(context, phone, gutter),
          Expanded(
            child: AnimatedSwitcher(
              duration: motion.base,
              switchInCurve: AppMotion.curve,
              layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
              child: SingleChildScrollView(
                key: ValueKey(stepKey),
                padding: const EdgeInsets.only(top: AppSpace.lg),
                child: column(page),
              ),
            ),
          ),
          _footer(context, phone, gutter),
        ]);
      }),
    );
  }

  Widget _bar(BuildContext context, bool phone, double gutter) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(color: c.cardBg, border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline))),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter, vertical: AppSpace.sm),
          child: Row(children: [
            AppIconButton(key: const ValueKey('create.close'), icon: Icons.close_rounded, tooltip: t('إغلاق', 'Close'), onPressed: onClose),
            AppSpace.gapSm,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(t('اختبار جديد', 'New exam'), style: AppType.meta(context).copyWith(color: c.textMedium)),
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              ]),
            ),
            if (!phone) ...[
              AppSpace.gapSm,
              Text(t('يُحفظ تلقائيًا مسودةً', 'Saved as a draft automatically'), style: AppType.meta(context).copyWith(color: c.textMedium)),
            ],
          ]),
        ),
      ),
    );
  }

  /// Where this is and what the exam comes to at the start, Back and the step's one action at the end. On a phone the
  /// action takes the width; why it waits stands over it.
  Widget _footer(BuildContext context, bool phone, double gutter) {
    final c = context.colors;
    final meta = AppType.meta(context).copyWith(color: c.textMedium);
    final facts = [for (final (label, value) in estimate) '$label: $value'];
    final where = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(appDigits(t('الخطوة ${index + 1} من ${items.length}', 'Step ${index + 1} of ${items.length}')), style: meta),
      if (hint != null)
        Text(hint!, key: const ValueKey('create.hint'), style: meta.copyWith(color: appInkOn(context, c.kit.accent(AppAccent.sun).ink, c.cardBg)))
      else if (facts.isNotEmpty)
        Text(appDigits(facts.join(' · ')), key: const ValueKey('create.estimate'), maxLines: 1, overflow: TextOverflow.ellipsis, style: meta),
    ]);
    final primary = KeyedSubtree(
      key: const ValueKey('create.primary'),
      child: AppButton.primary(label: primaryLabel, icon: primaryIcon, trailingIcon: primaryIcon == null ? Icons.chevron_right_rounded : null, expand: phone, busy: busy, onPressed: onPrimary),
    );
    // on the first step Back is the bar's Close
    final back = index == 0 ? null : AppButton.secondary(key: const ValueKey('create.back'), label: backLabel, icon: Icons.chevron_left_rounded, onPressed: onBack);
    return Container(
      decoration: BoxDecoration(color: c.cardBg, border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter, vertical: AppSpace.sm),
          child: phone
              ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (hint != null || (facts.isNotEmpty && index > 0)) ...[where, AppSpace.gapXs],
                  Row(children: [
                    if (back != null) ...[back, AppSpace.gapXs],
                    Expanded(child: primary),
                  ]),
                ])
              : Row(children: [
                  Expanded(child: where),
                  AppSpace.gapSm,
                  if (back != null) ...[back, AppSpace.gapXs],
                  primary,
                ]),
        ),
      ),
    );
  }
}

/// One way of answering (T02): the glyph, the name with its tag, one sentence, and a radio at the end.
class CreateAnswerCard extends StatelessWidget {
  const CreateAnswerCard({super.key, required this.icon, required this.tone, required this.title, required this.hint, required this.selected, required this.onTap, this.badge});
  final IconData icon;
  final KitTone tone;
  final String title, hint;
  final bool selected;
  final VoidCallback onTap;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? Color.lerp(c.cardBg, c.kit.primaryTone.tint, .5) : c.background,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: selected ? c.primary : c.kit.line, width: AppBorder.strong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AppIconBox(icon: icon, tone: tone),
              AppSpace.gapSm,
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(title, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                    ?badge,
                  ]),
                  Text(hint, style: AppType.meta(context).copyWith(color: c.textMedium, height: 1.6)),
                ]),
              ),
              AppSpace.gapSm,
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, size: AppIconSize.lg, color: selected ? c.primary : c.kit.line),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "Recommended", beside a choice.
class CreateRecommended extends StatelessWidget {
  const CreateRecommended({super.key});

  @override
  Widget build(BuildContext context) => TeaBadge(t('موصى به', 'Recommended'), color: context.colors.success);
}

/// A choice that cannot be taken now, with the reason in its own line.
class _Muted extends StatelessWidget {
  const _Muted({required this.off, required this.child});
  final bool off;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(opacity: off ? .55 : 1, child: child);
}

const _gap = SizedBox(height: AppSpace.sm);

// ═══════════════════════════════════════ where ═════════════════════════════════════════════════════════════════

class CreateWhereBody extends StatefulWidget {
  const CreateWhereBody({super.key, required this.places, required this.selected, required this.onPick, this.orgNames = const {}, this.multi = false, this.selectedCourseIds = const {}});

  /// null = loading.
  final List<NewExamPlace>? places;
  final NewExamPlace? selected;
  final ValueChanged<NewExamPlace> onPick;
  final Map<int, String> orgNames;

  /// «الدورات» (D-2463): courses are ticked, several from one space ([selectedCourseIds]); a place without a course is
  /// still a single choice.
  final bool multi;
  final Set<int> selectedCourseIds;

  @override
  State<CreateWhereBody> createState() => _CreateWhereBodyState();
}

class _CreateWhereBodyState extends State<CreateWhereBody> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final all = widget.places;
    if (all == null) return const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    final q = _q.trim().toLowerCase();
    final list = q.isEmpty ? all : [for (final p in all) if (p.name.toLowerCase().contains(q) || p.courseId == null) p];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (all.length > 8) ...[
        AppSearchField(hint: t('ابحث عن مقرر', 'Search for a course'), onChanged: (v) => setState(() => _q = v)),
        _gap,
      ],
      for (final (i, p) in list.indexed) ...[
        if (_spaceHead(list, i) case final head?) ...[
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSpace.sm, bottom: AppSpace.xs),
            child: Text(head, style: AppType.label(context)),
          ),
        ],
        SetupChoiceTile(
          key: ValueKey('create.place.${p.courseId}.${p.orgId}'),
          icon: p.courseId != null ? Icons.menu_book_rounded : (p.orgId != null ? Icons.apartment_rounded : Icons.person_outline_rounded),
          title: p.name.trim().isNotEmpty ? p.name : (widget.orgNames[p.orgId]?.trim().isNotEmpty ?? false) ? widget.orgNames[p.orgId]! : t('المؤسسة', 'The organization'),
          subtitle: _sub(p),
          selected: _isSelected(p),
          onTap: () => widget.onPick(p),
        ),
        _gap,
      ],
    ]);
  }

  /// With several courses ticked (D-2463), a header over each space's first course, when there is more than one space.
  String? _spaceHead(List<NewExamPlace> list, int i) {
    if (!widget.multi) return null;
    final p = list[i];
    if (p.courseId == null) return null;
    final spaces = {for (final x in list) if (x.courseId != null) x.orgId};
    if (spaces.length < 2) return null;
    final first = list.indexWhere((x) => x.courseId != null && x.orgId == p.orgId);
    if (first != i) return null;
    return p.orgId == null ? t('دوراتك الشخصية', 'Your own courses') : (widget.orgNames[p.orgId] ?? t('المؤسسة', 'The organization'));
  }

  bool _isSelected(NewExamPlace p) {
    final s = widget.selected;
    if (!widget.multi || p.courseId == null || s == null || s.courseId == null) return s == p;
    return s.orgId == p.orgId && widget.selectedCourseIds.contains(p.courseId);
  }

  String? _sub(NewExamPlace p) {
    if (p.courseId != null) return p.orgId == null ? null : widget.orgNames[p.orgId];
    if (p.orgId != null) return t('اختبار على مستوى المؤسسة، بدون مقرر', 'An organization exam, without a course');
    return t('لا طلاب مرتبطون به، ولا أسئلة تلقائية', 'No students linked to it, and no automatic questions');
  }
}

// ═══════════════════════════════════════ answers ═══════════════════════════════════════════════════════════════

IconData answerFormatIcon(AnswerFormat f) => switch (f) {
      AnswerFormat.online => Icons.desktop_windows_outlined,
      AnswerFormat.onPaper => Icons.description_outlined,
      AnswerFormat.table => Icons.table_chart_outlined,
      AnswerFormat.bubble => Icons.apps_rounded,
    };

/// How the exam is taken (Tea2Exams how): a card per way, two to a row, each glyph in its tone. An uploaded exam file is
/// a way of its own here ([onFile]): students open it in the app and hand their answer in.
class CreateAnswerBody extends StatelessWidget {
  const CreateAnswerBody({super.key, required this.formats, required this.value, required this.onPick, this.lastUsed, this.file = false, this.onFile, this.onMarks, this.onCopy, this.below});
  final List<AnswerFormat> formats;
  final AnswerFormat? value;
  final ValueChanged<AnswerFormat> onPick;

  /// The format of this teacher's previous exam: preselected, and said so while it is the one chosen.
  final AnswerFormat? lastUsed;

  /// The exam is an uploaded file taken online.
  final bool file;
  final VoidCallback? onFile;

  /// "Marks from Excel": an exam held outside, only its marks come in (null = no course, or its switch is off).
  final VoidCallback? onMarks;

  /// "Copy an earlier exam" (the duplicate picker).
  final VoidCallback? onCopy;

  /// Under the cards: the bubble form once a bubble sheet is picked.
  final Widget? below;

  static const double _cardMin = 380;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TeaGrid(min: _cardMin, children: [
        for (final f in const [AnswerFormat.online, AnswerFormat.bubble, AnswerFormat.onPaper, AnswerFormat.table])
          if (formats.contains(f))
            CreateAnswerCard(
              key: ValueKey('create.answer.${answerFormatKey(f)}'),
              icon: answerFormatIcon(f),
              tone: switch (f) {
                AnswerFormat.online => kit.primaryTone,
                AnswerFormat.bubble => kit.warmTone,
                AnswerFormat.onPaper => kit.accent(AppAccent.sky),
                AnswerFormat.table => kit.accent(AppAccent.mint),
              },
              title: answerFormatLabel(f),
              hint: answerFormatHint(f),
              selected: value == f && !(file && f == AnswerFormat.online),
              badge: f == lastUsed
                  ? TeaTag(t('آخر اختيار', 'Last used'), tone: kit.warmTone)
                  : (f == AnswerFormat.online && lastUsed == null ? TeaTag(xw('xw_p7_most_used'), tone: kit.warmTone) : null),
              onTap: () => onPick(f),
            ),
      ]),
      if (below != null) ...[const SizedBox(height: AppSpace.md), below!],
      if (onFile != null || onMarks != null || onCopy != null) ...[
        const SizedBox(height: AppSpace.md),
        CreateOtherWays(onFile: onFile, onMarks: onMarks, onCopy: onCopy, fileSelected: file),
      ],
    ]);
  }
}

/// What an answer table changes for the questions, said once above them.
class CreateTableRules extends StatelessWidget {
  const CreateTableRules({super.key});

  @override
  Widget build(BuildContext context) => TeaBanner(
        key: const ValueKey('create.table.rules'),
        icon: Icons.table_chart_outlined,
        text: t('الأسئلة الموضوعية تُجاب في جدول الإجابة، والمقالية في كراسة الإجابة.',
            'Objective questions are answered in the answer table; essay questions in the answer booklet.'),
      );
}

// ═══════════════════════════════════════ sheet notes ═══════════════════════════════════════════════════════════

/// The teacher's own sheet types waiting for approval: visible, not choosable, and the way forward said.
class CreatePendingTemplates extends StatelessWidget {
  const CreatePendingTemplates({super.key, required this.items, this.justSent = false});
  final List<OmrTemplateItem> items;

  /// The sheet the teacher has just taught went for approval.
  final bool justSent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TeaBanner(
        key: const ValueKey('create.pending'),
        icon: Icons.hourglass_top_rounded,
        color: c.warning,
        text: justSent
            ? t('أُرسلت ورقتك للاعتماد ولا يمكن استخدامها قبل موافقة مشرف المنصة. أكمل الآن بورقة أخرى، وستجدها هنا عند اعتمادها.',
                'Your sheet went for approval and cannot be used until the platform admin accepts it. Continue with another one now; it will be here once approved.')
            : t('هذه الأوراق بانتظار موافقة مشرف المنصة. اختر ورقة معتمدة لتكمل الآن.',
                'These sheets are waiting for the platform admin to approve them. Choose an approved one to continue now.'),
      ),
      const SizedBox(height: AppSpace.xs),
      for (final x in items) ...[
        Opacity(
          opacity: .6,
          child: SetupChoiceTile(
            icon: Icons.grid_on_rounded,
            title: x.title,
            subtitle: x.subtitle,
            selected: false,
            badge: TeaBadge(t('بانتظار الاعتماد', 'Waiting'), color: c.warning),
            onTap: null,
          ),
        ),
        const SizedBox(height: AppSpace.xs),
      ],
    ]);
  }
}

/// A sheet NextBrain does not print, in plain words.
class CreateOwnSheetNote extends StatelessWidget {
  const CreateOwnSheetNote({super.key});

  @override
  Widget build(BuildContext context) => TeaBanner(
        key: const ValueKey('create.ownsheet'),
        icon: Icons.info_outline_rounded,
        text: t('هذه ورقتك أنت: لا تطبعها NextBrain. اطبعها كما اعتدت، ثم صوّر الأوراق أو ارفعها للتصحيح. تُطبع ورقة الأسئلة وحدها من هنا، بنموذج واحد.',
            'This is your own sheet: NextBrain does not print it. Print it the way you normally do, then photograph or upload the sheets for marking. Only the question paper prints from here, in one version.'),
      );
}

// ═══════════════════════════════════════ questions ═════════════════════════════════════════════════════════════

/// The ways to questions. Automatic, manual, Google Forms and Excel all add to the same list and combine (D-717); a
/// ready exam file is the paper itself and stands alone.
enum CreateQuestionWay { automatic, manual, file, forms, excel }

/// How the questions start. The two main ways first, the imports below them, and the ready exam paper apart, since it
/// cannot be combined with the others.
class CreateQuestionWayBody extends StatelessWidget {
  const CreateQuestionWayBody({super.key, required this.onPick, required this.hasCourse, required this.canGenerate, required this.canImportForms, required this.bubble});
  final ValueChanged<CreateQuestionWay> onPick;
  final bool hasCourse;

  /// The generator's switch is on (regardless of the course).
  final bool canGenerate;
  final bool canImportForms;
  final bool bubble;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      QuestionWayCards(
        keyOf: (w) => 'create.way.${w.name}',
        bubble: bubble,
        onManual: () => onPick(CreateQuestionWay.manual),
        onGenerate: canGenerate && hasCourse ? () => onPick(CreateQuestionWay.automatic) : null,
        generateWhy: canGenerate && !hasCourse
            ? t('يحتاج إلى مقرر يقرأ منه. ارجع واختر مقررًا', 'Needs a course to read from: go back and choose one')
            : null,
        onForms: canImportForms ? () => onPick(CreateQuestionWay.forms) : null,
        onExcel: () => onPick(CreateQuestionWay.excel),
      ),
      AppSpace.gapSm,
      TeaNote(
        key: const ValueKey('create.way.combine'),
        text: t('يمكنك الجمع بين هذه الطرق: ابدأ بواحدة، ثم أضف أسئلة من غيرها إلى القائمة نفسها.',
            'You can combine these: start with one, then add questions from the others to the same list.'),
      ),
      AppSpace.gapSm,
      TeaOption(
        key: const ValueKey('create.way.file'),
        inline: true,
        check: false,
        icon: Icons.upload_file_rounded,
        tone: context.colors.kit.accent(AppAccent.sun),
        title: t('ملف امتحان جاهز هو الورقة نفسها', 'A ready exam file is the paper itself'),
        hint: bubble
            ? t('ورقة التظليل تحتاج إلى أسئلة بإجابات صحيحة، والملف لا يوفرها', 'A bubble sheet needs questions with right answers, which a file does not give')
            : t('PDF أو Word أو صورة تُطبع كما هي، بلا أسئلة في التطبيق', 'A PDF, Word file or photo printed as it is, with no questions in the app'),
        selected: false,
        onTap: bubble ? null : () => onPick(CreateQuestionWay.file),
      ),
    ]);
  }
}

/// The sources of questions as cards, four to a row and two on a phone (Tea2Exams q): the same cards start the list and
/// add to it later.
class QuestionWayCards extends StatelessWidget {
  const QuestionWayCards({super.key, required this.keyOf, required this.onManual, this.onGenerate, this.generateWhy, this.onForms, this.onExcel, this.bubble = false});
  final String Function(CreateQuestionWay) keyOf;

  /// null = not offered ([generateWhy] shows the generator muted with its reason).
  final VoidCallback? onManual, onGenerate, onForms, onExcel;
  final String? generateWhy;
  final bool bubble;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    Widget card(CreateQuestionWay w, IconData icon, KitTone tone, String title, String hint, VoidCallback? tap) =>
        TeaOption(key: ValueKey(keyOf(w)), check: false, icon: icon, tone: tone, title: title, hint: hint, selected: false, onTap: tap);
    return TeaGrid(columns: 4, min: 130, children: [
      if (onManual != null)
        card(CreateQuestionWay.manual, Icons.edit_outlined, AppAreaScope.of(context).tone, t('اكتبها بنفسك', 'Write them'),
            bubble ? t('اختيار، صح وخطأ', 'Choice, true / false') : t('اختيار، صح وخطأ، مقالي', 'Choice, true / false, essay'), onManual),
      if (onGenerate != null || generateWhy != null)
        card(CreateQuestionWay.automatic, Icons.auto_awesome_outlined, kit.primaryTone, t('ولّدها بالذكاء', 'Generate with AI'),
            generateWhy ?? t('من مستندات المقرر', 'From the course documents'), onGenerate),
      if (onForms != null)
        card(CreateQuestionWay.forms, Icons.link_rounded, kit.accent(AppAccent.sun), 'Google Forms', t('من نموذج في حسابك', 'From a form in your account'), onForms),
      if (onExcel != null)
        card(CreateQuestionWay.excel, Icons.table_chart_outlined, kit.ok, 'Excel', t('ارفع الملف النموذجي', 'Upload the template file'), onExcel),
    ]);
  }
}

/// What a bubble sheet changes for the questions, said once before the first one is written.
class CreateBubbleRules extends StatelessWidget {
  const CreateBubbleRules({super.key});

  @override
  Widget build(BuildContext context) => TeaBanner(
        key: const ValueKey('create.bubble.rules'),
        icon: Icons.grid_on_rounded,
        text: t('في ورقة التظليل: اختيار من متعدد وصح / خطأ فقط، ولكل سؤال إجابة صحيحة. يبقى ترتيب الأسئلة كما هو، ويمكن خلط الاختيارات.',
            'On a bubble sheet: multiple choice and true / false only, each with a right answer. The question order stays fixed; the choices can be shuffled.'),
      );
}

/// A bubble exam's questions that will not work, with the fix on the banner.
class CreateBubbleProblems extends StatelessWidget {
  const CreateBubbleProblems({super.key, required this.check, this.onRemove, this.onNormal, this.onEditor, this.onLarger});
  final BubbleCheck check;

  /// Takes a sheet with room for every question; null = there is none.
  final VoidCallback? onLarger;

  /// Takes the questions a bubble cannot hold out of the exam.
  final VoidCallback? onRemove;

  /// Makes the students answer on the paper instead (any question type).
  final VoidCallback? onNormal;

  /// Opens the full editor (for imported questions).
  final VoidCallback? onEditor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lines = <Widget>[];
    Widget row(String text, {List<Widget> actions = const [], bool warn = false}) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          // the fixes sit under the banner: its own action slot is a single short button in a row
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TeaBanner(icon: Icons.warning_amber_rounded, color: warn ? c.warning : c.danger, text: text),
            if (actions.isNotEmpty) Wrap(alignment: WrapAlignment.end, children: actions),
          ]),
        );
    final n = check.notHeld.length;
    if (n > 0) {
      lines.add(row(
        t('لا يمكن لورقة التظليل حمل ${questionsCountText(n)}: مقالي أو إجابة قصيرة أو أكمل أو مطابقة.',
            'A bubble sheet cannot hold ${questionsCountText(n)}: essay, short answer, complete or matching.'),
        actions: [
          if (onRemove != null) AppButton.ghost(key: const ValueKey('create.bubble.remove'), size: AppButtonSize.sm, onPressed: onRemove, label: t('احذفها', 'Remove them')),
          if (onNormal != null) AppButton.ghost(key: const ValueKey('create.bubble.normal'), size: AppButtonSize.sm, onPressed: onNormal, label: t('اجعل الإجابة على ورقة الأسئلة', 'Answer on the paper instead')),
        ],
      ));
    }
    if (check.importedNotHeld > 0) {
      lines.add(row(
        t('${questionsCountText(check.importedNotHeld)} من المستورد لا تناسب ورقة التظليل. احذفها من المحرر الكامل.',
            '${questionsCountText(check.importedNotHeld)} of the imported ones do not fit a bubble sheet. Remove them in the full editor.'),
        actions: [
          if (onEditor != null) AppButton.ghost(size: AppButtonSize.sm, onPressed: onEditor, label: t('المحرر الكامل', 'Full editor')),
          if (onNormal != null) AppButton.ghost(size: AppButtonSize.sm, onPressed: onNormal, label: t('اجعل الإجابة على ورقة الأسئلة', 'Answer on the paper instead')),
        ],
      ));
    }
    if (check.over > 0) {
      lines.add(row(t('الورقة تتسع لـ${questionsCountText(check.capacity ?? 0)} فقط. احذف ${questionsCountText(check.over)} أو اختر ورقة أكبر.',
          'This sheet holds only ${questionsCountText(check.capacity ?? 0)}. Remove ${questionsCountText(check.over)} or choose a larger sheet.'),
          actions: [if (onLarger != null) AppButton.ghost(key: const ValueKey('create.bubble.larger'), size: AppButtonSize.sm, onPressed: onLarger, label: xw('xw_fix_larger_sheet'))]));
    }
    if (check.choicesOver > 0) {
      // D-722: a warning before print, never a block: printing offers the ways out
      final nums = check.choicesOverNumbers.join(t('، ', ', '));
      final which = nums.isEmpty ? '' : t(' (رقم $nums)', ' (no. $nums)');
      lines.add(row(
          t('${questionsCountText(check.choicesOver)}$which بها اختيارات أكثر من فقاعات الورقة. عند الطباعة تختار: حذف خيارات خاطئة، أو تركها خارج ورقة التظليل، أو الإجابة عنها في الورقة الكتابية، أو ورقة أخرى.',
              '${questionsCountText(check.choicesOver)}$which have more choices than the sheet has bubbles. At printing you choose: remove wrong choices, leave them off the bubble sheet, answer them on the written sheet, or another sheet.'),
          warn: true));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: lines);
  }
}

// ═══════════════════════════════════════ publish ═══════════════════════════════════════════════════════════════

class CreatePublishBody extends StatelessWidget {
  const CreatePublishBody({
    super.key,
    required this.plan,
    required this.onPaperPlan,
    required this.onVersions,
    required this.onShuffleQuestions,
    required this.onShuffleOptions,
    required this.electronicDetail,
    this.proctorPreset,
    this.onProctorPreset,
    this.proctorLimits = ProctorLimits.fallback,
  });
  final ExamCreatePlan plan;
  final ValueChanged<PaperPlan> onPaperPlan;
  final ValueChanged<int> onVersions;
  final ValueChanged<bool> onShuffleQuestions, onShuffleOptions;

  /// The timing and the rules (the quick builder's panel).
  final Widget electronicDetail;

  /// The exam hall preset (PROCTOR_PLAN B8): three cards only; a null [onProctorPreset] hides them.
  final String? proctorPreset;
  final ValueChanged<String>? onProctorPreset;
  final ProctorLimits proctorLimits;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = plan;
    final noStudents = !p.hasCourse && p.exam.orgId == null;
    // the kind was chosen in the Answers step: here only what follows from it
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (p.isElectronic) ...[
        TeaBanner(
          key: const ValueKey('create.audience'),
          icon: noStudents ? Icons.warning_amber_rounded : Icons.groups_outlined,
          color: noStudents ? c.warning : null,
          text: noStudents
              ? t('هذا الاختبار بلا مقرر ولا مؤسسة، فلن يظهر لأي طالب. اربطه بمقرر من المحرر الكامل، أو اختره ورقيًا.',
                  'This exam has no course or organization, so no student will see it. Link it to a course in the full editor, or make it a paper exam.')
              : (p.hasCourse
                  ? t('يظهر لطلاب «${p.place?.name ?? ''}» عند موعده.', 'Students of "${p.place?.name ?? ''}" see it when it opens.')
                  : t('يظهر لطلاب المؤسسة عند موعده.', 'The organization\'s students see it when it opens.')),
        ),
        const SizedBox(height: AppSpace.sm),
        electronicDetail,
        if (onProctorPreset != null) ...[
          const SizedBox(height: AppSpace.sm),
          Text(t('قاعة الاختبار', 'Exam hall'), style: AppType.section(context)),
          _gap,
          KeyedSubtree(
            key: const ValueKey('create.proctor'),
            child: ProctorPresetCards(value: proctorPreset ?? 'off', onPick: proctorLimits.teacherCanChange ? onProctorPreset : null),
          ),
        ],
      ],
      if (p.isPaper) ...[
        Text(t('كيف تُطبع الأوراق؟', 'How is it printed?'), style: AppType.section(context)),
        _gap,
        SetupChoiceTile(
          key: const ValueKey('create.paper.versions'),
          icon: Icons.layers_outlined,
          title: t('نموذج واحد أو عدة نماذج', 'One exam per version'),
          subtitle: t('كل نموذج يُطبع بعدد الحاضرين', 'Each version is printed for those attending'),
          selected: p.paperPlan == PaperPlan.versions,
          badge: const CreateRecommended(),
          onTap: () => onPaperPlan(PaperPlan.versions),
        ),
        if (p.paperPlan == PaperPlan.versions) ...[
          const SizedBox(height: AppSpace.xs),
          CreateVersionsPanel(plan: p, onVersions: onVersions, onShuffleQuestions: onShuffleQuestions, onShuffleOptions: onShuffleOptions),
        ],
        _gap,
        _Muted(
          off: !p.personalAllowed,
          child: SetupChoiceTile(
            key: const ValueKey('create.paper.personal'),
            icon: Icons.badge_outlined,
            title: t('ورقة شخصية لكل طالب', 'A personal version for each student'),
            subtitle: p.personalAllowed
                ? t('تُطبع باسم الطالب وبياناته فتُطابق ورقته تلقائيًا', 'Printed with the student\'s name and details, so each paper matches by itself')
                : _personalWhyNot(p),
            selected: p.paperPlan == PaperPlan.personal,
            onTap: p.personalAllowed ? () => onPaperPlan(PaperPlan.personal) : null,
          ),
        ),
      ],
    ]);
  }

  String _personalWhyNot(ExamCreatePlan p) {
    if (!p.hasCourse) return t('يحتاج إلى مقرر لنعرف طلابه', 'Needs a course, so we know its students');
    if (p.exam.isFile) return t('الملف المرفوع يُطبع كما هو', 'An uploaded file prints as it is');
    return t('ورقتك الخاصة لا تطبعها NextBrain', 'NextBrain does not print your own sheet');
  }
}

class CreateVersionsPanel extends StatelessWidget {
  const CreateVersionsPanel({super.key, required this.plan, required this.onVersions, required this.onShuffleQuestions, required this.onShuffleOptions});
  final ExamCreatePlan plan;
  final ValueChanged<int> onVersions;
  final ValueChanged<bool> onShuffleQuestions, onShuffleOptions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = plan;
    if (!p.versionsAllowed) {
      return TeaBanner(
        icon: Icons.info_outline_rounded,
        text: p.exam.isFile
            ? t('الملف المرفوع يُطبع كما هو، بنموذج واحد.', 'An uploaded file prints as it is, in one version.')
            : t('ورقتك الخاصة لا تحمل رمزًا يميز النموذج، فهو نموذج واحد.', 'Your own sheet carries no version mark, so it is one version.'),
      );
    }
    final n = p.versions;
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t('كم نموذجًا؟', 'How many versions?'), style: AppType.bodyStrong(context))),
          IconButton(key: const ValueKey('create.versions.less'), tooltip: t('أقل', 'Fewer'), onPressed: n > 1 ? () => onVersions(n - 1) : null, icon: const Icon(Icons.remove_circle_outline_rounded)),
          SizedBox(width: AppIconSize.xl, child: Text(teaDigits('$n'), key: const ValueKey('create.versions.count'), textAlign: TextAlign.center, style: AppType.figure(context))),
          IconButton(key: const ValueKey('create.versions.more'), tooltip: t('أكثر', 'More'), onPressed: n < 10 ? () => onVersions(n + 1) : null, icon: const Icon(Icons.add_circle_outline_rounded)),
        ]),
        if (n > 1 && !p.shuffleAllowed)
          // choice questions answered in the answer sheet's boxes follow the exam's own order: nothing to shuffle
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Text(
              t('لا خلط هنا: مربعات الاختيار في ورقة الإجابة تتبع ترتيب الأسئلة والاختيارات الأصلي، فالنماذج تختلف في رمزها فقط',
                  'No shuffling here: the answer sheet\'s choice boxes follow the exam\'s own question and option order, so the versions differ only by their code'),
              key: const ValueKey('create.versions.noshuffle'),
              style: AppType.meta(context),
            ),
          ),
        if (n > 1 && p.shuffleAllowed) ...[
          AppSwitchTile(
            title: t('اخلط ترتيب الأسئلة', 'Shuffle the questions'),
            subtitle: p.isBubble ? versionsBubbleText : null,
            value: p.shuffleQuestions && p.shuffleQuestionsAllowed,
            dense: true,
            onChanged: p.shuffleQuestionsAllowed ? onShuffleQuestions : null,
          ),
          AppSwitchTile(
            title: t('اخلط ترتيب الاختيارات', 'Shuffle the choices'),
            value: p.shuffleOptions,
            dense: true,
            onChanged: onShuffleOptions,
          ),
          if (versionsWouldMatch(p))
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: TeaBanner(
                key: const ValueKey('create.versions.same'),
                icon: Icons.warning_amber_rounded,
                color: c.warning,
                text: t('ستخرج النماذج متطابقة: لا شيء يمكن خلطه. فعّل الخلط أو اكتفِ بنموذج واحد.',
                    'The versions would come out the same: nothing can be shuffled. Turn shuffling on, or keep one version.'),
              ),
            ),
        ],
      ]),
    );
  }
}

// ═══════════════════════════════════════ leaving, done ═════════════════════════════════════════════════════════

enum CreateLeave { keep, delete, save, discard }

/// Leaving before the end: nothing is lost by surprise.
class CreateLeaveBody extends StatelessWidget {
  const CreateLeaveBody({super.key, required this.hasDraft, required this.canSave, required this.onPick, required this.onStay});
  final bool hasDraft, canSave;
  final ValueChanged<CreateLeave> onPick;
  final VoidCallback onStay;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TeaBanner(
        icon: hasDraft ? Icons.bookmark_added_outlined : Icons.info_outline_rounded,
        text: hasDraft
            ? t('اختبارك محفوظ كمسودة في صفحة الاختبارات، ويمكنك إكماله من هناك.', 'Your exam is saved as a draft on the Exams page, and you can finish it from there.')
            : t('ما كتبته لم يُحفظ بعد.', 'What you wrote is not saved yet.'),
      ),
      const SizedBox(height: AppSpace.md),
      if (hasDraft)
        AppButton.primary(key: const ValueKey('create.leave.keep'), label: t('احتفظ بالمسودة واخرج', 'Keep the draft and leave'), expand: true, onPressed: () => onPick(CreateLeave.keep))
      else if (canSave)
        AppButton.primary(key: const ValueKey('create.leave.save'), label: t('احفظ كمسودة واخرج', 'Save as a draft and leave'), expand: true, onPressed: () => onPick(CreateLeave.save)),
      AppSpace.gapXs,
      AppButton.secondary(key: const ValueKey('create.leave.stay'), label: t('أكمل الاختبار', 'Keep working'), expand: true, onPressed: onStay),
      AppSpace.gapXs,
      AppButton.danger(
        key: ValueKey(hasDraft ? 'create.leave.delete' : 'create.leave.discard'),
        label: hasDraft ? t('احذف المسودة', 'Delete the draft') : t('اخرج دون حفظ', 'Leave without saving'),
        dangerOutline: true,
        expand: true,
        onPressed: () => onPick(hasDraft ? CreateLeave.delete : CreateLeave.discard),
      ),
    ]);
  }
}

/// The electronic exam is out: what happened and the next useful things.
class CreateDoneBody extends StatelessWidget {
  const CreateDoneBody({super.key, required this.title, required this.place, required this.lines, required this.onDone, required this.onOpen, this.onFollow, this.onShare, this.onPreview});
  final String title;
  final String? place;
  final List<(String, String)> lines;
  final VoidCallback onDone, onOpen;
  final VoidCallback? onFollow, onShare, onPreview;

  @override
  Widget build(BuildContext context) {
    return TeaPage(
      bar: t('اختبار جديد', 'New exam'),
      kicker: t('تم', 'Done'),
      title: t('نُشر الاختبار', 'The exam is published'),
      subtitle: [title, ?place].join(' · '),
      primary: AppButton.onHero(key: const ValueKey('create.done.finish'), label: t('تم', 'Done'), icon: Icons.check_rounded, onPressed: onDone),
      width: AppWidth.form,
      children: [
        AppPopIn(
          child: AppCard(
            key: const ValueKey('create.done'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                AppIconBox(icon: Icons.task_alt_rounded, tone: context.colors.kit.ok, size: AppTouch.min),
                AppSpace.gapSm,
                Expanded(child: TeaHead(t('ملخص الاختبار', 'The exam in short'))),
              ]),
              AppSpace.gapSm,
              for (final l in lines) TeaKv(label: l.$1, value: l.$2, last: l == lines.last),
            ]),
          ),
        ),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            TeaHead(t('ماذا بعد؟', 'What next?')),
            TeaRow(
                key: const ValueKey('create.done.open'),
                icon: Icons.edit_outlined,
                title: t('افتح الاختبار', 'Open the exam'),
                last: onPreview == null && onFollow == null && onShare == null,
                onTap: onOpen),
            if (onPreview != null) TeaRow(key: const ValueKey('create.done.preview'), icon: Icons.visibility_outlined, title: t('معاينة كما يراها الطالب', 'Preview as the student sees it'), last: onFollow == null && onShare == null, onTap: onPreview),
            if (onFollow != null) TeaRow(icon: Icons.leaderboard_rounded, title: t('تابع النتائج', 'Follow the results'), last: onShare == null, onTap: onFollow),
            if (onShare != null) TeaRow(icon: Icons.campaign_outlined, title: t('أخبر الطلاب', 'Tell the students'), last: true, onTap: onShare),
          ]),
        ),
      ],
    );
  }
}

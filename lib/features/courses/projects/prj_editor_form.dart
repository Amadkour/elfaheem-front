// lib/features/courses/projects/prj_editor_form.dart — the teacher's project editor (D-2760): a six-step wizard at
// `AppWidth.form`. The draft is SAVED on every «التالي» (the first one creates the project as a draft, every next
// one PUTs the WHOLE object with the version last read) and lives in [PrjEditorState] between steps, so going back
// and forth never loses a field.
//
//   1 الأساسيات            title · brief · description (markdown text) · attachments (after the first save)
//   2 المتطلبات            exam / lesson / material lines (ALL must be met) · opening time · «قبل الفتح» card | hidden
//   3 الفريق               individual | group · min / max · formation · join lock time · grade mode
//   4 مساحة العمل والتسليم kinds · starter files · deadline · late policy (+ penalty % and cutoff)
//   5 التقييم              rubric (or one total) · show the rubric to students
//   6 المراجعة والنشر      what is set, with «عدّل» per step · «كما يراه الطالب»: the locked and the unlocked card ·
//                          «انشر» (a draft) / «احفظ» (published)
//
// The two previews are drawn here from the draft ([PrjLockedPreview], [PrjUnlockedPreview]); the student's own cards
// are F3's. The description is a plain multiline field: the markdown widgets are the workspace's (F4).
library;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_time_picker.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/export_hub/export_flow_parts.dart' show ExportFlowStepper;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'prj_api.dart';
import 'prj_models.dart';
import 'prj_requirement_picker.dart';
import 'prj_rubric_editor.dart';
import 'prj_texts.dart';

/// The stepper shows every label from this body width (one line under it on phones).
const double _kFullStepper = 560;

/// Two fields side by side from this width.
const double _kTwoFields = 420;

const int kPrjTitleMax = 120;
const int kPrjBriefMax = 300;
const int kPrjDescriptionMax = 20000;
const int kPrjAttachmentsMax = 10;
const int kPrjTeamLimit = 10;

/// What a project attachment may be (the server sniffs the bytes again).
const kPrjAttachmentExtensions = <String>['pdf', 'png', 'jpg', 'jpeg', 'webp', 'gif', 'docx', 'xlsx', 'pptx', 'zip'];

const kPrjWorkspaceKinds = <String>['python', 'cpp', 'document', 'files'];

List<String> prjStepLabels() => [
      t('الأساسيات', 'Basics'),
      t('المتطلبات', 'Requirements'),
      t('الفريق', 'Team'),
      t('مساحة العمل والتسليم', 'Workspace & delivery'),
      t('التقييم', 'Grading'),
      t('المراجعة والنشر', 'Review & publish'),
    ];

/// A date and a time in the platform / organization zone (AppTime), as a UTC instant; null when dismissed.
Future<DateTime?> pickPrjDateTime(BuildContext context, DateTime? current) async {
  final now = AppTime.toZone(AppTime.now());
  final wall = current == null ? DateTime(now.year, now.month, now.day + 7, 23, 59) : AppTime.toZone(current);
  final day = await showDatePicker(
    context: context,
    initialDate: wall,
    firstDate: DateTime(now.year - 1),
    lastDate: DateTime(now.year + 3, 12, 31),
  );
  if (day == null || !context.mounted) return null;
  final time = await showAppTimePicker(context: context, initialTime: TimeOfDay(hour: wall.hour, minute: wall.minute));
  if (time == null) return null;
  return AppTime.fromZone(DateTime(day.year, day.month, day.day, time.hour, time.minute));
}

/// `ar`: letters, digits, `. _ - /` and space, ≤ 120, no `..`, no leading `/` or `.` (the contract's path rule).
String? prjPathError(String path) {
  final p = path.trim();
  if (p.isEmpty) return t('اكتب اسم الملف', 'Name the file');
  if (p.length > 120) return t('الاسم أطول من 120 حرفًا', 'The name is longer than 120 characters');
  if (p.contains('..') || p.startsWith('/') || p.startsWith('.') || !RegExp(r'^[\p{L}\p{N}._\- /]+$', unicode: true).hasMatch(p)) {
    return t('استخدم الحروف والأرقام و . _ - / بس', 'Use letters, digits and . _ - / only');
  }
  return null;
}

/// The editor language of a starter file, from its name.
String prjLanguageOf(String path) {
  final p = path.toLowerCase();
  if (p.endsWith('.py')) return 'python';
  if (p.endsWith('.cpp') || p.endsWith('.cc') || p.endsWith('.cxx') || p.endsWith('.h') || p.endsWith('.hpp')) return 'cpp';
  if (p.endsWith('.md')) return 'markdown';
  return 'text';
}

// ── the draft ────────────────────────────────────────────────────────────────

/// The editor's whole draft and where the wizard is. Every edit goes through [edit] (marks it unsaved); [save]
/// creates or PUTs the whole object and keeps the server's id / version / status / attachments.
class PrjEditorState extends ChangeNotifier {
  PrjEditorState({PrjProject? project, this.position = 1}) {
    final p = project;
    final d = p == null ? const PrjDraft() : PrjDraft.from(p);
    projectId = p?.id;
    version = p?.version ?? 0;
    status = p?.status ?? PrjStatus.draft;
    attachments = p?.attachments ?? const [];
    if (p != null && p.position > 0) position = p.position;
    title = d.title;
    brief = d.brief;
    description = d.description;
    mode = d.mode;
    teamMin = d.mode == PrjMode.group ? d.teamMin : 2;
    teamMax = d.mode == PrjMode.group ? d.teamMax : 4;
    formation = d.teamFormation;
    teamLockAt = d.teamLockAt;
    kinds = [...d.workspaceKinds];
    starters = [...d.starterFiles];
    requirements = [for (final r in d.requirements) ?PrjReqEdit.fromRequirement(r)];
    opensAt = d.opensAt;
    dueAt = d.dueAt;
    latePolicy = d.latePolicy;
    penaltyPct = d.latePenaltyPct;
    lateCutoffAt = d.lateCutoffAt;
    criteria = [...d.criteria];
    maxPoints = d.maxPoints;
    gradeSame = d.gradeModeSame;
    showRubric = d.showRubric;
    lockedVisibility = d.lockedVisibility;
    if (p != null) reached = 5;
  }

  int? projectId;
  int version = 0;
  PrjStatus status = PrjStatus.draft;
  List<PrjAttachment> attachments = const [];
  int position;

  String title = '';
  String brief = '';
  String description = '';
  PrjMode mode = PrjMode.individual;
  int teamMin = 2;
  int teamMax = 4;
  PrjTeamFormation formation = PrjTeamFormation.self;
  DateTime? teamLockAt;
  List<String> kinds = ['document'];
  List<PrjStarterFile> starters = [];
  List<PrjReqEdit> requirements = [];
  DateTime? opensAt;
  DateTime? dueAt;
  PrjLatePolicy latePolicy = PrjLatePolicy.none;
  double? penaltyPct;
  DateTime? lateCutoffAt;
  List<PrjCriterion> criteria = [];
  double maxPoints = 100;
  bool gradeSame = true;
  bool showRubric = true;
  String lockedVisibility = 'card';

  int step = 0;
  int reached = 0;
  bool saving = false;
  int _edits = 0;
  int _savedAt = 0;

  bool get isNew => projectId == null;
  bool get dirty => isNew || _edits != _savedAt;
  bool get isGroup => mode == PrjMode.group;
  bool get hidden => lockedVisibility == 'hidden';
  double get total => criteria.isEmpty ? maxPoints : prjRubricTotal(criteria);

  void edit(void Function(PrjEditorState s) change) {
    change(this);
    _edits++;
    notifyListeners();
  }

  void goTo(int i) {
    step = i.clamp(0, 5);
    if (step > reached) reached = step;
    notifyListeners();
  }

  /// The create / PUT body's source: EVERY field, whatever the step.
  PrjDraft toDraft() => PrjDraft(
        title: title,
        brief: brief,
        description: description,
        mode: mode,
        teamMin: teamMin,
        teamMax: teamMax,
        teamFormation: formation,
        teamLockAt: formation == PrjTeamFormation.self ? teamLockAt : null,
        workspaceKinds: kinds,
        starterFiles: starters,
        requirements: [for (final r in requirements) r.toRequirement()],
        opensAt: opensAt,
        dueAt: dueAt,
        latePolicy: latePolicy,
        latePenaltyPct: penaltyPct,
        lateCutoffAt: lateCutoffAt,
        criteria: criteria,
        maxPoints: criteria.isEmpty ? maxPoints : prjRubricTotal(criteria),
        gradeModeSame: gradeSame,
        showRubric: showRubric,
        lockedVisibility: lockedVisibility,
      );

  /// The first problem of step [i], or null.
  String? validate(int i) {
    switch (i) {
      case 0:
        if (title.trim().isEmpty) return t('اكتب عنوان المشروع', 'Give the project a title');
        if (title.trim().length > kPrjTitleMax) return t('العنوان أطول من $kPrjTitleMax حرفًا', 'The title is longer than $kPrjTitleMax characters');
        if (brief.trim().length > kPrjBriefMax) return t('النبذة أطول من $kPrjBriefMax حرفًا', 'The brief is longer than $kPrjBriefMax characters');
        if (description.length > kPrjDescriptionMax) return t('الوصف أطول من المسموح', 'The description is too long');
      case 2:
        if (isGroup) {
          if (teamMin < 2 || teamMax > kPrjTeamLimit || teamMin > teamMax) {
            return t('حجم الفريق من 2 إلى $kPrjTeamLimit، والأدنى ما يتعدى الأعلى', 'A team has 2 to $kPrjTeamLimit students, the minimum not above the maximum');
          }
        }
      case 3:
        if (kinds.isEmpty) return t('اختر نوع واحد على الأقل لمساحة العمل', 'Pick at least one workspace kind');
        final seen = <String>{};
        for (final f in starters) {
          final e = prjPathError(f.path);
          if (e != null) return '${f.path}: $e';
          if (!seen.add(f.path.trim())) return t('اسم الملف «${f.path}» مكرر', 'The file name “${f.path}” is used twice');
        }
        if (latePolicy == PrjLatePolicy.penalty) {
          if (dueAt == null) return t('حدّد موعد التسليم أول عشان ينحسب الخصم', 'Set the deadline first: the penalty counts from it');
          final p = penaltyPct ?? 0;
          if (p <= 0 || p > 100) return t('اكتب نسبة الخصم لكل يوم (1 إلى 100)', 'Give the penalty per day (1 to 100)');
          if (lateCutoffAt != null && !lateCutoffAt!.isAfter(dueAt!)) return t('آخر موعد للقبول يجي بعد موعد التسليم', 'The last accepted time comes after the deadline');
        }
      case 4:
        return prjRubricError(criteria, maxPoints);
    }
    return null;
  }

  /// The first step with a problem, or null.
  int? firstInvalid() {
    for (var i = 0; i < 5; i++) {
      if (validate(i) != null) return i;
    }
    return null;
  }

  /// Creates (no id yet) or PUTs the whole draft. Throws the server's [ApiException]; on `stale_version` the newest
  /// version is read first, so a second save goes through with the teacher's draft.
  Future<void> save(PrjApi api, int courseId) async {
    final at = _edits;
    saving = true;
    notifyListeners();
    try {
      final draft = toDraft();
      final id = projectId;
      final p = id == null ? await api.create(courseId, draft) : await api.update(courseId, id, draft, version: version);
      _apply(p);
      _savedAt = at;
    } on ApiException catch (e) {
      if (e.code == 'stale_version' && projectId != null) {
        try {
          version = (await api.get(courseId, projectId!)).version;
        } catch (_) {}
      }
      rethrow;
    } finally {
      saving = false;
      notifyListeners();
    }
  }

  /// The server's own fields; the teacher's text stays as typed (it may have changed while the call ran).
  void _apply(PrjProject p) {
    projectId = p.id;
    version = p.version;
    status = p.status;
    attachments = p.attachments;
    if (p.position > 0) position = p.position;
    final server = [for (final r in p.requirements) ?PrjReqEdit.fromRequirement(r)];
    if (server.length == requirements.length) {
      requirements = [
        for (var i = 0; i < requirements.length; i++)
          requirements[i].refId == server[i].refId && requirements[i].kind == server[i].kind
              ? PrjReqEdit(
                  kind: requirements[i].kind,
                  refId: requirements[i].refId,
                  through: requirements[i].through,
                  title: requirements[i].title,
                  labelAr: server[i].labelAr,
                  labelEn: server[i].labelEn,
                )
              : requirements[i],
      ];
    }
  }

  void setAttachments(PrjProject p) {
    attachments = p.attachments;
    version = p.version;
    notifyListeners();
  }
}

// ── the page ─────────────────────────────────────────────────────────────────

/// The wizard. Pops `true` when something was saved (the caller reloads its list).
class PrjEditorPage extends StatefulWidget {
  const PrjEditorPage({super.key, required this.courseId, required this.api, this.project, this.content, this.position = 1, this.initialStep = 0});

  final int courseId;
  final PrjApi api;

  /// The project to edit (the staff object); null = a new one.
  final PrjProject? project;

  /// Where the requirement pickers read the course's exams / lessons / materials.
  final PrjContentSource? content;

  /// The new project's place among the course's projects («مشروع الدورة ٢» in the locked preview).
  final int position;
  final int initialStep;

  @override
  State<PrjEditorPage> createState() => _PrjEditorPageState();
}

class _PrjEditorPageState extends State<PrjEditorPage> {
  late final PrjEditorState _s = PrjEditorState(project: widget.project, position: widget.position);
  late final PrjContentSource _content = widget.content ?? RemotePrjContentSource();
  late final _title = TextEditingController(text: _s.title);
  late final _brief = TextEditingController(text: _s.brief);
  late final _description = TextEditingController(text: _s.description);
  bool _savedOnce = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialStep > 0) _s.goTo(widget.initialStep);
    _s.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _s.removeListener(_changed);
    _s.dispose();
    _title.dispose();
    _brief.dispose();
    _description.dispose();
    super.dispose();
  }

  void _error(Object e) => showAppNotice(e is ApiException ? prjErrorMessage(e) : appErrorMessage(e), error: true);

  /// Checks the open step, then saves the draft when it changed. True when the wizard may move on.
  Future<bool> _saveStep() async {
    final err = _s.validate(_s.step);
    if (err != null) {
      showAppNotice(err, error: true);
      return false;
    }
    if (!_s.dirty) return true;
    try {
      await _s.save(widget.api, widget.courseId);
      _savedOnce = true;
      return true;
    } catch (e) {
      _error(e);
      return false;
    }
  }

  Future<void> _next() async {
    if (await _saveStep()) _s.goTo(_s.step + 1);
  }

  Future<void> _jump(int i) async {
    if (i == _s.step) return;
    if (i < _s.step) {
      _s.goTo(i);
      return;
    }
    if (await _saveStep()) _s.goTo(i);
  }

  Future<void> _finish() async {
    final bad = _s.firstInvalid();
    if (bad != null) {
      showAppNotice(_s.validate(bad)!, error: true);
      _s.goTo(bad);
      return;
    }
    if (_s.dirty) {
      try {
        await _s.save(widget.api, widget.courseId);
        _savedOnce = true;
      } catch (e) {
        _error(e);
        return;
      }
    }
    if (!mounted) return;
    if (_s.status == PrjStatus.draft || _s.status == PrjStatus.archived) {
      final ok = await appConfirm(context,
          message: _s.requirements.isEmpty && _s.opensAt == null
              ? t('انشر المشروع؟ يُفتح فورًا لكل طلاب الدورة.', 'Publish the project? It opens to every student of the course at once.')
              : t('انشر المشروع؟ يُفتح لكل طالب حين يُنجز المتطلبات.', 'Publish the project? It opens to each student once they meet the requirements.'),
          confirmLabel: t('انشر', 'Publish'));
      if (!ok || !mounted) return;
      try {
        await widget.api.transition(widget.courseId, _s.projectId!, 'publish');
      } catch (e) {
        _error(e);
        return;
      }
      showAppNotice(t('نُشر المشروع', 'The project is published'));
    } else {
      showAppNotice(t('حُفظ المشروع', 'The project is saved'));
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _addAttachment() async {
    if (_s.attachments.length >= kPrjAttachmentsMax) return;
    if (_s.isNew && !await _saveStep()) return;
    final picked = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: kPrjAttachmentExtensions);
    if (picked == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final bytes = await picked.readAsBytes();
      final p = await widget.api.addAttachment(widget.courseId, _s.projectId!, fileName: picked.name, bytes: bytes);
      _s.setAttachments(p);
      _savedOnce = true;
    } catch (e) {
      _error(e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _removeAttachment(PrjAttachment a) async {
    final ok = await appConfirm(context, danger: true, message: t('احذف «${a.name}»؟', 'Remove “${a.name}”?'), confirmLabel: t('احذف', 'Remove'));
    if (!ok || !mounted) return;
    try {
      _s.setAttachments(await widget.api.removeAttachment(widget.courseId, _s.projectId!, a.id));
    } catch (e) {
      _error(e);
    }
  }

  Future<void> _addRequirement() async {
    final r = await showPrjRequirementSheet(context, courseId: widget.courseId, source: _content, taken: _s.requirements);
    if (r != null) _s.edit((s) => s.requirements = [...s.requirements, r]);
  }

  Future<void> _starter([int? index]) async {
    final f = await showAppSheet<PrjStarterFile>(
        context, (_) => PrjStarterSheet(file: index == null ? null : _s.starters[index], kinds: _s.kinds));
    if (f == null) return;
    _s.edit((s) => s.starters = [
          for (var i = 0; i < s.starters.length; i++) i == index ? f : s.starters[i],
          if (index == null) f,
        ]);
  }

  String get _saveState {
    if (_s.saving) return t('يُحفظ…', 'Saving…');
    if (_s.isNew) return t('مسودة جديدة، للحين ما انحفظت', 'A new draft, not saved yet');
    if (_s.dirty) return t('تغييرات ما انحفظت', 'Unsaved changes');
    return t('${prjStatusLabel(_s.status)} · حُفظ', '${prjStatusLabel(_s.status)} · saved');
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final last = s.step == 5;
    final publish = s.status == PrjStatus.draft || s.status == PrjStatus.archived;
    return AppUnsavedGuard(
      dirty: !s.isNew && s.dirty || s.isNew && s.title.trim().isNotEmpty,
      child: BasePage(
        useWebCard: true,
        width: AppWidth.form,
        child: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppPageHeader(
              title: s.isNew && !_savedOnce ? t('مشروع جديد', 'New project') : t('تعديل المشروع', 'Edit project'),
              subtitle: _saveState,
              icon: Icons.rocket_launch_outlined,
              onBack: () => Navigator.maybePop(context, _savedOnce),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.xs),
              child: LayoutBuilder(
                builder: (context, box) => ExportFlowStepper(
                  labels: prjStepLabels(),
                  current: s.step,
                  reached: s.reached,
                  compact: box.maxWidth < _kFullStepper,
                  onTap: _jump,
                ),
              ),
            ),
            Expanded(
              child: ListView(
                key: ValueKey('prj.editor.step.${s.step}'),
                padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xl),
                children: [_body(s)],
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(border: Border(top: BorderSide(color: context.colors.divider, width: AppBorder.hairline))),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.sm),
                child: AppButtonRow(
                  primary: last
                      ? AppButton.primary(
                          key: const ValueKey('prj.editor.finish'),
                          label: publish ? t('انشر', 'Publish') : t('احفظ', 'Save'),
                          icon: publish ? Icons.send_rounded : Icons.check_rounded,
                          busy: s.saving,
                          onPressed: s.saving ? null : _finish,
                        )
                      : AppButton.primary(
                          key: const ValueKey('prj.editor.next'),
                          label: t('احفظ وتابع', 'Save and continue'),
                          trailingIcon: Icons.arrow_forward_rounded,
                          busy: s.saving,
                          onPressed: s.saving ? null : _next,
                        ),
                  secondary: [
                    if (s.step > 0)
                      AppButton.ghost(
                        key: const ValueKey('prj.editor.back'),
                        label: t('السابق', 'Back'),
                        onPressed: s.saving ? null : () => s.goTo(s.step - 1),
                      ),
                  ],
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _body(PrjEditorState s) => switch (s.step) {
        0 => _Basics(
            title: _title,
            brief: _brief,
            description: _description,
            attachments: s.attachments,
            uploading: _uploading,
            canAttach: s.attachments.length < kPrjAttachmentsMax,
            isNew: s.isNew,
            onTitle: (v) => s.edit((x) => x.title = v),
            onBrief: (v) => s.edit((x) => x.brief = v),
            onDescription: (v) => s.edit((x) => x.description = v),
            onAdd: _addAttachment,
            onRemove: _removeAttachment,
          ),
        1 => _Requirements(
            s: s,
            onAdd: _addRequirement,
            onPickOpens: () async {
              final d = await pickPrjDateTime(context, s.opensAt);
              if (d != null) s.edit((x) => x.opensAt = d);
            },
          ),
        2 => _Team(s: s),
        3 => _Workspace(
            s: s,
            onStarter: _starter,
            onPick: (current, set) async {
              final d = await pickPrjDateTime(context, current);
              if (d != null) s.edit((x) => set(d));
            },
          ),
        4 => _Grading(s: s),
        _ => _Review(s: s, onEdit: (i) => s.goTo(i)),
      };
}

// ── shared bits ──────────────────────────────────────────────────────────────

/// A radio-like option: a paper card, the primary wash and edge when chosen.
class PrjChoice extends StatelessWidget {
  const PrjChoice({super.key, required this.title, required this.selected, required this.onTap, this.subtitle, this.icon});
  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? c.primaryWash : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardAll,
          side: BorderSide(color: selected ? c.primary : c.divider, width: selected ? AppBorder.strong : AppBorder.hairline),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.cardAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: Row(children: [
                Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    size: AppIconSize.md, color: selected ? c.primary : c.textLight),
                AppSpace.gapSm,
                if (icon != null) ...[
                  Icon(icon, size: AppIconSize.md, color: selected ? c.primary : c.textMedium),
                  AppSpace.gapXs,
                ],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: AppType.bodyStrong(context)),
                    if (subtitle != null) Text(subtitle!, style: AppType.meta(context)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A list of [PrjChoice]s, 8 apart.
class _Choices extends StatelessWidget {
  const _Choices({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) AppSpace.gapXs, children[i]],
      ]);
}

/// A date-and-time «field»: the label, a button with the AppTime text, and «امسح» when it is set.
class PrjDateField extends StatelessWidget {
  const PrjDateField({super.key, required this.label, required this.value, required this.onPick, this.onClear, this.helper, this.empty});
  final String label;
  final DateTime? value;
  final VoidCallback onPick;
  final VoidCallback? onClear;
  final String? helper;
  final String? empty;

  @override
  Widget build(BuildContext context) {
    final v = value;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppFieldLabel(label),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          AppButton.secondary(
            label: v == null ? (empty ?? t('اختر الموعد', 'Pick a time')) : AppTime.dateTime(v),
            icon: Icons.event_outlined,
            onPressed: onPick,
          ),
          if (v != null && onClear != null) AppButton.ghost(label: t('امسح', 'Clear'), onPressed: onClear),
        ]),
        if (helper != null) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(helper!, style: AppType.meta(context)),
        ],
      ]),
    );
  }
}

String prjFileSize(int bytes) {
  if (bytes >= 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  if (bytes >= 1024) return '${(bytes / 1024).round()} KB';
  return '$bytes B';
}

// ── 1 basics ─────────────────────────────────────────────────────────────────

class _Basics extends StatelessWidget {
  const _Basics({
    required this.title,
    required this.brief,
    required this.description,
    required this.attachments,
    required this.uploading,
    required this.canAttach,
    required this.isNew,
    required this.onTitle,
    required this.onBrief,
    required this.onDescription,
    required this.onAdd,
    required this.onRemove,
  });

  final TextEditingController title, brief, description;
  final List<PrjAttachment> attachments;
  final bool uploading, canAttach, isNew;
  final ValueChanged<String> onTitle, onBrief, onDescription;
  final Future<void> Function() onAdd;
  final ValueChanged<PrjAttachment> onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppField(
        key: const ValueKey('prj.editor.title'),
        controller: title,
        label: t('عنوان المشروع', 'Project title'),
        hint: t('مثل: آلة حاسبة بلغة بايثون', 'e.g. A calculator in Python'),
        required: true,
        maxLength: kPrjTitleMax,
        onChanged: onTitle,
      ),
      AppField(
        key: const ValueKey('prj.editor.brief'),
        controller: brief,
        label: t('نبذة قصيرة', 'Short brief'),
        hint: t('سطر أو سطرين عن وش بيبني الطالب', 'A line or two on what the student builds'),
        helper: t('تطلع في بطاقة المشروع بعد ما ينفتح', 'Shown on the project card once it opens'),
        maxLines: 3,
        maxLength: kPrjBriefMax,
        onChanged: onBrief,
      ),
      AppField(
        key: const ValueKey('prj.editor.description'),
        controller: description,
        label: t('الوصف الكامل', 'Full description'),
        hint: t('المطلوب بالتفصيل، والخطوات، وما يُسلَّم', 'What is asked in detail, the steps, what to hand in'),
        helper: t('يقبل تنسيق Markdown: # عنوان، **غامق**، - قائمة، `كود`', 'Markdown works: # heading, **bold**, - list, `code`'),
        maxLines: 10,
        maxLength: kPrjDescriptionMax,
        onChanged: onDescription,
      ),
      AppSection(
        title: t('المرفقات', 'Attachments'),
        subtitle: t('PDF وصور وWord وExcel وPowerPoint وZIP · حتى $kPrjAttachmentsMax ملفات، 25 MB للملف',
            'PDF, images, Word, Excel, PowerPoint, ZIP · up to $kPrjAttachmentsMax files, 25 MB each'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final a in attachments)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: AppCard(
                key: ValueKey('prj.editor.attachment.${a.id}'),
                padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.xxs, AppSpace.xxs, AppSpace.xxs),
                child: Row(children: [
                  Icon(Icons.attach_file_rounded, size: AppIconSize.md, color: c.textMedium),
                  AppSpace.gapSm,
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(a.name, style: AppType.row(context), maxLines: 1, overflow: TextOverflow.ellipsis),
                      if (a.size > 0) Text(prjFileSize(a.size), style: AppType.meta(context)),
                    ]),
                  ),
                  AppIconButton(icon: Icons.delete_outline_rounded, tooltip: t('احذف المرفق', 'Remove the attachment'), danger: true, onPressed: () => onRemove(a)),
                ]),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.tonal(
              key: const ValueKey('prj.editor.attach'),
              label: t('أضف مرفقًا', 'Add an attachment'),
              icon: Icons.upload_file_rounded,
              busy: uploading,
              onPressed: canAttach && !uploading ? onAdd : null,
            ),
          ),
          if (isNew) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(t('المسودة تنحفظ أول وبعدين ينرفع الملف', 'The draft is saved first, then the file is uploaded'), style: AppType.meta(context)),
          ],
        ]),
      ),
    ]);
  }
}

// ── 2 requirements ───────────────────────────────────────────────────────────

class _Requirements extends StatelessWidget {
  const _Requirements({required this.s, required this.onAdd, required this.onPickOpens});
  final PrjEditorState s;
  final VoidCallback onAdd;
  final VoidCallback onPickOpens;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppSection(
          spaceAbove: false,
          title: t('ما يجب إنجازه قبل الفتح', 'What must be done before it opens'),
          subtitle: t('يُفتح المشروع لكل طالب تلقائيًا حين يُنجزها كلها', 'The project opens to each student by itself once they complete them all'),
          child: PrjRequirementList(
            items: s.requirements,
            onAdd: onAdd,
            onRemove: (i) => s.edit((x) => x.requirements = [...x.requirements]..removeAt(i)),
            onThrough: (i, v) => s.edit((x) => x.requirements = [
                  for (var j = 0; j < x.requirements.length; j++) j == i ? x.requirements[j].withThrough(v) : x.requirements[j],
                ]),
          ),
        ),
        AppSection(
          title: t('موعد الفتح', 'Opening time'),
          child: PrjDateField(
            label: t('لا يُفتح قبل (اختياري)', 'Not before (optional)'),
            value: s.opensAt,
            empty: t('بلا موعد', 'No time'),
            helper: t('شرط إضافي مع المتطلبات', 'One more condition, with the requirements'),
            onPick: onPickOpens,
            onClear: () => s.edit((x) => x.opensAt = null),
          ),
        ),
        AppSection(
          title: t('قبل الفتح', 'Before it opens'),
          child: _Choices(children: [
            PrjChoice(
              key: const ValueKey('prj.editor.visibility.card'),
              title: t('بطاقة مقفلة', 'A locked card'),
              subtitle: t('الطالب يشوف «مشروع الدورة» مقفل ووش يفتحه، بدون عنوان ولا تفاصيل', 'Students see a locked «course project» and what opens it — no title, no details'),
              icon: Icons.lock_outline_rounded,
              selected: !s.hidden,
              onTap: () => s.edit((x) => x.lockedVisibility = 'card'),
            ),
            PrjChoice(
              key: const ValueKey('prj.editor.visibility.hidden'),
              title: t('مخفي تمامًا', 'Fully hidden'),
              subtitle: t('الطالب ما يشوف شي لين ينفتح له', 'Students see nothing until it opens for them'),
              icon: Icons.visibility_off_outlined,
              selected: s.hidden,
              onTap: () => s.edit((x) => x.lockedVisibility = 'hidden'),
            ),
          ]),
        ),
      ]);
}

// ── 3 team ───────────────────────────────────────────────────────────────────

class _Team extends StatelessWidget {
  const _Team({required this.s});
  final PrjEditorState s;

  @override
  Widget build(BuildContext context) {
    final min = AppNumberField(
      key: const ValueKey('prj.editor.team_min'),
      initialValue: s.teamMin,
      label: t('أقل عدد', 'Smallest team'),
      min: 2,
      max: kPrjTeamLimit,
      onChanged: (v) {
        if (v != null) s.edit((x) => x.teamMin = v.toInt());
      },
    );
    final max = AppNumberField(
      key: const ValueKey('prj.editor.team_max'),
      initialValue: s.teamMax,
      label: t('أكبر عدد', 'Largest team'),
      min: 2,
      max: kPrjTeamLimit,
      onChanged: (v) {
        if (v != null) s.edit((x) => x.teamMax = v.toInt());
      },
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppTabs(
        expand: true,
        items: [
          AppTabItem(prjModeLabel(PrjMode.individual), icon: Icons.person_outline_rounded),
          AppTabItem(prjModeLabel(PrjMode.group), icon: Icons.groups_2_outlined),
        ],
        index: s.isGroup ? 1 : 0,
        onChanged: (i) => s.edit((x) => x.mode = i == 1 ? PrjMode.group : PrjMode.individual),
      ),
      AppSpace.gapSm,
      Text(
        s.isGroup
            ? t('يعمل الفريق في مساحة عمل واحدة، ويُسلّم أي عضو باسم الفريق', 'A team shares one workspace; any member submits for the team')
            : t('لكل طالب مساحة عمل وتسليم خاصان به', 'Each student has their own workspace and submission'),
        style: AppType.body(context).copyWith(color: context.colors.textMedium),
      ),
      if (s.isGroup) ...[
        AppSection(
          title: t('حجم الفريق', 'Team size'),
          child: LayoutBuilder(
            builder: (context, box) => box.maxWidth < _kTwoFields
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [min, max])
                : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: min), AppSpace.gapSm, Expanded(child: max)]),
          ),
        ),
        AppSection(
          title: t('تكوين الفرق', 'Forming the teams'),
          child: _Choices(children: [
            PrjChoice(
              key: const ValueKey('prj.editor.formation.self'),
              title: t('يكوّنها الطلاب', 'Students form them'),
              subtitle: t('ينشئ طالب فريقًا ويشارك رمزًا من 6 أحرف مع زملائه', 'A student creates a team and shares a 6-character code'),
              icon: Icons.key_outlined,
              selected: s.formation == PrjTeamFormation.self,
              onTap: () => s.edit((x) => x.formation = PrjTeamFormation.self),
            ),
            PrjChoice(
              key: const ValueKey('prj.editor.formation.teacher'),
              title: t('يحددها المعلم', 'The teacher sets them'),
              subtitle: t('تضيف الطلاب إلى الفرق من صفحة الفرق', 'You place students in teams from the Teams page'),
              icon: Icons.how_to_reg_outlined,
              selected: s.formation == PrjTeamFormation.teacher,
              onTap: () => s.edit((x) => x.formation = PrjTeamFormation.teacher),
            ),
            PrjChoice(
              key: const ValueKey('prj.editor.formation.random'),
              title: t('توزيع عشوائي', 'Random split'),
              subtitle: t('زر واحد يوزّع من فُتح لهم المشروع على فرق', 'One button splits the students it is open to into teams'),
              icon: Icons.shuffle_rounded,
              selected: s.formation == PrjTeamFormation.random,
              onTap: () => s.edit((x) => x.formation = PrjTeamFormation.random),
            ),
          ]),
        ),
        if (s.formation == PrjTeamFormation.self) ...[
          AppSpace.gapSm,
          PrjDateField(
            label: t('يُغلق الانضمام في (اختياري)', 'Joining closes at (optional)'),
            value: s.teamLockAt,
            empty: t('يبقى مفتوح لين التسليم', 'Open until a submission'),
            onPick: () async {
              final d = await pickPrjDateTime(context, s.teamLockAt);
              if (d != null) s.edit((x) => x.teamLockAt = d);
            },
            onClear: () => s.edit((x) => x.teamLockAt = null),
          ),
        ],
        AppSection(
          title: t('الدرجة', 'The grade'),
          subtitle: t('الاختيار الافتراضي عند التصحيح، ويمكن تغييره لكل فريق', 'The default when grading; it can change per team'),
          child: _Choices(children: [
            PrjChoice(
              key: const ValueKey('prj.editor.grade.same'),
              title: t('درجة واحدة للفريق كله', 'One grade for the whole team'),
              selected: s.gradeSame,
              onTap: () => s.edit((x) => x.gradeSame = true),
            ),
            PrjChoice(
              key: const ValueKey('prj.editor.grade.individual'),
              title: t('درجة لكل طالب', 'A grade for each student'),
              selected: !s.gradeSame,
              onTap: () => s.edit((x) => x.gradeSame = false),
            ),
          ]),
        ),
      ],
    ]);
  }
}

// ── 4 workspace & delivery ───────────────────────────────────────────────────

class _Workspace extends StatelessWidget {
  const _Workspace({required this.s, required this.onStarter, required this.onPick});
  final PrjEditorState s;
  final Future<void> Function([int? index]) onStarter;
  final Future<void> Function(DateTime? current, void Function(DateTime d) set) onPick;

  IconData _kindIcon(String k) => switch (k) {
        'python' || 'cpp' => Icons.code_rounded,
        'document' => Icons.description_outlined,
        _ => Icons.folder_open_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final codeOrDoc = s.kinds.any((k) => k != 'files');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppSection(
        spaceAbove: false,
        title: t('ما يكتبه الطالب', 'What the student works in'),
        subtitle: t('اختر نوعًا أو أكثر: كود يُشغَّل، أو مستند، أو ملفات يرفعها', 'Pick one or more: code that runs, a document, or files to upload'),
        child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final k in kPrjWorkspaceKinds)
            AppChip(
              key: ValueKey('prj.editor.kind.$k'),
              label: prjKindLabel(k),
              icon: _kindIcon(k),
              selected: s.kinds.contains(k),
              onTap: () => s.edit((x) => x.kinds = x.kinds.contains(k) ? ([...x.kinds]..remove(k)) : [...x.kinds, k]),
            ),
        ]),
      ),
      if (s.kinds.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Text(t('اختر نوعًا واحدًا على الأقل', 'Pick at least one'), style: AppType.meta(context).copyWith(color: c.danger)),
        ),
      if (codeOrDoc)
        AppSection(
          title: t('ملفات البداية', 'Starter files'),
          subtitle: t('تُنسخ إلى مساحة عمل كل فريق عند إنشائه', 'Copied into every team\'s workspace when it is created'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < s.starters.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: AppCard(
                  key: ValueKey('prj.editor.starter.$i'),
                  onTap: () => onStarter(i),
                  padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.xxs, AppSpace.xxs, AppSpace.xxs),
                  child: Row(children: [
                    Icon(Icons.insert_drive_file_outlined, size: AppIconSize.md, color: c.textMedium),
                    AppSpace.gapSm,
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.starters[i].path, textDirection: TextDirection.ltr, style: AppType.row(context), maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(t('${s.starters[i].content.split('\n').length} سطر', '${s.starters[i].content.split('\n').length} lines'), style: AppType.meta(context)),
                      ]),
                    ),
                    AppIconButton(
                      icon: Icons.delete_outline_rounded,
                      tooltip: t('احذف الملف', 'Remove the file'),
                      danger: true,
                      onPressed: () => s.edit((x) => x.starters = [...x.starters]..removeAt(i)),
                    ),
                  ]),
                ),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.tonal(
                key: const ValueKey('prj.editor.starter.add'),
                label: t('أضف ملف بداية', 'Add a starter file'),
                icon: Icons.note_add_outlined,
                onPressed: () => onStarter(),
              ),
            ),
          ]),
        ),
      AppSection(
        title: t('موعد التسليم', 'Deadline'),
        child: PrjDateField(
          label: t('آخر موعد للتسليم', 'Hand in by'),
          value: s.dueAt,
          empty: t('بلا موعد', 'No deadline'),
          helper: t('تقدر تعطي فريق موعد خاص من صفحة الفرق', 'A team can get its own deadline from the Teams page'),
          onPick: () => onPick(s.dueAt, (d) => s.dueAt = d),
          onClear: () => s.edit((x) => x.dueAt = null),
        ),
      ),
      AppSection(
        title: t('بعد الموعد', 'After the deadline'),
        child: _Choices(children: [
          PrjChoice(
            key: const ValueKey('prj.editor.late.none'),
            title: t('ما ينقبل بعد الموعد', 'Nothing after the deadline'),
            selected: s.latePolicy == PrjLatePolicy.none,
            onTap: () => s.edit((x) => x.latePolicy = PrjLatePolicy.none),
          ),
          PrjChoice(
            key: const ValueKey('prj.editor.late.accept'),
            title: t('يُقبل ويُعلَّم متأخرًا', 'Accepted, marked late'),
            selected: s.latePolicy == PrjLatePolicy.accept,
            onTap: () => s.edit((x) => x.latePolicy = PrjLatePolicy.accept),
          ),
          PrjChoice(
            key: const ValueKey('prj.editor.late.penalty'),
            title: t('خصم نسبة لكل يوم', 'A penalty per day'),
            subtitle: t('يحسبه الخادم ويظهر سطرًا مستقلًا في الدرجة', 'The server counts it; it shows as its own line in the grade'),
            selected: s.latePolicy == PrjLatePolicy.penalty,
            onTap: () => s.edit((x) => x.latePolicy = PrjLatePolicy.penalty),
          ),
        ]),
      ),
      if (s.latePolicy == PrjLatePolicy.penalty) ...[
        AppSpace.gapSm,
        AppNumberField.plain(
          key: const ValueKey('prj.editor.penalty'),
          initialValue: s.penaltyPct,
          label: t('الخصم لكل يوم', 'Penalty per day'),
          unit: '%',
          min: 1,
          max: 100,
          decimals: 1,
          onChanged: (v) => s.edit((x) => x.penaltyPct = v?.toDouble()),
        ),
        PrjDateField(
          label: t('آخر موعد يُقبل فيه (اختياري)', 'Last accepted time (optional)'),
          value: s.lateCutoffAt,
          empty: t('بلا حد', 'No limit'),
          onPick: () => onPick(s.lateCutoffAt, (d) => s.lateCutoffAt = d),
          onClear: () => s.edit((x) => x.lateCutoffAt = null),
        ),
      ],
    ]);
  }
}

/// A starter file: its name (LTR) and content. Pops the [PrjStarterFile].
class PrjStarterSheet extends StatefulWidget {
  const PrjStarterSheet({super.key, this.file, this.kinds = const []});
  final PrjStarterFile? file;
  final List<String> kinds;

  @override
  State<PrjStarterSheet> createState() => _PrjStarterSheetState();
}

class _PrjStarterSheetState extends State<PrjStarterSheet> {
  late final _path = TextEditingController(text: widget.file?.path ?? _defaultName());
  late final _content = TextEditingController(text: widget.file?.content ?? '');
  String? _error;

  String _defaultName() => widget.kinds.contains('python')
      ? 'main.py'
      : widget.kinds.contains('cpp')
          ? 'main.cpp'
          : 'notes.md';

  @override
  void dispose() {
    _path.dispose();
    _content.dispose();
    super.dispose();
  }

  void _save() {
    final e = prjPathError(_path.text);
    if (e != null) {
      setState(() => _error = e);
      return;
    }
    final path = _path.text.trim();
    Navigator.of(context).pop(PrjStarterFile(path: path, language: prjLanguageOf(path), content: _content.text));
  }

  @override
  Widget build(BuildContext context) => AppSheetContent(
        title: widget.file == null ? t('ملف بداية', 'Starter file') : t('تعديل ملف البداية', 'Edit the starter file'),
        icon: Icons.note_add_outlined,
        footer: AppButtonRow(
          primary: AppButton.primary(key: const ValueKey('prj.starter.save'), label: t('احفظ', 'Save'), onPressed: _save),
          secondary: [AppButton.ghost(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.of(context).pop())],
        ),
        children: [
          AppField(
            key: const ValueKey('prj.starter.path'),
            controller: _path,
            label: t('اسم الملف', 'File name'),
            hint: 'main.py',
            ltr: true,
            required: true,
            maxLength: 120,
            errorText: _error,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          AppField(
            key: const ValueKey('prj.starter.content'),
            controller: _content,
            label: t('المحتوى', 'Content'),
            ltr: true,
            maxLines: 12,
          ),
        ],
      );
}

// ── 5 grading ────────────────────────────────────────────────────────────────

class _Grading extends StatelessWidget {
  const _Grading({required this.s});
  final PrjEditorState s;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppSection(
          spaceAbove: false,
          title: t('معايير التقييم', 'Grading criteria'),
          subtitle: t('درجة المشروع مجموع المعايير', 'The project\'s grade is their sum'),
          child: PrjRubricEditor(
            criteria: s.criteria,
            maxPoints: s.maxPoints,
            onChanged: (v) => s.edit((x) => x.criteria = v),
            onMaxPoints: (v) => s.edit((x) => x.maxPoints = v),
          ),
        ),
        AppSpace.gapMd,
        AppSwitchTile(
          key: const ValueKey('prj.editor.show_rubric'),
          title: t('اعرض المعايير للطلاب', 'Show the criteria to students'),
          subtitle: t('الطالب يشوفها قبل التسليم، ويشوف درجة كل معيار بعد النشر', 'Students see them before submitting, and each criterion\'s score once published'),
          icon: Icons.checklist_rounded,
          value: s.showRubric,
          onChanged: (v) => s.edit((x) => x.showRubric = v),
        ),
      ]);
}

// ── 6 review ─────────────────────────────────────────────────────────────────

class _Review extends StatelessWidget {
  const _Review({required this.s, required this.onEdit});
  final PrjEditorState s;
  final ValueChanged<int> onEdit;

  @override
  Widget build(BuildContext context) {
    final labels = prjStepLabels();
    final kinds = s.kinds.map(prjKindLabel).join('، ');
    final lines = <(int, String, String)>[
      (0, labels[0], s.title.trim().isEmpty ? t('بدون عنوان', 'No title') : s.title.trim()),
      (
        1,
        labels[1],
        s.requirements.isEmpty && s.opensAt == null
            ? t('يُفتح فور النشر', 'Opens on publishing')
            : t('${s.requirements.length} متطلبات${s.opensAt == null ? '' : ' · من ${AppTime.dateTime(s.opensAt!)}'}',
                '${s.requirements.length} requirements${s.opensAt == null ? '' : ' · from ${AppTime.dateTime(s.opensAt!)}'}'),
      ),
      (
        2,
        labels[2],
        s.isGroup ? '${prjModeLabel(PrjMode.group)} · ${s.teamMin}–${s.teamMax} · ${prjFormationLabel(s.formation)}' : prjModeLabel(PrjMode.individual),
      ),
      (3, labels[3], '$kinds · ${s.dueAt == null ? t('بلا موعد', 'No deadline') : AppTime.dateTime(s.dueAt!)} · ${prjLatePolicyLabel(s.latePolicy)}'),
      (4, labels[4], t('${prjNum(s.total)} درجة · ${s.criteria.length} معايير', '${prjNum(s.total)} points · ${s.criteria.length} criteria')),
    ];
    final locked = s.requirements.isNotEmpty || s.opensAt != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
        child: Column(children: [
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) Divider(height: AppBorder.hairline, color: context.colors.divider),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(lines[i].$2, style: AppType.meta(context)),
                    Text(lines[i].$3, style: AppType.row(context), maxLines: 2, overflow: TextOverflow.ellipsis),
                  ]),
                ),
                AppButton.ghost(
                  key: ValueKey('prj.editor.review.edit.${lines[i].$1}'),
                  label: t('عدّل', 'Edit'),
                  size: AppButtonSize.sm,
                  onPressed: () => onEdit(lines[i].$1),
                ),
              ]),
            ),
          ],
        ]),
      ),
      AppSection(
        title: t('كما يراه الطالب', 'As a student sees it'),
        subtitle: locked
            ? t('قبل أن يُنجز المتطلبات، ثم بعد الفتح', 'Before they meet the requirements, then once it opens')
            : t('بدون متطلبات: الطالب يشوفه مفتوح أول ما ينتشر', 'No requirements: students see it open on publishing'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (locked) ...[
            Text(t('قبل الفتح', 'Before it opens'), style: AppType.label(context)),
            AppSpace.gapXs,
            PrjLockedPreview(
              position: s.position,
              hidden: s.hidden,
              lines: [for (final r in s.requirements) r.sentence],
              opensAt: s.opensAt,
            ),
            AppSpace.gapMd,
            Text(t('بعد الفتح', 'Once open'), style: AppType.label(context)),
            AppSpace.gapXs,
          ],
          PrjUnlockedPreview(
            title: s.title,
            brief: s.brief,
            mode: s.mode,
            dueAt: s.dueAt,
            maxPoints: s.total,
            attachments: s.attachments.length,
          ),
        ]),
      ),
    ]);
  }
}

// ── the two previews (plain values) ──────────────────────────────────────────

/// What a locked student sees: «مشروع الدورة ١ — مقفل», the requirement lines unticked, «٠ من ٢», and NOTHING of
/// the project itself. [hidden]: the note that nothing at all is shown.
class PrjLockedPreview extends StatelessWidget {
  const PrjLockedPreview({super.key, required this.position, required this.lines, this.opensAt, this.hidden = false});
  final int position;
  final List<String> lines;
  final DateTime? opensAt;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (hidden) {
      return AppCard(
        key: const ValueKey('prj.preview.hidden'),
        variant: AppCardVariant.flat,
        child: Row(children: [
          Icon(Icons.visibility_off_outlined, size: AppIconSize.lg, color: c.textMedium),
          AppSpace.gapSm,
          Expanded(
            child: Text(t('ما يطلع للطالب أي شي عن هذا المشروع لين ينفتح له', 'Students see nothing of this project until it opens for them'),
                style: AppType.body(context).copyWith(color: c.textMedium)),
          ),
        ]),
      );
    }
    final total = lines.length + (opensAt == null ? 0 : 1);
    return AppCard(
      key: const ValueKey('prj.preview.locked'),
      variant: AppCardVariant.flat,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: AppTouch.min - AppSpace.xxs,
            height: AppTouch.min - AppSpace.xxs,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c.inputBg),
            child: Icon(Icons.lock_outline_rounded, size: AppIconSize.md, color: c.textMedium),
          ),
          AppSpace.gapSm,
          Expanded(child: Text(t('مشروع الدورة $position', 'Course project $position'), style: AppType.section(context))),
          AppStatusBadge(label: t('مقفل', 'Locked'), tone: AppTone.neutral, dense: true),
        ]),
        AppSpace.gapSm,
        for (final l in lines) _PreviewLine(text: l),
        if (opensAt != null) _PreviewLine(text: t('يُفتح في ${AppTime.dateTime(opensAt!)}', 'Opens on ${AppTime.dateTime(opensAt!)}')),
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(prjUnlockedOf(0, total), style: AppType.label(context).copyWith(color: c.textDark)),
          Text(t('يُفتح تلقائيًا عند إتمام المتطلبات', 'Opens by itself once the requirements are met'), style: AppType.meta(context)),
        ]),
      ]),
    );
  }
}

class _PreviewLine extends StatelessWidget {
  const _PreviewLine({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xxs),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.radio_button_unchecked_rounded, size: AppIconSize.sm, color: context.colors.textLight),
          AppSpace.gapXs,
          Expanded(child: Text(text, style: AppType.body(context))),
        ]),
      );
}

/// What an unlocked student sees on the course page: title, brief, mode · deadline · points, «لم يُسلَّم», and the
/// workspace button (inert here).
class PrjUnlockedPreview extends StatelessWidget {
  const PrjUnlockedPreview({super.key, required this.title, this.brief = '', this.mode = PrjMode.individual, this.dueAt, this.maxPoints = 0, this.attachments = 0});
  final String title;
  final String brief;
  final PrjMode mode;
  final DateTime? dueAt;
  final double maxPoints;
  final int attachments;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('prj.preview.unlocked'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(title.trim().isEmpty ? t('عنوان المشروع', 'Project title') : title.trim(),
                style: AppType.section(context), maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          AppSpace.gapXs,
          AppStatusBadge(label: prjStateLabel(PrjState.notSubmitted), tone: AppTone.neutral, dense: true),
        ]),
        if (brief.trim().isNotEmpty) ...[
          AppSpace.gapXs,
          Text(brief.trim(), style: AppType.body(context).copyWith(color: c.textMedium), maxLines: 3, overflow: TextOverflow.ellipsis),
        ],
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
          AppStatusBadge(
            label: prjModeLabel(mode),
            tone: AppTone.info,
            icon: mode == PrjMode.group ? Icons.groups_2_outlined : Icons.person_outline_rounded,
            dense: true,
          ),
          AppStatusBadge(
            label: dueAt == null ? t('بلا موعد', 'No deadline') : t('التسليم ${AppTime.dateTime(dueAt!)}', 'Due ${AppTime.dateTime(dueAt!)}'),
            tone: AppTone.warning,
            icon: Icons.event_outlined,
            dense: true,
          ),
          if (maxPoints > 0) AppStatusBadge(label: t('${prjNum(maxPoints)} درجة', '${prjNum(maxPoints)} points'), tone: AppTone.neutral, dense: true),
          if (attachments > 0) AppStatusBadge(label: t('$attachments مرفقات', '$attachments attachments'), tone: AppTone.neutral, icon: Icons.attach_file_rounded, dense: true),
        ]),
        AppSpace.gapMd,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ExcludeSemantics(
            child: IgnorePointer(
              child: AppButton.primary(label: t('افتح مساحة العمل', 'Open the workspace'), icon: Icons.terminal_rounded, onPressed: () {}),
            ),
          ),
        ),
      ]),
    );
  }
}

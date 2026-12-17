// lib/features/org/showcase/sc_submit_wizard.dart — «أضف مشروعك» / «رشّح مشروعًا» (SHOWCASE_PLAN §6.4): five steps, the
// server keeps a draft after every step. The rules (what blocks a step, what a step sends) are plain functions at the
// top so the tests need no widgets; the page is [ScSubmitWizardPage] over an [ScApi].
//
//   0 الأساسيات · 1 الفريق والمشرف · 2 الصور والملفات · 3 الروابط والوسوم · 4 المراجعة والإرسال
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_image_cropper.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../admin/admin_common.dart' show t;
import '../org_page_header.dart';
import '../org_v3.dart' show orgCall;
import 'sc_api.dart';
import 'sc_consent_card.dart';
import 'sc_media_upload.dart';
import 'sc_models.dart';
import 'sc_texts.dart';

const scWizardSteps = 5;

String scWizardStepTitle(int step) => switch (step) {
      0 => t('الأساسيات', 'Basics'),
      1 => t('الفريق والمشرف', 'Team and supervisor'),
      2 => t('الصور والملفات', 'Images and files'),
      3 => t('الروابط والوسوم', 'Links and tags'),
      _ => t('المراجعة والإرسال', 'Review and send'),
    };

// ── rules ───────────────────────────────────────────────────────────────────

/// What the steps look at.
class ScWizardInput {
  const ScWizardInput({
    this.title = '',
    this.summary = '',
    this.description = '',
    this.year,
    this.team = const [],
    this.supervisorId,
    this.hideNames = false,
    this.tags = const [],
    this.links = const [],
    this.hasCover = false,
    this.requireSupervisor = false,
    this.nominate = false,
    this.pledged = false,
    this.pendingConsents = 0,
  });

  final String title;
  final String summary;
  final String description;
  final int? year;
  final List<ScMember> team;
  final int? supervisorId;
  final bool hideNames;
  final List<String> tags;
  final List<ScLink> links;
  final bool hasCover;
  final bool requireSupervisor;
  final bool nominate;
  final bool pledged;
  final int pendingConsents;

  int get students => team.where((m) => m.isStudent).length;
}

/// The sentence that stops [step] from moving on, or null.
String? scWizardProblem(int step, ScWizardInput i) {
  switch (step) {
    case 0:
      if (i.title.trim().length < 3) return t('اكتب عنوانًا للمشروع (3 أحرف على الأقل)', 'Write a project title (at least 3 letters)');
      if (i.summary.trim().isEmpty) return t('اكتب نبذة قصيرة عن المشروع', 'Write a short summary of the project');
      if (i.summary.trim().length > 300) return t('النبذة أطول من 300 حرف', 'The summary is longer than 300 characters');
    case 1:
      if (i.nominate && i.students == 0) return t('اختر طالبًا واحدًا على الأقل لترشيحه', 'Choose at least one student to nominate');
      if (i.requireSupervisor && i.supervisorId == null) return t('اختر مشرفًا على المشروع', 'Choose a supervisor for the project');
    case 2:
      if (!i.hasCover) return scCodeTexts()['cover_required'];
    case 3:
      if (i.links.any((l) => !l.valid)) return scCodeTexts()['link_invalid'];
    case 4:
      if (i.pendingConsents > 0) return scCodeTexts()['consent_pending'];
      if (!i.pledged) return t('أقرّ بأن العمل من إنجاز الفريق قبل الإرسال', 'Confirm the work is the team’s own before sending');
  }
  return null;
}

/// What a step saves on the server (null: the step saves nothing through the draft routes; media has its own).
ScDraft? scDraftForStep(int step, ScWizardInput i, {int? version}) {
  switch (step) {
    case 0:
      return ScDraft(
        title: i.title.trim(),
        summary: i.summary.trim(),
        description: i.description.trim(),
        year: i.year,
        nominate: i.nominate,
        version: version,
      );
    case 1:
      // no supervisor picked: an explicit null, so a removed supervisor is cleared on the server
      return ScDraft(team: i.team, supervisorId: i.supervisorId, hideNames: i.hideNames, version: version,
          clear: {if (i.supervisorId == null) 'supervisor_id'});
    case 3:
      return ScDraft(tags: ScDraft.normaliseTags(i.tags), links: [for (final l in i.links) if (l.url.trim().isNotEmpty) l], version: version);
  }
  return null;
}

// ── the page ────────────────────────────────────────────────────────────────

class ScSubmitWizardPage extends StatelessWidget {
  const ScSubmitWizardPage({
    super.key,
    required this.api,
    this.settings = const ScSettings(),
    this.nominate = false,
    this.initial,
    this.userId,
    this.onDone,
    this.picker = scPickFiles,
    this.videoPut = scRawPut,
    this.initialStep = 0,
  });

  final ScApi api;
  final ScSettings settings;

  /// A supervisor nominating a project («رشّح مشروعًا»).
  final bool nominate;

  /// Open a draft / «مطلوب تعديل» project again.
  final ScProject? initial;

  /// The signed-in user: left out of the people picker (the server adds the caller to the team).
  final int? userId;
  final void Function(ScProject sent)? onDone;
  final Future<List<ScPickedFile>> Function(String kind) picker;
  final ScVideoPut videoPut;

  /// The step to open on (an edit that comes back from review; tests).
  final int initialStep;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        helpPageId: 'org.showcase.submit',
        title: nominate ? t('رشّح مشروعًا', 'Nominate a project') : t('أضف مشروعك', 'Add your project'),
        subtitle: t('معرض المشاريع', 'Projects showcase'),
        width: AppWidth.form,
        child: ScSubmitWizard(
            api: api, settings: settings, nominate: nominate, initial: initial, userId: userId, onDone: onDone, picker: picker, videoPut: videoPut, initialStep: initialStep),
      );
}

class ScSubmitWizard extends StatefulWidget {
  const ScSubmitWizard({
    super.key,
    required this.api,
    this.settings = const ScSettings(),
    this.nominate = false,
    this.initial,
    this.userId,
    this.onDone,
    this.picker = scPickFiles,
    this.videoPut = scRawPut,
    this.initialStep = 0,
  });

  final ScApi api;
  final ScSettings settings;
  final bool nominate;
  final ScProject? initial;
  final int? userId;
  final void Function(ScProject sent)? onDone;
  final Future<List<ScPickedFile>> Function(String kind) picker;
  final ScVideoPut videoPut;

  /// The step to open on (an edit that comes back from review; tests).
  final int initialStep;

  @override
  State<ScSubmitWizard> createState() => _ScSubmitWizardState();
}

class _ScSubmitWizardState extends State<ScSubmitWizard> {
  late int _step = widget.initialStep.clamp(0, scWizardSteps - 1);
  bool _busy = false;
  String? _problem;
  ScProject? _project;

  final _title = TextEditingController();
  final _summary = TextEditingController();
  final _description = TextEditingController();
  final _year = TextEditingController();
  final _tags = TextEditingController();
  final _search = TextEditingController();
  final _supSearch = TextEditingController();

  List<ScMember> _team = [];
  ScMember? _supervisor;
  bool _hideNames = false;
  List<ScLink> _links = [];
  bool _pledged = false;
  List<ScPerson> _found = [];
  List<ScPerson> _foundSup = [];
  Uint8List? _coverBytes;
  double? _videoProgress;
  final Set<int> _mediaBusy = {};
  final Map<int, TextEditingController> _roleCtl = {};
  final List<TextEditingController> _urlCtl = [];

  ScApi get _api => widget.api;
  bool get _requireSupervisor => widget.settings.requireSupervisor;

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    if (p != null) {
      _project = p;
      _title.text = p.card.title;
      _summary.text = p.card.summary;
      _description.text = p.description;
      _year.text = p.card.year > 0 ? '${p.card.year}' : '';
      _tags.text = p.card.tags.join('، ');
      _team = [for (final m in p.team) if (m.userId != widget.userId) m];
      _supervisor = p.supervisors.isEmpty ? null : p.supervisors.first;
      _hideNames = p.card.hideNames;
      _links = [...p.links];
    } else {
      _year.text = '${scCurrentAcademicYear()}';
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _summary, _description, _year, _tags, _search, _supSearch]) {
      c.dispose();
    }
    for (final c in [..._roleCtl.values, ..._urlCtl]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _tagList => _tags.text.split(RegExp(r'[,،\n]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  bool get _hasCover => (_project?.media.any((m) => m.isCover) ?? false) || (_project?.card.coverUrl != null) || (_project?.media.any((m) => m.kind == 'image') ?? false);

  ScWizardInput get _input => ScWizardInput(
        title: _title.text,
        summary: _summary.text,
        description: _description.text,
        year: int.tryParse(_year.text.trim()),
        team: _team,
        supervisorId: _supervisor?.userId,
        hideNames: _hideNames,
        tags: _tagList,
        links: _links,
        hasCover: _hasCover,
        requireSupervisor: _requireSupervisor,
        nominate: widget.nominate,
        pledged: _pledged,
        pendingConsents: ScConsentChecklist.pendingOf(_project?.team ?? const []),
      );

  /// Runs an API call: null (and a toast) on failure.
  Future<T?> _run<T>(Future<T> Function() fn, {String? ok}) async {
    final r = await orgCall(fn, ok: ok);
    if (!mounted) return null;
    return r.ok ? r.data as T : null;
  }

  Future<void> _next() async {
    final problem = scWizardProblem(_step, _input);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    setState(() {
      _problem = null;
      _busy = true;
    });
    final saved = await _saveStep(_step);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!saved) return;
    if (_step < scWizardSteps - 1) setState(() => _step++);
  }

  /// The server draft of [step]. Step 0 creates the project; the others patch it with the version they hold.
  Future<bool> _saveStep(int step) async {
    final draft = scDraftForStep(step, _input, version: _project?.card.version);
    if (draft == null) return true;
    final p = _project;
    final saved = await _run<ScProject>(() => p == null ? _api.create(draft) : _api.update(p.id, draft));
    if (saved == null) return false;
    // a PATCH answer carries the whole detail; keep the media we already know when the server leaves it out
    _project = saved;
    if (p == null) _adoptSupervisor(saved);
    return true;
  }

  Future<void> _ensureProject() async {
    if (_project != null) return;
    final draft = scDraftForStep(0, _input);
    final saved = await _run<ScProject>(() => _api.create(draft!));
    if (saved != null) {
      setState(() => _project = saved);
      _adoptSupervisor(saved);
    }
  }

  /// On create the server may set the supervisor itself (a nomination: the teacher). The team step sends "no
  /// supervisor" as an explicit clear, so the picker must start from what the server holds.
  void _adoptSupervisor(ScProject saved) {
    if (_supervisor == null && saved.supervisors.isNotEmpty) {
      setState(() => _supervisor = saved.supervisors.first);
    }
  }

  Future<void> _refreshProject() async {
    final p = _project;
    if (p == null) return;
    final fresh = await _run<ScProject>(() => _api.project(p.id));
    if (fresh != null && mounted) setState(() => _project = fresh);
  }

  Future<void> _send() async {
    final problem = scWizardProblem(4, _input);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    final p = _project;
    if (p == null) return;
    setState(() {
      _problem = null;
      _busy = true;
    });
    final sent = await _run<ScProject>(() => _api.submit(p.id, version: p.card.version), ok: t('أُرسل المشروع للمراجعة', 'The project was sent for review'));
    if (!mounted) return;
    setState(() => _busy = false);
    if (sent == null) return;
    if (widget.onDone != null) {
      widget.onDone!(sent);
    } else {
      Navigator.of(context).maybePop(sent);
    }
  }

  // ── step 1: people ──

  Future<void> _find(String q, {required bool teachers}) async {
    final r = await orgCall(() => _api.people(q, role: teachers ? 'teacher' : 'student'), quiet: true);
    if (!mounted || !r.ok) return;
    final list = (r.data as List<ScPerson>).where((p) => p.userId != widget.userId).toList();
    setState(() => teachers ? _foundSup = list : _found = list);
  }

  void _addStudent(ScPerson p) {
    if (_team.any((m) => m.userId == p.userId)) return;
    setState(() {
      _team = [..._team, ScMember(userId: p.userId, name: p.name, avatar: p.avatar, levelLabel: p.levelLabel)];
      _found = [];
      _search.clear();
    });
  }

  void _setMember(int userId, {String? role, bool? showName}) => setState(() {
        _team = [
          for (final m in _team)
            if (m.userId == userId)
              ScMember(
                  userId: m.userId,
                  name: m.name,
                  avatar: m.avatar,
                  kind: m.kind,
                  roleLabel: role ?? m.roleLabel,
                  showName: showName ?? m.showName,
                  consent: m.consent,
                  levelLabel: m.levelLabel)
            else
              m,
        ];
      });

  // ── step 2: media ──

  Future<void> _addImages({bool cover = false}) async {
    await _ensureProject();
    final p = _project;
    if (p == null) return;
    final files = await widget.picker('image');
    for (final f in files) {
      var bytes = f.bytes;
      var name = f.name;
      if (cover && mounted) {
        final cropped = await showAppImageCropper(context, bytes, shape: CropShape.wide, allowShapeChange: false, allowTransparent: false);
        if (cropped == null) return;
        bytes = cropped;
        name = '${name.split('.').first}.png';
        _coverBytes = cropped;
      }
      final have = (_project?.images.length ?? 0);
      final bad = scCheckFile('image', name, bytes.length, count: have);
      if (bad != null) {
        showAppNotice(scMediaProblemText(bad), error: true);
        continue;
      }
      final m = await _run<ScMedia>(() => _api.uploadMedia(p.id, name: name, bytes: bytes, cover: cover || (have == 0)));
      if (m == null) continue;
      await _refreshProject();
    }
  }

  Future<void> _addPdf() async {
    await _ensureProject();
    final p = _project;
    if (p == null) return;
    final files = await widget.picker('pdf');
    if (files.isEmpty) return;
    final f = files.first;
    final bad = scCheckFile('pdf', f.name, f.size, count: _project?.pdf == null ? 0 : 1);
    if (bad != null) {
      showAppNotice(scMediaProblemText(bad), error: true);
      return;
    }
    if (await _run<ScMedia>(() => _api.uploadMedia(p.id, name: f.name, bytes: f.bytes)) != null) await _refreshProject();
  }

  Future<void> _addVideo() async {
    await _ensureProject();
    final p = _project;
    if (p == null) return;
    final files = await widget.picker('video');
    if (files.isEmpty) return;
    final f = files.first;
    setState(() => _videoProgress = 0);
    final m = await _run<ScMedia>(() => scUploadVideo(_api, p.id,
        name: f.name,
        bytes: f.bytes,
        put: widget.videoPut,
        videoMaxMb: widget.settings.videoMaxMb,
        existingVideos: _project?.video == null ? 0 : 1,
        onProgress: (v) {
          if (mounted) setState(() => _videoProgress = v);
        }));
    if (mounted) setState(() => _videoProgress = null);
    if (m != null) await _refreshProject();
  }

  Future<void> _removeMedia(ScMedia m) async {
    final p = _project;
    if (p == null) return;
    setState(() => _mediaBusy.add(m.id));
    await _run<void>(() => _api.deleteMedia(p.id, m.id));
    if (!mounted) return;
    _mediaBusy.remove(m.id);
    await _refreshProject();
  }

  Future<void> _makeCover(ScMedia m) async {
    final p = _project;
    if (p == null) return;
    setState(() => _mediaBusy.add(m.id));
    await _run<ScMedia>(() => _api.updateMedia(p.id, m.id, isCover: true));
    if (!mounted) return;
    _mediaBusy.remove(m.id);
    await _refreshProject();
  }

  // ── build ──

  @override
  Widget build(BuildContext context) {
    final last = _step == scWizardSteps - 1;
    return AppUnsavedGuard(
      dirty: _project == null && (_title.text.trim().isNotEmpty || _summary.text.trim().isNotEmpty),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xs),
          child: ScWizardProgress(step: _step, onTap: (i) {
            if (i < _step && !_busy) setState(() => _step = i);
          }),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.md),
            children: [
              Text(scWizardStepTitle(_step), style: AppType.headline(context)),
              AppSpace.gapSm,
              switch (_step) {
                0 => _basics(),
                1 => _teamStep(),
                2 => _mediaStep(),
                3 => _linksStep(),
                _ => _review(),
              },
              if (_problem != null) ...[
                AppSpace.gapSm,
                AppBanner(icon: Icons.info_outline_rounded, text: _problem!, color: context.colors.warning),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Row(children: [
            if (_step > 0)
              Flexible(
                child: AppButton.secondary(
                    label: t('السابق', 'Back'), onPressed: _busy ? null : () => setState(() {
                          _step--;
                          _problem = null;
                        })),
              ),
            if (_step > 0) AppSpace.gapSm,
            Expanded(
              child: AppButton.primary(
                label: last ? t('إرسال للمراجعة', 'Send for review') : t('التالي', 'Next'),
                icon: last ? Icons.send_rounded : null,
                busy: _busy,
                expand: true,
                onPressed: last ? _send : _next,
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _basics() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppField(controller: _title, label: t('عنوان المشروع', 'Project title'), required: true, maxLength: 200, onChanged: (_) => setState(() {})),
        AppField(
            controller: _summary,
            label: t('نبذة قصيرة', 'Short summary'),
            helper: t('جملتان تظهران على بطاقة المشروع', 'Two sentences shown on the project card'),
            required: true,
            maxLines: 3,
            maxLength: 300,
            onChanged: (_) => setState(() {})),
        AppField(controller: _description, label: t('وصف المشروع', 'Description'), maxLines: 8, maxLength: 8000),
        AppNumberField(controller: _year, label: t('سنة بدء العام الدراسي', 'Start year of the academic year'), min: 2000, max: 2100),
      ]);

  Widget _teamStep() {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(widget.nominate ? t('الطلاب المرشَّحون', 'Nominated students') : t('أعضاء الفريق', 'Team members'), style: AppType.section(context)),
      Text(
          widget.nominate
              ? t('سيصل كل طالب طلب موافقة على النشر', 'Each student gets a request to agree to publication')
              : t('أنت قائد الفريق؛ أضف زملاءك وسيصلهم طلب موافقة', 'You lead the team; add your colleagues and they get a request to agree'),
          style: AppType.meta(context)),
      AppSpace.gapXs,
      AppField(
        controller: _search,
        label: t('ابحث عن طالب بالاسم', 'Search a student by name'),
        icon: Icons.search_rounded,
        onChanged: (v) => v.trim().length >= 2 ? _find(v.trim(), teachers: false) : setState(() => _found = []),
      ),
      for (final p in _found)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: p.levelLabel.isEmpty ? null : Text(p.levelLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Icon(Icons.add_circle_outline_rounded, color: c.primary),
          onTap: () => _addStudent(p),
        ),
      for (final m in _team)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(m.name, style: AppType.bodyStrong(context), maxLines: 2, overflow: TextOverflow.ellipsis)),
                AppIconButton(
                    icon: Icons.close_rounded, tooltip: t('إزالة', 'Remove'), onPressed: () => setState(() => _team = [for (final x in _team) if (x.userId != m.userId) x])),
              ]),
              AppField(
                  key: ValueKey('role-${m.userId}'),
                  controller: _roleCtl.putIfAbsent(m.userId, () => TextEditingController(text: m.roleLabel)),
                  label: t('دوره في المشروع', 'Role in the project'),
                  maxLength: 60,
                  onChanged: (v) => _team = [for (final x in _team) if (x.userId == m.userId) ScMember(userId: x.userId, name: x.name, avatar: x.avatar, kind: x.kind, roleLabel: v, showName: x.showName, consent: x.consent, levelLabel: x.levelLabel) else x]),
              AppSwitchTile(
                  title: t('أظهر اسمه', 'Show the name'),
                  value: m.showName,
                  dense: true,
                  onChanged: (v) => _setMember(m.userId, showName: v)),
            ]),
          ),
        ),
      AppSpace.gapMd,
      Text(t('المشرف', 'Supervisor'), style: AppType.section(context)),
      if (_supervisor != null)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.school_rounded, color: c.primary),
          title: Text(_supervisor!.name, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: AppIconButton(icon: Icons.close_rounded, tooltip: t('إزالة', 'Remove'), onPressed: () => setState(() => _supervisor = null)),
        )
      else ...[
        AppField(
          controller: _supSearch,
          label: _requireSupervisor ? t('ابحث عن مشرف (مطلوب)', 'Search a supervisor (required)') : t('ابحث عن مشرف (اختياري)', 'Search a supervisor (optional)'),
          icon: Icons.search_rounded,
          onChanged: (v) => v.trim().length >= 2 ? _find(v.trim(), teachers: true) : setState(() => _foundSup = []),
        ),
        for (final p in _foundSup)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: Icon(Icons.add_circle_outline_rounded, color: c.primary),
            onTap: () => setState(() {
              _supervisor = ScMember(userId: p.userId, name: p.name, avatar: p.avatar, kind: 'supervisor');
              _foundSup = [];
              _supSearch.clear();
            }),
          ),
      ],
      AppSpace.gapSm,
      AppSwitchTile(
        title: t('أخفِ أسماء الفريق عن الآخرين', 'Hide the team’s names from others'),
        subtitle: t('يظهر «فريق من N طلاب» دون أسماء', 'Shows «A team of N students» without names'),
        value: _hideNames,
        onChanged: (v) => setState(() => _hideNames = v),
      ),
    ]);
  }

  Widget _mediaStep() {
    final p = _project;
    final media = p?.media ?? const <ScMedia>[];
    final images = media.where((m) => m.kind == 'image').length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(t('صورة الغلاف', 'Cover image'), style: AppType.section(context)),
      Text(t('تظهر على بطاقة المشروع وفي واجهة المعرض', 'Shown on the project card and in the showcase'), style: AppType.meta(context)),
      AppSpace.gapXs,
      Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
        AppButton.secondary(label: _hasCover ? t('غيّر الغلاف', 'Change cover') : t('اختر الغلاف', 'Choose cover'), icon: Icons.crop_rounded, onPressed: () => _addImages(cover: true)),
      ]),
      AppSpace.gapMd,
      Text(t('معرض الصور ($images/$scMaxImages)', 'Gallery ($images/$scMaxImages)'), style: AppType.section(context)),
      AppSpace.gapXs,
      ScMediaGrid(media: media.where((m) => m.kind == 'image').toList(), onRemove: _removeMedia, onMakeCover: _makeCover, busyIds: _mediaBusy),
      AppSpace.gapXs,
      AppButton.secondary(label: t('أضف صورًا', 'Add images'), icon: Icons.add_photo_alternate_rounded, onPressed: () => _addImages()),
      AppSpace.gapMd,
      Text(t('التقرير (PDF)', 'Report (PDF)'), style: AppType.section(context)),
      ScMediaGrid(media: media.where((m) => m.kind == 'pdf').toList(), onRemove: _removeMedia, busyIds: _mediaBusy),
      if (p?.pdf == null) ...[
        AppSpace.gapXs,
        AppButton.secondary(label: t('أضف ملف PDF', 'Add a PDF'), icon: Icons.picture_as_pdf_rounded, onPressed: _addPdf),
      ],
      AppSpace.gapMd,
      Text(t('العرض المرئي', 'Video'), style: AppType.section(context)),
      Text(t('حتى ${widget.settings.videoMaxMb} ميغابايت (mp4 · webm · mov)', 'Up to ${widget.settings.videoMaxMb} MB (mp4 · webm · mov)'), style: AppType.meta(context)),
      ScMediaGrid(media: media.where((m) => m.kind == 'video').toList(), onRemove: _removeMedia, busyIds: _mediaBusy),
      if (_videoProgress != null) ...[
        AppSpace.gapXs,
        LinearProgressIndicator(value: _videoProgress),
        Text('${(_videoProgress! * 100).round()}%', style: AppType.meta(context)),
      ] else if (p?.video == null) ...[
        AppSpace.gapXs,
        AppButton.secondary(label: t('ارفع فيديو', 'Upload a video'), icon: Icons.movie_rounded, onPressed: _addVideo),
      ],
    ]);
  }

  Widget _linksStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppField(
          controller: _tags,
          label: t('الوسوم', 'Tags'),
          helper: t('افصل بينها بفاصلة؛ حتى 8 وسوم', 'Separate with commas; up to 8 tags'),
        ),
        AppSpace.gapSm,
        Text(t('روابط المشروع', 'Project links'), style: AppType.section(context)),
        Text(t('روابط https فقط', 'https links only'), style: AppType.meta(context)),
        for (var i = 0; i < _links.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: AppDropdown<String>(
                      value: _links[i].kind,
                      decoration: InputDecoration(labelText: t('النوع', 'Kind')),
                      items: [for (final k in const ['repo', 'demo', 'video', 'design', 'other']) DropdownMenuItem(value: k, child: Text(scLinkKindLabel(k)))],
                      onChanged: (v) => setState(() => _links[i] = ScLink(kind: v ?? 'other', url: _links[i].url, label: _links[i].label)),
                    ),
                  ),
                  AppIconButton(icon: Icons.close_rounded, tooltip: t('إزالة', 'Remove'), onPressed: () => setState(() {
                    _links.removeAt(i);
                    if (i < _urlCtl.length) _urlCtl.removeAt(i).dispose();
                  })),
                ]),
                AppField(
                  controller: _urlController(i),
                  label: t('الرابط', 'URL'),
                  ltr: true,
                  keyboard: TextInputType.url,
                  errorText: _links[i].url.trim().isNotEmpty && !_links[i].valid ? scCodeTexts()['link_invalid'] : null,
                  onChanged: (v) => setState(() => _links[i] = ScLink(kind: _links[i].kind, url: v, label: _links[i].label)),
                ),
              ]),
            ),
          ),
        if (_links.length < 6) ...[
          AppSpace.gapSm,
          AppButton.secondary(label: t('أضف رابطًا', 'Add a link'), icon: Icons.add_link_rounded, onPressed: () => setState(() => _links.add(const ScLink(url: '')))),
        ],
      ]);

  TextEditingController _urlController(int i) {
    while (_urlCtl.length <= i) {
      _urlCtl.add(TextEditingController(text: _links[_urlCtl.length].url));
    }
    return _urlCtl[i];
  }

  Widget _review() {
    final p = _project;
    final team = p?.team ?? _team;
    final pending = ScConsentChecklist.pendingOf(p?.team ?? const []);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ScWizardPreview(
        title: _title.text,
        summary: _summary.text,
        teamLine: scTeamLine([for (final m in team) if (m.isStudent) m]),
        chips: [if (_year.text.trim().isNotEmpty) scYearLabel(int.tryParse(_year.text.trim()) ?? 0)],
        tags: _tagList,
        coverBytes: _coverBytes,
        coverUrl: p?.card.coverUrl ?? p?.media.where((m) => m.isCover).firstOrNull?.thumbUrl,
      ),
      AppSpace.gapMd,
      Text(t('موافقات الفريق', 'Team agreements'), style: AppType.section(context)),
      AppSpace.gapXs,
      ScConsentChecklist(members: p?.team ?? const []),
      if (pending > 0) ...[
        AppSpace.gapXs,
        Text(t('لا يمكن الإرسال حتى يوافق الجميع على النشر', 'You can send only after everyone agrees to publication'), style: AppType.meta(context)),
      ],
      AppSpace.gapSm,
      AppSwitchTile(
        title: t('أقرّ بأن هذا العمل من إنجاز الفريق', 'I confirm this work is the team’s own'),
        value: _pledged,
        onChanged: (v) => setState(() => _pledged = v),
      ),
    ]);
  }
}

// ── plain-values pieces (layout-tested) ─────────────────────────────────────

/// The five steps as a row of numbered dots with the current title. A finished step can be tapped to go back.
class ScWizardProgress extends StatelessWidget {
  const ScWizardProgress({super.key, required this.step, this.onTap});

  final int step;
  final void Function(int step)? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        for (var i = 0; i < scWizardSteps; i++) ...[
          if (i > 0) Expanded(child: Container(height: AppSpace.hair, color: i <= step ? c.primary : c.divider)),
          Semantics(
            button: i < step,
            label: '${i + 1}. ${scWizardStepTitle(i)}',
            child: InkResponse(
              onTap: i < step ? () => onTap?.call(i) : null,
              child: Container(
                width: AppSpace.lg,
                height: AppSpace.lg,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < step ? c.primary : (i == step ? c.primaryTint : c.cardBg),
                  border: Border.all(color: i <= step ? c.primary : c.divider),
                ),
                child: i < step
                    ? Icon(Icons.check_rounded, size: AppIconSize.xs, color: c.cardBg)
                    : Text('${i + 1}', style: AppType.meta(context).copyWith(color: i == step ? c.primary : c.textLight)),
              ),
            ),
          ),
        ],
      ]),
      AppSpace.gapXs,
      Text(t('الخطوة ${step + 1} من $scWizardSteps — ${scWizardStepTitle(step)}', 'Step ${step + 1} of $scWizardSteps — ${scWizardStepTitle(step)}'),
          style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
    ]);
  }
}

/// A small local preview of the project's card (F2 owns the real card).
class ScWizardPreview extends StatelessWidget {
  const ScWizardPreview({
    super.key,
    required this.title,
    required this.summary,
    this.teamLine = '',
    this.chips = const [],
    this.tags = const [],
    this.coverBytes,
    this.coverUrl,
  });

  final String title;
  final String summary;
  final String teamLine;
  final List<String> chips;
  final List<String> tags;
  final Uint8List? coverBytes;
  final String? coverUrl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
          child: AspectRatio(
            aspectRatio: 16 / 10,
            child: coverBytes != null
                ? Image.memory(coverBytes!, fit: BoxFit.cover)
                : (coverUrl != null
                    ? Image.network(coverUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: c.primaryTint))
                    : ColoredBox(color: c.primaryTint, child: Icon(Icons.collections_rounded, color: c.primary, size: AppIconSize.xl))),
          ),
        ),
        Padding(
          padding: AppSpace.card,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title.trim().isEmpty ? t('عنوان المشروع', 'Project title') : title.trim(), style: AppType.section(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            if (summary.trim().isNotEmpty) Text(summary.trim(), style: AppType.body(context), maxLines: 3, overflow: TextOverflow.ellipsis),
            if (teamLine.isNotEmpty) Text(teamLine, style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            if (chips.isNotEmpty || tags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xs),
                child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
                  for (final x in [...chips, ...tags.take(2)]) AppStatusBadge(label: x, dense: true),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// The academic year a new project belongs to: the start year, the year changes in September.
int scCurrentAcademicYear([DateTime? now]) {
  final d = now ?? DateTime.now();
  return d.month >= 9 ? d.year : d.year - 1;
}

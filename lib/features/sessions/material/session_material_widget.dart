// shared/session/session_material_widget.dart
//
// SessionMaterialCard — one session of the course page's timeline, for the teacher and the student alike. It is
// drawn by the shared, plain-value [CourseSessionTile] (shared/course/course_space/course_sessions.dart); this
// widget adds what needs the providers: the role's actions (student: join live · start the session exam · the
// exam gate footer; teacher: the ⋮ menu with go live · guest link · attendance · exams · material · edit ·
// delete, and the drag handle), the materials panel the row opens, and the session rating inside that panel.
// The caller wraps the rows in CourseSessionsTimeline / CourseSessionsSurface and passes each row's
// [state] and [rail] (courseStudentStates / courseTeacherStates + courseSessionRail).
//
// Heavy sub-trees live in:
//   • components/session_shared_widgets.dart   (RtlDialog, SessionField)
//   • components/session_material_grid.dart    (material tiles, image viewer)
//   • components/add_material_sheet.dart       (upload / link sheet)
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter_education_app/design/app_share_sheet.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/utils/helpers.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/features/exams/legacy/student/student_course_exams_widget.dart'
    show SessionExamButton;
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_provider.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMapList;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show ExamEngineApi;
import 'package:flutter_education_app/features/exams/exam_link_parts.dart' show ExamLinksOf;
import 'package:flutter_education_app/features/exams/exam_links.dart' show ExamLinksStore;
// the exam builder and the exam player are parts of their own on the web (2026-12-03): naming them here kept the
// whole authoring stack in main.dart.js for every visitor; they download on the tap
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart' deferred as exam_taking;
import 'package:flutter_education_app/features/exams/exam_quick_screen.dart' deferred as exam_quick;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/course_access.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/utils/widget/rating_widget.dart';
import 'package:flutter_education_app/features/courses/course_space/course_sessions.dart';
import 'package:flutter_education_app/features/sessions/teacher/components/guest_link_sheet.dart';
import 'package:flutter_education_app/features/sessions/teacher/components/session_options_sheet.dart';
import 'package:flutter_education_app/features/sessions/teacher/components/sessions_section.dart' show mergeCourseVideos;
import 'package:flutter_education_app/features/courses/student/details/course_detail_provider.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/attendance/analysis/teacher/teacher_attendance_screen.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_provider.dart';
import 'package:flutter_education_app/features/sessions/material/components/add_material_sheet.dart';
import 'package:flutter_education_app/features/sessions/material/components/material_title.dart' show RatingShow, ratingShow, sessionRateable;
import 'package:flutter_education_app/features/sessions/material/components/session_material_grid.dart';
import 'package:flutter_education_app/features/sessions/material/components/session_shared_widgets.dart';
import 'package:flutter_education_app/features/sessions/material/lesson_material_page.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_attendance_flag.dart' show courseAttendanceFlagAvailable, setSessionAttendanceFlag;
import 'package:flutter_education_app/features/courses/course_space/course_teacher_sessions.dart';
import 'package:flutter_education_app/features/sessions/material/session_material_model.dart' show SessionMaterialModel;

class SessionMaterialCard extends StatefulWidget {
  final TeacherSessionItem session;
  final TeacherCourse course;
  final bool isTeacher;
  final int sessionNumber;

  /// Position inside the enclosing ReorderableListView (teacher only): a drag handle on wide screens, a long press
  /// on the row on phones.
  final int? dragIndex;

  /// True when this session should be shown as locked to the current
  /// student — i.e. it's beyond what an unpaid preview or the student's
  /// current progress allows them to open. Ignored for teachers.
  final bool locked;

  /// Where the session stands in the timeline (null → live / locked / open from the session itself).
  final CourseSessionState? state;

  /// The timeline line through this row (none by default).
  final CourseSessionRail rail;

  /// The course is a live course (overrides the session's own `type`).
  final bool? liveType;

  /// "Continue learning" asked for this row: each new value opens it and scrolls it into view.
  final int? focusTick;

  /// Under the row's actions (the student's exam-gate notice).
  final Widget? footer;

  /// A month header above the row (courseSessionGroups).
  final String? group;

  const SessionMaterialCard({
    super.key,
    required this.session,
    required this.course,
    required this.isTeacher,
    this.locked = false,
    required this.sessionNumber,
    this.dragIndex,
    this.state,
    this.rail = (top: null, bottom: null),
    this.liveType,
    this.footer,
    this.focusTick,
    this.group,
  });

  @override
  State<SessionMaterialCard> createState() => _SessionMaterialCardState();
}

class _SessionMaterialCardState extends State<SessionMaterialCard>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;
  late final AnimationController _animController;
  late final Animation<double> _expandAnim;

  TeacherSessionItem get _session => widget.session;


  /// Locking only ever applies to students — teachers always keep full
  /// access to manage their own sessions.
  bool get _isLocked => widget.locked && !widget.isTeacher;

  void _showLockedMessage() {
    // Why it is locked (D-210): an ENROLLED student is held by progress ("finish «X» first") or by an unpassed exam;
    // only a student without access is told to subscribe / renew, with the server's exact reason.
    var message = 'session_locked_subscribe'.tr;
    if (!widget.isTeacher) {
      try {
        final cd = context.read<CourseDetailProvider>();
        final idx = cd.sessions.indexWhere((s) => s.id == _session.id);
        final blocking = idx < 0 ? null : cd.blockingExamFor(idx);
        final kind = lockedSessionKind(enrolled: cd.course.isEnrolled, hasBlockingExam: blocking != null, access: cd.course.access);
        message = lockedSessionMessage(
          kind,
          previousName: idx < 0 ? null : cd.previousSessionOf(idx)?.name,
          examName: blocking?.name,
          access: cd.course.access,
        );
      } catch (_) {}
    }
    Helpers.showMessage(message, isError: true);
  }

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _expandAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeInOutCubic,
    );
    _loadStudentExams();
    _maybeFocus();
  }

  int? _seenFocus;

  @override
  void didUpdateWidget(covariant SessionMaterialCard old) {
    super.didUpdateWidget(old);
    _maybeFocus();
  }

  /// Opens this row and brings it into view when [SessionMaterialCard.focusTick] changed.
  void _maybeFocus() {
    final tick = widget.focusTick;
    if (tick == null || tick == _seenFocus) return;
    _seenFocus = tick;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_expanded && !_isLocked) _toggleExpanded();
      Scrollable.ensureVisible(context, duration: const Duration(milliseconds: 320), alignment: 0.15, curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  // ── Expand / collapse ──────────────────────────────────────────────────────

  Future<void> _toggleExpanded() async {
    if (_isLocked) {
      _showLockedMessage();
      return;
    }
    // a student's lesson opens as its own page (Stu1Learn material): the video, the files and the quiz
    if (!widget.isTeacher) {
      await openLessonMaterialPage(context, session: _session, number: widget.sessionNumber, onOpenExam: _openSessionExam);
      return;
    }
    setState(() => _expanded = !_expanded);
    _expanded ? _animController.forward() : _animController.reverse();
    // Lazy-load materials on first expand
    context.read<TeacherCourseScreenProvider>().fetchMaterials(_session);
  }

  // ── Navigation ─────────────────────────────────────────────────────────────

  void _openAttendance() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: context.read<TeacherCourseScreenProvider>(),
          child: TeacherAttendanceScreen(
            sessionId: _session.id,
            courseId: _session.courseId,
            courseTitle: (AppConfig.lang=='ar'? widget.course.titleAr:widget.course.titleEn)??'',
          ),
        ),
      ),
    );
  }

  void _openExams() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => deferredTeacherExamHub(
          courseId: _session.courseId,
          courseTitle: (AppConfig.lang=='ar'? widget.course.titleAr:widget.course.titleEn)??'',
        ),
      ),
    );
  }

  /// "New exam" in the session menu (D-197): the quick builder with this session pre-selected in "Lock the lessons
  /// after …", so the exam gates what comes after it. Its quiet "Classic exam" link, and an unavailable Exam Engine,
  /// open the legacy hub with its create sheet already open (live quiz in the room, legacy Excel).
  Future<void> _openAddExam() async {
    final courseId = _session.courseId;
    final ok = (await ExamAuthoringApi().resolveScope(courseId)).list.ok;
    if (!mounted) return;
    if (!ok) return _openClassicExam();
    if (!await loadDeferredShown('exam_quick', exam_quick.loadLibrary) || !mounted) return;
    await exam_quick.openQuickExam(context,
        courseId: courseId,
        sessionId: _session.id,
        course: (AppConfig.lang == 'ar' ? widget.course.titleAr : widget.course.titleEn) ?? '',
        onClassic: () {
          if (mounted) _openClassicExam();
        });
  }

  void _openClassicExam() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => deferredTeacherExamHub(
          courseId: _session.courseId,
          courseTitle: (AppConfig.lang=='ar'? widget.course.titleAr:widget.course.titleEn)??'',
          initialSessionId: _session.id,
          openCreateOnStart: true,
        ),
      ),
    );
  }

  // ── Session exam ───────────────────────────────────────────────────────────

  /// The exam(s) attached to this session (teacher: from the sessions list of
  /// TeacherCourseScreenProvider, student: from CourseDetailProvider).
  SessionExamGate? _examGate(TeacherCourseScreenProvider prov) {
    if (widget.isTeacher) return prov.examGates[_session.id];
    try {
      return context.watch<CourseDetailProvider>().examGates[_session.id];
    } catch (_) {
      return null;
    }
  }

  void _openSessionExam() {
    if (widget.isTeacher) {
      _openExams();
      return;
    }
    final prov = context.read<CourseDetailProvider>();
    final pending = prov.examGates[_session.id]?.firstPending;
    if (pending != null && pending.engine) {
      _openEngineGate(pending.engineId, prov);
      return;
    }
    prov.setTab(CourseDetailTab.exam);
  }

  /// A gate that is an Exam Engine exam (D-197): the student's own engine entry point opens it. Anything that needs
  /// the Exams tab (a passcode, not startable yet) goes there, where the engine list explains why.
  Future<void> _openEngineGate(int examId, CourseDetailProvider prov) async {
    final r = await ExamEngineApi().studentExams(courseId: _session.courseId);
    if (!mounted) return;
    final exam = r.ok ? asMapList(r.map['items']).where((e) => asInt(e['id']) == examId).firstOrNull : null;
    if (exam == null || engineGateTarget(exam) == EngineGateTarget.examsTab) {
      prov.setTab(CourseDetailTab.exam);
      return;
    }
    if (!await loadDeferredShown('exam_taking', exam_taking.loadLibrary) || !mounted) return;
    await exam_taking.openEngineExam(context, exam);
  }

  // ── Live controls ──────────────────────────────────────────────────────────

  Future<void> _toggleLive() async {
    final prov = context.read<TeacherCourseScreenProvider>();
    if (_session.isLiveActive) {
      await prov.endLive(_session.id);
    } else {
      await prov.startLive(_session.id);
      if (mounted) {
        prov.joinLive(context, _session.id, _session.courseId, 200, false);
      }
    }
  }

  Future<void> _joinLive() async {
    if (_isLocked) {
      _showLockedMessage();
      return;
    }
    context.read<TeacherCourseScreenProvider>().joinLive(
      context,
      _session.id,
      _session.courseId,
      100,
      _session.isLiveActive,
    );
  }

  // ── Teacher session dialogs ────────────────────────────────────────────────

  void _showEditSessionDialog() {
    final nameCtrl = TextEditingController(text: _session.name);
    final descCtrl = TextEditingController(text: _session.description ?? '');

    showDialog(
      context: context,
      builder: (_) => RtlDialog(
        title: 'edit_session'.tr,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SessionField(ctrl: nameCtrl, label: 'name_label'.tr),
            const SizedBox(height: AppSpace.sm),
            SessionField(ctrl: descCtrl, label: 'description'.tr),
          ],
        ),
        onCancel: () => Navigator.pop(context),
        onConfirm: () async {
          Navigator.pop(context);
          await context.read<TeacherCourseScreenProvider>().updateSession(
            _session.id,
            name: nameCtrl.text.trim(),
            description: descCtrl.text.trim().isEmpty
                ? null
                : descCtrl.text.trim(),
          );
        },
        confirmLabel: 'save'.tr,
        confirmColor: context.colors.primary,
      ),
    );
  }

  void _showDeleteSessionDialog() {
    showDialog(
      context: context,
      builder: (_) => RtlDialog(
        title: 'delete_session'.tr,
        content: Text(
          'delete_confirm_message'.tr.replaceAll('{name}', _session.name),
          style: context.colors.body,
        ),
        onCancel: () => Navigator.pop(context),
        onConfirm: () async {
          Navigator.pop(context);
          bool result = await context
              .read<TeacherCourseScreenProvider>()
              .deleteSession(_session.id);
          if (result) {
            Helpers.showMessage(
              result
                  ? 'delete_session_successfully'.tr
                  : 'exam_delete_failed_snack'.tr,
              isError: !result,
            );
          }
        },
        confirmLabel: 'delete'.tr,
        confirmColor: context.colors.danger,
      ),
    );
  }

  // ── Row parts ──────────────────────────────────────────────────────────────

  /// Students: the course's exams (several rows mount together; only the first one fetches).
  void _loadStudentExams() {
    if (widget.isTeacher) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final prov = context.read<StudentExamProvider>();
        final cid = '${_session.courseId}';
        if (!prov.courseExamsLoadedFor(cid) && !prov.loadingCourseExamsFor(cid)) prov.loadCourseExams(cid);
      } catch (_) {}
    });
  }

  /// The session exam the gate button already draws (its id), so the chip does not repeat it.
  Set<int> _gateExamIds() {
    try {
      final e = context.read<StudentExamProvider>().examForSession('${_session.courseId}', _session.id);
      final id = e == null ? null : int.tryParse('${e.id}');
      return id == null ? const {} : {id};
    } catch (_) {
      return const {};
    }
  }

  /// The exam-links of this session that are left to draw (empty = no chip row, no gap).
  List<int> _examLinkIds() {
    if (widget.isTeacher || _isLocked) return const [];
    final skip = _gateExamIds();
    return [
      for (final l in ExamLinksStore.instance.peek(_session.courseId).forSession(_session.id))
        if (!skip.contains(l.examId)) l.examId,
    ];
  }

  /// The student's exam attached to this session (drives the "Start exam" action under the row).
  bool _hasStudentExam() {
    if (widget.isTeacher || _isLocked) return false;
    try {
      return context.watch<StudentExamProvider>().examForSession('${_session.courseId}', _session.id) != null;
    } catch (_) {
      return false;
    }
  }

  /// Live join / end and the session exam, under the row's meta line; null when there is nothing to show.
  /// The session's rating under its files: the stars once someone rated, a "Rate this session" link for a student
  /// once it has happened, nothing else (the "☆☆☆☆☆ 0.0 (0)" row on every session, N9).
  Widget? _ratingFooter() {
    final s = _session;
    final show = ratingShow(
      total: s.rateSummary?.total ?? 0,
      canRate: sessionRateable(isTeacher: widget.isTeacher, completedFiles: s.completeMaterial, scheduledAt: s.scheduledAt),
    );
    return switch (show) {
      RatingShow.stars => RatingWidget(
          type: RateType.session,
          sourceId: s.id.toString(),
          canEdit: !widget.isTeacher,
          rateSummary: s.rateSummary,
        ),
      RatingShow.invite => RateLater(
          type: RateType.session,
          sourceId: s.id.toString(),
          rateSummary: s.rateSummary,
          labelKey: 'session_rate_it',
        ),
      RatingShow.none => null,
    };
  }

  Widget? _below(TeacherCourseScreenProvider prov) {
    final c = context.colors;
    final live = _session.isLiveActive;
    final items = <Widget>[
      if (live && !_isLocked)
        CourseSessionAction(
          icon: Icons.videocam_rounded,
          label: widget.isTeacher ? _tt('دخول الغرفة', 'Enter room') : 'join_live_session'.tr,
          tone: c.danger,
          filled: true,
          loading: prov.joinSessionId == _session.id,
          onTap: prov.joinSessionId != -1 ? null : _joinLive,
        ),
      if (live && widget.isTeacher)
        CourseSessionAction(
          icon: Icons.stop_circle_outlined,
          label: 'end_session'.tr,
          tone: c.danger,
          loading: prov.startSessionId == _session.id,
          onTap: prov.startSessionId != -1 ? null : _toggleLive,
        ),
      // the student's "Up next" card carries its one primary action: open the lesson's materials
      if (!widget.isTeacher && !live && !_isLocked && !_expanded && widget.state == CourseSessionState.next &&
          _session.totalMaterial > 0)
        CourseSessionAction(
          icon: Icons.play_arrow_rounded,
          label: _session.completeMaterial > 0 ? _tt('تابع', 'Continue') : _tt('ابدأ', 'Start'),
          filled: true,
          onTap: _toggleExpanded,
        ),
      if (_hasStudentExam())
        SessionExamButton(
          courseId: _session.courseId,
          sessionId: _session.id,
          builder: (ctx, {required icon, required label, required color, required onTap}) =>
              CourseSessionAction(icon: icon, label: label, tone: color, onTap: onTap),
          callback: prov.refresh,
        ),
      // A6: the exams the teacher tied to this lesson / live session (exam-links), besides the gate button
      if (_examLinkIds().isNotEmpty)
        ExamLinksOf(courseId: _session.courseId, sessionId: _session.id, skipExamIds: _gateExamIds()),
    ];
    final uploading = prov.isUploadingMaterial(_session.id);
    if (items.isEmpty && widget.footer == null && !uploading) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (items.isNotEmpty) Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: items),
        if (widget.footer != null) ...[if (items.isNotEmpty) const SizedBox(height: AppSpace.xs), widget.footer!],
        if (uploading) ...[
          const SizedBox(height: AppSpace.xs),
          LinearProgressIndicator(
            value: prov.uploadProgressForSession(_session.id),
            minHeight: 3,
            color: c.primary,
            backgroundColor: c.primaryFill.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
        ],
      ],
    );
  }

  /// The quiet line under a teacher's row: no materials yet · no attendance (D-1110).
  String? _teacherHint(bool hasExam) {
    final parts = [
      if (_session.totalMaterial == 0 && !hasExam) _tt('لا مواد بعد', 'No materials yet'),
      if (!_session.attendanceEnabled) _tt('بلا حضور', 'No attendance'),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  Future<void> _setAttendance(TeacherCourseScreenProvider prov, bool enabled) async {
    final ok = await setSessionAttendanceFlag(context, courseId: _session.courseId, sessionId: _session.id, enabled: enabled);
    if (ok) prov.setSessionAttendanceLocal(_session.id, enabled);
  }

  /// The teacher's ⋮: live · guest link · attendance · exams · material · edit · delete.
  Widget _teacherMenu(TeacherCourseScreenProvider prov) {
    final c = context.colors;
    final live = _session.isLiveActive;
    final guest = !AppConfig.disableList.contains(kGuestLinkFeatureKey);
    void act(String v) {
      switch (v) {
        case 'live':
          if (prov.startSessionId == -1) _toggleLive();
        case 'guest':
          showGuestLinkSheet(context, sessionId: _session.id, sessionName: _session.name);
        case 'share': // the session's member link (D-307): the course's students open it after signing in
          shareAppLink(context, AppLink.session(_session.id), title: _session.name);
        case 'attendance':
          _openAttendance();
        case 'attendance_on':
          _setAttendance(prov, true);
        case 'attendance_off':
          _setAttendance(prov, false);
        case 'exams':
          _openExams();
        case 'new_exam':
          _openAddExam();
        case 'material':
          showAddMaterialSheet(context, sessionId: _session.id);
        case kSessionMergeOptionId:
          mergeCourseVideos(context, prov, sessionId: _session.id);
        case 'edit':
          _showEditSessionDialog();
        case 'delete':
          _showDeleteSessionDialog();
      }
    }

    final options = [
      SessionOption(
        id: 'live',
        icon: live ? Icons.stop_circle_outlined : Icons.videocam_rounded,
        label: live ? 'end_session'.tr : 'meet_now'.tr,
        danger: live,
        live: !live,
      ),
      if (guest) SessionOption(id: 'guest', icon: Icons.link_rounded, label: 'guest_link_title'.tr),
      if (!AppConfig.disableList.contains(kShareLinksKey))
        SessionOption(id: 'share', icon: Icons.ios_share_rounded, label: _tt('مشاركة رابط الحصة', 'Share session link')),
      if (_session.attendanceEnabled) SessionOption(id: 'attendance', icon: Icons.how_to_reg_rounded, label: 'attendance'.tr),
      // D-1110: this session's own attendance switch
      if (courseAttendanceFlagAvailable)
        _session.attendanceEnabled
            ? SessionOption(id: 'attendance_off', icon: Icons.person_off_outlined, label: _tt('إيقاف الحضور في الحصة', 'Turn attendance off'))
            : SessionOption(id: 'attendance_on', icon: Icons.how_to_reg_outlined, label: _tt('تشغيل الحضور في الحصة', 'Turn attendance on')),
      SessionOption(id: 'exams', icon: Icons.quiz_outlined, label: 'exams'.tr),
      SessionOption(id: 'new_exam', icon: Icons.add_task_rounded, label: 'new_exam'.tr),
      SessionOption(id: 'material', icon: Icons.attach_file_rounded, label: 'add_material'.tr),
      if (_session.totalMaterial > 0) ?sessionMergeOption(),
      SessionOption(id: 'edit', icon: Icons.tune_rounded, label: 'edit_session'.tr),
      SessionOption(id: 'delete', icon: Icons.delete_outline_rounded, label: 'delete_session'.tr, danger: true),
    ];
    return Builder(
      builder: (anchor) => CtIconButton(
        key: ValueKey('session_menu.${_session.id}'),
        tooltip: _tt('خيارات الحصة', 'Class options'),
        onTap: () async {
          final v = await showSessionOptionsMenu(anchor, options: options);
          if (v != null && mounted) act(v);
        },
        child: Icon(Icons.more_vert_rounded, color: c.textDark, size: AppIconSize.md),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<TeacherCourseScreenProvider>();
    final materials = prov.materialsFor(_session.id);
    final examGate = _examGate(prov);
    final hasExam = examGate != null && !examGate.isEmpty;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final isSection = _session.track == 'section';

    final state = widget.state ??
        (_session.isLiveActive
            ? CourseSessionState.live
            : _isLocked
            ? CourseSessionState.locked
            : CourseSessionState.open);
    final kind = isSection
        ? CourseSessionKind.section
        : (widget.liveType ?? _session.isLive) || _session.isLiveActive
        ? CourseSessionKind.live
        : CourseSessionKind.recorded;
    // a student's row opens only when there is something in it
    final expandable = !_isLocked && (_session.totalMaterial > 0 || hasExam);

    final data = CourseSessionView(
      number: widget.sessionNumber,
      title: _session.name,
      subtitle: _session.description,
      kind: kind,
      state: state,
      when: sessionUtc(_session.scheduledAt),
      durationMinutes: _session.durationMinutes,
      materials: _session.totalMaterial,
      materialsDone: _session.completeMaterial,
      showProgress: !widget.isTeacher,
      hint: widget.isTeacher ? _teacherHint(hasExam) : null,
      thumbnailUrl: _session.thumbnailUrl,
    );

    if (widget.isTeacher) return _teacherRow(prov, data, materials, examGate, wide: wide);

    // rebuilt when the course's exam-links arrive (one call by the course page, A6)
    final tile = ListenableBuilder(
      listenable: ExamLinksStore.instance,
      builder: (_, _) => CourseSessionTile(
        data: data,
        rail: widget.rail,
        group: widget.group,
        wide: wide,
        onTap: _isLocked ? _showLockedMessage : (expandable ? _toggleExpanded : null),
        trailing: expandable ? const CourseSessionChevron(open: false) : null,
        below: _isLocked ? null : _below(prov),
      ),
    );
    return KeyedSubtree(key: ValueKey('session_row:${_session.id}'), child: tile);
  }

  /// The teacher's row (Tea1Course): the materials open inside it as a grid.
  Widget _teacherRow(TeacherCourseScreenProvider prov, CourseSessionView data, List<SessionMaterialModel> materials, SessionExamGate? examGate,
      {required bool wide}) {
    final drag = widget.dragIndex;
    Widget tile = CtSessionRow(
      data: data,
      open: _expanded,
      onTap: _toggleExpanded,
      menu: _teacherMenu(prov),
      grip: drag == null || !wide
          ? null
          : (glyph) => ReorderableDragStartListener(index: drag, child: MouseRegion(cursor: SystemMouseCursors.grab, child: glyph)),
      below: _below(prov),
      panel: SizeTransition(
        sizeFactor: _expandAnim,
        child: CtSessionPanel(
          action: AddMaterialButton(sessionId: _session.id),
          footer: _ratingFooter(),
          child: SessionMaterialGrid(
            isLoading: prov.isLoading && !(prov.materialLoaded[_session.id] ?? false),
            session: _session,
            materials: materials,
            columns: 1,
            isTeacher: true,
            examGate: examGate,
            onOpenExam: _openSessionExam,
          ),
        ),
      ),
    );
    // phones: a long press anywhere on the row picks it up to reorder
    if (drag != null && !wide) tile = ReorderableDelayedDragStartListener(index: drag, child: tile);
    return KeyedSubtree(key: ValueKey('session_row:${_session.id}'), child: tile);
  }
}

String _tt(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// A session's `scheduledAt` (already the real instant, `sessionInstantUtc` in the models) as the UTC
/// instant AppTime expects.
DateTime? sessionUtc(DateTime? d) => d?.toUtc();

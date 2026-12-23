// The teacher's manual attendance (Tea1Class.dc.html?screen=attmanual): the lesson, the group's figures, a search and
// the two bulk choices, one row per student with a presence switch, and the save bar. Behaviour unchanged: the
// provider loads the course's lessons, a switch marks one student, "all present / all absent" saves at once and
// Save sends the changes. Teacher pages use the restrained motion only (M9 presses, M10 figures).
library;

import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/attendance/attendance_strings.dart';
import 'package:flutter_education_app/features/attendance/attendance_ui.dart' show AttChoice;
import 'package:flutter_education_app/features/exams/legacy/student/exam_ui.dart' show ExamError;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/features/attendance/analysis/teacher/attendance_model.dart';
import 'package:flutter_education_app/features/attendance/analysis/teacher/teacher_attendance_provider.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_profile_screen.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/student_open.dart';
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;

class TeacherAttendanceScreen extends StatelessWidget {
  final int courseId;
  final String courseTitle;
  final int? sessionId;

  const TeacherAttendanceScreen({super.key, required this.courseId, required this.courseTitle, this.sessionId});

  @override
  Widget build(BuildContext context) => T2Scope(
        child: BasePage(
          key: const ValueKey('teacher_attendance'),
          useWebCard: true,
          width: AppWidth.wide,
          appBar: AppHeader(title: courseTitle, subtitle: 'attendance_record'.tr),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.md),
            child: AttendanceRegister(courseId: courseId, sessionId: sessionId),
          ),
        ),
      );
}

/// The register itself in one card: on its own page, and inside the course page's Attendance tab ([onChangeLesson]
/// then leads back to the lessons; without it the link opens the lesson chips here).
class AttendanceRegister extends StatelessWidget {
  const AttendanceRegister({super.key, required this.courseId, this.sessionId, this.onChangeLesson, this.onSaved});

  final int courseId;
  final int? sessionId;
  final VoidCallback? onChangeLesson, onSaved;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => TeacherAttendanceProvider(courseId: courseId)..loadSessions(sessionId),
        child: _Register(onChangeLesson: onChangeLesson, onSaved: onSaved),
      );
}

class _Register extends StatefulWidget {
  const _Register({this.onChangeLesson, this.onSaved});

  final VoidCallback? onChangeLesson, onSaved;

  @override
  State<_Register> createState() => _RegisterState();
}

class _RegisterState extends State<_Register> {
  final _searchCtrl = TextEditingController();
  bool _lessons = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _all(TeacherAttendanceProvider prov, bool present) async {
    final ok = await prov.markAll(present);
    if (!mounted) return;
    showAppNotice(ok ? 'attendance_saved'.tr : 'save_failed'.tr, error: !ok);
    if (ok) widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<TeacherAttendanceProvider>();
    if (prov.isLoadingSessions || prov.isLoadingStudents) return const AppListSkeleton(items: 5);
    if (prov.hasError) {
      return ExamError(
        message: prov.errorMessage ?? 'something-went-wrong'.tr,
        retryLabel: 'retry'.tr,
        onRetry: () => prov.sessions.isEmpty ? prov.loadSessions(null) : prov.selectSession(prov.selectedSession ?? prov.sessions.first),
      );
    }
    final s = prov.selectedSession;
    final bar = ParentComponent(featureKey: 'teacher_attendance.session_flag', child: _lessonChips(prov));
    if (s == null) {
      return AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          bar,
          AppEmpty(icon: Icons.touch_app_rounded, title: 'select_lecture'.tr, message: 'select_session_hint_sub'.tr),
        ]),
      );
    }
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClHead(
          title: attT('t1_cl_manual_title', args: {'lesson': s.name}),
          trailing: prov.sessions.length < 2 && widget.onChangeLesson == null
              ? null
              : ClLink(
                  key: const ValueKey('att.change_lesson'),
                  label: attT('t1_cl_change_lesson'),
                  onPressed: widget.onChangeLesson ?? () => setState(() => _lessons = !_lessons),
                ),
        ),
        if (_lessons) ...[AppSpace.gapXs, bar],
        AppSpace.gapSm,
        ..._students(prov),
        AppSpace.gapMd,
        ParentComponent(featureKey: 'teacher_attendance.save_bar', child: _saveRow(prov)),
      ]),
    );
  }

  Widget _lessonChips(TeacherAttendanceProvider prov) => prov.sessions.isEmpty
      ? Text('no_sessions_available'.tr, style: AppType.meta(context))
      : AppHScroll(
          thumbVisibility: false,
          child: Row(children: [
            for (final (i, s) in prov.sessions.indexed) ...[
              if (i > 0) AppSpace.gapXs,
              AttChoice(label: s.name, selected: prov.selectedSession?.id == s.id, onTap: () => prov.selectSession(s)),
            ],
          ]),
        );

  List<Widget> _students(TeacherAttendanceProvider prov) {
    final c = context.colors;
    final list = prov.filtered;
    Widget stat(String key, int n, KitTone? tone) => Expanded(
          child: Semantics(
            label: '${attT(key)}: $n',
            excludeSemantics: true,
            child: ClStatTile(value: appNumber(n), label: attT(key), tone: tone),
          ),
        );
    return [
      ParentComponent(
        featureKey: 'teacher_attendance.stats',
        child: Row(children: [
          stat('t1_cl_group_students', prov.allStudents.length, null),
          AppSpace.gapXs,
          stat('t1_cl_present', prov.presentCount, c.kit.ok),
          AppSpace.gapXs,
          stat('t1_cl_absent', prov.absentCount, c.kit.error),
        ]),
      ),
      AppSpace.gapSm,
      LayoutBuilder(builder: (context, box) {
        final search = ParentComponent(
          featureKey: 'teacher_attendance.search',
          child: AppSearchField(controller: _searchCtrl, hint: attT('t1_cl_search'), debounce: Duration.zero, onChanged: prov.setSearch),
        );
        final all = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppButton.secondary(size: AppButtonSize.sm, icon: Icons.check_rounded, label: attT('t1_cl_all_present'), onPressed: () => _all(prov, true)),
          AppButton.secondary(size: AppButtonSize.sm, icon: Icons.close_rounded, label: attT('t1_cl_all_absent'), onPressed: () => _all(prov, false)),
        ]);
        return box.maxWidth >= 620
            ? Row(children: [Expanded(child: search), AppSpace.gapSm, all])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [search, AppSpace.gapXs, all]);
      }),
      AppSpace.gapSm,
      if (list.isEmpty)
        AppEmpty(icon: Icons.search_off_rounded, title: 'no_search_results'.tr)
      else
        LayoutBuilder(builder: (context, box) {
          final two = box.maxWidth >= 640;
          final w = two ? (box.maxWidth - AppSpace.sm) / 2 : box.maxWidth;
          return Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
            for (final s in list)
              SizedBox(
                key: ValueKey('att.student.${s.id}'),
                width: w,
                child: _StudentTile(student: s, onToggle: (v) => prov.toggleStudent(s.id, v)),
              ),
          ]);
        }),
    ];
  }

  Widget _saveRow(TeacherAttendanceProvider prov) {
    final n = {for (final c in prov.changes) c['id']}.length;
    final note = Text(
      n == 0
          ? attT('t1_cl_no_changes')
          : countText(n,
              ar1: 'عدّلت طالبًا واحدًا',
              ar2: 'عدّلت طالبين',
              arFew: 'عدّلت {n} طلاب',
              arMany: 'عدّلت {n} طالبًا',
              en1: 'You edited 1 student',
              en: 'You edited {n} students'),
      style: AppType.meta(context).copyWith(color: context.colors.textLight),
    );
    return LayoutBuilder(builder: (context, box) {
      final narrow = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 320;
      final save = AppButton.primary(
        icon: Icons.check_rounded,
        busy: prov.saving,
        expand: narrow,
        label: attT('t1_cl_save'),
        onPressed: prov.saving || prov.changes.isEmpty
            ? null
            : () async {
                final ok = await prov.saveAttendance(prov.changes);
                prov.clearChanges();
                if (!mounted) return;
                showAppNotice(ok ? 'attendance_saved'.tr : 'save_failed'.tr, error: !ok);
                if (ok) widget.onSaved?.call();
              },
      );
      return narrow
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [note, AppSpace.gapXs, save])
          : Row(children: [Expanded(child: note), AppSpace.gapSm, save]);
    });
  }
}

/// Student tile with presence switch: the name opens the student's analytics, the switch marks them.
class _StudentTile extends StatelessWidget {
  final AttendanceStudent student;
  final ValueChanged<bool> onToggle;

  const _StudentTile({required this.student, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final present = student.isPresent;
    final tone = present ? c.success : c.danger;
    // absent: a soft wash of the danger tint (the reference), present: the plain card
    final surface = present ? c.cardBg : Color.lerp(c.cardBg, c.kit.error.tint, .5)!;
    final meta = student.durationMinutes != null
        ? attT('t1_cl_duration_min', args: {'n': appNumber(student.durationMinutes ?? 0)})
        : (present ? '' : attT('t1_cl_no_show'));
    return AnimatedContainer(
      duration: AppMotion.of(context).fast,
      curve: AppMotion.curve,
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: present ? c.kit.line : c.danger.withValues(alpha: 0.22), width: AppBorder.strong),
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
      child: Row(children: [
        StudentTap(
            id: student.id,
            name: student.name,
            imageUrl: student.imageUrl,
            courseId: context.read<TeacherAttendanceProvider>().courseId,
            child: AppAvatar(name: student.name, url: student.imageUrl, size: AppIconSize.xl)),
        AppSpace.gapSm,
        Expanded(
          // tap the student → their analytics profile (progress, exams, marks, flags — the same one parents see)
          child: InkWell(
            borderRadius: AppRadius.controlAll,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => StudentAnalyticsProfileScreen.forTeacher(
                  studentId: student.id,
                  studentName: student.name,
                  courseId: context.read<TeacherAttendanceProvider>().courseId,
                ),
              ),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
              Text(student.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
              if (meta.isNotEmpty) Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
        ),
        AppSpace.gapXs,
        Text(present ? attT('t1_cl_present') : attT('t1_cl_absent'),
            style: AppType.label(context).copyWith(color: appInkOn(context, tone, surface))),
        AppSpace.gapXs,
        AppSwitch(value: present, onChanged: onToggle, semanticLabel: student.name),
      ]),
    );
  }
}

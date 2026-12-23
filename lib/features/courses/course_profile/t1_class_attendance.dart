// lib/features/courses/course_profile/t1_class_attendance.dart
//
// The Attendance tab of the teacher's course page (Tea1Class.dc.html?screen=attendance / attqr / attmanual), one page:
//
//   nothing running     [take attendance: lesson · way · settings]      [the course's switch · the attendance report]
//   registration open   [the QR with its time · projector · close]      [who checked in]
//   by hand             the register in one card (AttendanceRegister)
//
// and under it what the page always had: the full attendance list and the certificates. The numbers come from
// GET /course-profile/{id}/attendance; the running window is TeacherAttendanceController (app-wide: leaving the page
// keeps it open, the global bar shows the code). Opening "code on the screen" goes straight to the projector view.
//
//   ClassAttendancePage(profile:, onChanged:)     the tab
//   ClAttendanceReport(...)  ClPresentCard(...)   its cards, from plain values
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/attendance/analysis/teacher/teacher_attendance_screen.dart' show AttendanceRegister;
import 'package:flutter_education_app/features/attendance/attendance_live_screen.dart' show openAttendanceLive;
import 'package:flutter_education_app/features/attendance/attendance_qr_card.dart';
import 'package:flutter_education_app/features/attendance/attendance_strings.dart';
import 'package:flutter_education_app/features/attendance/attendance_take_panel.dart';
import 'package:flutter_education_app/features/attendance/attendance_ui.dart' show AttView, attViewMode;
import 'package:flutter_education_app/features/attendance/attendance_widgets.dart' show showTeacherAttendanceSheet;
import 'package:flutter_education_app/features/attendance/relay_host_provider.dart';
import 'package:flutter_education_app/features/attendance/teacher_attendance_controller.dart';
import 'package:flutter_education_app/features/attendance/teacher_attendance_launcher.dart' show LauncherSession;
import 'package:flutter_education_app/features/courses/course_profile/course_attendance_flag.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_page_api.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_page_models.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_models.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_parts.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_screen.dart' show cpErrorMessage;
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';
import 'package:flutter_education_app/features/profile/student_open.dart';

/// One student of the report's "lowest attendance".
typedef ClLowRow = ({int? id, String name, String? imageUrl, double rate});

/// The report's figures of [a]: the average share, who never came, the classes nobody took, the lowest three.
({double? average, int never, int notHeld, List<ClLowRow> lowest}) clAttendanceReport(CpAttendance a) {
  num n(dynamic v) => v is num ? v : 0;
  final counted = [for (final r in a.students) if (n(r['expected']) > 0) r];
  final held = [for (final s in a.sessions) if (s['held'] == true && n(s['expected']) > 0) s];
  return (
    average: held.isEmpty ? null : held.fold<double>(0, (m, s) => m + 100.0 * n(s['present']) / n(s['expected'])) / held.length,
    never: counted.where((r) => n(r['attended']) == 0).length,
    notHeld: a.missedByStaff,
    lowest: [
      for (final r in a.byRisk.where((r) => n(r['expected']) > 0 && n(r['absence_pct']) > 0).take(3))
        (
          id: r['user'] is Map ? int.tryParse('${(r['user'] as Map)['id']}') : null,
          name: '${r['user'] is Map ? (r['user'] as Map)['name'] ?? '' : ''}',
          imageUrl: r['user'] is Map ? (r['user'] as Map)['image_url']?.toString() : null,
          rate: 100.0 - n(r['absence_pct']),
        ),
    ],
  );
}

class ClassAttendancePage extends StatefulWidget {
  const ClassAttendancePage({super.key, required this.profile, required this.onChanged});

  final CourseProfile profile;
  final Future<void> Function() onChanged;

  @override
  State<ClassAttendancePage> createState() => _ClassAttendancePageState();
}

class _ClassAttendancePageState extends State<ClassAttendancePage> {
  final _ctl = TeacherAttendanceController.instance;
  Map<String, dynamic>? _raw;
  int _rev = 0;
  String? _error;
  CourseAttendanceFlag? _flag;
  bool _flagBusy = false;

  /// The lesson whose register is open.
  int? _manual;

  CourseProfile get _p => widget.profile;
  bool get _canAttend => _p.caps.anyAttend && !_p.readOnly && !_p.closed;
  bool get _canFlag => _p.caps.courseSettings && !_p.readOnly && courseAttendanceFlagAvailable;

  @override
  void initState() {
    super.initState();
    _load();
    if (_canFlag) _loadFlag();
  }

  Future<void> _load() async {
    if (!_p.caps.viewAttendance) return;
    try {
      final r = await ApiClient().get('/api/v1/course-profile/${_p.id}/attendance',
          queryParams: _p.pastVersion && _p.runId != null ? {'run_id': _p.runId} : null);
      if (!mounted) return;
      setState(() {
        _raw = Map<String, dynamic>.from(r as Map);
        _error = null;
        _rev++;
      });
    } catch (e) {
      if (mounted) setState(() => _error = cpErrorMessage(e));
    }
  }

  Future<void> _loadFlag() async {
    try {
      final s = await CoursePageApi(_p.id).attendanceFlag();
      if (mounted) setState(() => _flag = s);
    } catch (_) {} // an older server: the switch stays in the page's menu
  }

  Future<void> _reload() async {
    await _load();
    await widget.onChanged();
  }

  Future<void> _setFlag(bool on) async {
    final s = _flag;
    if (s == null) return;
    final ok = await appConfirm(
      context,
      message: courseAttendanceConfirmText(s, turnOn: on),
      danger: !on,
      confirmLabel: on ? t('تشغيل الحضور', 'Turn attendance on') : t('إيقاف الحضور', 'Turn attendance off'),
    );
    if (!ok || !mounted) return;
    setState(() => _flagBusy = true);
    try {
      showAppNotice(courseAttendanceDoneText(await CoursePageApi(_p.id).setAttendanceFlag(on)));
      await _loadFlag();
      await _reload();
    } catch (e) {
      showAppNotice(cpErrorMessage(e), error: true);
    }
    if (mounted) setState(() => _flagBusy = false);
  }

  List<LauncherSession> _lessons(CpAttendance? a) {
    final rows = {for (final s in a?.sessions ?? const <Map<String, dynamic>>[]) (s['id'] as num?)?.toInt(): s};
    return [
      for (final (i, s) in _p.attendableSessions.indexed)
        LauncherSession(
          id: s.id,
          number: i + 1,
          name: s.name,
          date: s.scheduledAt,
          section: s.track == 'section',
          missed: rows[s.id]?['missed_by_staff'] == true,
          rate: switch (rows[s.id]) {
            {'held': true, 'present': final num p, 'expected': final num e} when e > 0 => 100.0 * p / e,
            _ => null,
          },
        ),
    ];
  }

  Future<void> _start(LauncherSession s, AttView view) async {
    if (view == AttView.manual) {
      setState(() => _manual = s.id);
      return;
    }
    if (_ctl.isOpen) {
      showAppNotice(t('التسجيل مفتوح لحصة أخرى، أغلقه أولًا', 'Registration is open for another class, close it first'), error: true);
      return;
    }
    RelayHostProvider? host;
    try {
      host = context.read<RelayHostProvider>();
    } catch (_) {}
    attViewMode.value = view;
    _ctl.prepare(s.id, host, title: s.name, course: _p.id);
    await _ctl.open();
    if (mounted && _ctl.isOpen && view == AttView.code) await openAttendanceLive(context);
  }

  Future<void> _close() async {
    await _ctl.close();
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final a = _raw == null ? null : CpAttendance(_raw!);
    final manual = _manual;
    if (manual != null) {
      return AttendanceRegister(
        courseId: _p.id,
        sessionId: manual,
        onSaved: _reload,
        onChangeLesson: () => setState(() => _manual = null),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ListenableBuilder(
        listenable: _ctl,
        builder: (context, _) {
          final running = _ctl.window != null && (_ctl.isOpen || _ctl.isClosing) && _p.attendableSessions.any((s) => s.id == _ctl.sessionId);
          if (running) {
            return ClColumns(main: [
              AttQrCard(
                code: _ctl.code?.code ?? '------',
                secondsLeft: _ctl.secondsLeft,
                registrationLeft: _ctl.registrationLeft,
                lesson: _ctl.lessonTitle,
                open: _ctl.isOpen,
                busy: _ctl.loading,
                onProject: () => openAttendanceLive(context),
                onClose: _close,
              ),
            ], side: [
              ClPresentCard(present: _ctl.code?.presentCount ?? 0, expected: _ctl.expected, arrivals: _ctl.arrivals),
            ]);
          }
          return ClColumns(
            main: [
              if (_canAttend)
                AppCard(
                  child: AttendanceTakePanel(
                    key: ValueKey('take.${_p.attendableSessions.length}'),
                    sessions: _lessons(a),
                    manualAvailable: true,
                    busy: _ctl.loading,
                    error: _ctl.error,
                    settings: AttTakeSettings(
                      minutes: _ctl.minutes,
                      confirmations: _ctl.usesWitnesses ? _ctl.requiredWitnesses : 0,
                      allowWeb: _ctl.allowWeb,
                      onMinutes: _ctl.setMinutes,
                      onConfirmations: (n) {
                        _ctl.setMethod(n == 0 ? 'code' : 'both');
                        if (n > 0) _ctl.setWitnesses(n);
                      },
                      onAllowWeb: _ctl.setAllowWeb,
                      onMore: (s) => showTeacherAttendanceSheet(context, s.id, title: s.name),
                    ),
                    onStart: _start,
                  ),
                ),
            ],
            side: [
              if (_flag != null)
                AppCard(
                  child: ClSettingRow(
                    title: t('الحضور في الدورة', 'Attendance in this course'),
                    subtitle: t('إيقافه يوقف الحضور في كل حصص الدورة', 'Turning it off stops attendance in every class'),
                    trailing: AppSwitch(
                      key: const ValueKey('course_attendance_flag.switch'),
                      value: _flag!.enabled,
                      onChanged: _flagBusy ? null : _setFlag,
                      semanticLabel: t('الحضور في الدورة', 'Attendance in this course'),
                    ),
                  ),
                ),
              if (a != null && (a.sessions.isNotEmpty || a.students.isNotEmpty))
                ClAttendanceReport(report: clAttendanceReport(a), onExport: a.students.isEmpty ? null : () => cpExportAttendance(context, _p, a)),
            ],
          );
        },
      ),
      if (_p.role == 'ta') ...[
        SizedBox(height: clGap(context)),
        ClCallout(
          icon: Icons.badge_outlined,
          text: _p.caps.manageLecture
              ? t('مسموح لك بتعديل المحاضرات أيضًا', 'You may also edit lectures')
              : t('صلاحيتك في هذه الدورة: السكاشن والمعامل', 'Your part of this course: sections and labs'),
        ),
      ],
      if (_p.caps.viewAttendance) ...[
        SizedBox(height: clGap(context)),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ClHead(title: t('سجل الحضور', 'Attendance record')),
            AppSpace.gapSm,
            if (_raw == null && _error != null)
              AppEmpty(icon: Icons.error_outline_rounded, title: _error!, actionLabel: t('إعادة المحاولة', 'Retry'), onAction: _load)
            else if (_raw == null)
              const AppListSkeleton(items: 3)
            else
              CpAttendanceTab(key: ValueKey('record.$_rev'), profile: _p, initial: _raw, onChanged: _reload),
          ]),
        ),
      ],
      if (_p.certificates.isNotEmpty || _p.caps.manageCertificates) ...[
        SizedBox(height: clGap(context)),
        AppSectionTitle(t('الشهادات', 'Certificates'), subtitle: t('الجزء الذي تُمنح عنه كل شهادة وطريقة إرسالها', 'What each certifies and how it is sent')),
        AppSpace.gapXs,
        CpCertificatesTab(profile: _p, onChanged: widget.onChanged),
      ],
    ]);
  }
}

/// "Attendance report": three figures and the three students who came least.
class ClAttendanceReport extends StatelessWidget {
  const ClAttendanceReport({super.key, required this.report, this.onExport});

  final ({double? average, int never, int notHeld, List<ClLowRow> lowest}) report;
  final VoidCallback? onExport;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = report;
    final tiles = [
      ClStatTile(value: r.average == null ? '—' : appPercent(r.average!.round()), label: t('المتوسط', 'Average')),
      ClStatTile(value: appNumber(r.never), label: t('دون حضور', 'Never came')),
      ClStatTile(value: appNumber(r.notHeld), label: t('لم تُعقد', 'Not held')),
    ];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClHead(
          title: t('تقرير الحضور', 'Attendance report'),
          trailing: onExport == null
              ? null
              : AppButton.secondary(label: t('تصدير', 'Export'), icon: Icons.file_download_outlined, size: AppButtonSize.sm, onPressed: onExport),
        ),
        AppSpace.gapSm,
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, w) in tiles.indexed) ...[if (i > 0) AppSpace.gapXs, Expanded(child: w)],
          ]),
        ),
        if (r.lowest.isNotEmpty) ...[
          AppSpace.gapMd,
          Text(t('الأقل حضورًا', 'Lowest attendance'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
          for (final s in r.lowest)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.sm),
              child: Row(children: [
                StudentTap(id: s.id, name: s.name, imageUrl: s.imageUrl, child: AppAvatar(name: s.name, url: s.imageUrl, size: AppIconSize.xl)),
                AppSpace.gapSm,
                Expanded(
                  child: StudentTap(
                    id: s.id,
                    name: s.name,
                    imageUrl: s.imageUrl,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
                    ),
                  ),
                ),
                AppSpace.gapXs,
                ClTag(appPercent(s.rate.round()), s.rate < 50 ? c.kit.error : (s.rate < 75 ? c.kit.warmTone : c.kit.ok)),
              ]),
            ),
        ],
      ]),
    );
  }
}

/// "Present": the count, its bar and the last students who checked in.
class ClPresentCard extends StatelessWidget {
  const ClPresentCard({super.key, required this.present, required this.expected, required this.arrivals});

  final int present;
  final int? expected;
  final List<AttArrival> arrivals;

  static String? _via(String? v) => switch (v) {
        'qr' || 'code' || 'relay' || 'manual' => attT('t1_cl_via_$v'),
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = expected ?? 0;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClHead(
          title: attT('t1_cl_attendees'),
          trailing: ClTag(total == 0 ? appNumber(present) : attT('t1_cl_of', args: {'n': appNumber(present), 't': appNumber(total)}), c.kit.ok),
        ),
        if (total > 0) ...[AppSpace.gapSm, AppProgressBar(value: (100.0 * present / total).clamp(0, 100).toDouble(), color: c.success)],
        AppSpace.gapXs,
        if (arrivals.isEmpty && present == 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
            child: Text(attT('t1_cl_none_yet'), textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textLight)),
          ),
        for (final (i, a) in arrivals.take(8).indexed) ...[
          if (i > 0) const ClDashRule(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: Row(children: [
              StudentTap(id: a.id, name: a.name, imageUrl: a.imageUrl, child: AppAvatar(name: a.name, url: a.imageUrl, size: AppIconSize.xl)),
              AppSpace.gapSm,
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  StudentTap(id: a.id, name: a.name, imageUrl: a.imageUrl, child: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context))),
                  if (_via(a.via) != null) Text(_via(a.via)!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight)),
                ]),
              ),
              if (a.at != null) Text(AppTime.time(a.at!), style: AppType.meta(context).copyWith(color: c.textLight)),
            ]),
          ),
        ],
      ]),
    );
  }
}

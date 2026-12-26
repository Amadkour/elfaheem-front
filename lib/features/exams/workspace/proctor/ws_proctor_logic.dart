// The proctor report's decisions, pure (exams redesign P4, T12): who needs a decision, who has alerts, the first tab, the
// timeline in short chips and the export. Built on proctor_report.dart's models.
library;

import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asBool, asInt, asMap;
import 'package:flutter_education_app/features/exams/exam_rounds.dart' show roundName;
import 'package:flutter_education_app/features/exams/proctor/proctor_report.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// The order of the report: who waits for a decision, then alerts, then everyone.
enum ProctorGroup { decide, alerts, all }

/// A cancelled attempt no longer waits for anything.
bool proctorNeedsDecision(ProctorAttemptItem i) => i.locked;
bool proctorHasAlerts(ProctorAttemptItem i) => !i.locked && i.flagged && i.state != 'void';

/// A cancelled attempt (void): neither waiting, nor flagged, nor clean.
bool proctorCancelled(ProctorAttemptItem i) => !i.locked && i.state == 'void';
bool proctorClean(ProctorAttemptItem i) => !proctorNeedsDecision(i) && !proctorHasAlerts(i) && !proctorCancelled(i);

List<ProctorAttemptItem> proctorGroup(List<ProctorAttemptItem> items, ProctorGroup g) => switch (g) {
      ProctorGroup.decide => [for (final i in items) if (proctorNeedsDecision(i)) i],
      ProctorGroup.alerts => [for (final i in items) if (proctorHasAlerts(i)) i],
      ProctorGroup.all => items,
    };

/// The page opens on the first group that holds someone.
ProctorGroup proctorFirstGroup(List<ProctorAttemptItem> items) =>
    ProctorGroup.values.firstWhere((g) => proctorGroup(items, g).isNotEmpty, orElse: () => ProctorGroup.all);

/// The attempt is open, so minutes can be added.
bool proctorOpenAttempt(ProctorAttemptItem i) => i.state == 'in_progress' || i.state == 'locked';

const _leaveKinds = {'leave', 'tab_hidden', 'blur', 'window_blur'};

/// A moment of the timeline in a chip: «١٠:٠٤ خروج ٢٠ ث»; [hot] = the one that locked the exam.
class ProctorMoment {
  const ProctorMoment(this.text, {this.hot = false});
  final String text;
  final bool hot;
}

/// The last [max] moments worth showing (no notes, no start photo, no engine's own `locked` mark), and how many
/// earlier ones are left out.
(List<ProctorMoment>, int) proctorMoments(ProctorReport r, {int max = 4}) {
  final rows = [for (final x in r.rows) if (!const {'note', 'start', 'locked'}.contains(x.kind) && !x.companionEnded) x];
  final from = rows.length > max ? rows.length - max : 0;
  return (
    [
      for (final x in rows.skip(from))
        ProctorMoment(
          appDigits([
            if (x.at != null) _hour(x.at!),
            _leaveKinds.contains(x.kind) ? xw('xw_p4_rep_left') : proctorEventLabel(x.kind),
            if (asInt(x.meta['seconds']) > 0) _span(asInt(x.meta['seconds'])),
          ].join(' ')),
          hot: x.consequence == 'lock',
        ),
    ],
    from,
  );
}

/// The hour without ص / م: the card's line says the half of the day.
String _hour(DateTime at) => AppTime.time(at).split(AppTime.nbsp).first;

String _span(int s) => s < 60 ? xwFill('xw_p4_rep_sec', {'n': '$s'}) : xwFill('xw_p4_rep_min', {'n': '${(s / 60).round()}'});

/// «مغادرة الصفحة، الكاميرا».
String proctorWatched(ProctorOptions o) {
  final l = [
    if (o.leave.enabled) xw('xw_p4_rep_w_leave'),
    if (o.cameraRequired || o.look.enabled || o.evidence.photos) xw('xw_p4_rep_w_camera'),
    if (o.micRequired || o.audio.enabled) xw('xw_p4_rep_w_mic'),
    if (o.fullscreen) xw('xw_p4_rep_w_full'),
  ];
  return l.isEmpty ? xw('xw_p4_rep_w_none') : l.join(xw('xw_p4_comma'));
}

/// The phone may stand in for the camera (`proctoring.companion.allowed`), and there is a camera to stand in for.
bool proctorPhoneAllowed(Map<String, dynamic> proctoring, ProctorOptions o) =>
    (o.cameraRequired || o.micRequired) && asBool(asMap(proctoring['companion'])['allowed']);

String proctorLevelLabel(String preset) =>
    xw('xw_p4_rep_level_${const {'standard', 'strict', 'custom'}.contains(preset) ? preset : 'off'}');

AppTableExport proctorExport(List<ProctorAttemptItem> items, String Function(int id) name, {required String examTitle, required bool rounds}) =>
    bilingualExport(() => AppTableExport(
          id: 'exam_proctor_report',
          title: xw('xw_p4_report'),
          subtitle: examTitle,
          columns: [
            AppExportColumn('student', xw('xw_p4_rep_student'), locked: true),
            if (rounds) AppExportColumn('round', xw('xw_p4_rep_round')),
            AppExportColumn('state', xw('xw_p4_rep_state')),
            AppExportColumn('alerts', xw('xw_p4_d_alerts'), type: AppColType.integer),
            AppExportColumn('risk', xw('xw_p4_rep_risk'), type: AppColType.integer),
            AppExportColumn('locked_at', xw('xw_p4_rep_lock_time')),
            AppExportColumn('reason', xw('xw_p4_d_lock')),
            AppExportColumn('photos', xw('xw_p4_photos'), type: AppColType.integer),
          ],
          rows: [
            for (final i in items)
              {
                'student': name(i.studentId),
                'round': roundName(i.roundNo),
                'state': proctorStateText(i.state),
                'alerts': i.eventCount,
                'risk': i.riskScore,
                'locked_at': i.lockedAt == null ? '' : AppTime.dateTime(i.lockedAt!),
                'reason': proctorTeacherLockReason(i.lockReason) ?? '',
                'photos': i.photos,
              },
          ],
        ));

/// The attempt's state in words, the engine's own ends included.
String proctorStateText(String state) => switch (state) {
      'in_progress' => xw('xw_p4_s_sitting'),
      'locked' => xw('xw_p4_s_locked'),
      'submitted' || 'auto_submitted' => xw('xw_p4_s_done'),
      'void' => xw('xw_p4_s_void'),
      _ => proctorStateLabel(state),
    };

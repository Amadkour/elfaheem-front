// The settings page's decisions (exams redesign P3, T14). Pure: which sections an exam has, and why a field is locked
// (the server's `editable` list first, the guard's words for the reason).
library;

import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamDraft;
import 'package:flutter_education_app/features/exams/exam_live_settings.dart';
import 'package:flutter_education_app/features/exams/exam_policy.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_scope.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

enum WsSettingsSection { time, entry, students, results, proctoring, fields, scope, paper }

String wsSectionTitle(WsSettingsSection s) => xw('xw_set_${s.name}');

/// The short word of the phone's strip.
String wsSectionShort(WsSettingsSection s) => xw('xw_set_${s.name}_short');

/// [scopeOn]: the exam belongs to a course and the scope or the certificate switch is on.
List<WsSettingsSection> wsSettingsSections({required bool paper, required bool scopeOn, required bool proctoring}) => [
      WsSettingsSection.time,
      WsSettingsSection.entry,
      WsSettingsSection.students,
      WsSettingsSection.results,
      if (!paper && proctoring) WsSettingsSection.proctoring,
      WsSettingsSection.fields,
      if (scopeOn) WsSettingsSection.scope,
      if (paper) WsSettingsSection.paper,
    ];

/// The settings to send for a new scope, role or certificate: only those, over what the server holds [now] (it replaces
/// the whole object). [loaded]: the exam as the page last read it.
Map<String, dynamic> wsScopeSettings({required ExamDraft now, required ExamDraft loaded, required ExamScopeRef scope, required ExamRole role, int? cert}) {
  final picked = examScopeSettings(scope: scope, role: role, certificateId: cert);
  final certMoved = cert != wsCertificateOf(loaded);
  final scopeMoved = scope != ExamScopeRef.fromSettings(loaded.settings) || (role == ExamRole.entry) != loaded.isEntry;
  return {
    ...now.settings,
    for (final e in picked.entries)
      if (e.key == 'certificate_id' ? certMoved : scopeMoved) e.key: e.value,
  };
}

int? wsCertificateOf(ExamDraft e) => e.settings['certificate_id'] == null ? null : asInt(e.settings['certificate_id']);

/// Why [field] (a live-settings field) cannot change now; null = it can.
String? wsFieldLock(LiveSettings s, ExamWsGuards g, String field) {
  final timing = const {'ends_at', 'duration_minutes', 'extra_minutes'}.contains(field);
  final guard = field == 'starts_at' ? g.canEditStart() : (timing ? g.canEditTiming() : null);
  if (guard != null && !guard.allowed) return guard.reason;
  // more attempts would let a student who saw the answers sit again
  if (field == 'max_attempts' && g.f.keyOut && !s.closed) return Guard.fromCode('key_released')!.reason;
  if (s.can(field)) return null;
  if (s.closed || s.status == 'archived') return Guard.fromCode('exam_closed')!.reason;
  if (field == 'starts_at') return Guard.fromCode('exam_started')!.reason;
  return Guard.fromCode('exam_paused')!.reason;
}

/// The platform's (and the organization's) limits, said under their section; empty = none to say.
List<String> wsLimitLines(WsSettingsSection s, ExamPolicy p) => switch (s) {
      WsSettingsSection.time => [if (p.maxDurationMinutes > 0) ?examPolicyCodeText('policy_duration', policy: p)],
      WsSettingsSection.entry => [
          if (p.attemptsCap < 100) ?examPolicyCodeText('policy_attempts', policy: p),
          if (!p.allowUnlimitedAttempts) ?examPolicyCodeText('policy_unlimited_attempts', policy: p),
        ],
      WsSettingsSection.results => [if (!p.allowAnswerKey) ?examPolicyCodeText('policy_answer_key', policy: p)],
      _ => const [],
    };

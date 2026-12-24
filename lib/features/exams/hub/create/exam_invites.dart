// Invitations of a "specific students" exam (D-2463): the audience route, used by the wizard after publishing (the
// guests' e-mails) and by the Exams hub's «إضافة طلاب» at any time, also while the exam runs. Every new student gets
// an e-mail and an in-app notification at once (never twice); an address without an account becomes a guest invite.
//
//   POST /api/v1/exam/exams/{id}/audience/students  {user_ids?, emails?, access_code?}
//     → {user_ids, invited, already, mail_configured, delivered, guests: [{email, invited, reason?}]}
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_notice.dart' show showAppNotice;
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, asMapList, t;
import 'package:flutter_education_app/features/certificates/issue/cert_issue_api.dart' show CertIssueApi;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show authoringError;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult, ExamEngineApi, engineCall;
import 'package:flutter_education_app/features/exams/hub/create/exam_audience.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_audience_step.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show SharedCourse;

typedef ExamInviteSaver = Future<EngineResult> Function(int examId, Map<String, dynamic> body);

/// The body of the audience route (empty parts left out).
Map<String, dynamic> audienceStudentsBody({Iterable<int> userIds = const [], Iterable<String> emails = const [], String? accessCode}) => {
      if (userIds.isNotEmpty) 'user_ids': userIds.toList(),
      if (emails.isNotEmpty) 'emails': emails.toList(),
      if (accessCode != null && accessCode.trim().isNotEmpty) 'access_code': accessCode.trim(),
    };

/// The most addresses one call carries (the route takes 500 people per call, ids included).
const kInviteChunk = 400;

/// [body] as the calls it takes: one, or several when a file brought more than [kInviteChunk] addresses (the ids and
/// the first addresses together, then the rest; each call carries the access code).
List<Map<String, dynamic>> inviteBodies(Map<String, dynamic> body, {int chunk = kInviteChunk}) {
  final emails = [for (final e in (body['emails'] as List? ?? const [])) '$e'];
  if (emails.length <= chunk) return [body];
  return [
    for (var i = 0; i < emails.length; i += chunk)
      {
        if (i == 0 && body['user_ids'] != null) 'user_ids': body['user_ids'],
        'emails': emails.sublist(i, i + chunk > emails.length ? emails.length : i + chunk),
        if (body['access_code'] != null) 'access_code': body['access_code'],
      },
  ];
}

/// The answers of several calls as one: counts added up, every guest row, e-mail "not set up" if any call said so.
Map<String, dynamic> mergeInviteAnswers(List<Map<String, dynamic>> answers) => answers.length == 1
    ? answers.single
    : {
        ...answers.last,
        'invited': answers.fold<int>(0, (n, m) => n + asInt(m['invited'])),
        'already': answers.fold<int>(0, (n, m) => n + asInt(m['already'])),
        'guests': [for (final m in answers) ...asMapList(m['guests'])],
        'mail_configured': answers.every((m) => m['mail_configured'] != false),
        'delivered': answers.every((m) => m['delivered'] != false),
      };

/// A long list goes in several calls; the first refusal stops it (what went before stays invited, and a new try
/// answers "already" for those).
Future<EngineResult> addExamStudents(int examId, Map<String, dynamic> body) async {
  final answers = <Map<String, dynamic>>[];
  for (final b in inviteBodies(body)) {
    final r = await engineCall(() => ApiClient().post('${ExamEngineApi.base}/exams/$examId/audience/students', body: b));
    if (!r.ok) return r;
    answers.add(asMap(r.map));
  }
  return EngineResult.ok(mergeInviteAnswers(answers));
}

/// What the teacher is told after invitations went out; the warning when the platform's e-mail is not set up.
({String text, bool warn}) inviteOutcomeText(Map<String, dynamic> m) {
  final sent = asInt(m['invited'] ?? m['sent_now']) + [for (final g in asMapList(m['guests'])) if (g['invited'] == true) g].length + asInt(m['guests_now']);
  final mail = m['mail_configured'] != false;
  if (!mail) {
    return (
      text: t('وصلت الإشعارات داخل التطبيق، لكن البريد الإلكتروني غير مُعدّ في المنصة فلم تُرسل رسائل البريد',
          'The in-app notifications went out, but e-mail is not set up on the platform, so no e-mail was sent'),
      warn: true,
    );
  }
  return (text: sent == 0 ? t('ما فيه دعوات جديدة: كلهم مدعوين من قبل', 'No new invitations: everyone was invited already') : t('أُرسلت ${invitedCountText(sent)}', 'Sent ${invitedCountText(sent)}'), warn: false);
}

/// «إضافة طلاب»: the hub's drawer that adds students (and guests) to a "specific students" exam.
Future<void> openExamStudentsSheet(BuildContext context, {required int examId, required List<SharedCourse> courses, required Future<void> Function() onSaved, ExamInviteSaver? saver}) =>
    showAppDrawer<void>(
      context,
      title: t('إضافة طلاب', 'Add students'),
      icon: Icons.person_add_alt_1_outlined,
      builder: (ctx) => SingleChildScrollView(
        child: ExamStudentsEditor(
          examId: examId,
          courses: courses,
          saver: saver ?? addExamStudents,
          onSaved: () async {
            Navigator.of(ctx).pop();
            await onSaved();
          },
        ),
      ),
    );

class ExamStudentsEditor extends StatefulWidget {
  const ExamStudentsEditor({super.key, required this.examId, required this.courses, required this.saver, required this.onSaved});
  final int examId;
  final List<SharedCourse> courses;
  final ExamInviteSaver saver;
  final Future<void> Function() onSaved;

  @override
  State<ExamStudentsEditor> createState() => _ExamStudentsEditorState();
}

class _ExamStudentsEditorState extends State<ExamStudentsEditor> {
  final _audience = ExamAudience()..kind = AudienceKind.students;
  bool _busy = false;
  String? _error;

  Future<List<AudienceStudent>> _search(String q) async {
    final api = CertIssueApi();
    final out = <int, AudienceStudent>{};
    await Future.wait([
      for (final c in widget.courses)
        api.students(courseId: c.id, q: q, size: 10).then((r) {
          for (final s in r.items) {
            out[s.id] = AudienceStudent(id: s.id, name: s.name, hint: s.hint);
          }
        }).catchError((_) {}),
    ]);
    return out.values.toList();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.saver(widget.examId, audienceStudentsBody(userIds: [for (final s in _audience.students) s.id], emails: _audience.emails));
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _busy = false;
        _error = examAudienceCodeText(r.code) ?? authoringError(r);
      });
      return;
    }
    final o = inviteOutcomeText(asMap(r.map));
    showAppNotice(o.text, error: o.warn);
    await widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AudiencePicker(
        audience: _audience,
        courses: widget.courses,
        onChanged: () => setState(() {}),
        search: _search,
        studentsOnly: true,
        guestsOn: !AppConfig.disableList.contains(kExamGuestInvitesKey),
      ),
      if (_error != null) ...[
        const SizedBox(height: AppSpace.xs),
        Text(_error!, style: AppType.meta(context).copyWith(color: c.danger)),
      ],
      const SizedBox(height: AppSpace.sm),
      AppButton.primary(
        key: const ValueKey('invite.add'),
        label: t('أضف وأرسل الدعوات', 'Add and send the invitations'),
        icon: Icons.send_rounded,
        expand: true,
        busy: _busy,
        onPressed: _busy || !_audience.ready ? null : _save,
      ),
    ]);
  }
}

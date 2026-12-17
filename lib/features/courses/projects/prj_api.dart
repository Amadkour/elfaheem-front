// lib/features/courses/projects/prj_api.dart — the course projects' API (D-2760 …): one interface, the real client over
// `ApiClient` and an in-memory fake the widget tests use. Every route is under `/api/v1/courses/{cid}/projects`
// (contract: D:/platform/PROJECTS_CONTRACT.md). Errors are `ApiException` with the server's `code`; their sentences are
// `prjErrorText` (prj_texts.dart). The workspace / run routes (F4) are not here yet.
//
//   GET    …/projects                          → PrjList (student cards or staff rows, by role)
//   GET    …/projects/{pid}                    → PrjProject (staff); ?as=student[&locked=1] → PrjMe
//   POST   …/projects                          → PrjProject (draft); PUT …/{pid} (whole object + version)
//   POST   …/{pid}/publish|close|reopen|archive → PrjProject;   DELETE …/{pid}
//   POST   …/{pid}/attachments (multipart) / DELETE …/attachments/{aid} → PrjProject;  GET …/attachments/{aid}/link
//   POST   …/{pid}/unlock {student_id}
//   GET|POST …/{pid}/teams, PUT|DELETE …/teams/{tid}, POST …/teams/random|lock
//   GET    …/{pid}/grading, GET …/teams/{tid}/review, PUT …/teams/{tid}/grade, POST …/teams/{tid}/return,
//          POST …/{pid}/grades/publish
//   GET    …/{pid}/me, POST …/me/team|team/join|team/leave, POST …/me/submit
library;

import 'dart:typed_data';

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap;

import 'prj_models.dart';

abstract class PrjApi {
  // ── both roles
  Future<PrjList> list(int courseId);

  // ── staff: projects
  Future<PrjProject> get(int courseId, int projectId);

  /// The project as a student would see it (no team, no submissions); [locked] = the locked card.
  Future<PrjMe> previewAsStudent(int courseId, int projectId, {bool locked = false});
  Future<PrjProject> create(int courseId, PrjDraft draft);

  /// A PUT replaces the WHOLE object: [draft] carries every field; [version] is the one last read (409 `stale_version`).
  Future<PrjProject> update(int courseId, int projectId, PrjDraft draft, {required int version});

  /// [action]: `publish` | `close` | `reopen` | `archive`.
  Future<PrjProject> transition(int courseId, int projectId, String action);
  Future<void> delete(int courseId, int projectId);
  Future<PrjProject> addAttachment(int courseId, int projectId, {required String fileName, required Uint8List bytes});
  Future<PrjProject> removeAttachment(int courseId, int projectId, int attachmentId);
  Future<PrjFileLink> attachmentLink(int courseId, int projectId, int attachmentId);
  Future<void> unlock(int courseId, int projectId, int studentId);

  // ── staff: teams
  Future<PrjTeamsBody> teams(int courseId, int projectId);
  Future<PrjTeam> createTeam(int courseId, int projectId, {required String name, required List<int> studentIds});

  /// The PUT replaces the team: send every field. A warning code (`membership_after_submission`) comes back in [PrjTeamSaved].
  Future<PrjTeamSaved> updateTeam(int courseId, int projectId, int teamId,
      {required String name, required List<int> studentIds, required bool locked, DateTime? dueOverrideAt});
  Future<void> deleteTeam(int courseId, int projectId, int teamId);
  Future<PrjTeamsBody> randomTeams(int courseId, int projectId, int size);
  Future<PrjTeamsBody> lockTeams(int courseId, int projectId);

  // ── staff: grading
  Future<PrjQueue> grading(int courseId, int projectId, {PrjGradeState? state, String? cursor});
  Future<PrjReview> review(int courseId, int projectId, int teamId, {int? submissionId});

  /// [same] = one grade for the whole team ([teamScores]); otherwise each member's own scores. [version] is the review's.
  Future<PrjReview> saveGrade(
    int courseId,
    int projectId,
    int teamId, {
    required bool same,
    Map<String, double>? teamScores,
    List<PrjMemberGrade> members = const [],
    String feedback = '',
    required int version,
  });

  /// Sends the team back to edit (a [note] is required); [reopenUntil] null = the server's 7 days.
  Future<PrjReview> returnForEdit(int courseId, int projectId, int teamId, {required String note, DateTime? reopenUntil});

  /// Publishes the grades of [teamIds] (null = every graded team).
  Future<PrjPublishResult> publishGrades(int courseId, int projectId, {List<int>? teamIds});

  // ── student
  Future<PrjMe> me(int courseId, int projectId);
  Future<PrjMe> createMyTeam(int courseId, int projectId, String name);
  Future<PrjMe> joinTeam(int courseId, int projectId, String code);
  Future<PrjMe> leaveTeam(int courseId, int projectId);
  Future<PrjSubmitResult> submit(int courseId, int projectId, {String? note});
}

/// A team save: the team and the server's optional warning code.
class PrjTeamSaved {
  const PrjTeamSaved(this.team, {this.warning});
  final PrjTeam team;
  final String? warning;
}

class RemotePrjApi implements PrjApi {
  RemotePrjApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;

  static String _base(int cid) => '/api/v1/courses/$cid/projects';
  static String _p(int cid, int pid) => '${_base(cid)}/$pid';
  static String _t(int cid, int pid, int tid) => '${_p(cid, pid)}/teams/$tid';

  @override
  Future<PrjList> list(int courseId) async => PrjList.fromJson(await _api.get(_base(courseId)));

  @override
  Future<PrjProject> get(int courseId, int projectId) async => PrjProject.fromJson(await _api.get(_p(courseId, projectId)));

  @override
  Future<PrjMe> previewAsStudent(int courseId, int projectId, {bool locked = false}) async => PrjMe.fromJson(
      await _api.get(_p(courseId, projectId), queryParams: {'as': 'student', if (locked) 'locked': 1}));

  @override
  Future<PrjProject> create(int courseId, PrjDraft draft) async =>
      PrjProject.fromJson(await _api.post(_base(courseId), body: draft.toBody()));

  @override
  Future<PrjProject> update(int courseId, int projectId, PrjDraft draft, {required int version}) async =>
      PrjProject.fromJson(await _api.put(_p(courseId, projectId), body: draft.toBody(version: version)));

  @override
  Future<PrjProject> transition(int courseId, int projectId, String action) async {
    assert(const {'publish', 'close', 'reopen', 'archive'}.contains(action));
    return PrjProject.fromJson(await _api.post('${_p(courseId, projectId)}/$action'));
  }

  @override
  Future<void> delete(int courseId, int projectId) async {
    await _api.delete(_p(courseId, projectId));
  }

  @override
  Future<PrjProject> addAttachment(int courseId, int projectId, {required String fileName, required Uint8List bytes}) async =>
      PrjProject.fromJson(await _api.postMultipart('${_p(courseId, projectId)}/attachments',
          fields: const {}, fileField: 'file', fileName: fileName, fileBytes: bytes));

  @override
  Future<PrjProject> removeAttachment(int courseId, int projectId, int attachmentId) async =>
      PrjProject.fromJson(await _api.delete('${_p(courseId, projectId)}/attachments/$attachmentId'));

  @override
  Future<PrjFileLink> attachmentLink(int courseId, int projectId, int attachmentId) async =>
      PrjFileLink.fromJson(await _api.get('${_p(courseId, projectId)}/attachments/$attachmentId/link'));

  @override
  Future<void> unlock(int courseId, int projectId, int studentId) async {
    await _api.post('${_p(courseId, projectId)}/unlock', body: {'student_id': studentId});
  }

  @override
  Future<PrjTeamsBody> teams(int courseId, int projectId) async =>
      PrjTeamsBody.fromJson(await _api.get('${_p(courseId, projectId)}/teams'));

  PrjTeam _team(dynamic r) => PrjTeam.fromJson(asMap(r)) ?? const PrjTeam(id: 0);

  @override
  Future<PrjTeam> createTeam(int courseId, int projectId, {required String name, required List<int> studentIds}) async =>
      _team(await _api.post('${_p(courseId, projectId)}/teams', body: {'name': name.trim(), 'student_ids': studentIds}));

  @override
  Future<PrjTeamSaved> updateTeam(int courseId, int projectId, int teamId,
      {required String name, required List<int> studentIds, required bool locked, DateTime? dueOverrideAt}) async {
    final r = asMap(await _api.put(_t(courseId, projectId, teamId), body: {
      'name': name.trim(),
      'student_ids': studentIds,
      'locked': locked,
      'due_override_at': dueOverrideAt?.toUtc().toIso8601String(),
    }));
    final w = r['warning'];
    return PrjTeamSaved(_team(r), warning: w == null ? null : '$w');
  }

  @override
  Future<void> deleteTeam(int courseId, int projectId, int teamId) async {
    await _api.delete(_t(courseId, projectId, teamId));
  }

  @override
  Future<PrjTeamsBody> randomTeams(int courseId, int projectId, int size) async =>
      PrjTeamsBody.fromJson(await _api.post('${_p(courseId, projectId)}/teams/random', body: {'size': size}));

  @override
  Future<PrjTeamsBody> lockTeams(int courseId, int projectId) async =>
      PrjTeamsBody.fromJson(await _api.post('${_p(courseId, projectId)}/teams/lock'));

  @override
  Future<PrjQueue> grading(int courseId, int projectId, {PrjGradeState? state, String? cursor}) async =>
      PrjQueue.fromJson(await _api.get('${_p(courseId, projectId)}/grading',
          queryParams: {if (state != null) 'state': state.wire, if (cursor != null) 'cursor': cursor}));

  @override
  Future<PrjReview> review(int courseId, int projectId, int teamId, {int? submissionId}) async => PrjReview.fromJson(
      await _api.get('${_t(courseId, projectId, teamId)}/review', queryParams: {if (submissionId != null) 'submission': submissionId}));

  @override
  Future<PrjReview> saveGrade(
    int courseId,
    int projectId,
    int teamId, {
    required bool same,
    Map<String, double>? teamScores,
    List<PrjMemberGrade> members = const [],
    String feedback = '',
    required int version,
  }) async =>
      PrjReview.fromJson(await _api.put('${_t(courseId, projectId, teamId)}/grade', body: {
        'mode': same ? 'same' : 'individual',
        'team_scores': ?teamScores,
        'members': [for (final m in members) m.toBody()],
        'feedback': feedback,
        'version': version,
      }));

  @override
  Future<PrjReview> returnForEdit(int courseId, int projectId, int teamId, {required String note, DateTime? reopenUntil}) async =>
      PrjReview.fromJson(await _api.post('${_t(courseId, projectId, teamId)}/return',
          body: {'note': note.trim(), 'reopen_until': ?reopenUntil?.toUtc().toIso8601String()}));

  @override
  Future<PrjPublishResult> publishGrades(int courseId, int projectId, {List<int>? teamIds}) async =>
      PrjPublishResult.fromJson(await _api.post('${_p(courseId, projectId)}/grades/publish', body: {'team_ids': ?teamIds}));

  @override
  Future<PrjMe> me(int courseId, int projectId) async => PrjMe.fromJson(await _api.get('${_p(courseId, projectId)}/me'));

  @override
  Future<PrjMe> createMyTeam(int courseId, int projectId, String name) async =>
      PrjMe.fromJson(await _api.post('${_p(courseId, projectId)}/me/team', body: {'name': name.trim()}));

  @override
  Future<PrjMe> joinTeam(int courseId, int projectId, String code) async =>
      PrjMe.fromJson(await _api.post('${_p(courseId, projectId)}/me/team/join', body: {'code': code.trim().toUpperCase()}));

  @override
  Future<PrjMe> leaveTeam(int courseId, int projectId) async => PrjMe.fromJson(await _api.post('${_p(courseId, projectId)}/me/team/leave'));

  @override
  Future<PrjSubmitResult> submit(int courseId, int projectId, {String? note}) async => PrjSubmitResult.fromJson(
      await _api.post('${_p(courseId, projectId)}/me/submit', body: {if (note != null && note.trim().isNotEmpty) 'note': note.trim()}));
}

/// An in-memory [PrjApi] for widget tests: answers what the test sets, records every call as `name(args)` in [calls], and
/// throws [error] (an `ApiException`) instead when set. Every field has a calm default.
class FakePrjApi implements PrjApi {
  FakePrjApi({
    this.listAnswer = const PrjList(),
    PrjProject? project,
    this.meAnswer = const PrjMeLocked(PrjLockedCard(id: 1, position: 1)),
    this.teamsAnswer = const PrjTeamsBody(),
    this.queueAnswer = const PrjQueue(),
    PrjReview? reviewAnswer,
    this.error,
  })  : project = project ?? const PrjProject(id: 1),
        reviewAnswer = reviewAnswer ?? const PrjReview(team: PrjTeam(id: 1));

  PrjList listAnswer;
  PrjProject project;
  PrjMe meAnswer;
  PrjTeamsBody teamsAnswer;
  PrjQueue queueAnswer;
  PrjReview reviewAnswer;
  PrjPublishResult publishAnswer = const PrjPublishResult();
  PrjFileLink linkAnswer = const PrjFileLink(url: 'https://example.test/file');

  /// Thrown by the NEXT call (and cleared) when [failOnce], by every call otherwise.
  ApiException? error;
  bool failOnce = false;

  final calls = <String>[];

  T _go<T>(String call, T Function() answer) {
    calls.add(call);
    final e = error;
    if (e != null) {
      if (failOnce) error = null;
      throw e;
    }
    return answer();
  }

  @override
  Future<PrjList> list(int courseId) async => _go('list($courseId)', () => listAnswer);
  @override
  Future<PrjProject> get(int courseId, int projectId) async => _go('get($courseId,$projectId)', () => project);
  @override
  Future<PrjMe> previewAsStudent(int courseId, int projectId, {bool locked = false}) async =>
      _go('previewAsStudent($courseId,$projectId,$locked)', () => meAnswer);
  @override
  Future<PrjProject> create(int courseId, PrjDraft draft) async => _go('create($courseId)', () => project);
  @override
  Future<PrjProject> update(int courseId, int projectId, PrjDraft draft, {required int version}) async =>
      _go('update($courseId,$projectId,v$version)', () => project);
  @override
  Future<PrjProject> transition(int courseId, int projectId, String action) async =>
      _go('$action($courseId,$projectId)', () => project);
  @override
  Future<void> delete(int courseId, int projectId) async => _go('delete($courseId,$projectId)', () {});
  @override
  Future<PrjProject> addAttachment(int courseId, int projectId, {required String fileName, required Uint8List bytes}) async =>
      _go('addAttachment($courseId,$projectId,$fileName)', () => project);
  @override
  Future<PrjProject> removeAttachment(int courseId, int projectId, int attachmentId) async =>
      _go('removeAttachment($courseId,$projectId,$attachmentId)', () => project);
  @override
  Future<PrjFileLink> attachmentLink(int courseId, int projectId, int attachmentId) async =>
      _go('attachmentLink($courseId,$projectId,$attachmentId)', () => linkAnswer);
  @override
  Future<void> unlock(int courseId, int projectId, int studentId) async => _go('unlock($courseId,$projectId,$studentId)', () {});
  @override
  Future<PrjTeamsBody> teams(int courseId, int projectId) async => _go('teams($courseId,$projectId)', () => teamsAnswer);
  @override
  Future<PrjTeam> createTeam(int courseId, int projectId, {required String name, required List<int> studentIds}) async =>
      _go('createTeam($courseId,$projectId,$name,$studentIds)', () => const PrjTeam(id: 1));
  @override
  Future<PrjTeamSaved> updateTeam(int courseId, int projectId, int teamId,
          {required String name, required List<int> studentIds, required bool locked, DateTime? dueOverrideAt}) async =>
      _go('updateTeam($courseId,$projectId,$teamId,$name,$studentIds,$locked)', () => PrjTeamSaved(PrjTeam(id: teamId)));
  @override
  Future<void> deleteTeam(int courseId, int projectId, int teamId) async => _go('deleteTeam($courseId,$projectId,$teamId)', () {});
  @override
  Future<PrjTeamsBody> randomTeams(int courseId, int projectId, int size) async =>
      _go('randomTeams($courseId,$projectId,$size)', () => teamsAnswer);
  @override
  Future<PrjTeamsBody> lockTeams(int courseId, int projectId) async => _go('lockTeams($courseId,$projectId)', () => teamsAnswer);
  @override
  Future<PrjQueue> grading(int courseId, int projectId, {PrjGradeState? state, String? cursor}) async =>
      _go('grading($courseId,$projectId,${state?.wire},$cursor)', () => queueAnswer);
  @override
  Future<PrjReview> review(int courseId, int projectId, int teamId, {int? submissionId}) async =>
      _go('review($courseId,$projectId,$teamId,$submissionId)', () => reviewAnswer);
  @override
  Future<PrjReview> saveGrade(int courseId, int projectId, int teamId,
          {required bool same,
          Map<String, double>? teamScores,
          List<PrjMemberGrade> members = const [],
          String feedback = '',
          required int version}) async =>
      _go('saveGrade($courseId,$projectId,$teamId,${same ? 'same' : 'individual'},$teamScores,v$version)', () => reviewAnswer);
  @override
  Future<PrjReview> returnForEdit(int courseId, int projectId, int teamId, {required String note, DateTime? reopenUntil}) async =>
      _go('returnForEdit($courseId,$projectId,$teamId)', () => reviewAnswer);
  @override
  Future<PrjPublishResult> publishGrades(int courseId, int projectId, {List<int>? teamIds}) async =>
      _go('publishGrades($courseId,$projectId,$teamIds)', () => publishAnswer);
  @override
  Future<PrjMe> me(int courseId, int projectId) async => _go('me($courseId,$projectId)', () => meAnswer);
  @override
  Future<PrjMe> createMyTeam(int courseId, int projectId, String name) async => _go('createMyTeam($courseId,$projectId,$name)', () => meAnswer);
  @override
  Future<PrjMe> joinTeam(int courseId, int projectId, String code) async => _go('joinTeam($courseId,$projectId,$code)', () => meAnswer);
  @override
  Future<PrjMe> leaveTeam(int courseId, int projectId) async => _go('leaveTeam($courseId,$projectId)', () => meAnswer);
  @override
  Future<PrjSubmitResult> submit(int courseId, int projectId, {String? note}) async => _go(
      'submit($courseId,$projectId)', () => PrjSubmitResult(submission: const PrjSubmission(id: 1), me: meAnswer));
}

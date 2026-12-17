// Projects Showcase submit wizard (SHOWCASE_PLAN F3): what blocks each step, what each step saves, the file checks
// and the video upload (presign -> PUT -> confirm) over FakeScApi.
import 'dart:typed_data';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/org/showcase/sc_api.dart';
import 'package:flutter_education_app/features/org/showcase/sc_media_upload.dart';
import 'package:flutter_education_app/features/org/showcase/sc_models.dart';
import 'package:flutter_education_app/features/org/showcase/sc_submit_wizard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('step 0 needs a title and a short summary', () {
    expect(scWizardProblem(0, const ScWizardInput()), isNotNull);
    expect(scWizardProblem(0, const ScWizardInput(title: 'نظام ري', summary: '')), isNotNull);
    expect(scWizardProblem(0, ScWizardInput(title: 'نظام ري', summary: 'ا' * 301)), isNotNull);
    expect(scWizardProblem(0, const ScWizardInput(title: 'نظام ري', summary: 'نبذة')), isNull);
  });

  test('step 1: a nomination needs a student; a required supervisor must be chosen', () {
    expect(scWizardProblem(1, const ScWizardInput(nominate: true)), isNotNull);
    expect(scWizardProblem(1, const ScWizardInput(nominate: true, team: [ScMember(userId: 5, name: 'علي')])), isNull);
    expect(scWizardProblem(1, const ScWizardInput(requireSupervisor: true)), isNotNull);
    expect(scWizardProblem(1, const ScWizardInput(requireSupervisor: true, supervisorId: 9)), isNull);
    expect(scWizardProblem(1, const ScWizardInput()), isNull);
  });

  test('step 2 needs a cover, step 3 only https links, step 4 the pledge and every consent', () {
    expect(scWizardProblem(2, const ScWizardInput()), isNotNull);
    expect(scWizardProblem(2, const ScWizardInput(hasCover: true)), isNull);
    expect(scWizardProblem(3, const ScWizardInput(links: [ScLink(url: 'http://a.com')])), isNotNull);
    expect(scWizardProblem(3, const ScWizardInput(links: [ScLink(url: 'https://a.com/x')])), isNull);
    expect(scWizardProblem(4, const ScWizardInput(pledged: true, pendingConsents: 2)), isNotNull);
    expect(scWizardProblem(4, const ScWizardInput()), isNotNull);
    expect(scWizardProblem(4, const ScWizardInput(pledged: true)), isNull);
  });

  test('each step saves its own part of the draft', () {
    const i = ScWizardInput(
      title: ' نظام ',
      summary: ' نبذة ',
      year: 2026,
      team: [ScMember(userId: 5, name: 'علي', roleLabel: 'قائد', showName: false)],
      supervisorId: 9,
      hideNames: true,
      tags: ['#ذكاء', 'ذكاء', ' IoT '],
      links: [ScLink(kind: 'repo', url: 'https://g.com/x'), ScLink(url: '  ')],
    );
    expect(scDraftForStep(0, i, version: 3)!.toBody(), {'title': 'نظام', 'summary': 'نبذة', 'description': '', 'year': 2026, 'version': 3});
    final team = scDraftForStep(1, i)!.toBody();
    expect(team['supervisor_id'], 9);
    expect(team['hide_names'], true);
    expect((team['team'] as List).single, containsPair('show_name', false));
    final links = scDraftForStep(3, i)!.toBody();
    expect(links['tags'], ['ذكاء', 'IoT']);
    expect((links['links'] as List).length, 1);
    expect(scDraftForStep(2, i), isNull);
    expect(scDraftForStep(4, i), isNull);
    expect(scDraftForStep(0, const ScWizardInput(nominate: true))!.toBody()['nominate'], true);
  });

  test('file checks follow the server limits', () {
    expect(scCheckFile('image', 'a.exe', 10), 'media_type');
    expect(scCheckFile('image', 'a.png', 9 * 1024 * 1024), 'media_too_large');
    expect(scCheckFile('image', 'a.png', 10, count: scMaxImages), 'media_limit');
    expect(scCheckFile('image', 'a.PNG', 10), isNull);
    expect(scCheckFile('pdf', 'r.pdf', 10, count: 1), 'media_limit');
    expect(scCheckFile('pdf', 'r.pdf', 26 * 1024 * 1024), 'media_too_large');
    expect(scCheckFile('video', 'v.mov', 10), isNull);
    expect(scCheckFile('video', 'v.mp4', 2 * 1024 * 1024, videoMaxMb: 1), 'media_too_large');
    expect(scCheckFile('video', 'v.avi', 10), 'media_type');
    expect(scVideoContentType('x.mov'), 'video/quicktime');
  });

  test('academic year changes in September', () {
    expect(scCurrentAcademicYear(DateTime(2026, 8, 31)), 2025);
    expect(scCurrentAcademicYear(DateTime(2026, 9, 1)), 2026);
  });

  test('video upload: presign -> PUT with progress -> confirm', () async {
    final api = FakeScApi();
    final p = await api.create(const ScDraft(title: 'مشروع', summary: 'نبذة'));
    final calls = <String>[];
    final progress = <double>[];
    final m = await scUploadVideo(
      api,
      p.id,
      name: 'demo.mp4',
      bytes: Uint8List(1000),
      put: (url, bytes, type, onProgress) async {
        calls.add('put:$url:$type:${bytes.length}');
        onProgress(500, 1000);
        onProgress(1000, 1000);
      },
      onProgress: progress.add,
    );
    expect(m.kind, 'video');
    expect(calls.single, contains('video/mp4:1000'));
    expect(calls.single, contains('upload.invalid'));
    expect(progress, [0.5, 1.0]);
  });

  test('video upload refuses a wrong type or size before any request', () async {
    final api = FakeScApi();
    await expectLater(
      scUploadVideo(api, 1, name: 'x.avi', bytes: Uint8List(10), put: (_, _, _, _) async => fail('no PUT')),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'media_type')),
    );
    await expectLater(
      scUploadVideo(api, 1, name: 'x.mp4', bytes: Uint8List(2 * 1024 * 1024), videoMaxMb: 1, put: (_, _, _, _) async => fail('no PUT')),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'media_too_large')),
    );
  });

  test('draft -> consent -> submit over the fake', () async {
    final api = FakeScApi();
    var p = await api.create(scDraftForStep(0, const ScWizardInput(title: 'مشروع', summary: 'نبذة', year: 2026))!);
    await api.uploadMedia(p.id, name: 'c.png', bytes: Uint8List(5), cover: true);
    p = await api.update(p.id, ScDraft(team: const [ScMember(userId: 5, name: 'علي', consent: 'accepted')], version: p.card.version));
    final sent = await api.submit(p.id, version: p.card.version);
    expect(sent.card.status, 'submitted');
  });
}

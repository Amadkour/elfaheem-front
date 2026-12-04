// Group A2x-e, systems (super admin): live performance, exam settings, AI models. Demo data near the reference's
// SupSystems numbers on top of FakeApi (the models hub answers with its REAL recorded payloads).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/features/admin/live_settings/live_settings_draft.dart';

import '../fake_api.dart';

/// A live-settings API that answers at once: a tuned set two steps from the recommended one.
class A2xSysLiveApi extends LiveSettingsApi {
  const A2xSysLiveApi();

  static const tuned = LiveSettingsDraft(
    videoCodec: 'vp8',
    weakNetwork: 'adaptive',
    cameraMaxHost: '720p',
    cameraMaxParticipant: '360p',
    cameraFps: 24,
    screenFpsMax: 15,
    screenBitrateKbps: 2500,
    audioDtx: true,
    audioRed: true,
    participantsCameraDefaultOff: true,
    pauseHiddenVideo: true,
    recordingMode: 'server',
    serverRecordingEngine: 'composite',
    serverRecordingTiers: 'single',
  );

  @override
  Future<LiveSettingsInfo> load() async => const LiveSettingsInfo(settings: tuned, stored: {'video_codec'});

  @override
  Future<LiveSettingsInfo> save(Map<String, dynamic> changes) => load();

  @override
  Future<LiveSettingsInfo> reset() => load();
}

Object? a2xHub(String name) =>
    (jsonDecode(File('test/fixtures/payloads/models_hub/$name.json').readAsStringSync()) as Map<String, dynamic>)['payload'];

Map<String, dynamic> _method(String key, String group, String ar, String en, String aboutAr, String aboutEn, {bool on = true}) =>
    {'key': key, 'group': group, 'title_ar': ar, 'title_en': en, 'about_ar': aboutAr, 'about_en': aboutEn, 'on': on};

/// GET /api/v1/admin/exam-policy: 45 minutes, one attempt, results when published, four of five methods on.
Map<String, dynamic> a2xExamPolicy() => {
      'defaults': {
        'duration_minutes': 45,
        'max_attempts': 1,
        'shuffle': true,
        'results_policy': 'when_published',
        'results_view': 'answers',
        'passing_percent': 60,
        'high_stakes': false,
      },
      'limits': {'max_duration_minutes': 180, 'max_attempts': 5, 'allow_unlimited_attempts': true, 'max_questions': 100, 'allow_answer_key': true},
      'methods': [
        _method('exam.auto_create', 'create', 'بالذكاء الاصطناعي', 'With AI', 'من ملف أو درس', 'From a file or a lesson'),
        _method('exam.google_forms_import', 'create', 'من نماذج جوجل', 'From Google Forms', 'يستورد النموذج كما هو', 'Brings a form in as it is', on: false),
        _method('exam.omr', 'create', 'ورقة تظليل', 'Bubble sheet', 'اختبار ورقي يتصحح بالكاميرا', 'A paper exam corrected with the camera'),
        _method('exam.auto_grade', 'grade', 'بالذكاء الاصطناعي للمكتوب', 'AI for written answers', 'المعلّم يراجع قبل النشر', 'The teacher reviews before publishing'),
        _method('exam.results.import', 'results', 'استيراد الدرجات من إكسل', 'Import marks from Excel', 'مجموع كل طالب من ملف', 'Each student total from a file'),
      ],
    };

/// The exam settings page's calls (+ the feedback store of the More tab).
Map<String, FakeHandler> a2xSysRoutes() => {
      'GET /api/v1/admin/exam-policy': (_) => a2xExamPolicy(),
      'GET /api/v1/exam/admin/feedback/settings': (_) =>
          {'enabled': true, 'org_default': false, 'retention_days': 365, 'records': 84210, 'updated_at': '2026-11-20T10:00:00'},
      'GET /api/v1/models': (_) => a2xHub('overview'),
      'GET /api/v1/models/alerts': (_) => a2xHub('alerts_none'),
      'GET /api/v1/models/downloads': (_) => a2xHub('downloads_running'),
      'GET /api/v1/models/system': (_) => a2xHub('system'),
      'GET /api/v1/models/audit': (_) => a2xHub('audit'),
    };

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
    screenMax: '1080p',
    audioKbps: 32,
    noiseSuppression: true,
  );

  @override
  Future<LiveSettingsInfo> load() async => const LiveSettingsInfo(
        settings: tuned,
        stored: {'video_codec', 'recording_mode'},
        stats: LiveStats(running: 14, smoothPct: 97.4, latencyMs: 210, weakPct: 3),
        rules: [
          LiveRule(
              titleAr: 'مدة الحصة',
              titleEn: 'Length of a class',
              valueAr: '50 دقيقة',
              valueEn: '50 minutes',
              helpAr: 'لا يستطيع المعلم تغييرها',
              helpEn: 'The teacher cannot change it'),
          LiveRule(
              titleAr: 'حجم المجموعة',
              titleEn: 'Group size',
              valueAr: 'من 5 إلى 10 طلاب',
              valueEn: '5 to 10 students',
              helpAr: 'أقل من 5 تتحول إلى حصة فردية',
              helpEn: 'Fewer than 5 become one-to-one classes'),
          LiveRule(
              titleAr: 'نوع المجموعة',
              titleEn: 'Kind of group',
              valueAr: 'طلاب فقط، أو طالبات فقط',
              valueEn: 'Boys only, or girls only',
              helpAr: 'مجموعات الطالبات تدرّسها معلمة',
              helpEn: 'A woman teaches the girls\' groups'),
        ],
      );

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

/// GET /api/v1/exam/omr/templates: two approved sheets and one waiting.
List<Map<String, dynamic>> a2xSheets() => [
      for (final (id, name, v, q, o, st) in const [
        (1, 'ورقة 50 سؤالًا، 4 اختيارات', 3, 50, 4, 'published'),
        (2, 'ورقة 100 سؤال، 5 اختيارات', 1, 100, 5, 'published'),
        (3, 'ورقة أ. سامي حسن', 1, 40, 4, 'pending_approval'),
      ])
        {'id': id, 'family_id': 'f$id', 'version': v, 'name': name, 'status': st, 'questions': q, 'options': o, 'builtin': st == 'published' ? 'b$id' : null},
    ];

/// The exam settings page's calls (+ the feedback store of the More tab).
Map<String, FakeHandler> a2xSysRoutes() => {
      'GET /api/v1/admin/exam-policy': (_) => a2xExamPolicy(),
      'GET /api/v1/admin/grades/visibility': (_) => {'parents_see': 'when_published'},
      'GET /api/v1/exam/omr/templates': (_) => {'items': a2xSheets(), 'require_approval': true},
      'GET /api/v1/admin/settings': (_) =>
          {'allow_review_flags': true, 'allow_read_flags': true, 'review_limit_per_exam': 20, 'review_limit_per_course': 200},
      'GET /api/v1/exam/admin/feedback/settings': (_) =>
          {'enabled': true, 'org_default': false, 'retention_days': 365, 'records': 84210, 'updated_at': '2026-11-20T10:00:00'},
      'GET /api/v1/models': (_) => a2xAiOverview(),
      'GET /api/v1/models/alerts': (_) => a2xHub('alerts_none'),
      'GET /api/v1/models/downloads': (_) => {
            'downloads': [
              {'id': 7, 'model_id': 4, 'status': 'running', 'ref': 'jais-30b-chat v2', 'bytes_done': 11520000000, 'bytes_total': 18000000000, 'percent': 64, 'speed_bps': 12e6, 'eta_s': 540},
            ],
          },
      'GET /api/v1/models/system': (_) => a2xAiSystem(),
      'GET /api/v1/models/audit': (_) => a2xAiAudit(),
    };

Map<String, dynamic> _aiModel(int id, String name, int gb, {String status = 'ready', String source = 'registry', String? tested, bool fallback = false}) => {
      'id': id,
      'role': 'generation',
      'name': name,
      'version': 'v1',
      'ref': name,
      'provider': 'ollama',
      'source': source,
      'status': status,
      'size_bytes': gb * 1000000000,
      'disk_bytes': status == 'downloading' ? 0 : gb * 1000000000,
      'ram_mb': gb * 1200,
      'deletable': true,
      'recommended_for': source == 'registry' ? ['generation.chat'] : <String>[],
      'used_as': fallback ? ['fallback'] : <String>[],
      if (tested != null) 'last_test': {'ok': true, 'at': tested, 'speed': 42.0, 'checks': <Object>[]},
    };

/// GET /api/v1/models near the reference: four tasks, each with its active, fallback and previous model, one download.
Map<String, dynamic> a2xAiOverview() {
  final now = DateTime.now().toUtc();
  String ago(int d) => now.subtract(Duration(days: d)).toIso8601String();
  final q14 = _aiModel(1, 'qwen2.5-14b-instruct', 9, status: 'active', tested: ago(1));
  final jais = _aiModel(2, 'jais-30b-chat', 18, status: 'active', tested: ago(0));
  final llama = _aiModel(3, 'llama3.1-8b', 5, source: 'ollama', tested: ago(17), fallback: true);
  final jais2 = _aiModel(4, 'jais-30b-chat v2', 18, status: 'downloading');
  final q7 = _aiModel(5, 'qwen2-7b', 4, tested: ago(27));
  Map<String, dynamic> role(String role, String? task, int threads, int at, List<Object?> slots, List<Object> models, {Object? pending}) => {
        'role': role,
        'task': task,
        'active': slots[0],
        'active_id': {'qwen2.5-14b-instruct': 1, 'jais-30b-chat': 2}[slots[0]],
        'fallback': slots[1],
        'previous': slots[2],
        'limits': {'threads': threads, 'max_concurrency': at, 'priority': 'interactive', 'idle_unload_s': 0, 'ram_mb': 0},
        'pending': pending,
        'models': models,
      };
  return {
    'stats': {'median_answer_ms': 1800},
    'roles': [
      role('generation.chat', 'chat', 8, 4, ['qwen2.5-14b-instruct', 'llama3.1-8b', 'qwen2-7b'], [q14, jais, llama, jais2, q7]),
      role('generation.exam', 'exam', 16, 2, ['qwen2.5-32b-instruct', 'qwen2.5-14b-instruct', null], [q14, q7]),
      role('grading', 'grading', 16, 3, ['jais-30b-chat', 'qwen2.5-14b-instruct', 'jais-13b'], [jais, jais2, q14],
          pending: {'model_id': 4, 'ref': 'jais-30b-chat v2', 'stage': 'downloading'}),
      role('embedding', null, 4, 1, ['bge-m3', null, 'e5-large'], const []),
    ],
  };
}

/// GET /api/v1/models/audit near the reference.
Map<String, dynamic> a2xAiAudit() {
  final now = DateTime.now().toUtc();
  Map<String, dynamic> row(int id, String action, String role, int days, String who, {int? model, Map<String, dynamic>? old, Map<String, dynamic>? to}) => {
        'id': id,
        'actor': 7,
        'actor_name': who,
        'action': action,
        'role': role,
        'model_id': model,
        'old': old,
        'new': to,
        'at': now.subtract(Duration(days: days)).toIso8601String(),
      };
  return {
    'audit': [
      row(3, 'activate', 'grading', 1, 'محمود سالم', model: 2, old: {'ref': 'jais-13b'}, to: {'ref': 'jais-30b-chat'}),
      row(2, 'set_fallback', 'generation.chat', 17, 'سارة عادل', old: {'fallback_id': null}, to: {'fallback_id': 3}),
      row(1, 'reindex_start', 'embedding', 19, 'محمود سالم'),
    ],
  };
}

Map<String, dynamic> a2xAiSystem() => {
      'cpu_count': 32,
      'cpu_pct': 46,
      'disk': {'total_mb': 1000000, 'free_mb': 588000},
      'ram': {'total_mb': 128000, 'available_mb': 54000},
    };

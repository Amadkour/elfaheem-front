// The running exam of the mockups (exams redesign P4): T05's five students in a board of 62, T12's two locked ones, and
// the exam itself, as the server sends them. Used by the board test, the layout tests and the goldens.
final xwNow = DateTime.utc(2026, 12, 18, 8, 52, 46); // 10:52 in Cairo
String xwIso(DateTime d) => d.toIso8601String().replaceAll('Z', '');

Map<String, dynamic> xwExam({bool paused = false, bool keyOut = false, Duration left = const Duration(minutes: 22, seconds: 14), String status = 'published'}) => {
      'id': 7,
      'title': 'الدوال الأسية',
      'status': status,
      'question_count': 20,
      'duration_minutes': 45,
      'starts_at': xwIso(xwNow.subtract(const Duration(minutes: 23))),
      'ends_at': xwIso(xwNow.add(left)),
      if (paused)
        'paused': {'at': xwIso(xwNow), 'note': '', 'waiting': 24},
      'attempts': {
        'total': 54,
        'by_state': {'in_progress': 24},
      },
      'grading': {'ended': status == 'closed', 'state': 'waiting', 'submitted': 28, 'papers': 0},
      'settings': {
        if (keyOut) 'key_release': {'all': true, 'at': xwIso(xwNow), 'sent': 28},
        'proctoring': {
          'preset': 'standard',
          'fullscreen': false,
          'camera_required': true,
          'leave': {'enabled': true, 'seconds': 10, 'consequence': 'lock'},
        },
      },
    };

Map<String, dynamic> xwRow(int id, String name, String state, {int answered = 0, int flags = 0, String? lock, DateTime? submitted, bool guest = false}) => {
      'key': state == 'not_started' ? 's$id' : 'a$id',
      'student_id': id,
      'name': name,
      'guest': guest,
      'source': 'course',
      'state': state,
      'attempt_state': state == 'not_started' ? null : 'in_progress',
      'attempt_id': state == 'not_started' ? null : id,
      'attempt_no': state == 'not_started' ? null : 1,
      'attempts': state == 'not_started' ? 0 : 1,
      'answered': answered,
      'total': 20,
      'started_at': state == 'not_started' ? null : xwIso(xwNow.subtract(const Duration(minutes: 22))),
      'submitted_at': submitted == null ? null : xwIso(submitted),
      'deadline_at': state == 'not_started' ? null : xwIso(xwNow.add(const Duration(minutes: 22))),
      'last_seen_at': state == 'not_started' ? null : xwIso(xwNow),
      'flags_count': flags,
      'lock_reason': lock,
      'extra_minutes': 0,
    };

/// 2 locked + 24 sitting + 28 handed in + 8 not started = 62.
Map<String, dynamic> xwBoard({bool paused = false, List<Map<String, dynamic>>? rows}) {
  final run = paused ? 'paused' : 'sitting';
  final items = rows ??
      [
        xwRow(1, 'سارة محمود', 'locked', answered: 7, flags: 3, lock: 'policy:leave'),
        xwRow(2, 'كريم فؤاد', 'locked', answered: 11, flags: 1, lock: 'leave_timeout'),
        xwRow(3, 'يوسف أحمد', run, answered: 16, flags: 2),
        xwRow(5, 'عمر حسن', run, answered: 9),
        for (var i = 0; i < 22; i++) xwRow(100 + i, 'مازن عبد الرحمن ${i + 1}', run, answered: i % 20),
        xwRow(4, 'مريم خالد', 'submitted', answered: 20, submitted: xwNow.subtract(const Duration(minutes: 10))),
        for (var i = 0; i < 27; i++) xwRow(200 + i, 'نور الدين علي ${i + 1}', i.isEven ? 'graded' : 'submitted', answered: 20, submitted: xwNow),
        xwRow(6, 'ليلى نبيل', 'not_started'),
        for (var i = 0; i < 7; i++) xwRow(300 + i, 'هناء السيد ${i + 1}', 'not_started', guest: i == 0),
      ];
  return {
    'exam_id': 7,
    'round': 1,
    'current_round': 1,
    'status': 'published',
    'server_time': xwIso(xwNow),
    'anonymous': false,
    'device_check_required': false,
    'total_questions': 20,
    'counts': {'total': items.length},
    'items': items,
  };
}

Map<String, dynamic> xwAttempt(int id, String state, {int risk = 0, Map<String, int> counts = const {}, String? lock, Duration? lockedAgo, int photos = 0, int round = 1}) => {
      'attempt_id': id,
      'student_id': id,
      'attempt_no': 1,
      'round_no': round,
      'state': state,
      'risk_score': risk,
      'counts': counts,
      'lock_reason': lock,
      'locked_at': lockedAgo == null ? null : xwIso(xwNow.subtract(lockedAgo)),
      'started_at': xwIso(xwNow.subtract(const Duration(minutes: 52))),
      'needs_review': state == 'locked',
      'photos': photos,
    };

/// 2 locked, 3 with alerts, 57 without.
Map<String, dynamic> xwProctorList({bool twoRounds = false}) => {
      'items': [
        xwAttempt(1, 'locked', risk: 9, counts: {'leave': 3}, lock: 'policy:leave', lockedAgo: const Duration(minutes: 31), photos: 3),
        xwAttempt(2, 'locked', risk: 7, counts: {'multiple_faces': 1}, lock: 'policy:multiple_faces', lockedAgo: const Duration(minutes: 22), photos: 1),
        xwAttempt(3, 'in_progress', risk: 4, counts: {'leave': 2}),
        xwAttempt(5, 'in_progress', risk: 2, counts: {'looking_away': 1}),
        xwAttempt(4, 'submitted', risk: 1, counts: {'leave': 1}),
        for (var i = 0; i < 57; i++) xwAttempt(100 + i, i.isEven ? 'submitted' : 'in_progress'),
        if (twoRounds) xwAttempt(900, 'submitted', round: 2),
      ],
    };

const xwNames = {1: 'سارة محمود', 2: 'كريم فؤاد', 3: 'يوسف أحمد', 4: 'مريم خالد', 5: 'عمر حسن'};

Map<String, dynamic> xwProctorReport(int id) {
  Map<String, dynamic> e(int n, String kind, int ago, {int? seconds, String? cons}) => {
        'id': n,
        'kind': kind,
        'at': xwIso(xwNow.subtract(Duration(minutes: ago))),
        'counted': true,
        'consequence': cons,
        'meta': {'seconds': ?seconds},
        'has_evidence': false,
      };
  return {
    'attempt_id': id,
    'student': {'id': id},
    'state': 'locked',
    'risk_score': 9,
    'needs_review': true,
    'lock_reason': 'policy:leave',
    'timeline': id == 1
        ? [
            e(1, 'start', 52),
            e(2, 'leave', 48, seconds: 20, cons: 'warn'),
            e(3, 'leave', 40, seconds: 45, cons: 'warn'),
            e(4, 'leave', 31, seconds: 120, cons: 'lock'),
            e(5, 'locked', 31),
          ]
        : [e(6, 'multiple_faces', 22, cons: 'lock')],
    'proctoring': {'preset': 'standard'},
  };
}

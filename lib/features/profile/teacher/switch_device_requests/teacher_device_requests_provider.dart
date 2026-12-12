/// features/teacher/device_requests/teacher_device_requests_provider.dart
///   GET  /api/v1/devices/teacher/switch-requests
///   POST /api/v1/devices/teacher/switch-requests/{id}/approve
///   POST /api/v1/devices/teacher/switch-requests/{id}/reject
library;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/base_provider.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart';

class DeviceSwitchItem {
  final int id;
  final String studentName;
  final String? studentPhone, courseName, newDeviceName, createdAt;

  /// What the student leaves, what they wrote, their grade: each null until the server sends it.
  final String? oldDeviceName, note, studentLevel;

  /// The student and course of the request (null from an older server): their chips open the connected detail.
  final int? studentId, courseId;
  DeviceSwitchItem.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        studentId = (j['student_id'] as num?)?.toInt(),
        courseId = (j['course_id'] as num?)?.toInt(),
        studentName = (j['student_name'] ?? '') as String,
        studentPhone = j['student_phone'] as String?,
        courseName = j['course_name'] as String?,
        newDeviceName = _device(j['new_device_name']),
        oldDeviceName = _device(j['old_device_name']),
        note = _text(j['note']),
        studentLevel = _text(j['student_level']),
        createdAt = j['created_at'] as String?;

  static String? _text(dynamic v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

  /// The app sends device names percent-encoded; one that is not (a stray "%") is shown as it is.
  static String? _device(dynamic v) {
    final s = _text(v);
    if (s == null) return null;
    try {
      return Uri.decodeComponent(s);
    } on ArgumentError {
      return s;
    }
  }
}

class TeacherDeviceRequestsProvider extends BaseProvider {
  TeacherDeviceRequestsProvider({ApiClient? api}) : api = api ?? ApiClient();
  final ApiClient api;

  List<DeviceSwitchItem> items = [];

  /// What I approved / rejected this month; null = the server sends no such count.
  int? approvedMonth, rejectedMonth;
  final Set<int> _processing = {};

  /// Decided here, still on [items] while its card animates out.
  final Set<int> _decided = {};

  /// The badge: requests still waiting. Drops the moment the server accepted the decision — counting [items] kept
  /// a handled request on the badge whenever the screen closed before the card's exit animation ended.
  int get pendingCount => items.where((e) => !_decided.contains(e.id)).length;

  /// True once the first load finished successfully.
  bool hasLoaded = false;
  bool isProcessing(int id) => _processing.contains(id);

  /// Loads only if nothing was loaded yet and no load is running, so the
  /// dashboard badge and the screen share ONE request.
  Future<void> ensureLoaded() async {
    if (hasLoaded && _decided.isNotEmpty) {
      // decided while its card was animating out, but the screen closed first: never show it again
      items.removeWhere((e) => _decided.contains(e.id));
      _decided.clear();
      notifyListeners();
    }
    if (hasLoaded || isLoading) return;
    await load();
  }

  /// Clears cached data (call on logout / account switch).
  @override
  void reset() {
    items = [];
    approvedMonth = rejectedMonth = null;
    _processing.clear();
    _decided.clear();
    hasLoaded = false;
    notifyListeners();
  }

  Future<void> load() async {
    final json = asJsonMap(await run(() async => api.get('/api/v1/devices/teacher/switch-requests', auth: true)));
    if (json == null) return;
    items = [
      for (final raw in (json['items'] as List? ?? const []))
        DeviceSwitchItem.fromJson(Map<String, dynamic>.from(raw as Map)),
    ];
    approvedMonth = (json['approved_month'] as num?)?.toInt();
    rejectedMonth = (json['rejected_month'] as num?)?.toInt();
    _decided.clear();
    hasLoaded = true;
    notifyListeners();
  }

  Future<bool> approve(int id) => _act(id, 'approve');

  Future<bool> reject(int id, String reason) => _act(id, 'reject', body: {'rejection_reason': reason});

  /// Calls the server only. The item is NOT removed here: the screen plays
  /// its exit animation first and then calls [removeItem].
  Future<bool> _act(int id, String action, {Map<String, dynamic>? body}) async {
    _processing.add(id);
    notifyListeners();
    final ok = await run(() async => api.post(
      '/api/v1/devices/teacher/switch-requests/$id/$action',
      body: body ?? {},
      auth: true,
    )) !=
        null;
    _processing.remove(id);
    if (ok) {
      _decided.add(id);
      final approved = approvedMonth, rejected = rejectedMonth;
      if (action == 'approve' && approved != null) approvedMonth = approved + 1;
      if (action == 'reject' && rejected != null) rejectedMonth = rejected + 1;
    }
    notifyListeners();
    return ok; // on failure `errorMessage` (e.g. "one switch per month") is shown by the screen
  }

  /// Drops a handled request from the list (called after the exit animation).
  void removeItem(int id) {
    items.removeWhere((e) => e.id == id);
    _decided.remove(id);
    notifyListeners();
  }
}
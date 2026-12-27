// lib/features/calendar/timetable/teacher_timetable_api.dart — the weekly timetable's one call and its state, owned by
// the schedule page: switching tabs keeps what was loaded, the page's refresh reloads it.
library;

import 'package:flutter/foundation.dart';

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/calendar/calendar_api.dart' show calErrorText;
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_models.dart';

class TeacherTimetableApi {
  const TeacherTimetableApi();

  Future<TeacherTimetable> load() async => TeacherTimetable.fromJson(await ApiClient().get('/api/v1/me/teacher/timetable'));
}

class TeacherTimetableController extends ChangeNotifier {
  TeacherTimetableController({this.api = const TeacherTimetableApi(), this.onUnsupported});

  final TeacherTimetableApi api;

  /// The server is older than the timetable (404): the page goes to its calendar.
  final VoidCallback? onUnsupported;

  /// How long a loaded timetable is shown without asking again when its tab comes back to the front.
  static const Duration ttl = Duration(seconds: 30);

  TeacherTimetable? data;

  /// The last load failed; with [data] still there the old timetable stays on screen under it.
  String? error;
  bool unsupported = false;
  bool _disposed = false;
  DateTime? _at;
  Future<void>? _running;

  bool get asked => _at != null || error != null || _running != null;

  /// Loads the first time, and again once what is shown is older than [ttl].
  Future<void> ensure() async {
    if (unsupported || (_at != null && error == null && DateTime.now().difference(_at!) < ttl)) return;
    await reload();
  }

  Future<void> reload() => _running ??= _load().whenComplete(() => _running = null);

  Future<void> _load() async {
    try {
      data = await api.load();
      error = null;
      unsupported = false;
      _at = DateTime.now();
    } catch (e) {
      if (e is ApiException && e.statusCode == 404) {
        unsupported = true;
        if (!_disposed) onUnsupported?.call();
      } else {
        error = calErrorText(e);
      }
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

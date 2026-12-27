// lib/features/teachers/centers/centers_models.dart — the centres a teacher gives classes at (plan W32, contract in the
// back's FLUTTER_API_CHANGES.md). `day` 0..6 = Monday..Sunday, times are "HH:MM" wall time of the platform; `close` at or
// before `open` = it closes the next day. Every parser reads defensively.
library;

const String kTeachCentersFeature = 'teachers.centers';

String _s(Object? v) => v == null ? '' : '$v';
String? _sn(Object? v) => _s(v).trim().isEmpty ? null : _s(v).trim();
int? _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
double? _d(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
List<Object?> _l(Object? v) => v is List ? v : const [];

int _min(String hhmm) {
  final p = hhmm.split(':');
  return (int.tryParse(p.first) ?? 0) * 60 + (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
}

/// One open interval of a weekday.
class CenterHours {
  const CenterHours({required this.day, required this.open, required this.close});

  final int day;
  final String open, close;

  static CenterHours? maybe(Object? raw) {
    if (raw is! Map) return null;
    final day = _i(raw['day']);
    final open = _sn(raw['open']), close = _sn(raw['close']);
    if (day == null || day < 0 || day > 6 || open == null || close == null) return null;
    return CenterHours(day: day, open: open, close: close);
  }

  Map<String, dynamic> toJson() => {'day': day, 'open': open, 'close': close};

  @override
  bool operator ==(Object other) => other is CenterHours && other.day == day && other.open == open && other.close == close;

  @override
  int get hashCode => Object.hash(day, open, close);
}

/// A weekly interval another class holds at the centre: never whose it is.
class CenterBusy {
  const CenterBusy({required this.day, required this.start, required this.end});

  final int day;
  final String start, end;
}

class TeachCenter {
  const TeachCenter({
    required this.id,
    required this.name,
    this.address,
    this.area,
    this.areaId,
    this.lat,
    this.lng,
    this.hours = const [],
    this.rooms = 1,
    this.role = 'member',
    this.status = 'approved',
    this.isDefault = false,
    this.canEdit = false,
    this.reason,
  });

  factory TeachCenter.fromJson(Object? raw) {
    final j = raw is Map ? raw : const {};
    final area = j['area'];
    return TeachCenter(
      id: _i(j['id']) ?? 0,
      name: _s(j['name']),
      address: _sn(j['address']),
      area: area is Map ? _sn(area['name_ar'] ?? area['name']) : _sn(area),
      areaId: _i(j['area_id'] ?? (area is Map ? area['id'] : null)),
      lat: _d(j['lat']),
      lng: _d(j['lng']),
      hours: [for (final h in _l(j['hours'])) ?CenterHours.maybe(h)],
      rooms: _i(j['rooms']) ?? 1,
      role: _sn(j['role']) ?? 'member',
      status: _sn(j['status']) ?? 'approved',
      isDefault: j['is_default'] == true,
      canEdit: j['can_edit'] == true,
      reason: _sn(j['reason']),
    );
  }

  final int id, rooms;
  final String name;
  final String? address, area, reason;
  final int? areaId;
  final double? lat, lng;
  final List<CenterHours> hours;

  /// owner | member.
  final String role;

  /// My link: pending | approved | rejected.
  final String status;
  final bool isDefault, canEdit;

  bool get pending => status == 'pending';
  bool get approved => status == 'approved';

  /// A class on [day] (0 = Monday) from [startMin] for [minutes] fits inside one open interval; no hours set = always.
  bool openFor(int day, int startMin, int minutes) {
    if (hours.isEmpty) return true;
    const week = 7 * 1440;
    final at = day * 1440 + startMin;
    for (final h in hours) {
      final open = h.day * 1440 + _min(h.open);
      var length = _min(h.close) - _min(h.open);
      if (length <= 0) length += 1440;
      final from = (at - open) % week; // how far into the interval the class starts, the week wrapping
      if (from + minutes <= length) return true;
    }
    return false;
  }
}

/// A search result: never the address.
class CenterMatch {
  const CenterMatch({required this.id, required this.name, this.area, this.linkStatus});

  factory CenterMatch.fromJson(Object? raw) {
    final j = raw is Map ? raw : const {};
    final area = j['area'];
    return CenterMatch(
        id: _i(j['id']) ?? 0, name: _s(j['name']), area: area is Map ? _sn(area['name_ar'] ?? area['name']) : _sn(area), linkStatus: _sn(j['link_status']));
  }

  final int id;
  final String name;
  final String? area;

  /// My link with it: null = none | pending | approved | rejected.
  final String? linkStatus;

  static List<CenterMatch> listFrom(Object? raw) => [for (final e in _l(raw)) CenterMatch.fromJson(e)];
}

/// What a class may use at a centre: its hours, how many classes run at once, and when every room is taken by others.
class CenterAvailability {
  const CenterAvailability({this.hours = const [], this.rooms = 1, this.busy = const []});

  factory CenterAvailability.fromJson(Object? raw) {
    final j = raw is Map ? raw : const {};
    return CenterAvailability(
      hours: [for (final h in _l(j['hours'])) ?CenterHours.maybe(h)],
      rooms: _i(j['rooms']) ?? 1,
      busy: [
        for (final b in _l(j['busy']))
          if (b is Map && _i(b['day']) != null && _sn(b['start']) != null && _sn(b['end']) != null)
            CenterBusy(day: _i(b['day'])!, start: _s(b['start']), end: _s(b['end'])),
      ],
    );
  }

  final List<CenterHours> hours;
  final int rooms;
  final List<CenterBusy> busy;

  /// null = free; closed | busy.
  String? problem(int day, String start, int minutes) {
    final s = _min(start);
    if (!TeachCenter(id: 0, name: '', hours: hours).openFor(day, s, minutes)) return 'closed';
    const week = 7 * 1440;
    final at = day * 1440 + s;
    for (final b in busy) {
      final from = b.day * 1440 + _min(b.start);
      var length = _min(b.end) - _min(b.start);
      if (length <= 0) length += 1440;
      if ((at - from) % week < length || (from - at) % week < minutes) return 'busy';
    }
    return null;
  }
}

/// What the centre form sends.
class CenterDraft {
  const CenterDraft({required this.name, required this.address, this.areaId, this.lat, this.lng, this.hours = const [], this.rooms = 1});

  final String name, address;
  final int? areaId;
  final double? lat, lng;
  final List<CenterHours> hours;
  final int rooms;

  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        'address': address.trim(),
        'area_id': areaId,
        'lat': lat,
        'lng': lng,
        'hours': [for (final h in hours) h.toJson()],
        'rooms': rooms,
      };
}

/// A teacher waiting for the admins' word on a centre.
class CenterLinkRequest {
  const CenterLinkRequest({required this.id, required this.teacherId, required this.teacherName, required this.center, this.requestedAt, this.status = 'pending'});

  factory CenterLinkRequest.fromJson(Object? raw) {
    final j = raw is Map ? raw : const {};
    final t = j['teacher'] is Map ? j['teacher'] as Map : const {};
    return CenterLinkRequest(
      id: _i(j['id']) ?? 0,
      teacherId: _i(t['user_id'] ?? t['id']) ?? 0,
      teacherName: _s(t['name']),
      center: TeachCenter.fromJson(j['center']),
      requestedAt: _sn(j['requested_at']),
      status: _sn(j['status']) ?? 'pending',
    );
  }

  final int id, teacherId;
  final String teacherName, status;
  final TeachCenter center;

  /// Naive UTC, as sent.
  final String? requestedAt;
}

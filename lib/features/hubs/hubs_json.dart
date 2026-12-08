// lib/features/hubs/hubs_json.dart — the tolerant readers every hubs model uses: a missing or odd field is a safe
// default, never a crash. Quran text goes through [hubStr] only: it is shown exactly as the server sent it (no trim).
library;

import 'package:flutter_education_app/config/app_config.dart';

int hubInt(Object? v, [int d = 0]) => hubIntN(v) ?? d;
int? hubIntN(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
double hubDbl(Object? v, [double d = 0]) => hubDblN(v) ?? d;
double? hubDblN(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
String hubStr(Object? v) => v == null ? '' : '$v';
String? hubStrN(Object? v) => v == null || '$v'.isEmpty ? null : '$v';
Map<String, dynamic> hubMap(Object? v) => v is Map ? {for (final e in v.entries) '${e.key}': e.value} : <String, dynamic>{};
List<Map<String, dynamic>> hubMaps(Object? v) => [if (v is List) for (final e in v) if (e is Map) hubMap(e)];
List<String> hubStrs(Object? v) => [if (v is List) for (final e in v) if (e != null) '$e'];
List<int> hubInts(Object? v) => [if (v is List) for (final e in v) if (e is num) e.toInt()];

/// A server time (naive UTC, or zoned) as UTC.
DateTime? hubUtc(Object? v) {
  final d = v is String ? DateTime.tryParse(v) : null;
  return d == null || d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second, d.millisecond);
}

/// A bilingual text of the server (`{ar, en}`, or a pair of `…_ar` / `…_en` fields).
class HubText {
  const HubText(this.ar, this.en);
  factory HubText.of(Object? v) => HubText(hubStr(hubMap(v)['ar']), hubStr(hubMap(v)['en']));

  /// `name` reads `name_ar` and `name_en` of [m].
  factory HubText.fields(Map<String, dynamic> m, String name) => HubText(hubStr(m['${name}_ar']), hubStr(m['${name}_en']));

  final String ar, en;

  /// In the app's language, the other one when that one is empty.
  String get text => AppConfig.lang == 'ar' ? (ar.isEmpty ? en : ar) : (en.isEmpty ? ar : en);

  bool get isEmpty => ar.isEmpty && en.isEmpty;

  @override
  String toString() => text;
}

/// A page of a list: `{items, total, has_more}`.
class HubPage<T> {
  const HubPage(this.items, this.total, this.hasMore);
  factory HubPage.of(Object? v, T Function(Map<String, dynamic>) row) {
    final m = hubMap(v);
    final items = [for (final e in hubMaps(m['items'])) row(e)];
    return HubPage(items, hubInt(m['total'], items.length), m['has_more'] == true);
  }

  final List<T> items;
  final int total;
  final bool hasMore;
}

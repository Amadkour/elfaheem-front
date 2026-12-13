// Per-user access to any feature key (Grade Cam first, D-2341): everyone, only the people listed, or everyone except
// the people listed. Pure: no widget, ApiClient only, so a test hands a fake.
//
//   GET /api/v1/admin/features/{key}/user-access  → {key, mode, users: [{id, name, username, email}]}
//   PUT /api/v1/admin/features/{key}/user-access  {mode, user_ids: [int]}
//   GET /api/v1/admin/features/user-search?q=     → users
library;

import 'package:flutter_education_app/core/api_client.dart';

enum FeatureAccessMode {
  all('all'),
  onlyListed('only_listed'),
  allExceptListed('all_except_listed');

  const FeatureAccessMode(this.wire);
  final String wire;

  static FeatureAccessMode parse(Object? v) => values.firstWhere((m) => m.wire == v, orElse: () => FeatureAccessMode.all);
}

class FeatureUser {
  const FeatureUser({required this.id, required this.name, this.username = '', this.email = ''});
  final int id;
  final String name, username, email;

  static FeatureUser? tryParse(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    final n = id is num ? id.toInt() : int.tryParse('$id');
    if (n == null) return null;
    return FeatureUser(id: n, name: '${j['name'] ?? ''}', username: '${j['username'] ?? ''}', email: '${j['email'] ?? ''}');
  }

  /// "Name · @username" (or the email when there is none).
  String get line {
    final extra = username.isNotEmpty ? '@$username' : email;
    return extra.isEmpty ? name : '$name · $extra';
  }
}

class FeatureUserAccess {
  const FeatureUserAccess({required this.key, required this.mode, this.users = const []});
  final String key;
  final FeatureAccessMode mode;
  final List<FeatureUser> users;

  static FeatureUserAccess parse(String key, Object? body) {
    final m = body is Map ? body : const {};
    return FeatureUserAccess(key: '${m['key'] ?? key}', mode: FeatureAccessMode.parse(m['mode']), users: parseFeatureUsers(m['users']));
  }
}

List<FeatureUser> parseFeatureUsers(Object? v) {
  final list = v is Map ? v['users'] ?? v['items'] ?? v['results'] : v;
  if (list is! List) return const [];
  return [for (final x in list) ?FeatureUser.tryParse(x)];
}

String _path(String key) => '/api/v1/admin/features/${Uri.encodeComponent(key)}/user-access';

Future<FeatureUserAccess> loadFeatureUserAccess(String key, {ApiClient? api}) async =>
    FeatureUserAccess.parse(key, await (api ?? ApiClient()).get(_path(key)));

Future<FeatureUserAccess> saveFeatureUserAccess(String key, FeatureAccessMode mode, List<int> userIds, {ApiClient? api}) async {
  final r = await (api ?? ApiClient()).put(_path(key), body: {'mode': mode.wire, 'user_ids': userIds});
  final parsed = FeatureUserAccess.parse(key, r);
  return parsed;
}

Future<List<FeatureUser>> searchFeatureUsers(String q, {ApiClient? api}) async {
  if (q.trim().isEmpty) return const [];
  return parseFeatureUsers(await (api ?? ApiClient()).get('/api/v1/admin/features/user-search', queryParams: {'q': q.trim()}));
}

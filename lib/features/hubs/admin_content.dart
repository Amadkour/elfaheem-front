// lib/features/hubs/admin_content.dart — the content manager's calls: the five banks (reminders, Quran notes, grammar
// rules, lessons, exercises), their import, the change history and the hub switches. Server: B6,
// ../back/docs/hubs/api_content.md §2, §4, §5. Reported questions: question_report_api.dart. Game items stay on the
// existing items editor (features/games/admin).
//
//   AdminContentApi.list / one / create / update / remove / check / review / template / import   per [ContentBank]
//   AdminContentApi.revisions / revision / revert                                                 the history
//   AdminContentApi.hubs / setSwitches                                                            super admin
//
// Rows are maps in the server's own field names ([ContentRow] types the shared ones): each bank has its own form, and a
// PUT sends only what changed. Guard `learning.manage`; page switch `admin.content_manager`.
library;

import 'dart:typed_data';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';

import 'hubs_json.dart';
import 'reminders_hub.dart' show ReminderAyah, ReminderHadith;

const String kContentManagerFeature = 'admin.content_manager';
bool contentManagerOff() => AppConfig.disableList.contains(kContentManagerFeature);

enum ContentBank {
  reminders,
  quranNotes,
  nahwRules,
  nahwLessons,
  nahwExercises;

  /// Has `status` and the review call.
  bool get reviewed => this == reminders || this == quranNotes;
}

String _bank(ContentBank b) => b == ContentBank.reminders
    ? '/api/v1/admin/content/reminders'
    : b == ContentBank.quranNotes
        ? '/api/v1/admin/content/quran/notes'
        : b == ContentBank.nahwRules
            ? '/api/v1/admin/content/nahw/rules'
            : b == ContentBank.nahwLessons
                ? '/api/v1/admin/content/nahw/lessons'
                : '/api/v1/admin/content/nahw/exercises';

/// A row of any bank.
class ContentRow {
  const ContentRow(this.raw);
  factory ContentRow.fromJson(Object? v) => ContentRow(hubMap(v));

  /// As sent: the bank's own fields.
  final Map<String, dynamic> raw;

  /// Null in a check's preview.
  int? get id => hubIntN(raw['id']);

  /// `draft` | `pending_review` | `approved` | `rejected` (reminders and notes), null elsewhere.
  String? get status => hubStrN(raw['status']);

  /// Rules, lessons, exercises.
  bool get active => raw['active'] != false;
  String get kind => hubStr(raw['kind']);
  HubText get title => HubText.fields(raw, 'title');
  String get sourceRef => hubStr(raw['source_ref']);

  /// A reminder's resolved text.
  ReminderAyah? get ayah => ReminderAyah.parse(raw['ayah']);
  ReminderHadith? get hadith => ReminderHadith.parse(raw['hadith']);
}

typedef ContentImportError = ({int row, String field, String why, List<String> allowed});

/// An import's answer, the trial run and the real one alike.
class ContentImport {
  const ContentImport({this.rows = 0, this.ok = 0, this.created = 0, this.pending = 0, this.errors = const [], this.preview = const []});

  factory ContentImport.fromJson(Object? v) {
    final m = hubMap(v);
    return ContentImport(
      rows: hubInt(m['rows']),
      ok: hubInt(m['ok']),
      created: hubInt(m['created']),
      pending: hubInt(m['pending']),
      errors: [for (final e in hubMaps(m['errors'])) (row: hubInt(e['row']), field: hubStr(e['field']), why: hubStr(e['why']), allowed: [for (final a in (e['allowed'] is List ? e['allowed'] as List : const [])) '$a'])],
      preview: [for (final r in hubMaps(m['preview'])) ContentRow(r)],
    );
  }

  final int rows, ok, created, pending;
  final List<ContentImportError> errors;

  /// The first 20 good rows, texts resolved.
  final List<ContentRow> preview;
}

/// One change. `changes` = field → (before, after).
class ContentRevision {
  const ContentRevision({
    required this.id,
    required this.table,
    required this.rowId,
    this.rev = 1,
    this.action = '',
    this.at,
    this.note,
    this.actorId,
    this.actorName = '',
    this.label = const HubText('', ''),
    this.revertible = false,
    this.changes = const {},
    this.before,
    this.after,
  });

  factory ContentRevision.fromJson(Object? v) {
    final m = hubMap(v), actor = hubMap(m['actor']);
    return ContentRevision(
      id: hubInt(m['id']),
      table: hubStr(m['table']),
      rowId: hubStr(m['row_id']),
      rev: hubInt(m['rev'], 1),
      action: hubStr(m['action']),
      at: hubUtc(m['at']),
      note: hubStrN(m['note']),
      actorId: hubIntN(actor['id']),
      actorName: hubStr(actor['name']),
      label: HubText.fields(m, 'label'),
      revertible: m['revertible'] == true,
      changes: {for (final e in hubMap(m['changes']).entries) e.key: (before: hubMap(e.value)['before'], after: hubMap(e.value)['after'])},
      before: m['before'] is Map ? hubMap(m['before']) : null,
      after: m['after'] is Map ? hubMap(m['after']) : null,
    );
  }

  final int id, rev;
  final String table, rowId;

  /// What the change is about: the question, a title, an ayah by its reference ('' from an older server).
  final HubText label;

  /// `create` | `update` | `delete` | `restore` | `review` | `revert` | `import`.
  final String action;
  final DateTime? at;
  final String? note;
  final int? actorId;
  final String actorName;
  final bool revertible;
  final Map<String, ({Object? before, Object? after})> changes;

  /// The detail only: the whole row (null = it did not exist).
  final Map<String, dynamic>? before, after;
}

typedef ContentRevisions = ({HubPage<ContentRevision> page, List<String> tables});

class HubSwitch {
  const HubSwitch({required this.key, required this.title, this.main = false, this.on = true, this.partial = false, this.platformsOff = const []});
  factory HubSwitch.fromJson(Map<String, dynamic> m) => HubSwitch(
        key: hubStr(m['key']),
        title: HubText.fields(m, 'title'),
        main: m['main'] == true,
        on: m['on'] != false,
        partial: m['partial'] == true,
        platformsOff: hubStrs(m['platforms_off']),
      );

  final String key;
  final HubText title;

  /// The whole hub.
  final bool main;

  /// False as soon as one platform lost it; [partial] = only some did.
  final bool on, partial;
  final List<String> platformsOff;
}

/// [key] `games` | `quran` | `nahw` | `more` | `admin`.
class HubSwitchGroup {
  const HubSwitchGroup({required this.key, required this.title, this.on = true, this.switches = const []});
  factory HubSwitchGroup.fromJson(Map<String, dynamic> m) => HubSwitchGroup(
        key: hubStr(m['key']),
        title: HubText.fields(m, 'title'),
        on: m['on'] != false,
        switches: [for (final s in hubMaps(m['switches'])) HubSwitch.fromJson(s)],
      );

  static List<HubSwitchGroup> listFrom(Object? v) => [for (final h in hubMaps(hubMap(v)['hubs'])) HubSwitchGroup.fromJson(h)];

  final String key;
  final HubText title;
  final bool on;
  final List<HubSwitch> switches;
}

class AdminContentApi {
  AdminContentApi({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  // ---- the banks ----

  /// [filters] as in the doc's table (`status`, `kind`, `band`, `level_id`, `active` …); [limit] at most 200.
  Future<HubPage<ContentRow>> list(ContentBank b, {String? q, Map<String, dynamic> filters = const {}, int skip = 0, int limit = 50}) async =>
      HubPage.of(await _api.get(_bank(b), queryParams: {'q': ?q, ...filters, 'skip': skip, 'limit': limit}), ContentRow.new);

  Future<ContentRow> one(ContentBank b, int id) async => ContentRow.fromJson(await _api.get('${_bank(b)}/$id'));

  Future<ContentRow> create(ContentBank b, Map<String, dynamic> body) async => ContentRow.fromJson(await _api.post(_bank(b), body: body));

  /// Only the fields sent change; `null` empties the ones that may be empty.
  Future<ContentRow> update(ContentBank b, int id, Map<String, dynamic> body) async =>
      ContentRow.fromJson(await _api.put('${_bank(b)}/$id', body: body));

  /// Soft: an exercise is only switched off.
  Future<void> remove(ContentBank b, int id) => _api.delete('${_bank(b)}/$id');

  /// The row as it would be stored; nothing is saved.
  Future<ContentRow> check(ContentBank b, Map<String, dynamic> body) async =>
      ContentRow.fromJson(hubMap(await _api.post('${_bank(b)}/check', body: body))['preview']);

  /// Reminders and notes only ([ContentBank.reviewed]).
  Future<ContentRow> review(ContentBank b, int id, {required bool approve, String? note}) async {
    final body = {'decision': approve ? 'approve' : 'reject', 'note': ?note};
    return ContentRow.fromJson(b == ContentBank.reminders
        ? await _api.post('/api/v1/admin/content/reminders/$id/review', body: body)
        : await _api.post('/api/v1/admin/content/quran/notes/$id/review', body: body));
  }

  /// [format] `xlsx` | `csv` | `json`.
  Future<Uint8List> template(ContentBank b, {String format = 'xlsx'}) =>
      _api.getBytes('${_bank(b)}/import/template', queryParams: {'format': format});

  /// [dryRun] first (nothing is saved), then false: the good rows are saved, bad rows never block them.
  Future<ContentImport> import(ContentBank b, {required String fileName, required Uint8List bytes, required bool dryRun}) async =>
      ContentImport.fromJson(await _api.postMultipart('${_bank(b)}/import?dry_run=$dryRun',
          fields: const {}, fileField: 'file', fileName: fileName, fileBytes: bytes));

  // ---- the change history ----

  Future<ContentRevisions> revisions({String? table, String? rowId, int? actorId, String? action, int skip = 0, int limit = 50}) async {
    final r = await _api.get('/api/v1/admin/content/revisions',
        queryParams: {'table': ?table, 'id': ?rowId, 'actor_id': ?actorId, 'action': ?action, 'skip': skip, 'limit': limit});
    return (page: HubPage.of(r, ContentRevision.fromJson), tables: hubStrs(hubMap(r)['tables']));
  }

  Future<ContentRevision> revision(int id) async => ContentRevision.fromJson(await _api.get('/api/v1/admin/content/revisions/$id'));

  /// [after] false = undo that change; true = bring that version back.
  Future<void> revert(int id, {bool after = false, String? note}) =>
      _api.post('/api/v1/admin/content/revisions/$id/revert', body: {'to': after ? 'after' : 'before', 'note': ?note});

  // ---- the hub switches (super admin) ----

  Future<List<HubSwitchGroup>> hubs() async => HubSwitchGroup.listFrom(await _api.get('/api/v1/admin/hubs'));

  /// Keys not sent stay as they are.
  Future<List<HubSwitchGroup>> setSwitches(Map<String, bool> switches) async =>
      HubSwitchGroup.listFrom(await _api.put('/api/v1/admin/hubs', body: {'switches': switches}));
}

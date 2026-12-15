// Grade Cam: what a finished (or paused) session hands out. Entry mode: the marks as a workbook. Review mode: the
// uploaded sheet written back in its own format with the changes the person approved, and the report (changes, cover
// errors, codes never scanned). Pure functions over the session and the sheet context.
library;

import 'dart:typed_data';

import 'grade_cam_controller.dart';
import 'grade_cam_rules.dart';
import 'grade_cam_session.dart';
import 'grade_cam_sheet.dart';

/// The sheet edits recorded in the session ([GcSession.sheetState] 'edits'), in order.
List<GcSheetEdit> gcSheetEdits(GcSession s) {
  final raw = (s.sheetState?['edits'] as List?) ?? const [];
  final out = <GcSheetEdit>[];
  for (final e in raw) {
    final m = (e as Map).cast<String, dynamic>();
    if (m['field'] == 'new_row') {
      final cols = ((m['cols'] ?? const {}) as Map).cast<String, dynamic>();
      out.add(GcSheetEdit(row: null, values: {for (final c in cols.entries) int.parse(c.key): c.value}, code: m['code'] as String?, reason: '${m['reason'] ?? ''}'));
    } else if (m['row'] != null && m['col'] != null) {
      out.add(GcSheetEdit(row: (m['row'] as num).toInt(), values: {(m['col'] as num).toInt(): m['value']}, reason: '${m['reason'] ?? ''}'));
    }
  }
  return out;
}

/// The uploaded sheet with the session's edits, in the original format.
Uint8List gcSheetExportBytes(GcSession s, GcSheetContext ctx) => gcWriteSheet(ctx.sheet, gcSheetEdits(s), ctx.map);

/// "marks-<title>.xlsx" / ".csv" next to the original file's format.
String gcSheetExportName(GcSession s, GcSheetContext ctx) {
  final ext = ctx.sheet.format == GcSheetFormat.csv ? 'csv' : 'xlsx';
  final base = ctx.fileName.replaceFirst(RegExp(r'\.[A-Za-z0-9]+$'), '');
  return '${base.isEmpty ? (s.title.isEmpty ? 'grades' : s.title) : base}-updated.$ext';
}

/// Entry mode: one row per cover that counts (a duplicate scan or an ignored one is left out).
Uint8List gcEntryExportBytes(GcSession s, {required bool arabic, required String Function(GcCoverStatus) statusLabel}) {
  final rows = [
    for (final c in s.covers)
      if (c.status != GcCoverStatus.ignored && c.status != GcCoverStatus.duplicate)
        GcEntryRow(code: c.seat ?? '', written: c.values?.written, coursework: c.values?.coursework, total: c.values?.total, status: statusLabel(c.status)),
  ];
  return gcEntryXlsx(rows, arabic: arabic);
}

String _checkText(GcArithIssue i, bool ar) => switch (i.check) {
      GcCheck.sumQuestions => ar ? 'مجموع الأسئلة لا يساوي التحريري' : 'The questions do not add up to the written mark',
      GcCheck.total => ar ? 'التحريري + أعمال السنة لا يساوي المجموع' : 'Written + coursework does not equal the total',
      GcCheck.boxTotal => ar ? 'المجموع في الجدول يخالف المربع' : 'The table total differs from the box',
      GcCheck.overMax => ar ? 'درجة أكبر من العظمى' : 'A mark above its maximum',
    };

class GcFinishData {
  const GcFinishData({required this.changes, required this.coverErrors, required this.neverScanned, required this.extraHeaders, required this.extraByCode});
  final List<GcReportChange> changes;
  final List<GcReportCoverError> coverErrors;
  final List<String> neverScanned;
  final List<String> extraHeaders;
  final Map<String, List<Object?>> extraByCode;
}

String _markName(String f, bool ar) => switch (f) {
      'written' => ar ? 'التحريري' : 'Written',
      'coursework' => ar ? 'أعمال السنة' : 'Coursework',
      'total' => ar ? 'المجموع' : 'Total',
      'new_row' => ar ? 'صف جديد' : 'New row',
      _ => f,
    };

/// The numbers behind the finish page and the report.
GcFinishData gcFinishData(GcSession s, GcSheetContext? ctx, {required bool arabic}) {
  final changes = <GcReportChange>[];
  for (final e in (s.sheetState?['edits'] as List?) ?? const []) {
    final m = (e as Map).cast<String, dynamic>();
    final isNew = m['field'] == 'new_row';
    changes.add(GcReportChange(
      code: '${m['code'] ?? ''}',
      field: _markName('${m['field']}', arabic),
      oldValue: m['old'],
      newValue: isNew ? (((m['cols'] ?? const {}) as Map).values.join(' / ')) : m['value'],
      by: '${m['by'] ?? ''}',
      at: '${m['at'] ?? ''}',
      reason: '${m['reason'] ?? ''}',
    ));
  }
  final errors = <GcReportCoverError>[];
  for (final c in s.covers) {
    if (c.status != GcCoverStatus.coverError || c.values == null) continue;
    final issues = gcCheckValues(s.setup, c.values!);
    errors.add(GcReportCoverError(
      code: c.seat ?? '',
      problem: issues.isEmpty ? (arabic ? 'خطأ في الورقة' : 'Cover error') : issues.map((i) => _checkText(i, arabic)).join(arabic ? '، ' : ', '),
      computed: issues.isEmpty ? null : issues.first.computed,
      written: issues.isEmpty || issues.first.written == -1 ? null : issues.first.written,
    ));
  }
  final never = <String>[];
  final extra = <String, List<Object?>>{};
  var headers = <String>[];
  if (ctx != null) {
    final seen = {for (final c in s.covers) if (c.status != GcCoverStatus.ignored && c.seat != null) gcNormCode(c.seat)};
    final byRow = ctx.index.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    final nameCol = ctx.map.name;
    if (nameCol != null && nameCol < ctx.sheet.headers.length) headers = [ctx.sheet.headers[nameCol]];
    for (final e in byRow) {
      if (seen.contains(e.key)) continue;
      never.add(e.key);
      if (nameCol != null) extra[e.key] = [nameCol < ctx.sheet.rows[e.value].length ? ctx.sheet.rows[e.value][nameCol] : null];
    }
  }
  return GcFinishData(changes: changes, coverErrors: errors, neverScanned: never, extraHeaders: headers, extraByCode: extra);
}

Uint8List gcReportExportBytes(GcFinishData d, {required bool arabic}) => gcReportXlsx(
      changes: d.changes,
      coverErrors: d.coverErrors,
      neverScanned: d.neverScanned,
      arabic: arabic,
      extraHeaders: d.extraHeaders,
      extraByCode: d.extraByCode,
    );

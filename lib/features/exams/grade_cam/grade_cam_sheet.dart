// Grade Cam spreadsheets: read the staff's grade sheet (xlsx or csv), guess which column is which, find a student by
// code, write the changes back in the SAME format, and build the report / entry workbooks. Pure Dart: bytes in, bytes
// out (no widget, no dart:io). Every xlsx is read and written by hand on `archive` (the `excel` package is banned, see
// CLAUDE.md): an edit touches only the cells it changes inside the original package, so styles, other sheets and the
// formulas elsewhere stay as they were.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/export/table_export_model.dart' show xmlEsc;
import 'package:flutter_education_app/design/export/table_export_xlsx.dart' show xlsxCol, xlsxSheetName;
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_rules.dart';

enum GcSheetFormat { xlsx, csv }

/// A sheet that cannot be used. [code]: `not_a_sheet`, `empty`, `no_header`.
class GcSheetError implements Exception {
  const GcSheetError(this.code);
  final String code;
  @override
  String toString() => 'GcSheetError($code)';
}

/// How a CSV file was written, so it can be written back the same way.
class GcCsvStyle {
  const GcCsvStyle({
    this.delimiter = ',',
    this.quoteAll = false,
    this.lineEnding = '\n',
    this.bom = false,
    this.endsWithNewline = true,
    this.cp1256 = false,
  });
  final String delimiter;
  final bool quoteAll;
  final String lineEnding;
  final bool bom;
  final bool endsWithNewline;

  /// The file was Windows-1256 (Arabic) and not UTF-8; it is written back in 1256.
  final bool cp1256;
}

class GcSheet {
  GcSheet._({
    required this.format,
    required this.headerRow,
    required this.headers,
    required this.rows,
    required this.rowRefs,
    this.xlsxBytes,
    this.sheetPath,
    this.lastRowNumber = 0,
    this.csvRecords,
    this.csvStyle,
  });

  final GcSheetFormat format;

  /// Index of the header row among the source rows (csv: record index; xlsx: position among the rows that have cells).
  final int headerRow;
  final List<String> headers;

  /// The data rows under the header (empty rows skipped), every row as wide as [width].
  final List<List<Object?>> rows;

  /// Per data row, where it lives: xlsx = the sheet's 1-based row number, csv = the record index.
  final List<int> rowRefs;

  // xlsx
  final Uint8List? xlsxBytes;
  final String? sheetPath;
  final int lastRowNumber;

  // csv
  final List<List<String>>? csvRecords;
  final GcCsvStyle? csvStyle;

  int get width => headers.length;
}

// ---------------------------------------------------------------- reading

/// Reads a sheet. [fileName] only helps when the bytes alone do not say (csv vs xlsx is decided by the zip signature).
GcSheet gcReadSheet(Uint8List bytes, {String? fileName}) {
  if (bytes.isEmpty) throw const GcSheetError('empty');
  final isZip = bytes.length > 3 && bytes[0] == 0x50 && bytes[1] == 0x4B;
  final name = (fileName ?? '').toLowerCase();
  if (isZip || name.endsWith('.xlsx') || name.endsWith('.xlsm')) {
    if (!isZip) throw const GcSheetError('not_a_sheet');
    return _readXlsx(bytes);
  }
  return _readCsv(bytes);
}

class _Grid {
  _Grid(this.rowNumbers, this.cells);
  final List<int> rowNumbers; // xlsx: row number; csv: record index
  final List<Map<int, Object?>> cells; // col -> value (null values omitted)
}

int _findHeader(List<Map<int, Object?>> rows) {
  var seen = 0;
  for (var i = 0; i < rows.length && seen < 10; i++) {
    if (rows[i].isEmpty) continue;
    seen++;
    var texts = 0;
    for (final v in rows[i].values) {
      if (v is String && v.trim().isNotEmpty && gcParseMark(v) == null) texts++;
    }
    if (texts >= 2) return i;
  }
  return -1;
}

GcSheet _assemble(
  _Grid g, {
  required GcSheetFormat format,
  Uint8List? xlsxBytes,
  String? sheetPath,
  List<List<String>>? csvRecords,
  GcCsvStyle? csvStyle,
}) {
  final nonEmpty = [for (var i = 0; i < g.cells.length; i++) if (g.cells[i].isNotEmpty) i];
  if (nonEmpty.isEmpty) throw const GcSheetError('empty');
  final h = _findHeader(g.cells);
  if (h < 0) throw const GcSheetError('no_header');
  var width = 0;
  for (var i = h; i < g.cells.length; i++) {
    for (final c in g.cells[i].keys) {
      if (c + 1 > width) width = c + 1;
    }
  }
  List<Object?> dense(Map<int, Object?> m) => [for (var c = 0; c < width; c++) m[c]];
  final headers = [for (final v in dense(g.cells[h])) '${v ?? ''}'.trim()];
  final rows = <List<Object?>>[];
  final refs = <int>[];
  for (var i = h + 1; i < g.cells.length; i++) {
    if (g.cells[i].isEmpty) continue;
    rows.add(dense(g.cells[i]));
    refs.add(g.rowNumbers[i]);
  }
  var last = 0;
  for (final n in g.rowNumbers) {
    if (n > last) last = n;
  }
  return GcSheet._(
    format: format,
    headerRow: h,
    headers: headers,
    rows: rows,
    rowRefs: refs,
    xlsxBytes: xlsxBytes,
    sheetPath: sheetPath,
    lastRowNumber: last,
    csvRecords: csvRecords,
    csvStyle: csvStyle,
  );
}

// ---- xlsx

final _rowRe = RegExp(r'<row\b([^>]*?)(?:/>|>(.*?)</row>)', dotAll: true);
final _cellRe = RegExp(r'<c\b([^>]*?)(?:/>|>(.*?)</c>)', dotAll: true);
final _attrRe = RegExp(r'([\w:]+)="([^"]*)"');

Map<String, String> _attrs(String s) => {for (final m in _attrRe.allMatches(s)) m.group(1)!: m.group(2)!};

String _unesc(String s) {
  if (!s.contains('&')) return s;
  return s
      .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)))
      .replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m.group(1)!)))
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');
}

String _textOf(String xml) {
  final clean = xml.replaceAll(RegExp(r'<rPh\b.*?</rPh>', dotAll: true), '');
  final b = StringBuffer();
  for (final m in RegExp(r'<t\b[^>]*?(?:/>|>(.*?)</t>)', dotAll: true).allMatches(clean)) {
    b.write(_unesc(m.group(1) ?? ''));
  }
  return b.toString();
}

int _colIndex(String letters) {
  var n = 0;
  for (final u in letters.toUpperCase().codeUnits) {
    n = n * 26 + (u - 64);
  }
  return n - 1;
}

final _refRe = RegExp(r'^([A-Za-z]+)(\d+)$');

GcSheet _readXlsx(Uint8List bytes) {
  final Archive arc;
  try {
    arc = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const GcSheetError('not_a_sheet');
  }
  String? read(String name) {
    final f = arc.files.where((f) => f.isFile && f.name == name).firstOrNull;
    return f == null ? null : utf8.decode(f.content as List<int>, allowMalformed: true);
  }

  final wb = read('xl/workbook.xml');
  if (wb == null) throw const GcSheetError('not_a_sheet');
  String? path;
  final first = RegExp(r'<sheet\b[^>]*?>').firstMatch(wb);
  if (first != null) {
    final rid = _attrs(first.group(0)!)['r:id'];
    final rels = read('xl/_rels/workbook.xml.rels');
    if (rid != null && rels != null) {
      for (final m in RegExp(r'<Relationship\b[^>]*?>').allMatches(rels)) {
        final a = _attrs(m.group(0)!);
        if (a['Id'] == rid && a['Target'] != null) {
          final t = a['Target']!;
          path = t.startsWith('/') ? t.substring(1) : 'xl/$t';
        }
      }
    }
  }
  if (path == null || read(path) == null) {
    final names = [for (final f in arc.files) if (f.isFile && RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(f.name)) f.name]
      ..sort((a, b) => int.parse(RegExp(r'\d+').firstMatch(a)!.group(0)!).compareTo(int.parse(RegExp(r'\d+').firstMatch(b)!.group(0)!)));
    if (names.isEmpty) throw const GcSheetError('not_a_sheet');
    path = names.first;
  }
  final xml = read(path)!;
  final sst = read('xl/sharedStrings.xml');
  final shared = <String>[];
  if (sst != null) {
    for (final m in RegExp(r'<si\b[^>]*?(?:/>|>(.*?)</si>)', dotAll: true).allMatches(sst)) {
      shared.add(_textOf(m.group(1) ?? ''));
    }
  }

  final nums = <int>[];
  final cells = <Map<int, Object?>>[];
  var autoRow = 0;
  for (final rm in _rowRe.allMatches(xml)) {
    final ra = _attrs(rm.group(1) ?? '');
    autoRow = int.tryParse(ra['r'] ?? '') ?? autoRow + 1;
    final m = <int, Object?>{};
    var autoCol = -1;
    for (final cm in _cellRe.allMatches(rm.group(2) ?? '')) {
      final ca = _attrs(cm.group(1) ?? '');
      final ref = _refRe.firstMatch(ca['r'] ?? '');
      autoCol = ref != null ? _colIndex(ref.group(1)!) : autoCol + 1;
      final inner = cm.group(2) ?? '';
      final v = RegExp(r'<v\b[^>]*?>(.*?)</v>', dotAll: true).firstMatch(inner)?.group(1);
      Object? val;
      switch (ca['t']) {
        case 's':
          final i = int.tryParse(v ?? '');
          val = i != null && i >= 0 && i < shared.length ? shared[i] : null;
        case 'inlineStr':
          val = _textOf(RegExp(r'<is\b[^>]*?>(.*?)</is>', dotAll: true).firstMatch(inner)?.group(1) ?? '');
        case 'str':
        case 'd':
          val = v == null ? null : _unesc(v);
        case 'b':
          val = v == null ? null : (v.trim() == '1' ? 'TRUE' : 'FALSE');
        case 'e':
          val = null;
        default:
          val = v == null ? null : (num.tryParse(v.trim()) ?? _unesc(v));
      }
      if (val is String && val.isEmpty) val = null;
      if (val != null) m[autoCol] = val;
    }
    nums.add(autoRow);
    cells.add(m);
  }
  return _assemble(_Grid(nums, cells), format: GcSheetFormat.xlsx, xlsxBytes: bytes, sheetPath: path);
}

// ---- csv

const _cp1256High = <int, int>{
  0xC0: 0x06C1, 0xC1: 0x0621, 0xC2: 0x0622, 0xC3: 0x0623, 0xC4: 0x0624, 0xC5: 0x0625, 0xC6: 0x0626, 0xC7: 0x0627,
  0xC8: 0x0628, 0xC9: 0x0629, 0xCA: 0x062A, 0xCB: 0x062B, 0xCC: 0x062C, 0xCD: 0x062D, 0xCE: 0x062E, 0xCF: 0x062F,
  0xD0: 0x0630, 0xD1: 0x0631, 0xD2: 0x0632, 0xD3: 0x0633, 0xD4: 0x0634, 0xD5: 0x0635, 0xD6: 0x0636, 0xD8: 0x0637,
  0xD9: 0x0638, 0xDA: 0x0639, 0xDB: 0x063A, 0xDC: 0x0640, 0xDD: 0x0641, 0xDE: 0x0642, 0xDF: 0x0643, 0xE1: 0x0644,
  0xE3: 0x0645, 0xE4: 0x0646, 0xE5: 0x0647, 0xE6: 0x0648, 0xEC: 0x0649, 0xED: 0x064A, 0xF0: 0x064B, 0xF1: 0x064C,
  0xF2: 0x064D, 0xF3: 0x064E, 0xF5: 0x064F, 0xF6: 0x0650, 0xF8: 0x0651, 0xFA: 0x0652, 0xFD: 0x200E, 0xFE: 0x200F,
  0xFF: 0x06D2,
};

String _decode1256(List<int> b) => String.fromCharCodes([for (final x in b) x < 0xC0 ? x : (_cp1256High[x] ?? x)]);

List<int> _encode1256(String s) {
  final rev = {for (final e in _cp1256High.entries) e.value: e.key};
  return [
    for (final r in s.runes)
      if (r < 0xC0) r else (rev[r] ?? (r < 0x100 ? r : 0x3F))
  ];
}

GcSheet _readCsv(Uint8List bytes) {
  if (bytes.contains(0)) throw const GcSheetError('not_a_sheet');
  var bom = false;
  var body = bytes;
  if (bytes.length >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF) {
    bom = true;
    body = Uint8List.sublistView(bytes, 3);
  }
  String text;
  var cp = false;
  try {
    text = utf8.decode(body);
  } catch (_) {
    text = _decode1256(body);
    cp = true;
  }
  if (text.trim().isEmpty) throw const GcSheetError('empty');
  final lineEnding = text.contains('\r\n') ? '\r\n' : (text.contains('\n') ? '\n' : (text.contains('\r') ? '\r' : '\n'));

  // the delimiter: the most frequent of , ; tab on the first non-empty line, outside quotes
  final firstLine = text.split(RegExp(r'\r\n|\n|\r')).firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
  final counts = {',': 0, ';': 0, '\t': 0};
  var inQ = false;
  for (final ch in firstLine.split('')) {
    if (ch == '"') {
      inQ = !inQ;
    } else if (!inQ && counts.containsKey(ch)) {
      counts[ch] = counts[ch]! + 1;
    }
  }
  var delim = ',';
  for (final k in [',', ';', '\t']) {
    if (counts[k]! > counts[delim]!) delim = k;
  }

  final records = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false, wasQuoted = false;
  var firstQuoted = <bool>[];
  var firstDone = false;
  var any = false;
  void endField() {
    row.add(field.toString());
    if (!firstDone) firstQuoted.add(wasQuoted);
    field.clear();
    wasQuoted = false;
  }

  void endRecord() {
    endField();
    if (!firstDone && row.any((f) => f.trim().isNotEmpty)) firstDone = true;
    if (!firstDone) firstQuoted = <bool>[];
    records.add(row);
    row = <String>[];
    any = false;
  }

  final n = text.length;
  for (var i = 0; i < n; i++) {
    final ch = text[i];
    if (quoted) {
      if (ch == '"') {
        if (i + 1 < n && text[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        field.write(ch);
      }
    } else if (ch == '"' && field.isEmpty && !wasQuoted) {
      quoted = true;
      wasQuoted = true;
      any = true;
    } else if (ch == delim) {
      endField();
      any = true;
    } else if (ch == '\r' || ch == '\n') {
      if (ch == '\r' && i + 1 < n && text[i + 1] == '\n') i++;
      endRecord();
    } else {
      field.write(ch);
      any = true;
    }
  }
  final endsWithNewline = text.endsWith('\n') || text.endsWith('\r');
  if (any || field.isNotEmpty || row.isNotEmpty) endRecord();

  final style = GcCsvStyle(
    delimiter: delim,
    quoteAll: firstQuoted.isNotEmpty && firstQuoted.every((q) => q),
    lineEnding: lineEnding,
    bom: bom,
    endsWithNewline: endsWithNewline,
    cp1256: cp,
  );
  final cells = <Map<int, Object?>>[
    for (final r in records)
      {
        for (var c = 0; c < r.length; c++)
          if (r[c].trim().isNotEmpty) c: r[c].trim(),
      }
  ];
  return _assemble(_Grid([for (var i = 0; i < records.length; i++) i], cells), format: GcSheetFormat.csv, csvRecords: records, csvStyle: style);
}

// ---------------------------------------------------------------- column guessing

class GcColumnMap {
  const GcColumnMap({this.code, this.written, this.coursework, this.total, this.name, this.confidence = const {}});

  /// Column indexes (null = not found).
  final int? code, written, coursework, total, name;

  /// 0..1 per field name (`code`, `written`, `coursework`, `total`, `name`): 1 = the header says exactly that.
  final Map<String, double> confidence;

  double confidenceOf(String field) => confidence[field] ?? 0;

  /// Every field the cover feeds, found.
  bool get complete => code != null && written != null && coursework != null && total != null;

  GcColumnMap copyWith({int? code, int? written, int? coursework, int? total, int? name}) => GcColumnMap(
        code: code ?? this.code,
        written: written ?? this.written,
        coursework: coursework ?? this.coursework,
        total: total ?? this.total,
        name: name ?? this.name,
        confidence: confidence,
      );
}

/// Header text for comparing: lower case, Arabic hamza / taa-marbuta / alef-maqsura variants folded, diacritics and
/// punctuation dropped, digits Western.
String gcNormHeader(Object? raw) {
  final b = StringBuffer();
  for (final r in '${raw ?? ''}'.toLowerCase().runes) {
    if ((r >= 0x064B && r <= 0x065F) || r == 0x0640 || r == 0x0670) continue;
    if (r >= 0x0660 && r <= 0x0669) {
      b.writeCharCode(0x30 + r - 0x0660);
      continue;
    }
    switch (r) {
      case 0x0623 || 0x0625 || 0x0622 || 0x0671:
        b.write('ا');
      case 0x0629:
        b.write('ه');
      case 0x0649 || 0x0626:
        b.write('ي');
      case 0x0624:
        b.write('و');
      default:
        final letter = (r >= 0x61 && r <= 0x7A) || (r >= 0x30 && r <= 0x39) || (r >= 0x0621 && r <= 0x064A);
        b.write(letter ? String.fromCharCode(r) : ' ');
    }
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

const _synRaw = <String, List<String>>{
  'code': [
    'رقم الجلوس', 'رقم جلوس', 'الجلوس', 'كود', 'كود الطالب', 'الكود', 'الرقم', 'رقم الطالب', 'رقم', 'seat', 'seat number',
    'seat no', 'code', 'id', 'student id', 'student code',
  ],
  'written': ['تحريري', 'التحريري', 'مجموع التحريري', 'النظري', 'نظري', 'written', 'theory', 'exam', 'written exam'],
  'coursework': ['أعمال السنة', 'اعمال سنة', 'أعمال', 'سنة', 'السنة', 'coursework', 'course work', 'year work', 'cw', 'continuous assessment'],
  'total': ['المجموع', 'مجموع', 'الإجمالي', 'الاجمالي', 'اجمالي', 'المجموع الكلي', 'المجموع الكلى', 'total', 'sum', 'grand total'],
  'name': ['اسم', 'الاسم', 'اسم الطالب', 'اسم الطالبة', 'name', 'student name', 'full name'],
};

final Map<String, List<String>> _syn = {
  for (final e in _synRaw.entries) e.key: [for (final s in e.value) gcNormHeader(s)],
};

double _headerScore(String h, String field) {
  if (h.isEmpty) return 0;
  var best = 0.0;
  for (final s in _syn[field]!) {
    double v = 0;
    if (h == s) {
      v = 1;
    } else if (' $h '.contains(' $s ')) {
      v = 0.6 + 0.35 * s.length / h.length;
    }
    if (v > best) best = v;
  }
  return best;
}

class _ColStat {
  _ColStat(this.nonEmpty, this.numeric, this.nums, this.unique, this.intDigits);
  final int nonEmpty, numeric;
  final List<num?> nums; // per row
  final double unique; // share of distinct among non-empty
  final double intDigits; // share of numeric that are integers of 4..10 digits
  double get numShare => nonEmpty == 0 ? 0 : numeric / nonEmpty;
}

_ColStat _stat(GcSheet s, int c) {
  final nums = <num?>[];
  var ne = 0, nu = 0, ints = 0;
  final seen = <String>{};
  for (final r in s.rows) {
    final v = c < r.length ? r[c] : null;
    if (v == null || (v is String && v.trim().isEmpty)) {
      nums.add(null);
      continue;
    }
    ne++;
    final n = gcParseMark(v);
    nums.add(n);
    if (n != null) {
      nu++;
      final txt = gcNormCode(v);
      if (RegExp(r'^\d{4,10}$').hasMatch(txt)) ints++;
    }
    seen.add(gcNormCode(v));
  }
  return _ColStat(ne, nu, nums, ne == 0 ? 0 : seen.length / ne, nu == 0 ? 0 : ints / nu);
}

/// Guesses the columns from the headers (synonyms, Arabic variants folded), then from the shape of the values for
/// whatever the headers did not settle. Never assumes an order; one column is never used twice.
GcColumnMap gcGuessColumns(GcSheet s) {
  const fields = ['code', 'written', 'coursework', 'total', 'name'];
  final pairs = <(double, String, int)>[];
  for (var c = 0; c < s.headers.length; c++) {
    final h = gcNormHeader(s.headers[c]);
    for (final f in fields) {
      final sc = _headerScore(h, f);
      if (sc > 0) pairs.add((sc, f, c));
    }
  }
  pairs.sort((a, b) {
    final r = b.$1.compareTo(a.$1);
    return r != 0 ? r : a.$3.compareTo(b.$3);
  });
  final col = <String, int>{};
  final conf = <String, double>{};
  final usedCols = <int>{};
  for (final p in pairs) {
    if (col.containsKey(p.$2) || usedCols.contains(p.$3)) continue;
    col[p.$2] = p.$3;
    conf[p.$2] = p.$1;
    usedCols.add(p.$3);
  }

  final stats = <int, _ColStat>{for (var c = 0; c < s.headers.length; c++) c: _stat(s, c)};

  // the code by shape: mostly unique integers of 4..10 digits
  if (!col.containsKey('code')) {
    int? pick;
    for (var c = 0; c < s.headers.length; c++) {
      if (usedCols.contains(c)) continue;
      final st = stats[c]!;
      if (st.nonEmpty >= 1 && st.numShare >= 0.8 && st.intDigits >= 0.8 && st.unique >= 0.95) {
        pick = c;
        break;
      }
    }
    if (pick != null) {
      col['code'] = pick;
      conf['code'] = 0.55;
      usedCols.add(pick);
    }
  }

  // the name by shape: text
  if (!col.containsKey('name')) {
    for (var c = 0; c < s.headers.length; c++) {
      if (usedCols.contains(c)) continue;
      final st = stats[c]!;
      if (st.nonEmpty >= 1 && st.numeric == 0 && st.unique >= 0.8) {
        col['name'] = c;
        conf['name'] = 0.4;
        usedCols.add(c);
        break;
      }
    }
  }

  // the three marks by arithmetic: total ≈ written + coursework on most rows
  if (!(col.containsKey('written') && col.containsKey('coursework') && col.containsKey('total'))) {
    final cand = [
      for (var c = 0; c < s.headers.length; c++)
        if ((!usedCols.contains(c) || ['written', 'coursework', 'total'].any((f) => col[f] == c)) &&
            stats[c]!.nonEmpty >= 1 &&
            stats[c]!.numShare >= 0.8)
          c
    ].take(12).toList();
    final nRows = s.rows.length < 300 ? s.rows.length : 300;
    double bestFrac = 0;
    (int, int, int)? best; // written, coursework, total
    for (final t in cand) {
      for (final a in cand) {
        if (a == t) continue;
        for (final b in cand) {
          if (b == t || b <= a) continue;
          var ok = 0, seen = 0;
          for (var r = 0; r < nRows; r++) {
            final x = stats[a]!.nums[r], y = stats[b]!.nums[r], z = stats[t]!.nums[r];
            if (x == null || y == null || z == null) continue;
            seen++;
            if (((x + y) - z).abs() < 1e-6) ok++;
          }
          if (ok < 2 || seen == 0) continue;
          final frac = ok / seen;
          if (frac < 0.6) continue;
          var ma = 0.0, mb = 0.0;
          for (var r = 0; r < nRows; r++) {
            ma += (stats[a]!.nums[r] ?? 0).toDouble();
            mb += (stats[b]!.nums[r] ?? 0).toDouble();
          }
          final (w, cw) = ma >= mb ? (a, b) : (b, a);
          bool compat(String f, int idx) => !col.containsKey(f) || col[f] == idx;
          if (!compat('written', w) || !compat('coursework', cw) || !compat('total', t)) continue;
          final score = frac + ok / 1000;
          if (score > bestFrac) {
            bestFrac = score;
            best = (w, cw, t);
          }
        }
      }
    }
    if (best != null) {
      final c0 = (bestFrac > 1 ? 1.0 : bestFrac);
      void put(String f, int idx) {
        if (col.containsKey(f)) return;
        col[f] = idx;
        conf[f] = 0.5 + 0.3 * c0;
        usedCols.add(idx);
      }

      put('written', best.$1);
      put('coursework', best.$2);
      put('total', best.$3);
    }
  }

  return GcColumnMap(
    code: col['code'],
    written: col['written'],
    coursework: col['coursework'],
    total: col['total'],
    name: col['name'],
    confidence: conf,
  );
}

// ---------------------------------------------------------------- index

/// Normalised code -> row index (the FIRST row with that code; see [gcDuplicateCodes]).
Map<String, int> gcCodeIndex(GcSheet s, int codeCol) {
  final m = <String, int>{};
  for (var i = 0; i < s.rows.length; i++) {
    final code = gcNormCode(codeCol < s.rows[i].length ? s.rows[i][codeCol] : null);
    if (code.isEmpty) continue;
    m.putIfAbsent(code, () => i);
  }
  return m;
}

/// Codes that appear on more than one row: code -> every row index.
Map<String, List<int>> gcDuplicateCodes(GcSheet s, int codeCol) {
  final m = <String, List<int>>{};
  for (var i = 0; i < s.rows.length; i++) {
    final code = gcNormCode(codeCol < s.rows[i].length ? s.rows[i][codeCol] : null);
    if (code.isEmpty) continue;
    (m[code] ??= []).add(i);
  }
  m.removeWhere((_, v) => v.length < 2);
  return m;
}

// ---------------------------------------------------------------- writing back

/// One change: [row] = the data row index (null = a new row after the last), [values] = column -> new value
/// (num, String or null to clear), [reason] for the report.
class GcSheetEdit {
  const GcSheetEdit({this.row, required this.values, this.reason = '', this.code});
  final int? row;
  final Map<int, Object?> values;
  final String reason;

  /// For a new row: the code, written in the code column of the map when [values] does not hold it.
  final String? code;
}

String _numText(num v) => v is int || v == v.roundToDouble() && v.abs() < 1e15 ? '${v.toInt()}' : '$v';

String _csvText(Object? v) => v == null ? '' : (v is num ? _numText(v) : '$v');

/// Writes [s] with [edits] applied, in the original format. The sheet itself is not changed.
Uint8List gcWriteSheet(GcSheet s, List<GcSheetEdit> edits, GcColumnMap map) {
  // merge the edits per target: existing row index or new row (kept in order)
  final byRow = <int, Map<int, Object?>>{};
  final fresh = <Map<int, Object?>>[];
  for (final e in edits) {
    final vals = {...e.values};
    if (e.row == null) {
      if (e.code != null && map.code != null && !vals.containsKey(map.code)) {
        // a code column that holds numbers gets a number back (no "number stored as text" flag in Excel)
        final cc = map.code!;
        final numeric = s.rows.where((r) => cc < r.length && r[cc] is num).length * 2 > s.rows.length;
        vals[cc] = numeric && RegExp(r'^[1-9]\d{0,14}$').hasMatch(e.code!) ? int.parse(e.code!) : e.code;
      }
      fresh.add(vals);
    } else {
      (byRow[e.row!] ??= {}).addAll(vals);
    }
  }
  return s.format == GcSheetFormat.xlsx ? _writeXlsx(s, byRow, fresh) : _writeCsv(s, byRow, fresh);
}

// ---- csv

Uint8List _writeCsv(GcSheet s, Map<int, Map<int, Object?>> byRow, List<Map<int, Object?>> fresh) {
  final st = s.csvStyle!;
  final recs = [for (final r in s.csvRecords!) [...r]];
  void apply(List<String> rec, Map<int, Object?> vals) {
    for (final e in vals.entries) {
      while (rec.length <= e.key) {
        rec.add('');
      }
      rec[e.key] = _csvText(e.value);
    }
  }

  byRow.forEach((i, vals) => apply(recs[s.rowRefs[i]], vals));
  for (final vals in fresh) {
    final rec = <String>[];
    apply(rec, vals);
    while (rec.length < s.width) {
      rec.add('');
    }
    recs.add(rec);
  }
  String q(String f) {
    final need = st.quoteAll || f.contains(st.delimiter) || f.contains('"') || f.contains('\n') || f.contains('\r');
    return need ? '"${f.replaceAll('"', '""')}"' : f;
  }

  final text = recs.map((r) => r.map(q).join(st.delimiter)).join(st.lineEnding) + (st.endsWithNewline ? st.lineEnding : '');
  final body = st.cp1256 ? _encode1256(text) : utf8.encode(text);
  return Uint8List.fromList([if (st.bom) ...const [0xEF, 0xBB, 0xBF], ...body]);
}

// ---- xlsx

String _cellXml(String ref, Object? v, String style) {
  final s = style.isEmpty ? '' : ' s="$style"';
  if (v == null || (v is String && v.isEmpty)) return '<c r="$ref"$s/>';
  if (v is num) return '<c r="$ref"$s><v>${_numText(v)}</v></c>';
  final t = '$v';
  return '<c r="$ref"$s t="inlineStr"><is><t xml:space="preserve">${xmlEsc(t)}</t></is></c>';
}

class _CellPart {
  _CellPart(this.col, this.xml, this.style, this.formula);
  final int col;
  String xml;
  final String style;
  final bool formula;
}

Uint8List _writeXlsx(GcSheet s, Map<int, Map<int, Object?>> byRow, List<Map<int, Object?>> fresh) {
  final arc = ZipDecoder().decodeBytes(s.xlsxBytes!);
  var xml = utf8.decode(arc.files.firstWhere((f) => f.name == s.sheetPath).content as List<int>, allowMalformed: true);
  final targets = <int, Map<int, Object?>>{for (final e in byRow.entries) s.rowRefs[e.key]: e.value};
  var droppedFormula = false;
  var maxRow = s.lastRowNumber, maxCol = s.width;

  String rebuild(String openAttrs, String inner, int rowNum, Map<int, Object?> vals) {
    final parts = <_CellPart>[];
    var auto = -1;
    for (final cm in _cellRe.allMatches(inner)) {
      final ca = _attrs(cm.group(1) ?? '');
      final ref = _refRe.firstMatch(ca['r'] ?? '');
      auto = ref != null ? _colIndex(ref.group(1)!) : auto + 1;
      parts.add(_CellPart(auto, cm.group(0)!, ca['s'] ?? '', (cm.group(2) ?? '').contains('<f')));
    }
    for (final e in vals.entries) {
      final at = parts.indexWhere((p) => p.col == e.key);
      final style = at >= 0 ? parts[at].style : '';
      if (at >= 0 && parts[at].formula) droppedFormula = true;
      final x = _cellXml('${xlsxCol(e.key)}$rowNum', e.value, style);
      if (at >= 0) {
        parts[at].xml = x;
      } else {
        parts.add(_CellPart(e.key, x, style, false));
      }
      if (e.key + 1 > maxCol) maxCol = e.key + 1;
    }
    parts.sort((a, b) => a.col.compareTo(b.col));
    final attrs = openAttrs.replaceAll(RegExp(r'\s+spans="[^"]*"'), '').replaceAll(RegExp(r'\s*/\s*$'), '');
    return '<row$attrs>${parts.map((p) => p.xml).join()}</row>';
  }

  xml = xml.replaceAllMapped(_rowRe, (m) {
    final attrs = _attrs(m.group(1) ?? '');
    final n = int.tryParse(attrs['r'] ?? '');
    final vals = n == null ? null : targets[n];
    if (vals == null) return m.group(0)!;
    return rebuild(m.group(1) ?? '', m.group(2) ?? '', n!, vals);
  });

  if (fresh.isNotEmpty) {
    final b = StringBuffer();
    var n = s.lastRowNumber;
    for (final vals in fresh) {
      n++;
      b.write(rebuild(' r="$n"', '', n, vals));
    }
    maxRow = n;
    if (xml.contains('</sheetData>')) {
      xml = xml.replaceFirst('</sheetData>', '$b</sheetData>');
    } else {
      xml = xml.replaceFirst(RegExp(r'<sheetData\s*/>'), '<sheetData>$b</sheetData>');
    }
  }

  xml = xml.replaceFirstMapped(RegExp(r'<dimension\s+ref="([^"]*)"\s*/>'), (m) {
    final parts = m.group(1)!.split(':');
    final endRef = _refRe.firstMatch(parts.last);
    var er = maxRow, ec = maxCol;
    if (endRef != null) {
      er = int.parse(endRef.group(2)!) > er ? int.parse(endRef.group(2)!) : er;
      ec = _colIndex(endRef.group(1)!) + 1 > ec ? _colIndex(endRef.group(1)!) + 1 : ec;
    }
    return '<dimension ref="${parts.first}:${xlsxCol(ec - 1)}$er"/>';
  });

  final out = Archive();
  for (final f in arc.files) {
    if (!f.isFile) continue;
    if (droppedFormula && f.name == 'xl/calcChain.xml') continue; // a calc chain that lists a cell that is no formula makes Excel "repair" the file
    List<int> content = f.content as List<int>;
    if (f.name == s.sheetPath) {
      content = utf8.encode(xml);
    } else if (droppedFormula && f.name == '[Content_Types].xml') {
      content = utf8.encode(utf8.decode(content, allowMalformed: true).replaceAll(RegExp(r'<Override\b[^>]*calcChain[^>]*/>'), ''));
    } else if (droppedFormula && f.name == 'xl/_rels/workbook.xml.rels') {
      content = utf8.encode(utf8.decode(content, allowMalformed: true).replaceAll(RegExp(r'<Relationship\b[^>]*calcChain[^>]*/>'), ''));
    }
    out.add(ArchiveFile.bytes(f.name, content));
  }
  return Uint8List.fromList(ZipEncoder().encodeBytes(out));
}

// ---------------------------------------------------------------- report and entry workbooks

class GcReportChange {
  const GcReportChange({required this.code, required this.field, this.oldValue, this.newValue, this.by = '', this.at = '', this.reason = ''});
  final String code, field;
  final Object? oldValue, newValue;
  final String by, at, reason;
}

class GcReportCoverError {
  const GcReportCoverError({required this.code, required this.problem, this.computed, this.written});
  final String code, problem;
  final Object? computed, written;
}

class GcEntryRow {
  const GcEntryRow({required this.code, this.written, this.coursework, this.total, this.status = ''});
  final String code;
  final num? written, coursework, total;
  final String status;
}

class _Sh {
  _Sh(this.name, this.header, this.rows);
  final String name;
  final List<String> header;
  final List<List<Object?>> rows;
}

Object? _codeCell(String code) => RegExp(r'^[1-9]\d{0,14}$').hasMatch(code) ? int.parse(code) : code;

/// The session report: changes, cover errors and the students nobody scanned.
Uint8List gcReportXlsx({
  required List<GcReportChange> changes,
  required List<GcReportCoverError> coverErrors,
  required List<String> neverScanned,
  required bool arabic,
  List<String> extraHeaders = const [],
  Map<String, List<Object?>> extraByCode = const {},
}) {
  String t(String key) => _gcTrIn(key, arabic);
  return _book([
    _Sh(t('gc_sheet_changes'), [t('gc_sheet_code'), t('gc_sheet_field'), t('gc_sheet_old'), t('gc_sheet_new'), t('gc_sheet_by'), t('gc_sheet_at'), t('gc_sheet_reason')], [
      for (final c in changes) [_codeCell(c.code), c.field, c.oldValue, c.newValue, c.by, c.at, c.reason],
    ]),
    _Sh(t('gc_sheet_cover_errors'), [t('gc_sheet_code'), t('gc_sheet_problem'), t('gc_sheet_computed'), t('gc_sheet_written_2')], [
      for (final c in coverErrors) [_codeCell(c.code), c.problem, c.computed, c.written],
    ]),
    _Sh(t('gc_sheet_not_scanned'), [t('gc_sheet_code'), ...extraHeaders], [
      for (final c in neverScanned) [_codeCell(c), ...(extraByCode[c] ?? const [])],
    ]),
  ], arabic);
}

/// One key's text in the sheet's own language (the `arabic` flag, not the app language), so the exported file
/// reads the same whatever the screen is set to.
String _gcTrIn(String key, bool arabic) {
  final e = translation[key];
  if (e is Map) {
    final v = e[arabic ? 'ar' : 'en'];
    if (v is String && v.isNotEmpty) return v;
  }
  return translate(key);
}

/// Entry mode: the marks typed from the covers, one row per cover.
Uint8List gcEntryXlsx(List<GcEntryRow> rows, {required bool arabic}) {
  String t(String key) => _gcTrIn(key, arabic);
  return _book([
    _Sh(t('gc_sheet_marks'), [t('gc_sheet_code'), t('gc_sheet_written'), t('gc_sheet_coursework'), t('gc_sheet_total'), t('gc_sheet_status')], [
      for (final r in rows) [_codeCell(r.code), r.written, r.coursework, r.total, r.status],
    ]),
  ], arabic);
}

Uint8List _book(List<_Sh> sheets, bool rtl) {
  final files = <String, String>{};
  files['[Content_Types].xml'] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '${[for (var i = 1; i <= sheets.length; i++) '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'].join()}'
      '</Types>';
  files['_rels/.rels'] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>';
  files['xl/workbook.xml'] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>'
      '${[for (var i = 0; i < sheets.length; i++) '<sheet name="${xmlEsc(xlsxSheetName(sheets[i].name))}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}'
      '</sheets></workbook>';
  files['xl/_rels/workbook.xml.rels'] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '${[for (var i = 1; i <= sheets.length; i++) '<Relationship Id="rId$i" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet$i.xml"/>'].join()}'
      '<Relationship Id="rId${sheets.length + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>';
  files['xl/styles.xml'] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
      '<fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFE8EEF2"/></patternFill></fill></fills>'
      '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf></cellXfs>'
      '</styleSheet>';
  for (var i = 0; i < sheets.length; i++) {
    final sh = sheets[i];
    final all = [sh.header, ...sh.rows];
    final width = all.fold<int>(0, (m, r) => r.length > m ? r.length : m);
    final cols = StringBuffer();
    for (var c = 0; c < width; c++) {
      var w = 8;
      for (final r in all) {
        final l = c < r.length ? '${r[c] ?? ''}'.length : 0;
        if (l > w) w = l;
      }
      cols.write('<col min="${c + 1}" max="${c + 1}" width="${(w > 50 ? 50 : w) + 3}" customWidth="1"/>');
    }
    final b = StringBuffer();
    for (var r = 0; r < all.length; r++) {
      b.write('<row r="${r + 1}">');
      for (var c = 0; c < all[r].length; c++) {
        final v = all[r][c];
        final ref = '${xlsxCol(c)}${r + 1}';
        b.write(_cellXml(ref, v, r == 0 ? '1' : ''));
      }
      b.write('</row>');
    }
    files['xl/worksheets/sheet${i + 1}.xml'] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<sheetViews><sheetView workbookViewId="0"${rtl ? ' rightToLeft="1"' : ''}><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>'
        '<sheetFormatPr defaultRowHeight="18"/>${width == 0 ? '' : '<cols>$cols</cols>'}<sheetData>$b</sheetData></worksheet>';
  }
  final a = Archive();
  files.forEach((name, body) => a.add(ArchiveFile.bytes(name, utf8.encode(body))));
  return Uint8List.fromList(ZipEncoder().encodeBytes(a));
}

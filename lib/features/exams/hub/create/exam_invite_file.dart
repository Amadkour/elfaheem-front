// Invitees from a file (back D-2897): the teacher picks an .xlsx or .csv with ONE column of e-mail addresses (a header
// row is optional) and sees how many are valid, invalid and repeated before anything is added. Pure Dart: bytes in,
// lists out (no widget, no dart:io). The xlsx is read by hand on `archive` (the `excel` package is banned, CLAUDE.md).
// The server never sees the file: the valid addresses go through `POST /exams/{id}/audience/students`.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

/// The most addresses one file may add (more are counted in [InviteFile.over] and left out).
const kInviteFileMax = 2000;

/// The largest file read (a list of addresses is tiny; a bigger file is not one).
const kInviteFileMaxBytes = 5 * 1024 * 1024;

const kInviteFileExtensions = ['xlsx', 'csv', 'txt'];

/// A file that cannot be used. [code]: `not_a_sheet` (also an old .xls), `too_big`, `empty`.
class InviteFileError implements Exception {
  const InviteFileError(this.code);
  final String code;
  @override
  String toString() => 'InviteFileError($code)';
}

/// What a file holds, after the check.
class InviteFile {
  const InviteFile({required this.valid, required this.invalid, required this.duplicates, required this.already, required this.over});

  /// New addresses, lower-cased, in the file's order.
  final List<String> valid;

  /// Cells that are not an address, as written (a header row is not counted).
  final List<String> invalid;

  /// Addresses repeated inside the file.
  final int duplicates;

  /// Addresses the teacher's list holds already.
  final int already;

  /// Valid addresses past [kInviteFileMax], left out.
  final int over;

  bool get isEmpty => valid.isEmpty && invalid.isEmpty && duplicates == 0 && already == 0;
}

// The server's own rule (`exam_invites._EMAIL`: ASCII, 254 characters at most), so a batch is never refused for one row.
final _email = RegExp(r'''^[^@\s<>"',;]+@[^@\s<>"',;]+\.[^@\s<>"',;]+$''');

bool inviteEmailOk(String v) => v.length <= 254 && v.codeUnits.every((u) => u > 0x20 && u < 0x7f) && _email.hasMatch(v);

/// Reads the addresses of an .xlsx / .csv [bytes]. [existing]: the addresses already in the teacher's list.
InviteFile readInviteFile(Uint8List bytes, {Iterable<String> existing = const [], int max = kInviteFileMax}) {
  if (bytes.length > kInviteFileMaxBytes) throw const InviteFileError('too_big');
  if (bytes.isEmpty) throw const InviteFileError('empty');
  final isZip = bytes.length > 3 && bytes[0] == 0x50 && bytes[1] == 0x4b;
  final isOldXls = bytes.length > 3 && bytes[0] == 0xd0 && bytes[1] == 0xcf;
  if (isOldXls) throw const InviteFileError('not_a_sheet');
  final rows = isZip ? _xlsxRows(bytes) : _csvRows(bytes);
  final have = {for (final e in existing) e.trim().toLowerCase()};
  final seen = <String>{};
  final valid = <String>[];
  final invalid = <String>[];
  var duplicates = 0, already = 0, over = 0;
  var first = true;
  for (final row in rows) {
    final cells = [for (final c in row) c.trim()].where((c) => c.isNotEmpty).toList();
    if (cells.isEmpty) continue;
    // one address per row: the cell that is an address, wherever it sits (a file with a name column still works)
    final hit = cells.map(_clean).where(inviteEmailOk).firstOrNull;
    final header = first && hit == null && !cells.any((c) => c.contains('@'));
    first = false;
    if (header) continue;
    if (hit == null) {
      invalid.add(cells.firstWhere((c) => c.contains('@'), orElse: () => cells.first));
      continue;
    }
    if (!seen.add(hit)) {
      duplicates++;
    } else if (have.contains(hit)) {
      already++;
    } else if (valid.length >= max) {
      over++;
    } else {
      valid.add(hit);
    }
  }
  final out = InviteFile(valid: valid, invalid: invalid, duplicates: duplicates, already: already, over: over);
  if (out.isEmpty) throw const InviteFileError('empty');
  return out;
}

/// `Name <a@b.c>`, `mailto:a@b.c` and stray quotes around an address.
String _clean(String c) {
  var s = c.trim().toLowerCase();
  final angle = RegExp(r'<([^<>]+)>').firstMatch(s);
  if (angle != null) s = angle.group(1)!.trim();
  if (s.startsWith('mailto:')) s = s.substring(7);
  return s.replaceAll(RegExp(r'''^["']+|["']+$'''), '').trim();
}

// ── csv ──

List<List<String>> _csvRows(Uint8List bytes) {
  // a text file never holds a NUL: anything that does is a binary file with the wrong extension
  if (bytes.take(4096).contains(0)) throw const InviteFileError('not_a_sheet');
  var s = utf8.decode(bytes, allowMalformed: true);
  if (s.startsWith('\uFEFF')) s = s.substring(1);
  return [
    for (final line in const LineSplitter().convert(s)) [for (final c in line.split(RegExp(r'[,;\t]'))) c.replaceAll('"', '')],
  ];
}

// ── xlsx ──

final _rowRe = RegExp(r'<row\b[^>]*?(?:/>|>(.*?)</row>)', dotAll: true);
final _cellRe = RegExp(r'<c\b([^>]*?)(?:/>|>(.*?)</c>)', dotAll: true);
final _tRe = RegExp(r'<t\b[^>]*?(?:/>|>(.*?)</t>)', dotAll: true);

String _unesc(String s) => s
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&');

/// The text of a shared string / inline string: every `<t>` run joined (phonetic runs `<rPh>` left out).
String _textOf(String xml) =>
    _unesc(_tRe.allMatches(xml.replaceAll(RegExp(r'<rPh\b.*?</rPh>', dotAll: true), '')).map((m) => m.group(1) ?? '').join());

List<List<String>> _xlsxRows(Uint8List bytes) {
  final Archive arc;
  try {
    arc = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const InviteFileError('not_a_sheet');
  }
  String? read(String name) {
    final f = arc.files.where((f) => f.isFile && f.name == name).firstOrNull;
    return f == null ? null : utf8.decode(f.content as List<int>, allowMalformed: true);
  }

  int no(String name) => int.parse(RegExp(r'\d+').firstMatch(name.split('/').last)!.group(0)!);
  final sheets = [for (final f in arc.files) if (f.isFile && RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(f.name)) f.name]
    ..sort((a, b) => no(a).compareTo(no(b)));
  if (sheets.isEmpty) throw const InviteFileError('not_a_sheet');
  final sst = read('xl/sharedStrings.xml');
  final shared = <String>[
    if (sst != null)
      for (final m in RegExp(r'<si\b[^>]*?(?:/>|>(.*?)</si>)', dotAll: true).allMatches(sst)) _textOf(m.group(1) ?? ''),
  ];
  final out = <List<String>>[];
  for (final rm in _rowRe.allMatches(read(sheets.first)!)) {
    final row = <String>[];
    for (final cm in _cellRe.allMatches(rm.group(1) ?? '')) {
      final type = RegExp(r'\bt="([^"]*)"').firstMatch(cm.group(1) ?? '')?.group(1);
      final inner = cm.group(2) ?? '';
      final v = RegExp(r'<v\b[^>]*?>(.*?)</v>', dotAll: true).firstMatch(inner)?.group(1);
      if (type == 's') {
        final i = int.tryParse(v ?? '');
        if (i != null && i >= 0 && i < shared.length) row.add(shared[i]);
      } else if (type == 'inlineStr') {
        row.add(_textOf(inner));
      } else if (v != null) {
        row.add(_unesc(v));
      }
    }
    out.add(row);
  }
  return out;
}

// ── words ──

String inviteFileErrorText(String code) => switch (code) {
      'too_big' => t('الملف أكبر من 5 ميغابايت. حط العناوين في عمود واحد في ملف صغير.', 'The file is over 5 MB. Put the addresses in one column of a small file.'),
      'empty' => t('ما فيه عناوين بريد في هذا الملف', 'This file holds no e-mail addresses'),
      _ => t('ما قدرنا نقرأ الملف. احفظه بصيغة Excel (.xlsx) أو CSV وجرّب مرة ثانية.', 'The file could not be read. Save it as Excel (.xlsx) or CSV and try again.'),
    };

String _addresses(int n) =>
    countText(n, ar1: 'عنوان واحد', ar2: 'عنوانان', arFew: '{n} عناوين', arMany: '{n} عنوانًا', en1: '1 address', en: '{n} addresses');

/// The lines of the preview: what will be added, and what is left out and why.
List<String> inviteFileSummary(InviteFile f) => [
      t('بينضاف: ${_addresses(f.valid.length)}', 'To add: ${_addresses(f.valid.length)}'),
      if (f.invalid.isNotEmpty) t('مو صحيح: ${_addresses(f.invalid.length)}', 'Not valid: ${_addresses(f.invalid.length)}'),
      if (f.duplicates > 0) t('مكرر في الملف: ${_addresses(f.duplicates)}', 'Repeated in the file: ${_addresses(f.duplicates)}'),
      if (f.already > 0) t('موجود في قائمتك: ${_addresses(f.already)}', 'Already in your list: ${_addresses(f.already)}'),
      if (f.over > 0)
        t('فوق الحد ($kInviteFileMax في الملف الواحد): ${_addresses(f.over)}', 'Over the limit ($kInviteFileMax per file): ${_addresses(f.over)}'),
    ];

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'gc_strings.dart';

import 'package:flutter_education_app/design/export/table_export_xlsx.dart' show xlsxCol;
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_rules.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_sheet.dart';

/// A minimal xlsx built by hand. A cell is a num, a String (shared string when [shared], else inline), null (skipped),
/// or a [_Formula]. [rowNums] gives sparse row numbers.
class _Formula {
  const _Formula(this.f, this.v);
  final String f;
  final num v;
}

Uint8List mkXlsx(List<List<Object?>> rows, {bool shared = true, List<int>? rowNums, bool calcChain = false}) {
  final sst = <String>[];
  final b = StringBuffer();
  for (var r = 0; r < rows.length; r++) {
    final n = rowNums == null ? r + 1 : rowNums[r];
    b.write('<row r="$n" spans="1:9">');
    for (var c = 0; c < rows[r].length; c++) {
      final v = rows[r][c];
      final ref = '${xlsxCol(c)}$n';
      if (v == null) continue;
      if (v is num) {
        b.write('<c r="$ref" s="2"><v>$v</v></c>');
      } else if (v is _Formula) {
        b.write('<c r="$ref" s="2"><f>${v.f}</f><v>${v.v}</v></c>');
      } else if (shared) {
        sst.add('$v');
        b.write('<c r="$ref" t="s" s="1"><v>${sst.length - 1}</v></c>');
      } else {
        b.write('<c r="$ref" t="inlineStr"><is><t>${'$v'.replaceAll('&', '&amp;')}</t></is></c>');
      }
    }
    b.write('</row>');
  }
  final a = Archive();
  void put(String n, String s) => a.add(ArchiveFile.bytes(n, utf8.encode(s)));
  put('[Content_Types].xml',
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Override PartName="/xl/workbook.xml" ContentType="x"/>${calcChain ? '<Override PartName="/xl/calcChain.xml" ContentType="y"/>' : ''}</Types>');
  put('xl/workbook.xml',
      '<workbook xmlns:r="r"><sheets><sheet name="Grades" sheetId="1" r:id="rId1"/><sheet name="Other" sheetId="2" r:id="rId2"/></sheets></workbook>');
  put('xl/_rels/workbook.xml.rels',
      '<Relationships><Relationship Id="rId1" Type="t" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="t" Target="worksheets/sheet2.xml"/>${calcChain ? '<Relationship Id="rId9" Type="t" Target="calcChain.xml"/>' : ''}</Relationships>');
  if (calcChain) put('xl/calcChain.xml', '<calcChain><c r="D2" i="1"/></calcChain>');
  put('xl/styles.xml', '<styleSheet/>');
  put('xl/worksheets/sheet1.xml',
      '<worksheet><dimension ref="A1:D${rows.length}"/><sheetData>$b</sheetData></worksheet>');
  put('xl/worksheets/sheet2.xml', '<worksheet><sheetData><row r="1"><c r="A1"><v>99</v></c></row></sheetData></worksheet>');
  if (sst.isNotEmpty) {
    put('xl/sharedStrings.xml',
        '<sst>${[for (final s in sst) '<si><t>${s.replaceAll('&', '&amp;')}</t></si>'].join()}</sst>');
  }
  return Uint8List.fromList(ZipEncoder().encodeBytes(a));
}

Uint8List csvBytes(String s, {bool bom = false}) => Uint8List.fromList([if (bom) 0xEF, if (bom) 0xBB, if (bom) 0xBF, ...utf8.encode(s)]);

void main() {
  gcLoadStrings();
  const hdr = ['رقم الجلوس', 'الاسم', 'التحريري', 'أعمال السنة', 'المجموع'];
  final data = <List<Object?>>[
    hdr,
    [10001, 'أحمد', 40, 10, 50],
    [10002, 'منى', 35.5, 8, 43.5],
    [10003, 'علي', 20, 5, 25],
  ];

  test('xlsx shared strings: read, edit, write, read again', () {
    final s = gcReadSheet(mkXlsx(data), fileName: 'a.xlsx');
    expect(s.format, GcSheetFormat.xlsx);
    expect(s.headers, hdr);
    expect(s.rows.length, 3);
    final m = gcGuessColumns(s);
    expect((m.code, m.name, m.written, m.coursework, m.total), (0, 1, 2, 3, 4));
    final idx = gcCodeIndex(s, m.code!);
    expect(idx['10002'], 1);
    final out = gcWriteSheet(s, [GcSheetEdit(row: 1, values: {m.written!: 36, m.total!: 44})], m);
    final t = gcReadSheet(out);
    expect(t.rows[1], [10002, 'منى', 36, 8, 44]);
    expect(t.rows[0], s.rows[0]);
    expect(t.rows[2], s.rows[2]);
    expect(t.headers, s.headers);
    // the other sheet and the style of the touched cell survive
    final arc = ZipDecoder().decodeBytes(out);
    expect(arc.files.any((f) => f.name == 'xl/worksheets/sheet2.xml'), isTrue);
    expect(utf8.decode(arc.findFile('xl/worksheets/sheet1.xml')!.content as List<int>), contains('<c r="C3" s="2"><v>36</v></c>'));
  });

  test('inline strings and sparse cells and sparse row numbers', () {
    final x = mkXlsx([
      [null, 'Seat', 'Name', 'Written', 'Coursework', 'Total'],
      [null, 5001, 'A & B', 30, null, 30],
      [null, 5002, null, 31, 9, 40],
    ], shared: false, rowNums: [3, 5, 9]);
    final s = gcReadSheet(x);
    expect(s.headers, ['', 'Seat', 'Name', 'Written', 'Coursework', 'Total']);
    expect(s.rows[0], [null, 5001, 'A & B', 30, null, 30]);
    expect(s.rowRefs, [5, 9]);
    final m = gcGuessColumns(s);
    expect((m.code, m.written, m.coursework, m.total), (1, 3, 4, 5));
    final out = gcWriteSheet(s, [GcSheetEdit(row: 0, values: {4: 0})], m);
    final t = gcReadSheet(out);
    expect(t.rows[0], [null, 5001, 'A & B', 30, 0, 30]);
    expect(t.rows[1], s.rows[1]);
    expect(t.rowRefs, [5, 9]);
  });

  test('a formula cell that is edited becomes a plain value; calcChain is dropped', () {
    final x = mkXlsx([
      hdr,
      [10001, 'أحمد', 40, 10, const _Formula('C2+D2', 50)],
      [10002, 'منى', 35, 8, const _Formula('C3+D3', 43)],
    ], calcChain: true);
    final s = gcReadSheet(x);
    expect(s.rows[0][4], 50);
    final m = gcGuessColumns(s);
    final out = gcWriteSheet(s, [GcSheetEdit(row: 0, values: {m.total!: 55})], m);
    final arc = ZipDecoder().decodeBytes(out);
    final xml = utf8.decode(arc.findFile('xl/worksheets/sheet1.xml')!.content as List<int>);
    expect(xml, isNot(contains('C2+D2')));
    expect(xml, contains('C3+D3'));
    expect(arc.findFile('xl/calcChain.xml'), isNull);
    expect(utf8.decode(arc.findFile('[Content_Types].xml')!.content as List<int>), isNot(contains('calcChain')));
    final t = gcReadSheet(out);
    expect(t.rows[0][4], 55);
    expect(t.rows[1][4], 43);
  });

  test('a new row is appended after the last row, numbers stay numbers', () {
    final s = gcReadSheet(mkXlsx(data));
    final m = gcGuessColumns(s);
    final out = gcWriteSheet(s, [GcSheetEdit(values: {2: 12.5, 3: 4, 4: 16.5}, code: '10009')], m);
    final t = gcReadSheet(out);
    expect(t.rows.length, 4);
    expect(t.rows[3], [10009, null, 12.5, 4, 16.5]);
    expect(t.rowRefs.last, 5);
    expect(gcCodeIndex(t, 0)['10009'], 3);
  });

  test('header variants (Arabic folded) and English', () {
    GcColumnMap g(List<String> h) => gcGuessColumns(gcReadSheet(mkXlsx([
          h,
          [20001, 'x', 30, 10, 40],
          [20002, 'y', 31, 9, 40],
        ])));
    var m = g(['رقم جلوس', 'اسم الطالب', 'مجموع التحريري', 'اعمال سنة', 'الإجمالي']);
    expect((m.code, m.written, m.coursework, m.total), (0, 2, 3, 4));
    expect(m.confidenceOf('written'), 1);
    m = g(['كود الطالب', 'name', 'النظري', 'أعمال', 'المجموع الكلي']);
    expect((m.code, m.written, m.coursework, m.total), (0, 2, 3, 4));
    m = g(['Student ID', 'Name', 'Theory', 'Year Work', 'Grand Total']);
    expect((m.code, m.written, m.coursework, m.total), (0, 2, 3, 4));
    m = g(['Seat', 'Name', 'Exam', 'CW', 'Sum']);
    expect((m.code, m.written, m.coursework, m.total), (0, 2, 3, 4));
  });

  test('shuffled column order', () {
    final s = gcReadSheet(mkXlsx([
      ['المجموع', 'أعمال السنة', 'ملاحظات', 'رقم الجلوس', 'التحريري'],
      [50, 10, 'ok', 30001, 40],
      [43, 8, null, 30002, 35],
    ]));
    final m = gcGuessColumns(s);
    expect((m.total, m.coursework, m.code, m.written), (0, 1, 3, 4));
    expect(m.name, isNot(0));
  });

  test('no usable headers: guess by the shape of the values', () {
    final s = gcReadSheet(mkXlsx([
      ['col a', 'col b', 'col c', 'col d', 'col e'],
      [40001, 'أحمد', 40, 10, 50],
      [40002, 'منى', 35, 8, 43],
      [40003, 'علي', 20, 5, 25],
      [40004, 'سلمى', 33, 9, 42],
    ]));
    final m = gcGuessColumns(s);
    expect((m.code, m.name, m.written, m.coursework, m.total), (0, 1, 2, 3, 4));
    expect(m.confidenceOf('total'), lessThan(0.9));
    final cols = [m.code, m.written, m.coursework, m.total];
    expect(cols.toSet().length, 4);
  });

  test('csv: BOM, semicolon, quoted commas, CRLF, round trip keeps the style', () {
    const src = 'رقم الجلوس;الاسم;التحريري;أعمال السنة;المجموع\r\n50001;"علي; محمد";40;10;50\r\n50002;منى;35,5;8;43,5\r\n';
    final s = gcReadSheet(csvBytes(src, bom: true), fileName: 'g.csv');
    expect(s.format, GcSheetFormat.csv);
    expect(s.csvStyle!.delimiter, ';');
    expect(s.csvStyle!.bom, isTrue);
    expect(s.csvStyle!.lineEnding, '\r\n');
    expect(s.rows[0][1], 'علي; محمد');
    final m = gcGuessColumns(s);
    expect((m.code, m.written, m.coursework, m.total), (0, 2, 3, 4));
    expect(gcParseMark(s.rows[1][2]), 35.5);
    final out = gcWriteSheet(s, [GcSheetEdit(row: 0, values: {2: 41, 4: 51})], m);
    expect(out.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
    final text = utf8.decode(out.sublist(3));
    expect(text, 'رقم الجلوس;الاسم;التحريري;أعمال السنة;المجموع\r\n50001;"علي; محمد";41;10;51\r\n50002;منى;35,5;8;43,5\r\n');
    final t = gcReadSheet(out);
    expect(t.rows[0][2], '41');
    expect(t.rows[1], s.rows[1]);
  });

  test('csv: comma, no BOM, LF, no trailing newline, new row', () {
    final s = gcReadSheet(csvBytes('code,total,written,cw\n6001,50,40,10\n6002,45,35,10'));
    expect(s.csvStyle!.bom, isFalse);
    expect(s.csvStyle!.endsWithNewline, isFalse);
    final m = gcGuessColumns(s);
    expect((m.code, m.total, m.written, m.coursework), (0, 1, 2, 3));
    final out = gcWriteSheet(s, [GcSheetEdit(values: {0: '6003', 1: 30, 2: 20, 3: 10})], m);
    expect(utf8.decode(out), 'code,total,written,cw\n6001,50,40,10\n6002,45,35,10\n6003,30,20,10');
  });

  test('csv: Windows-1256 fallback round trips Arabic text', () {
    final line1 = 'رقم الجلوس,الاسم,التحريري\n';
    // encode by hand: ر ق م = D1 DE E3, space, ا ل ج ل و س = C7 E1 CC E1 E6 D3 ...
    final bytes = <int>[
      0xD1, 0xDE, 0xE3, 0x20, 0xC7, 0xE1, 0xCC, 0xE1, 0xE6, 0xD3, 0x2C,
      0xC7, 0xE1, 0xC7, 0xD3, 0xE3, 0x2C,
      0xC7, 0xE1, 0xCA, 0xCD, 0xD1, 0xED, 0xD1, 0xED, 0x0A,
      ...utf8.encode('7001,x,30\n7002,y,31\n'),
    ];
    expect(line1.isNotEmpty, isTrue);
    final s = gcReadSheet(Uint8List.fromList(bytes));
    expect(s.csvStyle!.cp1256, isTrue);
    expect(s.headers, ['رقم الجلوس', 'الاسم', 'التحريري']);
    final m = gcGuessColumns(s);
    expect((m.code, m.written), (0, 2));
    final out = gcWriteSheet(s, [GcSheetEdit(row: 0, values: {2: 33})], m);
    expect(out.sublist(0, 11), bytes.sublist(0, 11));
    expect(gcReadSheet(out).rows[0][2], '33');
  });

  test('Arabic-Indic digits, decimals and Excel codes', () {
    final s = gcReadSheet(mkXlsx([
      ['رقم الجلوس', 'التحريري', 'أعمال السنة', 'المجموع'],
      ['١٢٣٤٥', '٧٫٥', '7.5', '١٥'],
      ['12346.0', '٣٠', 10, 40],
    ]));
    final idx = gcCodeIndex(s, 0);
    expect(idx.keys, containsAll(['12345', '12346']));
    expect(gcParseMark(s.rows[0][1]), 7.5);
    expect(gcParseMark(s.rows[0][2]), 7.5);
    expect(gcParseMark(s.rows[0][3]), 15);
    expect(gcMatchCode('12345', idx.keys).match, GcCodeMatch.exact);
    expect(gcMatchCode('٩٩٩٩٩', idx.keys).match, GcCodeMatch.notFound);
  });

  test('duplicate codes are reported; the index keeps the first', () {
    final s = gcReadSheet(mkXlsx([
      ['كود', 'التحريري'],
      [80001, 10],
      [80002, 20],
      ['80001', 30],
    ]));
    expect(gcCodeIndex(s, 0)['80001'], 0);
    expect(gcDuplicateCodes(s, 0), {'80001': [0, 2]});
  });

  test('errors: not a sheet, empty, no header', () {
    GcSheetError? err(Uint8List b, {String? n}) {
      try {
        gcReadSheet(b, fileName: n);
      } on GcSheetError catch (e) {
        return e;
      }
      return null;
    }

    expect(err(Uint8List(0))!.code, 'empty');
    expect(err(Uint8List.fromList([0x50, 0x4B, 1, 2, 3, 4]))!.code, 'not_a_sheet');
    expect(err(Uint8List.fromList([1, 0, 2, 0]))!.code, 'not_a_sheet');
    expect(err(csvBytes('\n\n'))!.code, 'empty');
    expect(err(csvBytes('12345\n67890\n'))!.code, 'no_header');
  });

  test('report and entry workbooks open with the reader', () {
    final r = gcReportXlsx(
      changes: [
        const GcReportChange(code: '10001', field: 'written', oldValue: 40, newValue: 41, by: 'Sara', at: '2026-12-13 10:00', reason: 'cover'),
        const GcReportChange(code: '10002', field: 'total', oldValue: null, newValue: 43.5),
      ],
      coverErrors: [const GcCoverErrorAlias(code: '10003', problem: 'sum', computed: 25, written: 26)],
      neverScanned: ['10004', '10005'],
      arabic: true,
      extraHeaders: ['الاسم'],
      extraByCode: {'10004': ['هدى']},
    );
    final arc = ZipDecoder().decodeBytes(r);
    expect(arc.files.where((f) => f.name.startsWith('xl/worksheets/')).length, 3);
    final wb = utf8.decode(arc.findFile('xl/workbook.xml')!.content as List<int>);
    expect(wb, contains('التغييرات'));
    expect(utf8.decode(arc.findFile('xl/worksheets/sheet1.xml')!.content as List<int>), contains('rightToLeft="1"'));
    final s = gcReadSheet(r); // the first sheet: Changes
    expect(s.headers.first, 'رقم الجلوس');
    expect(s.rows[0].sublist(0, 4), [10001, 'written', 40, 41]);
    final en = gcReportXlsx(changes: const [], coverErrors: const [], neverScanned: const [], arabic: false);
    expect(utf8.decode(ZipDecoder().decodeBytes(en).findFile('xl/workbook.xml')!.content as List<int>), contains('Not scanned'));

    final e = gcEntryXlsx([
      const GcEntryRow(code: '10001', written: 40, coursework: 10, total: 50, status: 'ok'),
      const GcEntryRow(code: '10002', written: 35.5, coursework: 8, total: 43.5, status: 'check'),
    ], arabic: true);
    final es = gcReadSheet(e);
    expect(es.headers, ['رقم الجلوس', 'التحريري', 'أعمال السنة', 'المجموع', 'الحالة']);
    expect(es.rows[1], [10002, 35.5, 8, 43.5, 'check']);
    final m = gcGuessColumns(es);
    expect((m.code, m.written, m.coursework, m.total), (0, 1, 2, 3));
  });
}

typedef GcCoverErrorAlias = GcReportCoverError;

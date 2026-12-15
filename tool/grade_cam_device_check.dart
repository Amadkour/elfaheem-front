// ignore_for_file: avoid_print, unused_element
// Throwaway on-device check of the Grade Cam reader (not shipped): decode -> register+crop -> ONNX -> gcDecide on JPEGs in
// <app documents>/gc/img (+ truth/*.json, cands.json). Prints one line per cover and a summary.
//   flutter run -d emulator-5554 --profile -t tool/grade_cam_device_check.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_frames.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_reader.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_rules.dart';
import 'package:onnxruntime/onnxruntime.dart';
import 'package:path_provider/path_provider.dart';

GcCell? _cellOf(String key) => switch (key) {
      'written' => const GcCell(GcField.written),
      'coursework' => const GcCell(GcField.coursework),
      'practical' => const GcCell(GcField.practical),
      'totalTable' => const GcCell(GcField.totalTable),
      'totalBox' => const GcCell(GcField.totalBox),
      _ when key.startsWith('q') => GcCell(GcField.question, int.parse(key.substring(1)) - 1),
      _ => null,
    };

num? _truthValue(Map t, GcCell c) {
  Object? v;
  switch (c.field) {
    case GcField.question:
      final q = t['questions'] as List;
      v = c.index < q.length ? (q[c.index] as Map)['value'] : null;
    case GcField.written:
      v = (t['written'] as Map?)?['value'];
    case GcField.coursework:
      v = (t['coursework'] as Map?)?['value'];
    case GcField.practical:
      v = (t['practical'] as Map?)?['value'];
    case GcField.totalTable:
      v = (t['total_table'] as Map?)?['value'];
    case GcField.totalBox:
      v = (t['total_box'] as Map?)?['value'];
  }
  return v as num?;
}

bool _same(num? a, num? b) => a == null || b == null ? a == b : gcUnits(a) == gcUnits(b);

GcSetup _setupOf(Map t) {
  final pm = t['practical_max'] as num?;
  return GcSetup(
    questions: (t['n_questions'] as num).toInt(),
    questionMax: [t['q_max'] as num],
    courseworkMax: (t['coursework_max'] as num?) ?? 0,
    practical: pm != null && pm > 0,
    practicalMax: pm ?? 0,
    halfMarks: t['has_half_marks'] == true,
  );
}

double _pct(List<int> v, double p) {
  if (v.isEmpty) return 0;
  final s = [...v]..sort();
  return s[((s.length - 1) * p).round()].toDouble();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox());
  try {
    await _run();
  } catch (e, st) {
    print('GCCHECK FATAL $e\n$st');
  }
  print('GCCHECK DONE');
}

Future<void> _run() async {
  final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/gc');
  final imgs = Directory('${dir.path}/img').listSync().whereType<File>().where((f) => f.path.endsWith('.jpg')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final candsFile = File('${dir.path}/cands.json');
  final cands = candsFile.existsSync() ? jsonDecode(candsFile.readAsStringSync()) as Map : const {};
  print('GCCHECK ${imgs.length} covers in ${dir.path}');

  try {
    OrtEnv.instance.init();
    print('GCCHECK ort env ok, providers ${OrtEnv.instance.availableProviders()}');
  } catch (e, st) {
    print('GCCHECK ort env FAILED $e\n$st');
  }
  final reader = createGcCellReader();
  final loadClock = Stopwatch()..start();
  await reader.load();
  loadClock.stop();
  print('GCCHECK load ${loadClock.elapsedMilliseconds} ms');

  const vision = GcRealVision();
  final tDec = <int>[], tReg = <int>[], tInf = <int>[], tDec2 = <int>[];
  final outcomes = <String, int>{};
  int cells = 0, top1 = 0, cellsPy = 0, agreePy = 0, pyTop1 = 0, notRead = 0, readFail = 0, autoWrong = 0, autoN = 0;
  for (final f in imgs) {
    final id = f.uri.pathSegments.last.replaceAll('.jpg', '');
    final truth = jsonDecode(File('${dir.path}/truth/$id.json').readAsStringSync()) as Map;
    final setup = _setupOf(truth);
    final bytes = await f.readAsBytes();
    final sw = Stopwatch()..start();
    final rgba = await gcDecodeRgba(bytes, maxSide: kGcFullMaxSide);
    final dec = sw.elapsedMilliseconds;
    if (rgba == null) {
      print('GCCHECK $id decode-failed');
      notRead++;
      continue;
    }
    sw..reset()..start();
    final v = await vision.process(gcRgbaToGray(rgba.width, rgba.height, rgba.rgba)); // the grey step runs on the vision isolate in the app
    final reg = sw.elapsedMilliseconds;
    final crops = v.crops;
    if (crops == null) {
      print('GCCHECK $id not-registered ${v.failure}');
      notRead++;
      continue;
    }
    sw..reset()..start();
    final r = await reader.read(crops, setup);
    final inf = sw.elapsedMilliseconds;
    sw..reset()..start();
    final d = gcDecide(setup, r.cells);
    final dc = sw.elapsedMilliseconds;
    tDec.add(dec);
    tReg.add(reg);
    tInf.add(inf);
    tDec2.add(dc);
    outcomes[d.outcome.name] = (outcomes[d.outcome.name] ?? 0) + 1;
    if (r.cells.isEmpty) readFail++;
    final py = cands[id] as Map?;
    var c1 = 0, n = 0, ag = 0, np = 0;
    var wrong = false;
    for (final c in gcCells(setup)) {
      n++;
      final top = r.cells[c] == null ? null : gcMergeRead(r.cells[c]!).top;
      final tv = _truthValue(truth, c);
      if (top != null && _same(top.value, tv)) c1++;
      if (d.outcome == GcOutcome.clean && !_same(d.values!.valueOf(c), tv)) wrong = true;
      if (py != null) {
        String key = c.field == GcField.question ? 'q${c.index + 1}' : c.field.name;
        final pl = py[key] as List?;
        if (pl != null && pl.isNotEmpty && top != null) {
          np++;
          final pv = (pl.first as List)[0] as num?;
          if (_same(top.value, pv)) ag++;
          if (_same(pv, tv)) pyTop1++;
        }
      }
    }
    cells += n;
    top1 += c1;
    cellsPy += np;
    agreePy += ag;
    if (d.outcome == GcOutcome.clean) {
      autoN++;
      if (wrong) autoWrong++;
    }
    print('GCCHECK $id dec=$dec reg=$reg inf=$inf decide=$dc ${d.outcome.name} top1=$c1/$n py-agree=$ag/$np');
  }
  String row(String n, List<int> v) => 'GCCHECK ${n.padRight(10)} median=${_pct(v, .5).toInt()} p90=${_pct(v, .9).toInt()} ms';
  print(row('decode', tDec));
  print(row('reg+crop', tReg));
  print(row('inference', tInf));
  print(row('decide', tDec2));
  print('GCCHECK outcomes $outcomes notRead=$notRead readerEmpty=$readFail');
  print('GCCHECK truth top-1 $top1/$cells; python-agree $agreePy/$cellsPy (python top-1 vs truth on those: $pyTop1); clean covers $autoN wrong-clean $autoWrong');
  reader.dispose();
}

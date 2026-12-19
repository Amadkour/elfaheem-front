// The paper exam's roster (T13, الطلاب tab) and the now card's words, pure.
//
//   paperRosterRows(plan, board)   one row per printed copy: the student, the seat number printed on it (the identifier
//                                   whose label says «جلوس» / seat; null = «حدّد رقمًا»), the version, scanned or not
//                                   (the student has an attempt on the board)
//   PaperRosterCounts.of(rows)     named papers · scanned · without a seat number
//   paperNowSpec(facts, now:)      which of the three sub-states the now card is in and its sentence
//
// The roster comes from the print plan (`POST …/print-plan`, the same call the delivery page makes) merged with the
// board; an exam with no named copies falls back to the board's rows.
library;

import 'package:flutter_education_app/features/exams/exam_versions.dart' show PrintPlanItem;
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart' show hubShortWhen;
import 'package:flutter_education_app/features/exams/hub/revision/revision_models.dart' show looksLikeSeatNumber;
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart' show BoardRow;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

class PaperRosterRow {
  const PaperRosterRow({required this.name, this.studentId, this.seat, this.version, this.scanned = false, this.attemptId});
  final String name;
  final int? studentId;

  /// The scanned paper, when there is one.
  final int? attemptId;
  final String? seat;
  final String? version;
  final bool scanned;

  bool get needsSeat => seat == null || seat!.trim().isEmpty;
}

class PaperRosterCounts {
  const PaperRosterCounts({this.named = 0, this.scanned = 0, this.noSeat = 0});
  final int named, scanned, noSeat;

  factory PaperRosterCounts.of(List<PaperRosterRow> rows) =>
      PaperRosterCounts(named: rows.length, scanned: rows.where((r) => r.scanned).length, noSeat: rows.where((r) => r.needsSeat).length);
}

String? _seatOf(PrintPlanItem i) {
  for (final p in i.identifiers) {
    if (looksLikeSeatNumber('${p.labelAr} ${p.labelEn}') && p.value.trim().isNotEmpty) return p.value.trim();
  }
  return null;
}

bool _scanned(BoardRow? b) => b != null && (b.attemptId != null || b.handedIn);

List<PaperRosterRow> paperRosterRows(List<PrintPlanItem> plan, List<BoardRow> board) {
  final byStudent = {for (final b in board) if (b.studentId > 0) b.studentId: b};
  final named = [for (final i in plan) if (i.studentId != null && i.studentName.isNotEmpty) i];
  if (named.isEmpty) {
    return [for (final b in board) if (b.name.isNotEmpty) PaperRosterRow(name: b.name, studentId: b.studentId, scanned: _scanned(b), attemptId: b.attemptId)];
  }
  return [
    for (final i in named)
      PaperRosterRow(name: i.studentName, studentId: i.studentId, seat: _seatOf(i), version: i.form, scanned: _scanned(byStudent[i.studentId]), attemptId: byStudent[i.studentId]?.attemptId),
  ];
}

enum PaperNowKind { notPrinted, printedBeforeDate, afterDate }

class PaperNowSpec {
  const PaperNowSpec(this.kind, this.title, this.line);
  final PaperNowKind kind;
  final String title, line;
}

PaperNowSpec paperNowSpec(ExamWsFacts f, {DateTime? now, bool sat = false}) {
  final at = f.exam.startsAt;
  final clock = now ?? DateTime.now().toUtc();
  if (!f.printed && !sat) return PaperNowSpec(PaperNowKind.notPrinted, xw('xw_p7_paper_unprinted_title'), xw('xw_p7_paper_unprinted_line'));
  if (!sat && at != null && clock.isBefore(at)) {
    return PaperNowSpec(PaperNowKind.printedBeforeDate, xw('xw_p7_paper_printed_title'), xwFill('xw_p7_paper_before_date', {'when': hubShortWhen(at, now: now)}));
  }
  return PaperNowSpec(PaperNowKind.afterDate, xw('xw_p7_paper_printed_title'), xw('xw_p7_paper_after_date'));
}

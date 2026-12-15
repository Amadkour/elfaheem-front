// Grade Cam verification (D-2341): what one scanned cover means. Pure Dart, no widget, no camera, no I/O, so every
// case is tested on its own (test/exams/grade_cam_rules_test.dart).
//
// The reader gives each cell a short list of candidate readings with calibrated probabilities. Nothing here trusts
// one cell on its own: the cover's own arithmetic (ΣQ = written, written + coursework (+ practical) = total, table
// total = big box total, every value within its maximum) is the independent check. A cover is accepted without a
// person only when the best reading of EVERY cell is the one that satisfies the arithmetic, every cell is confident,
// and no other plausible reading satisfies it too (the joint margin). Anything less goes to a person, never a guess.
//
// Marks are held as half-units (7.5 → 15) so sums are exact integers.
library;

import 'dart:math' as math;

/// The session's setup: what the covers of this subject hold.
class GcSetup {
  const GcSetup({
    required this.questions,
    required this.questionMax,
    required this.courseworkMax,
    this.practical = false,
    this.practicalMax = 0,
    this.halfMarks = false,
    this.subject = '',
  });

  final String subject;

  /// Number of question rows used (1..10).
  final int questions;

  /// Max per question: one value for all, or one per question (length == [questions]).
  final List<num> questionMax;
  final num courseworkMax;
  final bool practical;
  final num practicalMax;
  final bool halfMarks;

  num maxOfQuestion(int i) => questionMax.length == 1 ? questionMax.first : questionMax[i];

  num get writtenMax {
    var s = 0.0;
    for (var i = 0; i < questions; i++) {
      s += maxOfQuestion(i);
    }
    return s;
  }

  num get totalMax => writtenMax + courseworkMax + (practical ? practicalMax : 0);

  /// Null when valid, otherwise the reason (English key; the screen words it).
  String? get problem {
    if (questions < 1 || questions > 10) return 'questions_range';
    if (questionMax.isEmpty || (questionMax.length != 1 && questionMax.length != questions)) return 'question_max_count';
    if (questionMax.any((m) => m <= 0)) return 'question_max_positive';
    if (courseworkMax < 0 || (practical && practicalMax <= 0)) return 'max_positive';
    return null;
  }

  Map<String, dynamic> toJson() => {
        'subject': subject,
        'questions': questions,
        'question_max': questionMax,
        'coursework_max': courseworkMax,
        'practical': practical,
        'practical_max': practicalMax,
        'half_marks': halfMarks,
      };

  static GcSetup fromJson(Map<String, dynamic> j) => GcSetup(
        subject: (j['subject'] ?? '') as String,
        questions: (j['questions'] as num).toInt(),
        questionMax: [for (final v in (j['question_max'] as List)) v as num],
        courseworkMax: j['coursework_max'] as num,
        practical: j['practical'] == true,
        practicalMax: (j['practical_max'] ?? 0) as num,
        halfMarks: j['half_marks'] == true,
      );
}

/// The cells of a cover, in a fixed order.
enum GcField { question, written, coursework, practical, totalTable, totalBox }

/// One cell's address: the field, and the question index for [GcField.question].
class GcCell {
  const GcCell(this.field, [this.index = 0]);
  final GcField field;
  final int index;

  String get key => field == GcField.question ? 'q${index + 1}' : field.name;

  @override
  bool operator ==(Object other) => other is GcCell && other.field == field && other.index == index;

  @override
  int get hashCode => Object.hash(field, index);

  @override
  String toString() => key;
}

/// A candidate reading of one cell. [value] null = the cell is empty.
class GcCand {
  const GcCand(this.value, this.p);
  final num? value;
  final double p;
}

/// The reader's answer for one cell: candidates sorted by probability (best first), at most a few.
/// An empty list = unreadable (nothing could be read at all).
class GcCellRead {
  const GcCellRead(this.cands);
  final List<GcCand> cands;

  GcCand? get top => cands.isEmpty ? null : cands.first;

  static GcCellRead sure(num? v) => GcCellRead([GcCand(v, 1)]);
}

/// The seat number: one candidate list per digit (0-9), best first.
class GcSeatRead {
  const GcSeatRead(this.digits);
  final List<List<GcCand>> digits;

  String get text => digits.map((d) => d.isEmpty || d.first.value == null ? '?' : '${d.first.value!.toInt()}').join();

  double get minP => digits.isEmpty ? 0 : digits.map((d) => d.isEmpty ? 0.0 : d.first.p).reduce(math.min);
}

/// Thresholds (tuned on the bench, D-2340; the defaults are the conservative starting point).
class GcThresholds {
  const GcThresholds({
    this.cellMin = 0.90,
    this.jointMargin = 3.0,
    this.seatMin = 0.97,
    this.pitfallRunnerUp = 0.05,
    this.plausibleMin = 0.05,
    this.seatNeighbourMin = 0.995,
    this.beam = 64,
  });

  /// Every cell's best reading must be at least this sure.
  final double cellMin;

  /// ln(best consistent / second consistent) must be at least this (3.0 ≈ 20×).
  final double jointMargin;

  /// Every seat digit at least this sure (entry mode; review mode can also accept by an exact sheet match).
  final double seatMin;

  /// A known look-alike runner-up at or above this share of the cell is a pitfall (see [gcPitfallPairs]).
  final double pitfallRunnerUp;

  /// A candidate at or above this share of its cell is plausible: a second reading made only of plausible candidates
  /// that also adds up sends the cover to a person whatever the margin.
  final double plausibleMin;

  /// Review mode: a seat digit where the reading differs from another sheet code must be at least this sure.
  final double seatNeighbourMin;

  /// Assignments kept per partial sum while decoding the questions.
  final int beam;
}

/// Known look-alikes in handwritten Western / Arabic-Indic digits, by VALUE (the reader folds the two scripts):
/// ٠ (dot) vs 5 written as a loop vs 0, ٢/٣, ٦ vs 7, ١ vs 1 vs 7, 1/7, 3/8, 4/9.
const gcPitfallPairs = <(int, int)>[(0, 5), (2, 3), (6, 7), (1, 7), (3, 8), (4, 9), (1, 9)];

bool gcIsPitfall(num a, num b) {
  // Multi-digit values: a pitfall when they differ in exactly one digit and that digit pair is a pitfall.
  final sa = _fmt(a), sb = _fmt(b);
  if (sa.length != sb.length) return false;
  var diff = -1;
  for (var i = 0; i < sa.length; i++) {
    if (sa[i] != sb[i]) {
      if (diff >= 0) return false;
      diff = i;
    }
  }
  if (diff < 0) return false;
  final x = int.tryParse(sa[diff]), y = int.tryParse(sb[diff]);
  if (x == null || y == null) return false;
  return gcPitfallPairs.any((pr) => (pr.$1 == x && pr.$2 == y) || (pr.$1 == y && pr.$2 == x));
}

String _fmt(num v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

/// Half-units: 7.5 → 15. Null for a value that is not on the half grid.
int? gcUnits(num v) {
  final u = v * 2;
  final r = u.round();
  return (u - r).abs() < 1e-6 ? r : null;
}

num gcFromUnits(int u) => u.isEven ? u ~/ 2 : u / 2;

/// The outcome of one cover.
enum GcOutcome {
  /// Accepted: play "نيو".
  clean,

  /// A cell or the seat number needs a person (cropped image + candidates).
  needsLook,

  /// The readings are confident but the cover's own arithmetic does not add up: misread, or a real error on the cover.
  arithError,
}

/// Which check failed on a cover read as written.
enum GcCheck { sumQuestions, total, boxTotal, overMax }

class GcArithIssue {
  const GcArithIssue(this.check, {required this.computed, required this.written});
  final GcCheck check;
  final num computed, written;
}

/// The values of one cover (half marks allowed), as decided or as typed by a person.
class GcValues {
  const GcValues({
    required this.questions,
    required this.written,
    required this.coursework,
    this.practical,
    required this.totalTable,
    this.totalBox,
  });

  /// null entries = empty cells (counted as 0).
  final List<num?> questions;
  final num? written, coursework, practical, totalTable, totalBox;

  num? valueOf(GcCell c) => switch (c.field) {
        GcField.question => c.index < questions.length ? questions[c.index] : null,
        GcField.written => written,
        GcField.coursework => coursework,
        GcField.practical => practical,
        GcField.totalTable => totalTable,
        GcField.totalBox => totalBox,
      };

  GcValues withCell(GcCell c, num? v) {
    final q = [...questions];
    if (c.field == GcField.question) q[c.index] = v;
    return GcValues(
      questions: q,
      written: c.field == GcField.written ? v : written,
      coursework: c.field == GcField.coursework ? v : coursework,
      practical: c.field == GcField.practical ? v : practical,
      totalTable: c.field == GcField.totalTable ? v : totalTable,
      totalBox: c.field == GcField.totalBox ? v : totalBox,
    );
  }

  /// The grand total to record: the table total.
  num? get total => totalTable;

  Map<String, dynamic> toJson() => {
        'questions': questions,
        'written': written,
        'coursework': coursework,
        'practical': practical,
        'total_table': totalTable,
        'total_box': totalBox,
      };

  static GcValues fromJson(Map<String, dynamic> j) => GcValues(
        questions: [for (final v in (j['questions'] as List)) v as num?],
        written: j['written'] as num?,
        coursework: j['coursework'] as num?,
        practical: j['practical'] as num?,
        totalTable: j['total_table'] as num?,
        totalBox: j['total_box'] as num?,
      );
}

/// The cells a cover of [s] has, in order.
List<GcCell> gcCells(GcSetup s) => [
      for (var i = 0; i < s.questions; i++) GcCell(GcField.question, i),
      const GcCell(GcField.written),
      const GcCell(GcField.coursework),
      if (s.practical) const GcCell(GcField.practical),
      const GcCell(GcField.totalTable),
      const GcCell(GcField.totalBox),
    ];

num _maxOf(GcSetup s, GcCell c) => switch (c.field) {
      GcField.question => s.maxOfQuestion(c.index),
      GcField.written => s.writtenMax,
      GcField.coursework => s.courseworkMax,
      GcField.practical => s.practicalMax,
      GcField.totalTable || GcField.totalBox => s.totalMax,
    };

/// Whether [v] is a possible value of cell [c] (empty handled by the caller).
bool gcPossible(GcSetup s, GcCell c, num v) {
  if (v < 0 || v > _maxOf(s, c) + 1e-9) return false;
  final u = gcUnits(v);
  if (u == null) return false;
  if (!s.halfMarks && u.isOdd) return false;
  return true;
}

/// Every arithmetic problem of [v] under [s] (empty list = it adds up). Empty questions count as 0; an empty big box
/// is not checked; an empty written / total is a problem of its own (overMax with written = -1 is never produced).
List<GcArithIssue> gcCheckValues(GcSetup s, GcValues v) {
  final issues = <GcArithIssue>[];
  for (final c in gcCells(s)) {
    final x = v.valueOf(c);
    if (x != null && !gcPossible(s, c, x)) issues.add(GcArithIssue(GcCheck.overMax, computed: _maxOf(s, c), written: x));
  }
  var sumU = 0;
  for (var i = 0; i < s.questions; i++) {
    sumU += gcUnits(v.questions.length > i ? (v.questions[i] ?? 0) : 0) ?? 0;
  }
  final w = v.written;
  if (w == null || gcUnits(w) != sumU) {
    issues.add(GcArithIssue(GcCheck.sumQuestions, computed: gcFromUnits(sumU), written: w ?? -1));
  }
  if (w != null) {
    final tU = (gcUnits(w) ?? 0) + (gcUnits(v.coursework ?? 0) ?? 0) + (s.practical ? (gcUnits(v.practical ?? 0) ?? 0) : 0);
    if (v.totalTable == null || gcUnits(v.totalTable!) != tU) {
      issues.add(GcArithIssue(GcCheck.total, computed: gcFromUnits(tU), written: v.totalTable ?? -1));
    }
  }
  if (v.totalBox != null && v.totalTable != null && gcUnits(v.totalBox!) != gcUnits(v.totalTable!)) {
    issues.add(GcArithIssue(GcCheck.boxTotal, computed: v.totalTable!, written: v.totalBox!));
  }
  return issues;
}

/// Why a cell needs a person.
enum GcLookReason { unreadable, lowConfidence, pitfall, ambiguous, impossible, emptyRequired }

class GcLook {
  const GcLook(this.cell, this.reason, this.cands);
  final GcCell cell;
  final GcLookReason reason;
  final List<GcCand> cands;
}

/// The decision for one cover.
class GcDecision {
  const GcDecision({
    required this.outcome,
    required this.values,
    required this.topValues,
    this.looks = const [],
    this.issues = const [],
    this.margin,
    this.seatAccepted = false,
  });

  final GcOutcome outcome;

  /// The best consistent reading (accepted when [outcome] is clean); null when no reading adds up.
  final GcValues? values;

  /// Every cell's top-1 reading (what a person sees first when no consistent reading exists).
  final GcValues topValues;
  final List<GcLook> looks;

  /// For [GcOutcome.arithError]: the checks the top-1 reading fails.
  final List<GcArithIssue> issues;

  /// ln(best / second) among consistent readings; null when there is no second (infinitely clear) or no first.
  final double? margin;
  final bool seatAccepted;
}

/// The same value twice in one cell (two shapes read as one value) is one candidate: the probabilities add up, and
/// the list is sorted again, best first.
GcCellRead gcMergeRead(GcCellRead r) {
  final merged = <GcCand>[];
  for (final k in r.cands) {
    final at = merged.indexWhere((m) => m.value == k.value || (m.value != null && k.value != null && gcUnits(m.value!) != null && gcUnits(m.value!) == gcUnits(k.value!)));
    if (at < 0) {
      merged.add(k);
    } else {
      merged[at] = GcCand(merged[at].value, merged[at].p + k.p);
    }
  }
  merged.sort((a, b) => b.p.compareTo(a.p));
  return GcCellRead(merged);
}

/// Whether a reading other than [best] adds up using only candidates at or above [minP] in every cell. Exact (no
/// beam): per partial sum of the questions it keeps only two flags, "reachable with best's questions" and "reachable
/// with other questions".
bool _plausibleAlternative(GcSetup s, Map<GcCell, List<GcCand>> cand, GcValues best, double minP) {
  int u(num? v) => gcUnits(v ?? 0) ?? 0;
  bool same(num? a, num? b) => a == null || b == null ? a == b : gcUnits(a) == gcUnits(b);
  List<GcCand> ok(GcCell c) => cand[c]!.where((k) => k.p >= minP).toList();

  // sum -> (sameAsBest, different)
  var reach = <int, (bool, bool)>{0: (true, false)};
  for (var i = 0; i < s.questions; i++) {
    final cell = GcCell(GcField.question, i);
    final next = <int, (bool, bool)>{};
    for (final e in reach.entries) {
      for (final k in ok(cell)) {
        final ns = e.key + u(k.value);
        final isBest = same(k.value, best.questions[i]);
        final prev = next[ns] ?? (false, false);
        next[ns] = (prev.$1 || (e.value.$1 && isBest), prev.$2 || e.value.$2 || (e.value.$1 && !isBest));
      }
    }
    reach = next;
  }
  final pK = s.practical ? ok(const GcCell(GcField.practical)) : const [GcCand(0, 1)];
  for (final w in ok(const GcCell(GcField.written))) {
    final r = reach[u(w.value)];
    if (r == null) continue;
    for (final c in ok(const GcCell(GcField.coursework))) {
      for (final p in pK) {
        final tU = u(w.value) + u(c.value) + u(p.value);
        for (final t in ok(const GcCell(GcField.totalTable))) {
          if (u(t.value) != tU || t.value == null) continue;
          for (final b in ok(const GcCell(GcField.totalBox))) {
            if (b.value != null && u(b.value) != tU) continue;
            final restSame = same(w.value, best.written) &&
                same(c.value, best.coursework) &&
                (!s.practical || same(p.value, best.practical)) &&
                same(t.value, best.totalTable) &&
                same(b.value, best.totalBox);
            if (r.$2 || (r.$1 && !restSame)) return true;
          }
        }
      }
    }
  }
  return false;
}

class _Assign {
  _Assign(this.score, this.picks);
  final double score; // sum of ln p
  final List<int> picks; // candidate index per question
}

/// Decide one cover. [cells] holds a read for every cell of [gcCells(s)] (missing = unreadable).
/// [seat] is decided apart ([gcSeatAccepted] / the sheet match); pass [seatOk] = whether it is accepted.
GcDecision gcDecide(GcSetup s, Map<GcCell, GcCellRead> reads, {bool seatOk = true, GcThresholds th = const GcThresholds()}) {
  final order = gcCells(s);
  final cells = {for (final e in reads.entries) e.key: gcMergeRead(e.value)};

  // Candidates per cell after removing impossible values; empty-cell rules: an empty question = 0, an empty big box is
  // allowed (not checked), an empty written / coursework / practical / table total is not a valid reading.
  final cand = <GcCell, List<GcCand>>{};
  final looks = <GcLook>[];
  for (final c in order) {
    final r = cells[c];
    final raw = r?.cands ?? const <GcCand>[];
    final kept = <GcCand>[];
    for (final k in raw) {
      if (k.value == null) {
        final emptyOk = c.field == GcField.question || c.field == GcField.totalBox || (c.field == GcField.coursework && s.courseworkMax == 0);
        if (emptyOk) kept.add(k);
      } else if (gcPossible(s, c, k.value!)) {
        kept.add(k);
      }
    }
    cand[c] = kept;
    if (raw.isEmpty) {
      looks.add(GcLook(c, GcLookReason.unreadable, raw));
    } else if (kept.isEmpty) {
      looks.add(GcLook(c, raw.first.value == null ? GcLookReason.emptyRequired : GcLookReason.impossible, raw));
    }
  }

  num? topOf(GcCell c) => cells[c]?.top?.value;
  final topValues = GcValues(
    questions: [for (var i = 0; i < s.questions; i++) topOf(GcCell(GcField.question, i))],
    written: topOf(const GcCell(GcField.written)),
    coursework: topOf(const GcCell(GcField.coursework)),
    practical: s.practical ? topOf(const GcCell(GcField.practical)) : null,
    totalTable: topOf(const GcCell(GcField.totalTable)),
    totalBox: topOf(const GcCell(GcField.totalBox)),
  );

  double lp(GcCand k) => math.log(math.max(k.p, 1e-12));
  int unitsOf(GcCand k) => gcUnits(k.value ?? 0) ?? 0;

  // 1. The questions: beam DP, map partial sum (half-units) -> best few assignments.
  var bySum = <int, List<_Assign>>{0: [_Assign(0, const [])]};
  var pruned = false;
  for (var i = 0; i < s.questions; i++) {
    final ks = cand[GcCell(GcField.question, i)]!;
    final next = <int, List<_Assign>>{};
    bySum.forEach((sum, list) {
      for (final a in list) {
        for (var j = 0; j < ks.length; j++) {
          final ns = sum + unitsOf(ks[j]);
          (next[ns] ??= []).add(_Assign(a.score + lp(ks[j]), [...a.picks, j]));
        }
      }
    });
    for (final l in next.values) {
      l.sort((a, b) => b.score.compareTo(a.score));
      if (l.length > 2) l.removeRange(2, l.length); // the best two per sum is enough for best + second overall
    }
    // keep the [beam] best sums by their best assignment, so the map stays small
    if (next.length > th.beam) {
      pruned = true;
      final keys = next.keys.toList()..sort((a, b) => next[b]!.first.score.compareTo(next[a]!.first.score));
      for (final k in keys.skip(th.beam)) {
        next.remove(k);
      }
    }
    bySum = next;
  }

  // 2. The other cells: enumerate (each has a few candidates) and look the written value up in the sums.
  final wK = cand[const GcCell(GcField.written)]!;
  final cK = cand[const GcCell(GcField.coursework)]!;
  final pK = s.practical ? cand[const GcCell(GcField.practical)]! : const [GcCand(0, 1)];
  final tK = cand[const GcCell(GcField.totalTable)]!;
  final bK = cand[const GcCell(GcField.totalBox)]!;

  double? best, second;
  GcValues? bestValues;
  for (final w in wK) {
    final wl = bySum[unitsOf(w)];
    if (wl == null) continue;
    for (final c in cK) {
      for (final p in pK) {
        final tU = unitsOf(w) + unitsOf(c) + unitsOf(p);
        for (final t in tK) {
          if (unitsOf(t) != tU) continue;
          for (final b in bK) {
            if (b.value != null && unitsOf(b) != tU) continue;
            final rest = lp(w) + lp(c) + (s.practical ? lp(p) : 0) + lp(t) + lp(b);
            for (final a in wl) {
              final score = a.score + rest;
              if (best == null || score > best) {
                second = best;
                best = score;
                bestValues = GcValues(
                  questions: [
                    for (var i = 0; i < s.questions; i++) cand[GcCell(GcField.question, i)]![a.picks[i]].value,
                  ],
                  written: w.value,
                  coursework: c.value,
                  practical: s.practical ? p.value : null,
                  totalTable: t.value,
                  totalBox: b.value,
                );
              } else if (second == null || score > second) {
                second = score;
              }
            }
          }
        }
      }
    }
  }

  final margin = best == null || second == null ? null : best - second;

  if (bestValues == null) {
    // Nothing adds up. If every cell was read confidently, the cover itself is probably wrong.
    // (After beam pruning a consistent reading may exist unseen: then a person looks, the cover is not blamed.)
    final confident = !pruned && looks.isEmpty && order.every((c) => (cells[c]?.top?.p ?? 0) >= th.cellMin);
    if (confident) {
      return GcDecision(
        outcome: GcOutcome.arithError,
        values: null,
        topValues: topValues,
        issues: gcCheckValues(s, topValues),
        seatAccepted: seatOk,
      );
    }
    for (final c in order) {
      final top = cells[c]?.top;
      if (top != null && top.p < th.cellMin && !looks.any((l) => l.cell == c)) {
        looks.add(GcLook(c, GcLookReason.lowConfidence, cells[c]!.cands));
      }
    }
    return GcDecision(outcome: GcOutcome.needsLook, values: null, topValues: topValues, looks: looks, seatAccepted: seatOk);
  }

  // 3. The accept rule.
  for (final c in order) {
    final r = cells[c]!;
    final top = r.top!;
    final chosen = bestValues.valueOf(c);
    if (looks.any((l) => l.cell == c)) continue;
    if (top.value != chosen) {
      looks.add(GcLook(c, GcLookReason.ambiguous, r.cands));
    } else if (top.p < th.cellMin) {
      looks.add(GcLook(c, GcLookReason.lowConfidence, r.cands));
    }
  }
  // Another PLAUSIBLE reading that adds up too (every cell of it at least [GcThresholds.plausibleMin]) is never
  // out-voted by the margin: a writer's look-alike digit misread the same way in a question, the written subtotal and
  // the total (1 read as 7 in all three) keeps the sums right, so the cells' errors are not independent (D-2341 review).
  final plausibleAlt = _plausibleAlternative(s, cand, bestValues, th.plausibleMin);
  if (plausibleAlt) {
    for (final c in order) {
      final r = cells[c]!;
      if (looks.any((l) => l.cell == c)) continue;
      final runs = r.cands.skip(1).where((k) => k.p >= th.plausibleMin).toList();
      if (runs.isEmpty) continue;
      final top = r.top!.value;
      final lookAlike = top != null && runs.any((k) => k.value != null && gcIsPitfall(top, k.value!));
      looks.add(GcLook(c, lookAlike ? GcLookReason.pitfall : GcLookReason.ambiguous, r.cands));
    }
  }
  final marginOk = !plausibleAlt && (margin == null || margin >= th.jointMargin);
  if (!marginOk) {
    // Another reading adds up too: show the cells where the two readings could differ (all uncertain ones).
    for (final c in order) {
      final r = cells[c]!;
      if (r.cands.length > 1 && !looks.any((l) => l.cell == c)) looks.add(GcLook(c, GcLookReason.ambiguous, r.cands));
    }
  }
  final clean = looks.isEmpty && marginOk && seatOk;
  return GcDecision(
    outcome: clean ? GcOutcome.clean : GcOutcome.needsLook,
    values: bestValues,
    topValues: topValues,
    looks: looks,
    margin: margin,
    seatAccepted: seatOk,
  );
}

/// Entry mode: the seat number stands on its own reading.
bool gcSeatAccepted(GcSeatRead seat, {int? expectedLength, GcThresholds th = const GcThresholds()}) {
  if (seat.digits.isEmpty) return false;
  if (expectedLength != null && seat.digits.length != expectedLength) return false;
  for (final d in seat.digits) {
    if (d.isEmpty || d.first.value == null || d.first.p < th.seatMin) return false;
  }
  return true;
}

// ---------------------------------------------------------------- matching a code against a sheet (review mode)

/// Normalises a code: Arabic-Indic and Persian digits to Western, spaces / dashes / a trailing ".0" (Excel) dropped.
String gcNormCode(Object? raw) {
  var s = '${raw ?? ''}'.trim();
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      b.writeCharCode(0x30 + r - 0x0660);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      b.writeCharCode(0x30 + r - 0x06F0);
    } else if (r == 0x066B) {
      b.write('.');
    } else if (r == 0x20 || r == 0x09 || r == 0x2D || r == 0xA0 || r == 0x061C || r == 0xFEFF || (r >= 0x200B && r <= 0x200F) || (r >= 0x202A && r <= 0x202E) || (r >= 0x2066 && r <= 0x2069)) {
      continue;
    } else {
      b.writeCharCode(r);
    }
  }
  s = b.toString();
  if (RegExp(r'^\d+(\.\d+)?[eE]\+?\d+$').hasMatch(s)) {
    // Excel wrote a long code in scientific notation (1.2345E+4): only an exact integer is a code.
    final d = double.tryParse(s);
    if (d != null && d == d.roundToDouble() && d.abs() < 1e15) s = d.toInt().toString();
  }
  if (RegExp(r'^\d+\.0+$').hasMatch(s)) s = s.substring(0, s.indexOf('.'));
  return s;
}

enum GcCodeMatch { exact, notFound }

class GcCodeResult {
  const GcCodeResult(this.match, {this.suggestions = const []});
  final GcCodeMatch match;

  /// Sheet codes one digit away (one changed, one missing or one extra): "هل تقصد …؟".
  final List<String> suggestions;
}

/// Whether [a] and [b] differ by exactly one digit (substitution, insertion or deletion).
bool gcOneDigitApart(String a, String b) {
  if (a == b) return false;
  if (a.length == b.length) {
    var d = 0;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i] && ++d > 1) return false;
    }
    return d == 1;
  }
  if ((a.length - b.length).abs() != 1) return false;
  final (l, s) = a.length > b.length ? (a, b) : (b, a);
  for (var i = 0; i < l.length; i++) {
    if (l.substring(0, i) + l.substring(i + 1) == s) return true;
  }
  return false;
}

/// Match a read code against the sheet's codes (already normalised). Suggestions are sorted with same-length
/// (one digit misread) first, and with look-alike digit pairs first among those.
GcCodeResult gcMatchCode(String code, Iterable<String> sheetCodes) {
  final c = gcNormCode(code);
  final codes = sheetCodes.toSet();
  if (codes.contains(c)) return const GcCodeResult(GcCodeMatch.exact);
  final sug = codes.where((x) => gcOneDigitApart(c, x)).toList();
  int rank(String x) {
    if (x.length != c.length) return 2;
    final n = num.tryParse(x), m = num.tryParse(c);
    return n != null && m != null && gcIsPitfall(n, m) ? 0 : 1;
  }

  sug.sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    return r != 0 ? r : a.compareTo(b);
  });
  return GcCodeResult(GcCodeMatch.notFound, suggestions: sug.take(3).toList());
}

/// Review mode: the seat number, read with uncertainty, against the sheet. Returns the matched code, or null when a
/// person must decide. Accepted only when ALL hold: no digit is unreadable; the reading is an exact sheet code; it has
/// the sheet's usual code length ([expectedLength], default the most common length in the sheet); every digit is at
/// least [GcThresholds.cellMin] sure; no other sheet code is one inserted / dropped digit away; and for every other
/// sheet code one changed digit away, the digit where they differ is at least [GcThresholds.seatNeighbourMin] sure.
/// The seat has no arithmetic to confirm it, so a near neighbour in the sheet is only ruled out by a very sure digit.
String? gcSeatInSheet(GcSeatRead seat, Set<String> sheetCodes, {int? expectedLength, GcThresholds th = const GcThresholds()}) {
  final text = seat.text;
  if (text.contains('?') || !sheetCodes.contains(text)) return null;
  final len = expectedLength ?? gcUsualLength(sheetCodes);
  if (len != null && text.length != len) return null;
  if (seat.minP < th.cellMin) return null;
  for (final other in sheetCodes) {
    if (other == text || !gcOneDigitApart(text, other)) continue;
    if (other.length != text.length) return null;
    for (var i = 0; i < text.length; i++) {
      if (text[i] != other[i] && seat.digits[i].first.p < th.seatNeighbourMin) return null;
    }
  }
  return text;
}

/// The most common code length in a sheet (null for an empty sheet).
int? gcUsualLength(Iterable<String> codes) {
  final n = <int, int>{};
  for (final c in codes) {
    n[c.length] = (n[c.length] ?? 0) + 1;
  }
  if (n.isEmpty) return null;
  return n.entries.reduce((a, b) => b.value > a.value ? b : a).key;
}

// ---------------------------------------------------------------- comparing a cover with the sheet (review mode)

/// The three marks a sheet holds.
enum GcMark { written, coursework, total }

class GcMarkDiff {
  const GcMarkDiff(this.mark, {required this.cover, required this.sheet});
  final GcMark mark;
  final num? cover, sheet;
}

/// Differences between the cover's accepted values and the sheet row. A sheet value that is empty / not a number
/// differs from any cover value. [sheet] holds raw cell text by mark (a missing key = the column is not mapped).
List<GcMarkDiff> gcCompareWithSheet(GcValues v, Map<GcMark, Object?> sheet) {
  final out = <GcMarkDiff>[];
  void cmp(GcMark m, num? cover) {
    if (!sheet.containsKey(m)) return;
    final s = gcParseMark(sheet[m]);
    final cu = cover == null ? null : gcUnits(cover), su = s == null ? null : gcUnits(s);
    final same = cu != null && su != null && cu == su; // off the half grid never counts as equal
    if (!same) out.add(GcMarkDiff(m, cover: cover, sheet: s));
  }

  if (!sheet.keys.any((k) => GcMark.values.contains(k))) {
    // No mark column mapped: nothing can be confirmed, so every mark is reported (the mapping screen prevents this).
    return [for (final m in GcMark.values) GcMarkDiff(m, cover: m == GcMark.written ? v.written : (m == GcMark.coursework ? v.coursework : v.total), sheet: null)];
  }
  cmp(GcMark.written, v.written);
  cmp(GcMark.coursework, v.coursework ?? 0);
  cmp(GcMark.total, v.total);
  return out;
}

/// A mark from a sheet cell: numbers, numeric text in either digit script, "7,5" / "7.5" / "٧٫٥"; null otherwise.
num? gcParseMark(Object? raw) {
  if (raw is num) return raw.isFinite && raw >= 0 ? raw : null;
  final t = '${raw ?? ''}'.trim();
  if (t.startsWith('-') || t.startsWith('\u2212') || t.startsWith('+')) return null;
  final s = gcNormCode(raw).replaceAll(',', '.');
  // A mark is a plain non-negative decimal: no sign, no hex, no NaN / Infinity.
  if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(s)) return null;
  return num.tryParse(s);
}

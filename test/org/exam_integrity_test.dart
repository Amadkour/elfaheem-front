// The integrity signals' pure rules (PROCTOR_PLAN B7): one `tab_switch` per real switch, and the phone's `inactive`
// rule (a system sheet over the app for 3 s is a leave; a shorter one is nothing).
import 'package:flutter_education_app/features/exams/exam_integrity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 15, 10);
  DateTime at(int ms) => t0.add(Duration(milliseconds: ms));

  group('IntegrityDedupe', () {
    test('blur + visibilitychange of one switch count once', () {
      final d = IntegrityDedupe();
      expect(d.accept('tab_switch', at(0)), isTrue);
      expect(d.accept('tab_switch', at(40)), isFalse);
      expect(d.accept('tab_switch', at(1600)), isTrue, reason: 'a later switch is a new one');
    });

    test('kinds outside the list are never held back', () {
      final d = IntegrityDedupe();
      expect(d.accept('copy_paste', at(0)), isTrue);
      expect(d.accept('copy_paste', at(1)), isTrue);
      expect(d.accept('resumed', at(2)), isTrue);
      expect(d.accept('resumed', at(3)), isTrue);
    });

    test('full-screen exits are held back the same way', () {
      final d = IntegrityDedupe();
      expect(d.accept('fullscreen_exit', at(0)), isTrue);
      expect(d.accept('fullscreen_exit', at(1499)), isFalse);
      expect(d.accept('tab_switch', at(1499)), isTrue, reason: 'each kind has its own window');
    });
  });

  group('InactiveWatch', () {
    test('a short inactive (the shade pulled by mistake) is nothing', () {
      final w = InactiveWatch();
      w.inactive(at(0));
      expect(w.due(at(2900)), isFalse);
      expect(w.back(at(2950)), isNull, reason: 'no leave was reported, so no return either');
    });

    test('3 s inactive is one leave, and the return says how long', () {
      final w = InactiveWatch();
      w.inactive(at(0));
      expect(w.due(at(3000)), isTrue);
      expect(w.due(at(4000)), isFalse, reason: 'reported once');
      expect(w.reported, isTrue);
      expect(w.back(at(5200)), const Duration(milliseconds: 5200));
      expect(w.reported, isFalse);
    });

    test('a second inactive while already inactive keeps the first start', () {
      final w = InactiveWatch();
      w.inactive(at(0));
      w.inactive(at(2000));
      expect(w.due(at(3000)), isTrue);
    });

    test('going to the background drops the inactive leave (background is its own)', () {
      final w = InactiveWatch();
      w.inactive(at(0));
      w.reset();
      expect(w.due(at(5000)), isFalse);
      expect(w.back(at(6000)), isNull);
    });

    test('the 3 s timer firing reports the leave once, whatever the wall clock says', () {
      final w = InactiveWatch();
      expect(w.fire(), isFalse, reason: 'not inactive');
      w.inactive(at(0));
      expect(w.fire(), isTrue);
      expect(w.fire(), isFalse);
      expect(w.back(at(4000)), const Duration(seconds: 4));
    });

    test('a new trip after a return starts fresh', () {
      final w = InactiveWatch(limit: const Duration(seconds: 3));
      w.inactive(at(0));
      expect(w.due(at(3000)), isTrue);
      w.back(at(3500));
      w.inactive(at(10000));
      expect(w.due(at(12000)), isFalse);
      expect(w.due(at(13000)), isTrue);
    });
  });
}

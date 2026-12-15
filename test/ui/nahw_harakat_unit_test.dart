// The harakat helper (nahw_harakat.dart) on its own: the eight marks, the pure insert at the cursor with real Arabic
// words, and the row of buttons (48 dp each, named for a screen reader in both languages, the field keeps its focus).
// A case ending IS the answer in grammar, so a mark lost, doubled or put one letter off is a wrong answer for the child.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/nahw/nahw_harakat.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

String _c(int code) => String.fromCharCode(code);

final _fatha = _c(0x064E), _damma = _c(0x064F), _kasra = _c(0x0650), _sukun = _c(0x0652);
final _fathatan = _c(0x064B), _dammatan = _c(0x064C), _kasratan = _c(0x064D), _shadda = _c(0x0651);

TextEditingValue _at(String text, int offset) => TextEditingValue(text: text, selection: TextSelection.collapsed(offset: offset));

void main() {
  setUp(() => AppConfig.lang = 'en');

  group('the eight marks', () {
    test('fatha, damma, kasra, sukun, the three tanween and shadda: each once, each named in both languages', () {
      expect({for (final h in nahwHarakat) h.code}, {0x064E, 0x064F, 0x0650, 0x0652, 0x064B, 0x064C, 0x064D, 0x0651});
      expect(nahwHarakat.length, 8, reason: 'no mark twice');
      for (final h in nahwHarakat) {
        expect(h.ar.trim(), isNotEmpty);
        expect(h.en.trim(), isNotEmpty);
        expect(nahwHasHarakat(_c(h.code)), isTrue, reason: '${h.en} is a haraka the grader compares');
      }
      expect({for (final h in nahwHarakat) h.ar}.length, 8);
      expect({for (final h in nahwHarakat) h.en}.length, 8);
    });

    test('a mark alone is drawn on the dotted circle', () {
      for (final h in nahwHarakat) {
        final g = nahwMarkGlyph(h.code);
        expect(g.runes.toList(), [0x25CC, h.code]);
      }
    });
  });

  group('nahwInsertMark', () {
    test('at the cursor inside a word: the letters around it do not move, the cursor stands after the mark', () {
      // كتب, the cursor after the kaf
      final v = nahwInsertMark(_at('كتب', 1), 0x064E);
      expect(v.text, 'ك$_fathaتب');
      expect(v.selection, const TextSelection.collapsed(offset: 2));
    });

    test('at the end: the case ending of the last letter', () {
      for (final h in nahwHarakat) {
        final v = nahwInsertMark(_at('الطالب', 6), h.code);
        expect(v.text, 'الطالب${_c(h.code)}', reason: h.en);
        expect(v.selection.baseOffset, 7);
        expect(v.selection.isCollapsed, isTrue);
      }
    });

    test('at the very start, and into an empty field', () {
      expect(nahwInsertMark(_at('بيت', 0), 0x0650).text, '$_kasraبيت');
      final v = nahwInsertMark(TextEditingValue.empty, 0x064F);
      expect(v.text, _damma);
      expect(v.selection.baseOffset, 1);
    });

    test('no cursor yet (the field was never tapped): the mark goes to the end', () {
      const v = TextEditingValue(text: 'القلم');
      expect(v.selection.isValid, isFalse);
      final out = nahwInsertMark(v, 0x0650);
      expect(out.text, 'القلم$_kasra');
      expect(out.selection.baseOffset, out.text.length);
    });

    test('a selection is replaced by the mark, forwards or backwards', () {
      // the old damma selected, a fatha takes its place
      final text = 'الطالب$_damma';
      final fwd = nahwInsertMark(TextEditingValue(text: text, selection: const TextSelection(baseOffset: 6, extentOffset: 7)), 0x064E);
      expect(fwd.text, 'الطالب$_fatha');
      final back = nahwInsertMark(TextEditingValue(text: text, selection: const TextSelection(baseOffset: 7, extentOffset: 6)), 0x064E);
      expect(back.text, 'الطالب$_fatha');
      expect(back.selection, const TextSelection.collapsed(offset: 7));
    });

    test('a cursor past the end (a stale selection) never throws', () {
      final v = nahwInsertMark(const TextEditingValue(text: 'في', selection: TextSelection.collapsed(offset: 40)), 0x0652);
      expect(v.text, 'في$_sukun');
      expect(v.selection.baseOffset, 3);
    });

    test('shadda then its haraka, typed either way, is the same word to the grader', () {
      var a = _at('مد', 2), b = _at('مد', 2);
      a = nahwInsertMark(nahwInsertMark(a, 0x0651), 0x064E);
      b = nahwInsertMark(nahwInsertMark(b, 0x064E), 0x0651);
      expect(a.text, 'مد$_shadda$_fatha');
      expect(b.text, 'مد$_fatha$_shadda');
      expect(nahwSameText(a.text, b.text, withMarks: true), isTrue);
      expect(nahwSameText(a.text, 'مد$_shadda$_damma', withMarks: true), isFalse, reason: 'another haraka is another answer');
    });

    test('a word built mark by mark equals the vowelled word of the lesson', () {
      // الفَصْلِ: the cursor follows every insert
      var v = _at('', 0);
      void type(String s) => v = TextEditingValue(text: v.text + s, selection: TextSelection.collapsed(offset: v.text.length + s.length));
      type('الف');
      v = nahwInsertMark(v, 0x064E);
      type('ص');
      v = nahwInsertMark(v, 0x0652);
      type('ل');
      v = nahwInsertMark(v, 0x0650);
      expect(v.text, 'الف$_fathaص$_sukunل$_kasra');
      expect(nahwSameText(v.text, 'الفَصْلِ'), isTrue);
      expect(nahwSameText(v.text, 'الفَصْلُ'), isFalse);
    });

    test('tanween on an indefinite noun; lam-alef keeps its alef', () {
      expect(nahwInsertMark(_at('كتاب', 4), 0x064C).text, 'كتاب$_dammatan');
      expect(nahwInsertMark(_at('كتابا', 4), 0x064B).text, 'كتاب$_fathatanا');
      expect(nahwInsertMark(_at('بيت', 3), 0x064D).text, 'بيت$_kasratan');
      // لا: a fatha on the lam, between the two letters
      final la = nahwInsertMark(_at('لا', 1), 0x064E);
      expect(la.text.runes.toList(), [0x0644, 0x064E, 0x0627]);
    });

    test('text that is not Arabic, digits and spaces are left as they are', () {
      expect(nahwInsertMark(_at('abc 12', 3), 0x064E).text, 'abc$_fatha 12');
      expect(nahwInsertMark(_at('   ', 3), 0x064F).text, '   $_damma');
    });

    test('the marks already in the sentence are all still there, in their places', () {
      const s = 'خَرَجَ التَّلَامِيذُ مِنَ الفَصْلِ';
      final v = nahwInsertMark(_at(s, s.length), 0x0652);
      expect(v.text.substring(0, s.length), s);
      expect(v.text.runes.where((r) => r >= 0x064B && r <= 0x0652).length, s.runes.where((r) => r >= 0x064B && r <= 0x0652).length + 1);
    });
  });

  group('the row of buttons', () {
    Future<TextEditingController> pump(WidgetTester tester, {String text = '', ValueChanged<String>? onChanged, String prefix = 'nahw.haraka'}) async {
      final c = TextEditingController(text: text);
      addTearDown(c.dispose);
      await tester.pumpWidget(layoutHost(SingleChildScrollView(
        child: NahwHarakatField(fieldKey: const ValueKey('f'), controller: c, label: 'word', onChanged: onChanged, keyPrefix: prefix),
      )));
      await tester.pump();
      return c;
    }

    testWidgets('eight buttons, one per mark; a tap writes the mark and tells the page', (tester) async {
      final told = <String>[];
      final c = await pump(tester, text: 'الطالب', onChanged: told.add);
      for (final h in nahwHarakat) {
        expect(find.byKey(ValueKey('nahw.haraka.${h.code.toRadixString(16)}')), findsOneWidget, reason: h.en);
      }
      await tester.tap(find.byKey(const ValueKey('nahw.haraka.64f')));
      await tester.pump();
      expect(c.text, 'الطالب$_damma');
      expect(told, ['الطالب$_damma'], reason: 'the answer the page keeps is the text with the mark');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the mark lands where the cursor is, not at the end', (tester) async {
      final c = await pump(tester, text: 'كتب');
      c.selection = const TextSelection.collapsed(offset: 1);
      await tester.tap(find.byKey(const ValueKey('nahw.haraka.64e')));
      await tester.pump();
      expect(c.text, 'ك$_fathaتب');
      expect(c.selection.baseOffset, 2);
      // the next mark follows the cursor: shadda on the same letter
      await tester.tap(find.byKey(const ValueKey('nahw.haraka.651')));
      await tester.pump();
      expect(c.text, 'ك$_fatha$_shaddaتب');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the field keeps its focus after a mark: the phone keyboard stays open', (tester) async {
      final c = await pump(tester, text: 'بيت');
      final field = find.descendant(of: find.byKey(const ValueKey('f')), matching: find.byType(EditableText));
      await tester.tap(field);
      await tester.pump();
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      await tester.tap(find.byKey(const ValueKey('nahw.haraka.650')));
      await tester.pump();
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      expect(c.text.contains(_kasra), isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('typing goes on after a mark', (tester) async {
      final c = await pump(tester);
      final field = find.descendant(of: find.byKey(const ValueKey('f')), matching: find.byType(TextField));
      await tester.enterText(field, 'من');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('nahw.haraka.652')));
      await tester.pump();
      expect(c.text, 'من$_sukun');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('two fields on one page: each row writes into its own field', (tester) async {
      final a = TextEditingController(text: 'أ'), b = TextEditingController(text: 'ب');
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      await tester.pumpWidget(layoutHost(SingleChildScrollView(
        child: Column(children: [
          NahwHarakatField(controller: a, label: 'a', keyPrefix: 'a'),
          NahwHarakatField(controller: b, label: 'b', keyPrefix: 'b'),
        ]),
      )));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('b.64e')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('b.64e')));
      await tester.pump();
      expect(a.text, 'أ');
      expect(b.text, 'ب$_fatha');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('every button is a full 48 dp target, on a phone at large text too', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await pump(tester);
      for (final h in nahwHarakat) {
        final s = tester.getSize(find.byKey(ValueKey('nahw.haraka.${h.code.toRadixString(16)}')));
        expect(s.width, greaterThanOrEqualTo(AppTouch.min), reason: h.en);
        expect(s.height, greaterThanOrEqualTo(AppTouch.min), reason: h.en);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    for (final lang in ['ar', 'en']) {
      testWidgets('a screen reader hears each mark by its name ($lang)', (tester) async {
        AppConfig.lang = lang;
        final handle = tester.ensureSemantics();
        await pump(tester);
        for (final h in nahwHarakat) {
          final label = lang == 'ar' ? 'أضف ${h.ar}' : 'Add ${h.en.toLowerCase()}';
          expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
          expect(tester.getSemantics(find.bySemanticsLabel(label)), containsSemantics(isButton: true), reason: label);
        }
        expect(find.bySemanticsLabel(lang == 'ar' ? 'أزرار الحركات' : 'Harakat buttons'), findsOneWidget);
        handle.dispose();
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('the field with a long vowelled sentence fits every window', (tester) async {
      final c = TextEditingController(text: 'ذَهَبَ التَّلَامِيذُ المُجْتَهِدُونَ إِلَى المَدْرَسَةِ الجَدِيدَةِ فِي الصَّبَاحِ البَاكِرِ مَسْرُورِينَ');
      addTearDown(c.dispose);
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          child: NahwHarakatField(controller: c, label: 'الجملة صحيحة', helper: 'اكتب الجملة بحركاتها كاملة', maxLines: 3),
        ),
      );
    });
  });
}

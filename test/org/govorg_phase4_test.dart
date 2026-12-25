// Gov-org Phase 4 (B4 Student Affairs, D-2560 – D-2569): the CSV reader, the payload readers, the case's next step,
// and every plain-value Student Affairs body on every screen size.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';
import 'package:flutter_education_app/features/org/govorg/go_activation.dart';
import 'package:flutter_education_app/features/org/govorg/go_join.dart';
import 'package:flutter_education_app/features/org/govorg/go_sa_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_sa_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';

Map<String, dynamic> _item(int id, String review, {String original = 'not_required', String by = 'student'}) => {
      'id': id,
      'key': 'k$id',
      'name_ar': 'شهادة إتمام الثانوية العامة الأصلية مع بيان الدرجات رقم $id',
      'copies': 1,
      'supplied_by': by,
      'mandatory': id != 3,
      'review': review,
      'review_ar': review == 'returned' ? 'مرتجعة' : 'مقبولة',
      'reason': review == 'returned' ? 'الصورة غير واضحة' : null,
      'original': original,
      'original_ar': original == 'held' ? 'الأصل لدى الكلية' : 'الأصل مطلوب',
      'file_url': 'https://drive.example.com/file/d/$id/view',
    };

Map<String, dynamic> _file({String status = 'data_completed'}) => {
      'id': 7,
      'file_no': '2026-0007',
      'status': status,
      'status_ar': 'اكتملت البيانات',
      'name_ar': _long,
      'user_id': 40,
      'nid_masked': '**********0123',
      'frozen': false,
      'fields': [
        {'key': 'national_id', 'label_ar': 'الرقم القومي', 'source': 'imported', 'value': '**********0123', 'locked': true},
        {'key': 'mobile', 'label_ar': 'الهاتف المحمول', 'source': 'student', 'value': '01001234567', 'locked': false, 'step': 'contact', 'required': true},
        {'key': 'address', 'label_ar': 'العنوان', 'source': 'student', 'value': null, 'locked': false, 'step': 'contact', 'required': true},
        {'key': 'guardian_name', 'label_ar': 'اسم ولي الأمر', 'source': 'student', 'value': _long, 'locked': false, 'step': 'guardian', 'required': true},
      ],
      'items': [_item(1, 'accepted', original: 'held'), _item(2, 'returned', original: 'awaited'), _item(3, 'missing'), _item(4, 'missing', by: 'staff')],
      'readiness': {
        'flags': {'medical': false, 'fees': true, 'identity_sighted': false, 'declaration_signed': false},
        'ready': false,
        'chips': ['أوراق ناقصة', 'الكشف الطبي', 'لم تُطابَق الهوية', 'الإقرار غير موقّع'],
      },
      'flags': {'assisted': true},
    };

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('readers', () {
    test('csv: quotes, BOM, semicolons, tabs', () {
      final g = goParseCsv('﻿national_id,name_ar\r\n"30001011234567","أحمد, محمد"\r\n\r\n29912310000000,"قال ""نعم"""\n');
      expect(g.length, 3);
      expect(g[1][1], 'أحمد, محمد');
      expect(g[2][1], 'قال "نعم"');
      expect(goParseCsv('a;b\n1;2').last, ['1', '2']);
      expect(goParseCsv('a\tb\n1\t2').last, ['1', '2']);
      final recs = goCsvRecords(goParseCsv('seat_no,total\n12\n'));
      expect(recs.single['total'], '');
      expect(goCsvRecords(const []), isEmpty);
    });

    test('home, board, batch', () {
      final h = GoSaHome.fromJson({
        'unit_id': 5,
        'is_head': true,
        'discipline_access': false,
        'tiles': [
          {'key': 'admission', 'label_ar': 'المستجدون', 'count': 6},
          {'key': 'reports', 'label_ar': 'التقارير', 'count': null},
        ],
      });
      expect(h.tiles.first.count, 6);
      expect(h.tiles.last.count, isNull);
      final b = GoSaBoard.fromJson({
        'cycle': {'id': 1, 'year': '2026/2027', 'starts_on': '2026-08-01', 'status': 'open', 'files': 6, 'desk_capacity': 150},
        'stations': [
          {'key': 'nominated', 'label_ar': 'مرشح', 'count': 4},
          {'key': 'ready_for_desk', 'label_ar': 'جاهز للشباك', 'count': 2},
          {'key': 'enrolled', 'label_ar': 'مقيد', 'count': 3},
        ],
        'queue': 2,
        'imported': true,
        'mapping': {'national_id': 'الرقم القومي'},
      });
      expect(b.inProgress, 6);
      expect(b.mapping['national_id'], 'الرقم القومي');
      expect(GoSaBoard.fromJson(const {}).cycle, isNull);
      final batch = GoSaBatch.fromJson({
        'id': 3,
        'counts': {'new': 4, 'error': 1},
        'rows': [
          {'row': 1, 'data': {'name_ar': 'أحمد'}, 'match': 'error', 'messages': ['الرقم القومي غير صحيح'], 'nid_last4': '1234'},
        ],
      });
      expect(batch.count('new'), 4);
      expect(batch.count('duplicate'), 0);
      expect(batch.rows.single.messages.single, 'الرقم القومي غير صحيح');
    });

    test('file, items, readiness', () {
      final f = GoSaFile.fromJson(_file());
      expect(f.pocket.single.id, 1);
      expect(f.awaitedOriginals.single.id, 2);
      expect(f.fieldsOfStep('contact').length, 2);
      expect(f.assisted, isTrue);
      expect(f.items[1].canUpload, isTrue);
      expect(f.items[0].canUpload, isFalse);
      expect(f.items[3].byStudent, isFalse);
      expect(f.items[2].mandatory, isFalse);
      expect(f.readiness.flags['fees'], isTrue);
      expect(f.readiness.chips.length, 4);
      expect(GoSaFile.fromJson(const {'id': 1}).items, isEmpty);
    });

    test('chips, radar bands, case steps, discipline vault', () {
      expect(goSaChip('enrolled'), GovChipCategory.positive);
      expect(goSaChip('returned'), GovChipCategory.negative);
      expect(goSaChip('pending_council'), GovChipCategory.withOther);
      expect(goSaChip('whatever'), GovChipCategory.inactive);
      final r = GoSaRadarRow.fromJson({
        'file_id': 1,
        'name_ar': _long,
        'next': {'label_ar': 'نهاية التأجيل', 'on': '2027-03-01', 'days_left': 75},
        'band_months': 3,
        'deferral_until': '2027-03-01',
        'extended': true,
      });
      expect(r.category, GovChipCategory.negative);
      expect(r.daysLeft, 75);
      expect(GoSaRadarRow.fromJson(const {}).category, GovChipCategory.inactive);
      expect(GoSaCase.fromJson(const {'id': 1, 'status': 'reported'}).nextAction, 'investigate');
      expect(GoSaCase.fromJson(const {'id': 1, 'status': 'decided'}).nextAction, 'notify');
      expect(GoSaCase.fromJson(const {'id': 1, 'status': 'final'}).nextAction, isNull);
      final v = GoSaDiscipline.fromJson(const {'vault': true, 'counts': {'reported': 2, 'final': 1}, 'cases': null});
      expect(v.cases, isNull);
      expect(v.total, 3);
      final open = GoSaDiscipline.fromJson({
        'vault': false,
        'counts': null,
        'cases': [
          {'id': 1, 'status': 'notified', 'windows': {'grievance_until': '2027-01-01'}},
        ],
      });
      expect(open.cases!.single.windows['grievance_until'], '2027-01-01');
    });

    test('decisions, rollover, transfers, tasks, me', () {
      final d = GoSaDecision.fromJson(const {'id': 1, 'target': 'suspended', 'status': 'pending_council', 'needs_uc': true});
      expect(d.open, isTrue);
      expect(d.needsUc, isTrue);
      final run = GoSaRollover.fromJson({
        'id': 2,
        'from_year': '2025/2026',
        'to_year': '2026/2027',
        'status': 'proposed',
        'groups': {'promoted': 10, 'repeating': 2},
        'proposals': [
          {'record_id': 1, 'name': 'أ', 'outcome': 'promoted', 'level': '2'},
        ],
        'exceptions': [
          {'record_id': 3, 'name': 'ب', 'outcome': 'no_result', 'exception': 'لا توجد نتيجة'},
        ],
      });
      expect(run.groups['promoted'], 10);
      expect(run.exceptions.single.exception, 'لا توجد نتيجة');
      final t = GoSaTransfer.fromJson({
        'id': 1,
        'direction': 'out',
        'status': 'approved',
        'statement': {'contents': ['بيان الحالة', 'الأصول']},
      });
      expect(t.contents.length, 2);
      expect(GoSaTransfer.fromJson(const {'id': 2, 'statement': null}).contents, isEmpty);
      expect(GoSaTask.fromJson(const {'id': 1, 'title_ar': 'إخطار منطقة التجنيد', 'due_on': '2027-01-10', 'overdue': true}).overdue, isTrue);
      final me = GoSaMe.fromJson({
        'file': _file(status: 'account_activated'),
        'journey': {
          'stations': [
            {'key': 'nominated', 'label_ar': 'مرشح', 'state': 'done'},
            {'key': 'account_activated', 'label_ar': 'تفعيل الحساب', 'state': 'current'},
          ],
          'side': [
            {'key': 'medical', 'label_ar': 'الكشف الطبي', 'done': false},
          ],
          'next': {'key': 'data', 'label_ar': 'استكمال بياناتي'},
        },
        'record': null,
        'holds': [
          {'message_ar': 'برجاء مراجعة شؤون الطلاب'},
        ],
        'steps': [
          {'key': 'contact', 'label_ar': 'بيانات الاتصال'},
        ],
      });
      expect(me.journey!.nextKey, 'data');
      expect(me.holds.single, 'برجاء مراجعة شؤون الطلاب');
      expect(me.record, isNull);
      expect(GoSaMe.fromJson(const {}).file, isNull);
      expect(GoSaJourney.fromJson(const {'stations': []}).nextLabel, isNull);
    });
  });

  group('layout', () {
    testWidgets('home and board', (t) async {
      final h = GoSaHome.fromJson({
        'unit_id': 5,
        'discipline_access': false,
        'tiles': [
          for (final k in const ['admission', 'people', 'queue', 'status', 'military', 'documents', 'transfers', 'discipline', 'reports'])
            {'key': k, 'label_ar': 'لوحة $k الطويلة جدًا في شؤون الطلاب', 'count': k == 'reports' ? null : 1234},
        ],
      });
      await expectNoLayoutErrors(t, () => GoSaHomeBody(home: h, onTile: (_) {}, onDesk: () {}));
      final b = GoSaBoard.fromJson({
        'cycle': {'id': 1, 'year': '2026/2027', 'starts_on': '2026-08-01', 'status': 'open', 'files': 1250},
        'stations': [
          for (final k in const ['nominated', 'account_activated', 'data_completed', 'ready_for_desk', 'enrolled', 'no_show']) {'key': k, 'label_ar': 'محطة $k الطويلة', 'count': 120},
        ],
        'queue': 40,
        'imported': true,
      });
      await expectNoLayoutErrors(t, () => GoSaBoardBody(board: b, onNewCycle: () {}, onOpen: (_) {}, onClose: (_) {}, onEnrol: (_) {}, onImport: () {}, onStation: (_) {}));
      await expectNoLayoutErrors(t, () => GoSaBoardBody(board: const GoSaBoard(), onNewCycle: () {}));
    });

    testWidgets('import preview and files', (t) async {
      final batch = GoSaBatch.fromJson({
        'id': 3,
        'counts': {'new': 1200, 'updated': 30, 'duplicate': 4, 'moved_out': 2, 'error': 7},
        'rows': [
          for (final m in const ['updated', 'duplicate', 'moved_out', 'error'])
            {'row': 1, 'data': {'name_ar': _long}, 'match': m, 'messages': ['رسالة توضيحية طويلة عن سبب هذه الحالة في الصف'], 'nid_last4': '1234'},
        ],
      });
      await expectNoLayoutErrors(t, () => GoSaPreviewBody(batch: batch, onConfirm: () {}, onDiscard: () {}));
      await expectNoLayoutErrors(t, () => GoSaFilesBody(files: [GoSaFile.fromJson(_file()), GoSaFile.fromJson(_file(status: 'enrolled'))], onOpen: (_) {}));
      await expectNoLayoutErrors(t, () => const GoSaFilesBody(files: []));
    });

    testWidgets('file, queue, desk', (t) async {
      final f = GoSaFile.fromJson(_file());
      await expectNoLayoutErrors(t, () => GoSaFileBody(file: f, onFlag: (_) {}, onWaive: (_) {}, onRelease: () {}));
      final n = GoSaQueueNext.fromJson({
        'item': _item(2, 'uploaded'),
        'file': _file(),
        'left': 41,
        'reasons': [
          for (final r in const ['unclear', 'expired', 'not_student', 'mismatch']) {'key': r, 'label_ar': 'سبب الإرجاع $r'},
        ],
      });
      await expectNoLayoutErrors(t, () => GoSaQueueBody(next: n, onAccept: () {}, onReturn: (_) {}, onSkip: () {}));
      await expectNoLayoutErrors(t, () => const GoSaQueueBody(next: null));
      await expectNoLayoutErrors(t, () => GoSaDeskBody(file: f, originals: const {1}, receiptNo: 'R-7-1766000000', onIdentity: (_) {}, onDeclaration: (_) {}, onOriginal: (_, _) {}, onSave: () {}));
    });

    testWidgets('decisions, rollover, radar, transfers, discipline', (t) async {
      final ds = [
        GoSaDecision.fromJson({'id': 1, 'name': _long, 'target': 'suspended', 'target_ar': 'وقف القيد', 'status': 'pending_council', 'needs_uc': true}),
        GoSaDecision.fromJson({'id': 2, 'name': _long, 'target': 're_enrollment', 'status': 'effective', 'decision_no': '15/2026'}),
      ];
      await expectNoLayoutErrors(t, () => GoSaDecisionsBody(decisions: ds, onPropose: () {}, onRecord: (_) {}, onRollover: () {}));
      final run = GoSaRollover.fromJson({
        'id': 2,
        'from_year': '2025/2026',
        'to_year': '2026/2027',
        'status': 'proposed',
        'groups': {'promoted': 1000, 'repeating': 20, 'external': 4, 'dismissed_academic': 1},
        'exceptions': [
          {'name': _long, 'outcome': 'no_result', 'exception': 'لم تُرصد نتيجة هذا الطالب بعد في الفرقة'},
        ],
      });
      await expectNoLayoutErrors(t, () => GoSaRolloverBody(run: run, onConfirm: () {}));
      final rows = [
        for (final band in const [3, 6, 12, null])
          GoSaRadarRow.fromJson({'name_ar': _long, 'next': {'label_ar': 'نهاية سن التأجيل', 'on': '2027-03-01', 'days_left': 75}, 'band_months': band, 'extended': band == 3, 'deferral_until': '2027-03-01'}),
      ];
      await expectNoLayoutErrors(t, () => GoSaRadarBody(rows: rows));
      await expectNoLayoutErrors(t, () => GoSaTransfersBody(
            transfers: [
              GoSaTransfer.fromJson({'id': 1, 'name': _long, 'direction': 'out', 'status': 'requested', 'counterpart': 'كلية الحاسبات والمعلومات بجامعة القاهرة'}),
            ],
            tasks: [GoSaTask.fromJson(const {'id': 1, 'title_ar': 'إخطار منطقة التجنيد بتحويل الطالب خلال ثلاثين يومًا', 'due_on': '2027-01-10', 'overdue': true})],
            onDecide: (_) {},
            onDone: (_) {},
          ));
      await expectNoLayoutErrors(t, () => GoSaDisciplineBody(data: GoSaDiscipline.fromJson(const {'vault': true, 'counts': {'reported': 2, 'under_investigation': 1, 'final': 4}}), onReport: () {}));
      await expectNoLayoutErrors(t, () => GoSaDisciplineBody(
            data: GoSaDiscipline.fromJson({
              'vault': false,
              'cases': [
                {'id': 1, 'name': _long, 'violation': 'الغش في امتحان مقرر البرمجة المتقدمة', 'status': 'reported'},
                {'id': 2, 'name': _long, 'violation': 'الإخلال بالنظام', 'status': 'notified', 'penalty_ar': 'الحرمان من الامتحان', 'windows': {'grievance_until': '2027-01-01', 'appeal_until': '2027-01-01'}},
              ],
            }),
            onReport: () {},
            onAction: (_, _) {},
          ));
    });

    testWidgets('journey and activation', (t) async {
      final me = GoSaMe.fromJson({
        'file': _file(status: 'account_activated'),
        'journey': {
          'stations': [
            for (final s in const ['nominated', 'account_activated', 'data_completed', 'ready_for_desk', 'enrolled'])
              {'key': s, 'label_ar': 'محطة $s في رحلة القبول', 'state': s == 'nominated' ? 'done' : (s == 'account_activated' ? 'current' : 'todo')},
          ],
          'side': [
            {'key': 'medical', 'label_ar': 'الكشف الطبي', 'done': false},
            {'key': 'fees', 'label_ar': 'الرسوم الدراسية', 'done': true},
          ],
          'next': {'key': 'data', 'label_ar': 'استكمال بياناتي'},
        },
        'holds': [
          {'message_ar': 'برجاء مراجعة إدارة شؤون الطلاب بالكلية'},
        ],
        'steps': [
          {'key': 'contact', 'label_ar': 'بيانات الاتصال'},
          {'key': 'guardian', 'label_ar': 'ولي الأمر'},
          {'key': 'photo', 'label_ar': 'الصورة والاسم بالإنجليزية'},
        ],
      });
      await expectNoLayoutErrors(t, () => GoSaJourneyBody(me: me, onStep: (_) {}, onUpload: (_) {}, onBook: () {}));
      await expectNoLayoutErrors(t, () => const GoSaJourneyBody(me: GoSaMe()));
      await expectNoLayoutErrors(t, () => GoSaActivateBody(onSendCode: (_, _, _, _) async => null, onSubmit: (_, _, _, _, _) async {}));
    });

    // Q-27: the activation link page's states and its form under the organization's name
    testWidgets('activation link page', (t) async {
      for (final k in GoActivationKind.values) {
        await expectNoLayoutErrors(t, () => GoActivationState(kind: k, message: 'تعذّر الاتصال بالخادم', onAsk: () {}));
      }
      await expectNoLayoutErrors(t, () => GoActivationForm(orgName: 'كلية الحاسبات والمعلومات — $_long', onSubmit: (_, _, _, _, _) async {}));
      await expectNoLayoutErrors(t, () => GoJoinBody(orgName: 'كلية الحاسبات — $_long', selfApply: true, onActivate: () {}, onApply: (_) async {}));
      await expectNoLayoutErrors(t, () => const GoJoinBody(orgName: _long, received: true));
    });
  });

  group('Q-27 activation link', () {
    test('route parser: with /app/, a query, a trailing slash, bare, lower case; other routes are not it', () {
      expect(goActivationCodeFromRoute('/gov/activate/12-345-9f3a0c21'), '12-345-9F3A0C21');
      expect(goActivationCodeFromRoute('/app/gov/activate/12-345-9F3A0C21/?x=1'), '12-345-9F3A0C21');
      expect(goActivationCodeFromRoute('/gov/activate'), '');
      expect(goActivationCodeFromRoute('/gov/activate/garbage'), '');
      expect(goActivationCodeFromRoute('/gov/other/12-345-9F3A0C21'), isNull);
      expect(goActivationCodeFromRoute('/c/12'), isNull);
    });

    test('typed codes: spaces dropped, shape checked', () {
      expect(goCleanActivationCode(' 12 - 345 - 9f3a0c21 '), '12-345-9F3A0C21');
      expect(goCleanActivationCode('12-345-9F3A0C2'), isNull);
      expect(goCleanActivationCode(''), isNull);
    });

    test('a pending code is consumed once', () {
      GoActivationPending.set('1-2-ABCDEF12');
      expect(GoActivationPending.code, '1-2-ABCDEF12');
    });
  });
}

// No overflow from 320 px to desktop, Arabic and English, textScaler 1.3: every plain-value body of the Grade Cam
// phone link (D-2866) in every state, with a long subject, 400 covers and Arabic-Indic digits.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_session.dart';
import 'package:flutter_education_app/features/exams/grade_cam/link/gc_link_controller.dart';
import 'package:flutter_education_app/features/exams/grade_cam/link/gc_link_phone_view.dart';
import 'package:flutter_education_app/features/exams/grade_cam/link/gc_link_web_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../exams/gc_strings.dart';
import 'layout_harness.dart';

const _subject = 'مبادئ الإحصاء والاحتمالات التطبيقية للعلوم الاجتماعية والإنسانية - الفرقة الثالثة - الفصل الدراسي الثاني';
const _url = 'https://alfheemacademy.com/s/page/exams.grade_cam.link?clientId=mk3x9q0a1b2c';

final _rows = [
  for (var i = 400; i > 0; i--)
    GcLinkRow(
      id: 'c$i',
      seq: i,
      seat: '${20240000 + i}',
      written: 40 + i % 20,
      coursework: 17.5,
      total: 57.5 + i % 20,
      status: GcCoverStatus.values[i % GcCoverStatus.values.length],
      flash: i > 397,
    ),
];

Widget _web(GcLinkPhase phase, {bool qrPrimary = false, bool offline = false, int unsent = 0, List<GcLinkRow>? rows, bool last = true}) => GcLinkWebView(
      title: _subject,
      phase: phase,
      qrUrl: _url,
      qrPrimary: qrPrimary,
      offline: offline,
      unsent: unsent,
      rows: rows ?? _rows,
      lastRow: last ? _rows.first : null,
      clean: 380,
      review: 20,
      onOpenCover: (_) {},
      onFinish: () {},
      onAskAgain: () {},
    );

void main() {
  gcLoadStrings();

  testWidgets('home cards: start, resume on the web and on the phone', (tester) async {
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: GcLinkStartCard(onStart: () {})));
    for (final phone in [true, false]) {
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: GcLinkResumeCard(title: _subject, covers: 412, onPhone: phone, onOpen: () {})));
    }
  });

  testWidgets('live sheet: every phase', (tester) async {
    for (final p in GcLinkPhase.values) {
      await expectNoLayoutErrors(tester, () => _web(p));
    }
  });

  testWidgets('live sheet: no answer (QR first), offline with unsent changes, no covers yet', (tester) async {
    await expectNoLayoutErrors(tester, () => _web(GcLinkPhase.waiting, qrPrimary: true, rows: const [], last: false));
    await expectNoLayoutErrors(tester, () => _web(GcLinkPhase.lost, offline: true, unsent: 12));
    await expectNoLayoutErrors(tester, () => _web(GcLinkPhase.starting, rows: const [], last: false));
  });

  testWidgets('blocked: every reason', (tester) async {
    for (final b in GcLinkBlock.values) {
      await expectNoLayoutErrors(tester, () => GcLinkBlockedView(block: b, onAction: () {}));
    }
  });

  testWidgets('phone: the banner in every state, the prompt, get the app', (tester) async {
    for (final s in GcLinkPhoneState.values) {
      await expectNoLayoutErrors(tester, () => Center(child: GcLinkPhoneBanner(state: s, unsent: 37)));
    }
    await expectNoLayoutErrors(tester, () => GcLinkPromptBody(title: _subject, onOpen: () {}, onLater: () {}));
    await expectNoLayoutErrors(tester, () => GcLinkPromptBody(title: '', busy: true, onOpen: () {}, onLater: () {}));
    await expectNoLayoutErrors(tester, () => GcLinkGetAppView(onGetApp: () {}));
  });
}

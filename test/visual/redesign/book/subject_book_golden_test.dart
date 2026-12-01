// Review renders of the subject page's book (SubjectBookStage): closed at half the page width (at most
// AppHeroMetrics.bookMaxWide on the web) and opened in place, on the enrolled page and the guest page; and the V5
// spread (B2) — the bookmark page in its three states beside the course's picture. Not a CI suite.
//
//   flutter test test/visual/redesign/book --update-goldens
@Tags(['visual'])
library;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/courses/course_space/course_bookmark_api.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/redesign/bk_fakes.dart';
import '../../../support/redesign/sb_subject_fakes.dart';
import '../kit_golden_harness.dart';

Future<void> _open(WidgetTester t) async {
  await t.tap(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'sb_subj_tap_book_hint'.tr).first);
}

/// A picture already decoded, drawn in the first frame (a network picture never loads in a test).
class _Painted extends ImageProvider<_Painted> {
  const _Painted(this.image);

  final ui.Image image;

  @override
  Future<_Painted> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Painted key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: image.clone())));
}

/// A stand-in course cover: a sky, a sun and two hills.
Future<ui.Image> _cover(WidgetTester t) async {
  final image = await t.runAsync(() {
    const size = Size(640, 480);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7FC8E8), Color(0xFFFDE7C2)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawCircle(const Offset(470, 150), 60, Paint()..color = const Color(0xFFFFB84D));
    canvas.drawOval(const Rect.fromLTWH(-120, 300, 560, 380), Paint()..color = const Color(0xFF2E8B74));
    canvas.drawOval(const Rect.fromLTWH(260, 340, 560, 340), Paint()..color = const Color(0xFF13707E));
    return recorder.endRecording().toImage(size.width.toInt(), size.height.toInt());
  });
  return image!;
}

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());

  testWidgets('enrolled: closed', (t) async {
    await kitRender(t, 'book_subject_closed', () => demoSubjectSpace(bookAuto: false), storage: storage, modes: const [false], grow: false);
  });

  testWidgets('enrolled: open', (t) async {
    await kitRender(t, 'book_subject_open', () => demoSubjectSpace(bookAuto: false), storage: storage, modes: const [false], grow: false,
        act: _open);
  });

  testWidgets('guest: closed', (t) async {
    await kitRender(t, 'book_guest_closed', () => demoGuestSpace(), storage: storage, modes: const [false], grow: false);
  });

  testWidgets('enrolled: mid-turn', (t) async {
    await kitRender(t, 'book_subject_mid', () => demoSubjectSpace(bookAuto: false), storage: storage, modes: const [false], grow: false,
        act: (t) async {
      await _open(t);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
    });
  });

  testWidgets('guest: open', (t) async {
    await kitRender(t, 'book_guest_open', () => demoGuestSpace(), storage: storage, modes: const [false], grow: false,
        act: _open);
  });

  // V5 B2: the bookmark page and the picture page; the book opens by itself (a touch screen, whole on screen)
  for (final state in CourseBookmarkState.values) {
    testWidgets('v5 spread: ${state.name}', (t) async {
      final cover = state == CourseBookmarkState.start ? null : _Painted(await _cover(t));
      await kitRender(t, 'book_v5_${state.name}', () => demoSubjectSpace(bookmark: state, image: cover),
          storage: storage, grow: false);
    });
  }
}

// C2: the number of each video inside its module, from one helper, in every place the videos are listed.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/sessions/material/components/lesson_material_view.dart';
import 'package:flutter_education_app/features/sessions/material/components/material_tile_parts.dart';
import 'package:flutter_education_app/features/sessions/material/session_material_model.dart';
import 'package:flutter_education_app/features/sessions/material/video_numbers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

SessionMaterialModel _m(int id, SessionMaterialType type) =>
    SessionMaterialModel(id: id, sessionId: 1, name: 'm$id', type: type, order: id, createdAt: DateTime(2026), completed: false);

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    AppDigits.mode = 'arabic_indic';
  });

  test('numbers videos and recordings only, in list order; a recording in progress gets none', () {
    final list = [
      _m(10, SessionMaterialType.pdf),
      _m(11, SessionMaterialType.video),
      _m(12, SessionMaterialType.link),
      _m(13, SessionMaterialType.recording),
      _m(14, SessionMaterialType.recorded),
      _m(15, SessionMaterialType.video),
      _m(16, SessionMaterialType.document),
    ];
    expect(videoNumbers(list), {11: 1, 14: 2, 15: 3});
  });

  test('a reorder renumbers', () {
    final a = _m(1, SessionMaterialType.video), b = _m(2, SessionMaterialType.video);
    expect(videoNumbers([a, b]), {1: 1, 2: 2});
    expect(videoNumbers([b, a]), {2: 1, 1: 2});
  });

  test('digits follow the language, no zero padding', () {
    AppConfig.lang = 'ar';
    expect(videoNumberLabel(3), '٣');
    AppConfig.lang = 'en';
    expect(videoNumberLabel(3), '3');
  });

  testWidgets('badge and module view fit every size', (t) async {
    await expectNoLayoutErrors(t, () => const MaterialIndexBadge(index: 12));
    await expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
        child: LessonMaterialView(
          video: const LessonVideoData(number: 1, minutes: 12),
          videos: const [
            LessonVideoRowData(number: 2, title: 'A very long second lecture title that wraps on a small phone', meta: '12:00'),
            LessonVideoRowData(number: 3, title: 'Third', done: true),
          ],
          files: const [LessonFileData(kind: LessonFileKind.pdf, title: 'Notes'), LessonFileData(kind: LessonFileKind.link, title: 'Link')],
        ),
      ),
    );
  });
}

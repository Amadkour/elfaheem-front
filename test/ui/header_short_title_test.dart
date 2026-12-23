// A short tab title (Exams, Games) keeps its whole word on the phone head beside a crowded tool row: it shrinks
// instead of ending in an ellipsis; no layout error at 320x640 / 1400x900, ar / en, textScaler 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  for (final title in ['الاختبارات', 'الألعاب', 'Exams']) {
    testWidgets('short title "$title" beside five tools has no layout error', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => Scaffold(
          appBar: ScreenAppBar(
            title: title,
            showBack: false,
            actions: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (final i in [Icons.refresh, Icons.chat, Icons.notifications, Icons.search, Icons.menu])
                  IconButton(onPressed: () {}, icon: Icon(i)),
              ]),
            ],
          ),
          body: const SizedBox(),
        ),
        scaffold: false,
      );
    });
  }
}

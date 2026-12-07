// VISUAL review renders (tag visual, not a CI suite) of the address map picker (D-2230) with a plain box as the map.
//
//   flutter test test/visual/redesign/map_picker_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_side_sheet.dart' show AppDialogSheetFrame;
import 'package:flutter_education_app/design/edu_pickers.dart';
import 'package:flutter_education_app/design/map_picker/app_map_picker.dart';
import 'package:flutter_education_app/design/map_picker/map_picker_model.dart';
import 'package:flutter_education_app/design/map_picker/maps_config.dart';
import 'package:flutter_test/flutter_test.dart';

import 'kit_golden_harness.dart';

void main() {
  Widget page(MapPickerStatus s, {String text = '', String? resolved}) => Builder(builder: (context) {
        final view = AppMapPickerView(
          map: ColoredBox(color: context.colors.kit.track),
          text: TextEditingController(text: text),
          status: s,
          resolved: resolved,
          onLocate: () {},
          onZoomIn: () {},
          onZoomOut: () {},
          onTakeResolved: () {},
          onConfirm: text.isEmpty ? null : () {},
        );
        return MediaQuery.sizeOf(context).width < AppWidth.phoneMax
            ? Scaffold(backgroundColor: context.colors.cardBg, body: SafeArea(child: view))
            : AppDialogSheetFrame(width: AppWidth.reading.max, builder: (_) => view);
      });

  Future<void> render(WidgetTester t, String name, Widget Function() build) async {
    final storage = await kitGoldenSetUp();
    await kitRender(t, 'map_$name', build,
        storage: storage, langs: const ['ar'], modes: const [false, true], scaffold: false, grow: false);
  }

  const address = '15 شارع عباس العقاد، مدينة نصر، القاهرة';
  testWidgets('resolved', (t) => render(t, 'resolved', () => page(MapPickerStatus.resolved, text: address)));
  testWidgets('own text', (t) => render(t, 'own', () => page(MapPickerStatus.resolved, text: 'شقة 3', resolved: address)));
  testWidgets('no location', (t) => render(t, 'noloc', () => page(MapPickerStatus.noLocation)));
  testWidgets('field', (t) async {
    MapsConfig.debugAndroidKey = 'a';
    MapsConfig.instance.configure({'enabled': true});
    addTearDown(MapsConfig.instance.debugReset);
    await render(
        t,
        'field',
        () => Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(AppSpace.md),
                child: EduAreaPicker(
                    loadAreas: (_) async => const <EduArea>[],
                    address: TextEditingController(text: address),
                    onPlace: (_) {},
                    onChanged: (_, _) {}),
              ),
            ));
  });
}

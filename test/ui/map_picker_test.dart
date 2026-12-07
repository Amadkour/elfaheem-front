// The address map picker (D-2230): when there is a map at all, the picker's logic without a map, its page with a grey
// box as the map, and the button in EduAreaPicker.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/edu_pickers.dart';
import 'package:flutter_education_app/design/map_picker/app_map_picker.dart';
import 'package:flutter_education_app/design/map_picker/map_picker_model.dart';
import 'package:flutter_education_app/design/map_picker/maps_config.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const MapSpot _cairo = (lat: 30.0444, lng: 31.2357, zoom: 11);
const GeoPoint _home = (lat: 30.05, lng: 31.34), _other = (lat: 30.06, lng: 31.36), _nasr = (lat: 30.056, lng: 31.33);
const _step = Duration(milliseconds: 10);

Map<String, Object> _maps({bool enabled = true, String key = 'web'}) => {
      'enabled': enabled,
      'web_key': key,
      'center': {'lat': 30.0444, 'lng': 31.2357, 'zoom': 11},
      'geocoding': true,
    };

void main() {
  final cfg = MapsConfig.instance;
  setUp(() {
    cfg.debugReset();
    AppConfig.disableList = [];
    AppConfig.lang = 'en';
  });
  tearDown(() {
    cfg.debugReset();
    AppConfig.disableList = [];
  });

  group('MapsConfig.available', () {
    bool web() => cfg.availableFor(web: true, platform: TargetPlatform.android);

    test('each platform needs its own key', () {
      cfg.configure(_maps());
      expect(web(), isTrue);
      expect(cfg.availableFor(web: false, platform: TargetPlatform.android, iosKey: 'i'), isFalse);
      expect(cfg.availableFor(web: false, platform: TargetPlatform.android, androidKey: 'a'), isTrue);
      expect(cfg.availableFor(web: false, platform: TargetPlatform.iOS, androidKey: 'a'), isFalse);
      expect(cfg.availableFor(web: false, platform: TargetPlatform.iOS, iosKey: 'i'), isTrue);
      expect(cfg.availableFor(web: false, platform: TargetPlatform.windows, androidKey: 'a', iosKey: 'i'), isFalse);
      expect(cfg.center, _cairo);
      cfg.configure(_maps(key: ' '));
      expect(web(), isFalse);
    });

    test('the switch, the kill switch, an older server and a refused key hide it', () {
      expect(web(), isFalse, reason: 'nothing from the server yet');
      cfg.configure(_maps(enabled: false));
      expect(web(), isFalse);
      cfg.configure(_maps());
      AppConfig.disableList = ['profile.map_picker'];
      expect(web(), isFalse);
      AppConfig.disableList = [];
      expect(web(), isTrue);
      cfg.markBroken();
      expect(web(), isFalse);
      cfg.debugReset();
      cfg.configure(null);
      expect(web(), isFalse);
      expect(cfg.center, MapsConfig.world);
    });
  });

  group('MapPickerModel', () {
    late List<GeoPoint> asked;
    late List<MapSpot> moves;

    MapPickerModel model({
      Future<GeoPoint?> Function()? locate,
      Future<ResolvedPlace?> Function(GeoPoint)? reverse,
      AppPlace? initial,
      String? area,
      String typed = '',
    }) {
      asked = [];
      moves = [];
      final m = MapPickerModel(
        center: _cairo,
        initial: initial,
        areaName: area,
        typed: typed,
        debounce: _step,
        locate: locate ?? () async => null,
        reverse: (p) {
          asked.add(p);
          return reverse?.call(p) ?? Future.value((address: 'at ${p.lng}', areaId: 7));
        },
        forward: (_) async => _nasr,
      )..onGoTo = moves.add;
      addTearDown(m.dispose);
      return m;
    }

    Future<void> settle() => Future<void>.delayed(_step * 5);

    test('opens on the device, fills the address and confirms', () async {
      final m = model(locate: () async => _home);
      expect(m.canConfirm, isFalse);
      await m.begin();
      expect(moves.last, (lat: _home.lat, lng: _home.lng, zoom: MapPickerModel.streetZoom));
      m.cameraStarted();
      m.cameraIdle((lat: _cairo.lat, lng: _cairo.lng)); // the map's own first stop is not a move of the person
      m.cameraStarted();
      m.cameraIdle(_home);
      await settle();
      expect(asked, [_home]);
      expect(m.status, MapPickerStatus.resolved);
      expect(m.canConfirm, isTrue);
      expect(m.place, AppPlace(lat: _home.lat, lng: _home.lng, address: 'at 31.34', areaId: 7));
    });

    test('no location: the chosen area, and nothing is saved until the person moves the map', () async {
      final m = model(area: 'Nasr City');
      await m.begin();
      await settle();
      expect(moves.single, (lat: _nasr.lat, lng: _nasr.lng, zoom: MapPickerModel.areaZoom));
      m.cameraIdle(_nasr);
      m.text.text = 'x';
      m.typed('x');
      expect(m.status, MapPickerStatus.noLocation);
      expect(asked, isEmpty);
      expect(m.canConfirm, isFalse, reason: 'the middle of a city is not their address');
      m.cameraIdle(_other);
      expect(m.canConfirm, isTrue);
    });

    test('a person who moved the map first is not pulled back by a late position', () async {
      final late = Completer<GeoPoint?>();
      final m = model(locate: () => late.future);
      unawaited(m.begin());
      m.cameraIdle(_other);
      late.complete(_home);
      await settle();
      expect(moves, isEmpty);
      expect(m.place.lng, _other.lng);
    });

    test('own text stays while the pin moves; the pin address is offered', () async {
      final m = model(typed: 'Flat 3');
      m.cameraIdle(_home);
      await settle();
      expect(m.text.text, 'Flat 3');
      expect(m.offersResolved, isTrue);
      m.takeResolved();
      expect(m.text.text, 'at 31.34');
      m.cameraIdle(_other);
      expect((m.text.text, m.canConfirm), ('', false), reason: 'the old address is not this point');
      await settle();
      expect(m.text.text, 'at 31.36');
    });

    test('the last point wins and an unknown place is typed', () async {
      final first = Completer<ResolvedPlace?>();
      final m = model(reverse: (p) => p == _home ? first.future : Future.value(null));
      m.cameraIdle(_home);
      await settle();
      m.cameraIdle(_other);
      await settle();
      first.complete((address: 'late', areaId: 1));
      await settle();
      expect((m.text.text, m.status, m.canConfirm), ('', MapPickerStatus.unknown, false));
      m.text.text = 'My street';
      m.typed('My street');
      expect(m.canConfirm, isTrue);
      expect(m.place.areaId, isNull);
    });

    test('a saved point opens as it is, without a request', () async {
      final saved = AppPlace(lat: _home.lat, lng: _home.lng, address: 'Saved', areaId: 3);
      final m = model(initial: saved, typed: 'Saved', locate: () async => fail('no location request'));
      await m.begin();
      m.cameraIdle(_home);
      await settle();
      expect(asked, isEmpty);
      expect((m.canConfirm, m.place), (true, saved));
    });
  });

  group('AppMapPickerView', () {
    const long = 'شارع عباس العقاد، بجوار محطة الوقود، المنطقة السابعة، مدينة نصر، محافظة القاهرة، جمهورية مصر العربية 4450113';
    Widget view(MapPickerStatus s, {String text = '', String? resolved, bool map = true}) => AppMapPickerView(
          map: map ? const ColoredBox(color: Color(0xFF9E9E9E)) : null,
          text: TextEditingController(text: text),
          status: s,
          resolved: resolved,
          onLocate: () {},
          onZoomIn: () {},
          onZoomOut: () {},
          onTakeResolved: () {},
          onConfirm: text.isEmpty ? null : () {},
        );

    for (final s in MapPickerStatus.values) {
      testWidgets('layout: ${s.name}', (t) => expectNoLayoutErrors(t, () => view(s)));
    }
    testWidgets('layout: the map still loading, a long address, own text', (t) async {
      await expectNoLayoutErrors(t, () => view(MapPickerStatus.locating, map: false));
      await expectNoLayoutErrors(t, () => view(MapPickerStatus.resolved, text: long));
      await expectNoLayoutErrors(t, () => view(MapPickerStatus.resolved, text: 'شقة 3', resolved: long));
    });
    testWidgets('layout: the keyboard leaves 300 px', (t) async {
      await expectNoLayoutErrors(
          t, () => Align(alignment: Alignment.topCenter, child: SizedBox(height: 300, child: view(MapPickerStatus.resolved, text: long))));
    });
  });

  group('EduAreaPicker', () {
    final button = find.byKey(const ValueKey('edu.area.map'));
    Widget picker({bool onPlace = true}) => EduAreaPicker(
        loadAreas: (_) async => const <EduArea>[],
        address: TextEditingController(),
        onPlace: onPlace ? (_) {} : null,
        onChanged: (_, _) {});

    testWidgets('no key = no button, and the field is typed', (t) async {
      cfg.configure(_maps());
      await t.pumpWidget(layoutHost(picker()));
      expect(button, findsNothing);
      await t.enterText(find.byType(TextField), 'My street');
      expect(find.text('My street'), findsOneWidget);
    });

    testWidgets('a key shows it; the server switch takes it away while the form is open', (t) async {
      MapsConfig.debugAndroidKey = 'a';
      cfg.configure(_maps());
      await expectNoLayoutErrors(t, picker);
      await t.pumpWidget(layoutHost(picker()));
      expect(button, findsOneWidget);
      expect(t.getSize(button).shortestSide, greaterThanOrEqualTo(AppTouch.min));
      cfg.configure(_maps(enabled: false));
      await t.pump();
      expect(button, findsNothing);
    });

    testWidgets('a form that takes no place has no button', (t) async {
      MapsConfig.debugAndroidKey = 'a';
      cfg.configure(_maps());
      await t.pumpWidget(layoutHost(picker(onPlace: false)));
      expect(button, findsNothing);
    });
  });
}

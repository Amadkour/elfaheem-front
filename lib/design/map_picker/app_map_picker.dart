// lib/design/map_picker/app_map_picker.dart — choose an address on a Google map (D-2230).
//   showAppMapPicker   the entry: a full page on a phone, a wide panel elsewhere. Call it only while
//                      `MapsConfig.instance.available` (the button that opens it is hidden otherwise)
//   AppMapPickerView   the page from plain values, the map is a child (what the layout tests pump)
// The pin stands still in the middle and the map moves under it. The logic is `MapPickerModel`; addresses come from
// our server (`/api/v1/geo/…`), never from a key inside the app.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/chrome_button.dart';
import 'package:flutter_education_app/design/map_picker/app_place.dart';
import 'package:flutter_education_app/design/map_picker/map_picker_model.dart';
import 'package:flutter_education_app/design/map_picker/maps_config.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

export 'package:flutter_education_app/design/map_picker/app_place.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// Opens the map and answers the confirmed place, or null when it was closed. [initial] is the saved point, [areaName]
/// the chosen "city, governorate" (the map starts there when there is no point and no device location), [country] its
/// ISO code, [typed] the text already in the form's address field (the map never overwrites it by itself).
Future<AppPlace?> showAppMapPicker(BuildContext context,
    {AppPlace? initial, String? areaName, String? country, String typed = ''}) {
  Widget body(BuildContext _) =>
      _MapPicker(initial: initial, areaName: areaName, country: country, typed: typed);
  if (MediaQuery.sizeOf(context).width >= AppWidth.phoneMax) {
    return showAppSheet<AppPlace>(context, body, mode: AppSheetMode.dialog, width: AppWidth.reading.max);
  }
  // not a bottom sheet: dragging the map would drag the sheet
  return Navigator.of(context, rootNavigator: true).push<AppPlace>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (ctx) => Scaffold(backgroundColor: ctx.colors.cardBg, body: SafeArea(child: body(ctx))),
  ));
}

/// The device's position, or null: off, refused, or no fix in 6 seconds. Asks for the permission once.
Future<GeoPoint?> _deviceLocation() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;
    final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 6)));
    return (lat: p.latitude, lng: p.longitude);
  } catch (_) {
    return null;
  }
}

const _geoTimeout = Duration(seconds: 8);

Future<ResolvedPlace?> _reverse(GeoPoint p) async {
  if (!MapsConfig.instance.geocoding) return null;
  try {
    final r = await ApiClient().get('/api/v1/geo/reverse', auth: false, queryParams: {
      'lat': p.lat.toStringAsFixed(5),
      'lng': p.lng.toStringAsFixed(5),
      'lang': AppConfig.lang == 'ar' ? 'ar' : 'en',
    }).timeout(_geoTimeout);
    if (r is! Map) return null;
    final area = r['area_id'];
    return (address: '${r['address'] ?? ''}', areaId: area is num ? area.toInt() : null);
  } catch (_) {
    return null;
  }
}

Future<GeoPoint?> _forward(String name, String? country) async {
  if (!MapsConfig.instance.geocoding) return null;
  try {
    final r = await ApiClient().get('/api/v1/geo/forward', auth: false, queryParams: {
      'q': name,
      if (country != null && country.length == 2) 'country': country,
      'lang': AppConfig.lang == 'ar' ? 'ar' : 'en',
    }).timeout(_geoTimeout);
    final lat = r is Map ? r['lat'] : null, lng = r is Map ? r['lng'] : null;
    return lat is num && lng is num ? (lat: lat.toDouble(), lng: lng.toDouble()) : null;
  } catch (_) {
    return null;
  }
}

class _MapPicker extends StatefulWidget {
  const _MapPicker({this.initial, this.areaName, this.country, this.typed = ''});
  final AppPlace? initial;
  final String? areaName, country;
  final String typed;

  @override
  State<_MapPicker> createState() => _MapPickerState();
}

class _MapPickerState extends State<_MapPicker> {
  late final MapPickerModel _m = MapPickerModel(
    center: MapsConfig.instance.center,
    initial: widget.initial,
    areaName: widget.areaName,
    typed: widget.typed,
    locate: _deviceLocation,
    reverse: _reverse,
    forward: (name) => _forward(name, widget.country),
  );
  GoogleMapController? _map;
  late CameraPosition _camera = CameraPosition(target: LatLng(_m.start.lat, _m.start.lng), zoom: _m.start.zoom);
  bool _ready = false, _closing = false;

  @override
  void initState() {
    super.initState();
    MapsConfig.instance.addListener(_configChanged);
    _open();
  }

  Future<void> _open() async {
    final ok = await MapsConfig.instance.ensureReady();
    if (!mounted) return;
    if (!ok) return _giveUp();
    setState(() => _ready = true);
    unawaited(_m.begin());
  }

  // Google can refuse the key after the script loaded: the map is then an error box, so leave it
  void _configChanged() {
    if (mounted && !MapsConfig.instance.available) _giveUp();
  }

  void _giveUp() {
    if (_closing) return;
    _closing = true;
    showAppNotice(_t('تعذّر فتح الخريطة. اكتب عنوانك يدويًا.', 'The map could not be opened. Type your address.'),
        error: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final route = mounted ? ModalRoute.of(context) : null;
      if (route != null && route.isActive) Navigator.of(context).removeRoute(route);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    MapsConfig.instance.removeListener(_configChanged);
    _m.dispose();
    super.dispose();
  }

  void _created(GoogleMapController c) {
    if (!mounted) return;
    _map = c;
    CameraUpdate to(MapSpot s) => CameraUpdate.newLatLngZoom(LatLng(s.lat, s.lng), s.zoom);
    _m.onGoTo = (s) => unawaited(c.animateCamera(to(s)));
    if (_m.target != _m.start) unawaited(c.moveCamera(to(_m.target)));
  }

  Widget _googleMap(BuildContext context) => GoogleMap(
        initialCameraPosition: _camera,
        onMapCreated: _created,
        onCameraMoveStarted: _m.cameraStarted,
        onCameraMove: (p) => _camera = p,
        onCameraIdle: () => _m.cameraIdle((lat: _camera.target.latitude, lng: _camera.target.longitude)),
        onTap: (p) => _m.pick((lat: p.latitude, lng: p.longitude), _camera.zoom),
        // own buttons: Google's do not follow the app's language direction or colours
        myLocationButtonEnabled: false,
        zoomControlsEnabled: false,
        webCameraControlEnabled: false,
        mapToolbarEnabled: false,
        compassEnabled: false,
        rotateGesturesEnabled: false, // north stays up: the pin is the only thing to aim
        tiltGesturesEnabled: false,
        webGestureHandling: WebGestureHandling.greedy,
        colorScheme: context.colors.isDark ? MapColorScheme.dark : MapColorScheme.light, // web only
        gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)},
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _m,
        builder: (context, _) => AppMapPickerView(
          map: _ready ? _googleMap(context) : null,
          text: _m.text,
          status: _m.status,
          resolved: _m.offersResolved ? _m.resolved : null,
          lifted: _m.moving,
          locating: _m.locating,
          onLocate: _m.useMyLocation,
          onZoomIn: () => _map?.animateCamera(CameraUpdate.zoomIn()),
          onZoomOut: () => _map?.animateCamera(CameraUpdate.zoomOut()),
          onTyped: _m.typed,
          onTakeResolved: _m.takeResolved,
          onConfirm: _m.canConfirm ? () => Navigator.of(context).pop(_m.place) : null,
        ),
      );
}

/// The picker from plain values: the header, [map] (null = still loading) under a fixed pin and its buttons, then the
/// address panel. [resolved] is the pin's address when the person's own text differs from it: it is offered, never
/// forced. [onConfirm] null = not yet.
class AppMapPickerView extends StatelessWidget {
  const AppMapPickerView({
    super.key,
    required this.map,
    required this.text,
    required this.status,
    this.resolved,
    this.lifted = false,
    this.locating = false,
    this.onLocate,
    this.onZoomIn,
    this.onZoomOut,
    this.onTyped,
    this.onTakeResolved,
    this.onConfirm,
  });

  final Widget? map;
  final TextEditingController text;
  final MapPickerStatus status;
  final String? resolved;
  final bool lifted, locating;
  final VoidCallback? onLocate, onZoomIn, onZoomOut, onTakeResolved, onConfirm;
  final ValueChanged<String>? onTyped;

  /// The longest address the server keeps.
  static const int maxAddress = 300;

  /// The map's share that the panel never takes.
  static const double _minMap = AppTouch.min * 2;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppSheetHeader(_t('اختر عنوانك على الخريطة', 'Choose your address on the map')),
          Expanded(child: _map(context)),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: (box.maxHeight - AppTouch.min * 2 - _minMap).clamp(0, double.infinity)),
            child: SingleChildScrollView(child: _panel(context)),
          ),
        ]),
      );

  Widget _map(BuildContext context) {
    final c = context.colors;
    final m = map;
    if (m == null) return const AppShimmer(child: AppSkeletonBox(height: double.infinity, radius: 0));
    return Stack(children: [
      Positioned.fill(child: m),
      Positioned.fill(child: IgnorePointer(child: ExcludeSemantics(child: _Pin(lifted: lifted)))),
      PositionedDirectional(
        end: AppSpace.sm,
        bottom: AppSpace.lg,
        child: _OverMap(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final (icon, label, tap) in [
              (Icons.add_rounded, _t('تكبير', 'Zoom in'), onZoomIn),
              (Icons.remove_rounded, _t('تصغير', 'Zoom out'), onZoomOut),
              (Icons.my_location_rounded, _t('موقعي الحالي', 'My location'), onLocate),
            ]) ...[
              DecoratedBox(
                decoration: BoxDecoration(
                    color: c.cardBg, shape: BoxShape.circle, boxShadow: AppElevation.of(context, 2)),
                child: ChromeIconButton(
                    icon: icon, label: label, onTap: tap, busy: icon == Icons.my_location_rounded && locating),
              ),
              if (icon != Icons.my_location_rounded) AppSpace.gapXs,
            ],
          ]),
        ),
      ),
    ]);
  }

  Widget _panel(BuildContext context) => Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(liveRegion: true, child: _line(context)),
          AppSpace.gapSm,
          AppField(
            controller: text,
            label: _t('العنوان', 'Address'),
            hint: _t('الشارع ورقم المبنى والشقة', 'Street, building and flat'),
            maxLines: 2,
            textInputAction: TextInputAction.done,
            inputFormatters: [LengthLimitingTextInputFormatter(maxAddress)],
            onChanged: onTyped,
          ),
          Row(children: [
            Expanded(
              child: AppButton(
                label: _t('إلغاء', 'Cancel'),
                variant: AppButtonVariant.secondary,
                expand: true,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            AppSpace.gapSm,
            Expanded(
              flex: 2,
              child: AppButton.primary(label: _t('استخدم هذا العنوان', 'Use this address'), expand: true, onPressed: onConfirm),
            ),
          ]),
        ]),
      );

  /// One line over the field: what to do next, or the pin's own address when the text says something else.
  Widget _line(BuildContext context) {
    final style = AppType.meta(context);
    final offer = resolved;
    if (offer != null) {
      return Row(children: [
        Expanded(child: Text(offer, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.body(context))),
        TextButton(onPressed: onTakeResolved, child: Text(_t('استخدمه', 'Use it'))),
      ]);
    }
    if (status == MapPickerStatus.resolving) {
      return Semantics(
        label: _t('جارٍ البحث عن العنوان', 'Looking up the address'),
        child: const AppShimmer(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(widthFactor: 0.7, child: AppSkeletonBox()),
          ),
        ),
      );
    }
    return Text(
      switch (status) {
        MapPickerStatus.locating => _t('جارٍ تحديد موقعك…', 'Finding your location…'),
        MapPickerStatus.needsMove =>
          _t('حرّك الخريطة حتى يقف الدبوس على عنوانك.', 'Move the map until the pin is on your address.'),
        MapPickerStatus.noLocation => _t('لم نتمكن من تحديد موقعك، حرّك الخريطة حتى يقف الدبوس على عنوانك.',
            'We could not find your location. Move the map until the pin is on your address.'),
        MapPickerStatus.unknown =>
          _t('لم نجد اسم هذا المكان، اكتب عنوانك يدويًا.', 'No address found here. Type your address.'),
        _ => _t('راجع العنوان، وأضف رقم المبنى والشقة إن لزم.', 'Check the address and add the building and flat if needed.'),
      },
      style: style,
    );
  }
}

/// The fixed pin: its tip is the exact middle of the map; it lifts while the map moves.
class _Pin extends StatelessWidget {
  const _Pin({required this.lifted});
  final bool lifted;

  static const double _size = AppTouch.min;

  /// The glyph's tip is 22 / 24 of its box down.
  static const double _tip = _size * (22 / 24 - 0.5);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = AppMotion.of(context);
    return Stack(alignment: Alignment.center, children: [
      Container(
        width: AppSpace.xs,
        height: AppSpace.xs,
        decoration: BoxDecoration(color: c.shadowTone.withValues(alpha: 0.35), shape: BoxShape.circle),
      ),
      AnimatedContainer(
        duration: motion.off ? Duration.zero : motion.fast,
        transform: Matrix4.translationValues(0, -_tip - (lifted ? AppSpace.sm : 0), 0),
        child: Icon(Icons.location_on, size: _size, color: c.primary),
      ),
    ]);
  }
}

/// Buttons over a map: in a browser the map is an HTML element that would take their clicks too, so an empty element
/// of their own size goes between (what `pointer_interceptor` does).
class _OverMap extends StatelessWidget {
  const _OverMap({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => kIsWeb
      ? Stack(children: [
          Positioned.fill(child: HtmlElementView.fromTagName(tagName: 'div', isVisible: false)),
          child,
        ])
      : child;
}

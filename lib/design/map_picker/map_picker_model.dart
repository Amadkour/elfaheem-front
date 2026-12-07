// lib/design/map_picker/map_picker_model.dart — the map picker's logic without a map: which point is chosen, which
// address belongs to it, when it may be confirmed (D-2230). The map tells it where the camera is; it tells the map
// where to go through [MapPickerModel.onGoTo].
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import 'app_place.dart';
import 'maps_config.dart';

typedef GeoPoint = ({double lat, double lng});

/// What the server found at a point.
typedef ResolvedPlace = ({String address, int? areaId});

enum MapPickerStatus {
  /// Asking the device where it is (the map can be moved meanwhile).
  locating,

  /// No point chosen yet: the map stands on a city or a country.
  needsMove,

  /// Same, after the device could not say where it is.
  noLocation,

  /// Looking up the address under the pin.
  resolving,

  /// The address under the pin is known.
  resolved,

  /// The address is not known: it is typed.
  unknown,
}

class MapPickerModel extends ChangeNotifier {
  MapPickerModel({
    required MapSpot center,
    required this.locate,
    required this.reverse,
    required this.forward,
    this.initial,
    this.areaName,
    String typed = '',
    this.debounce = const Duration(milliseconds: 500),
  })  : start = initial == null ? center : (lat: initial.lat, lng: initial.lng, zoom: streetZoom),
        text = TextEditingController(text: typed.trim().isNotEmpty ? typed.trim() : initial?.address ?? '') {
    _at = _target = _before = (lat: start.lat, lng: start.lng);
    final i = initial;
    if (i != null) {
      _picked = true;
      _resolved = i.address;
      _areaId = i.areaId;
      if (i.address.isNotEmpty) _asked = _at;
    }
    // text the person typed in the form is theirs; text that came from the saved point follows the pin
    _edited = typed.trim().isNotEmpty && typed.trim() != i?.address;
  }

  static const double streetZoom = 17, areaZoom = 13;

  final MapSpot start;
  final AppPlace? initial;
  final String? areaName;
  final Duration debounce;

  /// The device's position, or null when it is off, refused or too slow.
  final Future<GeoPoint?> Function() locate;

  /// The address of a point, or null when nobody knows it.
  final Future<ResolvedPlace?> Function(GeoPoint at) reverse;

  /// Where a named area is, or null.
  final Future<GeoPoint?> Function(String name) forward;

  /// Moves the camera. Null until the map exists; it then starts at [target].
  void Function(MapSpot to)? onGoTo;

  final TextEditingController text;

  late GeoPoint _at, _target, _before;
  double _targetZoom = 0;
  GeoPoint? _asked; // the point of the last address request
  bool _picked = false, _touched = false, _moving = false, _edited = false;
  bool _locating = false, _noLocation = false, _resolving = false;
  String _resolved = '';
  int? _areaId;
  int _seq = 0, _locateSeq = 0;
  Timer? _timer;
  bool _gone = false;

  bool get moving => _moving;
  bool get locating => _locating;

  /// The address under the pin ('' when unknown).
  String get resolved => _resolved;

  /// Where a map created now must stand.
  MapSpot get target => (lat: _target.lat, lng: _target.lng, zoom: _targetZoom == 0 ? start.zoom : _targetZoom);

  MapPickerStatus get status {
    if (_locating && !_touched) return MapPickerStatus.locating;
    if (!_picked) return _noLocation ? MapPickerStatus.noLocation : MapPickerStatus.needsMove;
    if (_resolving) return MapPickerStatus.resolving;
    return _resolved.isEmpty ? MapPickerStatus.unknown : MapPickerStatus.resolved;
  }

  /// The person's own text differs from the address under the pin: offer the latter.
  bool get offersResolved =>
      status == MapPickerStatus.resolved && _edited && text.text.trim() != _resolved;

  /// A chosen point, a still map and a text that belongs to it.
  bool get canConfirm => _picked && !_moving && text.text.trim().isNotEmpty && (_edited || !_resolving);

  AppPlace get place => AppPlace(lat: _round(_at.lat), lng: _round(_at.lng), address: text.text.trim(), areaId: _areaId);

  static double _round(double v) => double.parse(v.toStringAsFixed(6));

  // about two metres: a camera set to a point reports it back with tiny rounding
  static bool _near(GeoPoint a, GeoPoint b) => (a.lat - b.lat).abs() < 2e-5 && (a.lng - b.lng).abs() < 2e-5;

  /// Finds where to open: the saved point, else the device's position, else the chosen area, else the centre.
  Future<void> begin() async {
    if (initial != null) {
      _lookUp();
      return;
    }
    final name = areaName?.trim() ?? '';
    if (name.isNotEmpty) unawaited(_showArea(name));
    await useMyLocation(asked: false);
  }

  Future<void> _showArea(String name) async {
    final p = await forward(name);
    if (_gone || p == null || _picked || _touched) return;
    _goTo(p, areaZoom);
  }

  /// [asked] = the person tapped the button: it then wins over where they moved the map before.
  Future<void> useMyLocation({bool asked = true}) async {
    if (_locating && !asked) return;
    final seq = ++_locateSeq;
    _locating = true;
    if (asked) _touched = false;
    _noLocation = false;
    notifyListeners();
    final p = await locate();
    if (_gone || seq != _locateSeq) return;
    _locating = false;
    _noLocation = p == null;
    if (p != null && !_touched) {
      _picked = true;
      _goTo(p, streetZoom);
      _lookUp();
    }
    notifyListeners();
  }

  /// The person tapped the map.
  void pick(GeoPoint p, double zoom) {
    _touched = _picked = true;
    _goTo(p, zoom < areaZoom ? areaZoom + 2 : zoom);
    _lookUp();
    notifyListeners();
  }

  void _goTo(GeoPoint p, double zoom) {
    _before = _target;
    _target = _at = p;
    _targetZoom = zoom;
    onGoTo?.call(target);
  }

  void cameraStarted() {
    if (_moving) return;
    _moving = true;
    notifyListeners();
  }

  /// The camera stopped at [p]. Anywhere we did not send it is the person's own move.
  void cameraIdle(GeoPoint p) {
    _moving = false;
    final ours = _near(p, _target) || _near(p, _before) && !_near(_before, _target) && !_touched;
    if (!ours) {
      _touched = _picked = true;
      _before = _target = _at = p;
      _lookUp();
    }
    notifyListeners();
  }

  void _lookUp() {
    if (!_picked) return;
    final p = _at;
    final asked = _asked;
    if (asked != null && _near(asked, p)) return;
    _asked = p;
    final seq = ++_seq;
    _timer?.cancel();
    _resolving = true;
    _resolved = '';
    _areaId = null;
    if (!_edited) text.clear();
    _timer = Timer(debounce, () async {
      final r = await reverse(p);
      if (_gone || seq != _seq) return;
      _resolving = false;
      _resolved = r?.address.trim() ?? '';
      _areaId = r?.areaId;
      if (!_edited) text.text = _resolved;
      notifyListeners();
    });
  }

  /// The person typed in the address field. An emptied field follows the pin again at its next move.
  void typed(String v) {
    _edited = v.trim().isNotEmpty;
    notifyListeners();
  }

  void takeResolved() {
    text.text = _resolved;
    _edited = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    _timer?.cancel();
    text.dispose();
    super.dispose();
  }
}

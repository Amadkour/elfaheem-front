// lib/design/map_picker/app_place.dart — what the map picker answers: a point, its address text, and the catalog area
// the server matched to it (D-2230).
library;

import 'package:flutter/foundation.dart';

@immutable
class AppPlace {
  const AppPlace({required this.lat, required this.lng, this.address = '', this.areaId});

  final double lat, lng;

  /// What the person confirmed: the resolved address, or their own correction of it.
  final String address;

  /// The `geo_areas` id the server matched, or null when it was not sure. A form adopts it only while no area is chosen.
  final int? areaId;

  @override
  bool operator ==(Object other) =>
      other is AppPlace && other.lat == lat && other.lng == lng && other.address == address && other.areaId == areaId;

  @override
  int get hashCode => Object.hash(lat, lng, address, areaId);

  @override
  String toString() => 'AppPlace($lat, $lng, "$address", area: $areaId)';
}

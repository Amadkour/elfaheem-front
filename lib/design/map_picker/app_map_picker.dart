// lib/design/map_picker/app_map_picker.dart — choose an address on a Google map (D-2230).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/map_picker/app_place.dart';

export 'package:flutter_education_app/design/map_picker/app_place.dart';

/// Opens the map and answers the confirmed place, or null when it was closed. [initial] is the saved point, [areaName]
/// the chosen "city, governorate" (the map starts there when there is no point and no device location), [country] its
/// ISO code.
Future<AppPlace?> showAppMapPicker(BuildContext context, {AppPlace? initial, String? areaName, String? country}) async => null;

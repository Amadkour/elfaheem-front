// lib/features/sessions/material/video_numbers.dart — the number of each video inside its module (C2).
//
// ONE helper for every place that lists a module's videos (the teacher's card, the student's lesson page, the subject
// panel, the player's lecture list): 1, 2, 3 in the order of the list given, videos and finished recordings only.
// Files, links, pictures and a recording still being made get no number. A reorder renumbers because the list is.
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/sessions/material/session_material_model.dart';

/// Does [m] count as a numbered video (a video or a finished recording)?
bool isNumberedVideo(SessionMaterialModel m) =>
    m.type == SessionMaterialType.video || m.type == SessionMaterialType.recorded;

/// Material id → its video number (1-based), in list order. A material that is not a video is not in the map.
Map<int, int> videoNumbers(List<SessionMaterialModel> materials) {
  final out = <int, int>{};
  for (final m in materials) {
    if (isNumberedVideo(m)) out[m.id] = out.length + 1;
  }
  return out;
}

/// The number as drawn: "1" in Latin digits, "١" in Arabic-Indic (never zero padded).
String videoNumberLabel(int n) => appDigits('$n');

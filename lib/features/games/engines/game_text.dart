// lib/features/games/engines/game_text.dart — how a typed or rebuilt answer is compared (D-1583): the tashkeel
// (harakat, tanween, shadda, sukun, the dagger alef, Quranic marks) and the tatweel are dropped, the alef forms
// (alef with hamza above / below, madda, wasla) become a bare alef, Latin letters are lower-cased and the spaces
// collapse. Nothing else is folded (taa marbuta and haa stay different: they are different words).
library;

bool _isMark(int c) =>
    (c >= 0x0610 && c <= 0x061A) ||
    (c >= 0x064B && c <= 0x065F) ||
    c == 0x0670 ||
    (c >= 0x06D6 && c <= 0x06DC) ||
    (c >= 0x06DF && c <= 0x06E8) ||
    (c >= 0x06EA && c <= 0x06ED) ||
    c == 0x0640; // tatweel

bool _isAlefForm(int c) => c == 0x0622 || c == 0x0623 || c == 0x0625 || c == 0x0671 || c == 0x0672 || c == 0x0673;

/// [s] in the comparable form described above.
String gameNormalize(String s) {
  final out = StringBuffer();
  var space = false;
  for (final c in s.trim().toLowerCase().runes) {
    if (_isMark(c)) continue;
    if (c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D || c == 0xA0) {
      space = true;
      continue;
    }
    if (space && out.isNotEmpty) out.write(' ');
    space = false;
    out.writeCharCode(_isAlefForm(c) ? 0x0627 : c);
  }
  return out.toString();
}

/// True when [given] and [expected] are the same answer once normalized (an empty answer is never right).
bool gameSameAnswer(String given, String expected) {
  final g = gameNormalize(given);
  return g.isNotEmpty && g == gameNormalize(expected);
}

/// True when [s] carries Arabic harakat, tanween, shadda or sukun (the marks a case-ending item tests).
bool gameHasHarakat(String s) => s.runes.any((c) => c >= 0x064B && c <= 0x0652);

/// The letters of [s] in the [gameNormalize] form, each with the set of marks typed on it (tatweel dropped).
List<(int, Set<int>)> _clusters(String s) {
  final out = <(int, Set<int>)>[];
  var space = false;
  for (final c in s.trim().toLowerCase().runes) {
    if (c == 0x0640) continue;
    if (_isMark(c)) {
      if (out.isNotEmpty) out.last.$2.add(c);
      continue;
    }
    if (c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D || c == 0xA0) {
      space = true;
      continue;
    }
    if (space && out.isNotEmpty) out.add((0x20, <int>{}));
    space = false;
    out.add((_isAlefForm(c) ? 0x0627 : c, <int>{}));
  }
  return out;
}

/// A typed fill-blank answer (review G0-7). The letters are compared as in [gameSameAnswer], so typing without marks
/// (or leaving some out) is still right, as the shared grading vectors require. But when [expected] carries harakat,
/// every mark the learner DID type must be one the answer has on that letter: the case ending is what such an item
/// tests, so العلمَ typed for العلمُ is wrong. The server's fill_blank grader (`games_config.grade`) must apply the
/// same rule, or such a ranked play is refused as `grade_mismatch`.
bool gameSameTyped(String given, String expected) {
  if (!gameSameAnswer(given, expected)) return false;
  if (!gameHasHarakat(expected)) return true;
  final g = _clusters(given), e = _clusters(expected);
  if (g.length != e.length) return false;
  for (var k = 0; k < g.length; k++) {
    if (!e[k].$2.containsAll(g[k].$2)) return false;
  }
  return true;
}

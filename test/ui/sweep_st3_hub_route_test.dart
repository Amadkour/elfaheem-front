// A reload on an inner address of a learning hub opens the hub's tab (sweep st3), never the loading fallback.
import 'package:flutter_education_app/core/routing/app_routes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('hubTabOf maps the hubs inner addresses to their tab', () {
    expect(AppRoutes.hubTabOf('/games/wardrobe'), 'games');
    expect(AppRoutes.hubTabOf('/games/champions'), 'games');
    expect(AppRoutes.hubTabOf('/games/hubs/quran'), 'games');
    expect(AppRoutes.hubTabOf('/nahw/review'), 'nahw');
    expect(AppRoutes.hubTabOf('/quran/today/session'), 'quran');
    expect(AppRoutes.hubTabOf('/teachers/7'), 'teachers');
    expect(AppRoutes.hubTabOf('/packages/3'), 'teachers');
    expect(AppRoutes.hubTabOf('/games'), isNull);
    expect(AppRoutes.hubTabOf('/inbox/x'), isNull);
    expect(AppRoutes.hubTabOf(null), isNull);
  });

  test('the pages that have their own route still match first', () {
    expect(AppRoutes.match('/games/progress')?.id, 'games.progress');
    expect(AppRoutes.match('/games/12')?.id, 'games.play');
    expect(AppRoutes.match('/games/wardrobe')?.intParam('gameId'), isNull);
  });
}

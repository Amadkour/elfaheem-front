// QA flow F17: a guest from the landing page to a paid seat. The pieces of the path that need no server:
// the landing link, the "book this package" intent across the sign-in, and what drops it.
import 'package:flutter_education_app/core/routing/pending_intent.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/onboarding/start_route.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PendingIntent.clock = DateTime.now;
  });

  test('the landing course link opens one course', () {
    final r = ExploreRequest.parse('/explore?course=12&lang=ar');
    expect(ExploreRequest.matches('/explore?course=12'), isTrue);
    expect(r.course, 12);
    expect(r.lang, 'ar');
    expect(ExploreRequest.parse('/explore?course=x').course, isNull);
  });

  test('a package intent resumes as that course with that package, once', () async {
    await PendingIntent.save(PendingIntent.forPackage('7', 3));
    PendingIntent? got;
    expect(await PendingIntent.resume((i) async => got = i), isTrue);
    expect(got!.id, '7');
    expect(got!.packageId, 3);
    expect(await PendingIntent.peek(), isNull, reason: 'consumed before the course opens');
    expect(PendingIntent.takeResumedPackage('7'), 3);
    expect(await PendingIntent.resume((_) async {}), isFalse, reason: 'never twice');
  });

  test('a new landing visit as a guest drops the earlier intent', () async {
    await PendingIntent.save(PendingIntent.forPackage('7', 3));
    GuestState.instance.start();
    await Future<void>.delayed(Duration.zero);
    expect(await PendingIntent.peek(), isNull);
    GuestState.instance.stop();
  });

  test('an intent older than two hours is dropped (a long registration)', () async {
    final t0 = DateTime(2026, 12, 25, 10);
    PendingIntent.clock = () => t0;
    await PendingIntent.save(PendingIntent.forPackage('7', 3));
    PendingIntent.clock = () => t0.add(const Duration(hours: 2, minutes: 1));
    expect(await PendingIntent.take(), isNull);
    expect(PendingIntent.takeResumedPackage('7'), isNull);
  });
}

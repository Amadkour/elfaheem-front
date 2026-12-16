import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the gov-org activation link is off until the server says some organization has it on (D-2721)', () {
    expect(AppConfig.govOrgActivation, isFalse);
  });
}

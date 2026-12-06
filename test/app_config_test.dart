import 'package:flutter_test/flutter_test.dart';
import 'package:shjj/config/app_config.dart';

void main() {
  test('api configuration uses the production domain', () {
    expect(AppConfig.apiBaseUrl, 'https://shjj.makcabxa02y.icu');
    expect(
      AppConfig.apiUri('v1/records').toString(),
      'https://shjj.makcabxa02y.icu/v1/records',
    );
    expect(
      AppConfig.apiUri('/v1/contacts').toString(),
      'https://shjj.makcabxa02y.icu/v1/contacts',
    );
  });
}

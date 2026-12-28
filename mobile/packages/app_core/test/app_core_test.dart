import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  AppEnvironment resolve(String flavor, [String url = '']) => AppEnvironment.resolve(flavorName: flavor, apiUrl: url, appVersion: '1');

  test('staging never falls back to production', () => expect(() => resolve('staging'), throwsStateError));
  test('only development may use http', () {
    expect(() => resolve('production', 'http://x/api/v1'), throwsStateError);
    expect(resolve('development', 'http://x/api/v1').apiBaseUrl, 'http://x/api/v1');
  });
  test('production defaults to the live HTTPS server', () => expect(resolve('production').apiBaseUrl, startsWith('https://')));
}

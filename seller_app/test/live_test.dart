import 'package:flutter_test/flutter_test.dart';
import 'package:seller_app/api.dart';

void main() {
  test('login/register against live server (storage failures tolerated)', () async {
    final api = Api('https://fashion-saas.onrender.com');
    final email = 'apk${DateTime.now().millisecondsSinceEpoch}@example.com';
    await api.register(email, 'LiveCheck#2026');
    expect(api.signedIn, true);
    final stores = await api.call('GET', '/v1/stores');
    expect(stores, isNotNull);
    await api.login(email, 'LiveCheck#2026');
    expect(api.signedIn, true);
  }, timeout: const Timeout(Duration(seconds: 120)), tags: ['live']);
}

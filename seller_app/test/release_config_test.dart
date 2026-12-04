import 'package:flutter_test/flutter_test.dart';
import 'package:seller_app/main.dart';

// Release-build guard: the app a user installs must point at the live server.
// v1.0.0 shipped with the emulator default (http://10.0.2.2:3000) because the
// build ran without --dart-define=API_BASE; this test fails the suite if the
// compiled default is ever anything but the live URL again.
void main() {
  test('release default base URL is the live server', () {
    expect(defaultBase, liveBase);
    expect(defaultBase, startsWith('https://'));
    expect(isDevAddress(defaultBase), isFalse);
  });

  test('isDevAddress flags emulator and LAN addresses only', () {
    for (final bad in [
      'http://10.0.2.2:3000', 'http://10.0.2.2:48720', 'http://127.0.0.1:3000',
      'http://localhost:3000', 'http://192.168.1.10:3000', 'http://10.1.2.3',
      'http://172.20.0.2:3000',
    ]) {
      expect(isDevAddress(bad), isTrue, reason: bad);
    }
    for (final good in [
      'https://fashion-saas.onrender.com', 'https://api.example.com',
    ]) {
      expect(isDevAddress(good), isFalse, reason: good);
    }
  });
}

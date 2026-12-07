import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shop_link/api.dart';

void main() {
  test('three calls at token expiry share ONE refresh and all succeed', () async {
    var refreshes = 0;
    final c = MockClient((r) async {
      if (r.url.path == '/v1/auth/refresh') { refreshes++; await Future<void>.delayed(const Duration(milliseconds: 30)); return http.Response(jsonEncode({'access_token': 'new', 'refresh_token': 'r2'}), 200); }
      if (r.headers['authorization'] == 'Bearer new') return http.Response(jsonEncode({'ok': true}), 200);
      return http.Response('{"error":"unauthorized"}', 401);
    });
    final a = Api('https://x.test', client: c);
    await a.write('access', 'old'); await a.write('refresh', 'r1'); await a.restore();
    final out = await Future.wait([a.call('GET', '/a'), a.call('GET', '/b'), a.call('GET', '/c')]);
    expect(out.length, 3);
    expect(refreshes, 1);
    expect(a.signedIn, true);
  });

  test('a dead session (refresh says 401) signs out once and tells the app', () async {
    var ended = 0;
    final c = MockClient((r) async => http.Response('{"error":"unauthorized"}', 401));
    final a = Api('https://x.test', client: c)..onSessionEnded = () => ended++;
    await a.write('access', 'old'); await a.write('refresh', 'r1'); await a.restore();
    await expectLater(a.call('GET', '/a'), throwsA(isA<ApiError>()));
    expect(a.signedIn, false);
    expect(ended, 1);
  });

  test('a network failure during refresh keeps the session', () async {
    final c = MockClient((r) async {
      if (r.url.path == '/v1/auth/refresh') throw http.ClientException('offline');
      return http.Response('{"error":"unauthorized"}', 401);
    });
    final a = Api('https://x.test', client: c);
    await a.write('access', 'old'); await a.write('refresh', 'r1'); await a.restore();
    await expectLater(a.call('GET', '/a'), throwsA(isA<ApiError>()));
    expect(a.signedIn, true);
  });
}

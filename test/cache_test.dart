import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shop_link/api.dart';

void main() {
  setUpAll(() => FlutterSecureStorage.setMockInitialValues({}));
  test('a GET answer is remembered, and any write clears it', () async {
    var n = 0;
    final api = Api('https://x.test', client: MockClient((r) async {
      n++;
      return http.Response(jsonEncode({'v': n}), 200, headers: {'content-type': 'application/json'});
    }));
    expect(api.peek('/a'), isNull);
    await api.call('GET', '/a');
    expect((api.peek('/a') as Map)['v'], 1);
    await api.call('POST', '/a', {'x': 1});
    expect(api.peek('/a'), isNull);
    await api.call('GET', '/a');
    await api.logout();
    expect(api.peek('/a'), isNull);
  });
}

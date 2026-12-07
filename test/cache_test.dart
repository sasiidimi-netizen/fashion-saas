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

  test('saved answers survive a restart and are wiped on logout', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final mk = MockClient((r) async => http.Response(jsonEncode({'orders': [1]}), 200, headers: {'content-type': 'application/json'}));
    final a = Api('https://x.test', client: mk);
    await a.call('GET', '/v1/stores/s1/lite/orders');
    await Future.delayed(const Duration(milliseconds: 50));
    final b = Api('https://x.test', client: mk);
    await b.restore();
    expect((b.peek('/v1/stores/s1/lite/orders') as Map)['orders'], [1]);
    await b.logout();
    final c = Api('https://x.test', client: mk);
    await c.restore();
    expect(c.peek('/v1/stores/s1/lite/orders'), isNull);
  });

  test('offline: saved answer is served with a banner state, no cache gives a clear error, writes say not saved', () async {
    var down = false;
    final api = Api('https://x.test', client: MockClient((r) async {
      if (down) throw http.ClientException('Failed host lookup');
      return http.Response(jsonEncode({'v': 1}), 200, headers: {'content-type': 'application/json'});
    }));
    await api.call('GET', '/a');
    down = true;
    expect((await api.call('GET', '/a') as Map)['v'], 1);
    expect(api.status.value, 1);
    await expectLater(api.call('GET', '/never'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'no_internet')));
    await expectLater(api.call('POST', '/a', {}), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'no_internet_write')));
    down = false;
    var back = 0;
    api.reconnected.addListener(() => back++);
    await api.call('GET', '/a');
    expect(api.status.value, 0);
    expect(back, 1);
  });
}

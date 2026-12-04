import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

const liveBase = 'https://fashion-saas.onrender.com';

class ApiError implements Exception {
  ApiError(this.status, this.code);
  final int status;
  final String code;
  @override
  String toString() => code;
}

String rupees(num paise) {
  final p = paise.toInt();
  final whole = p ~/ 100, frac = p % 100;
  final s = whole.toString();
  var out = s;
  if (s.length > 3) {
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    out = '${parts.join(',')},${s.substring(s.length - 3)}';
  }
  return 'Rs $out${frac == 0 ? '' : '.${frac.toString().padLeft(2, '0')}'}';
}

int? parseRupees(String input) {
  final t = input.replaceAll(',', '').replaceAll('Rs', '').trim();
  if (!RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(t)) return null;
  final parts = t.split('.');
  final frac = parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0;
  final v = int.parse(parts[0]) * 100 + frac;
  return v < 100 ? null : v;
}

/// Small client for the Shop Link server. Tokens are kept in secure storage.
class Api {
  Api(this.base, {http.Client? client, FlutterSecureStorage? storage})
      : _c = client ?? http.Client(),
        _s = storage ?? const FlutterSecureStorage();
  final String base;
  final http.Client _c;
  final FlutterSecureStorage _s;
  final Map<String, String> _mem = {};
  String? _access, _refresh;

  bool get signedIn => _refresh != null;

  Future<String?> read(String k) async {
    try { return await _s.read(key: k) ?? _mem[k]; } catch (_) { return _mem[k]; }
  }
  Future<void> write(String k, String? v) async {
    if (v == null) { _mem.remove(k); } else { _mem[k] = v; }
    try { v == null ? await _s.delete(key: k) : await _s.write(key: k, value: v); } catch (_) {}
  }

  Future<void> restore() async {
    _access = await read('access');
    _refresh = await read('refresh');
  }

  Future<void> _save(Map j) async {
    _access = j['access_token'] as String?;
    _refresh = j['refresh_token'] as String?;
    await write('access', _access);
    await write('refresh', _refresh);
  }

  Future<void> logout() async {
    _access = _refresh = null;
    await write('access', null);
    await write('refresh', null);
  }

  Future<http.Response> _send(String method, String path, Object? body, {Uint8List? bytes, String? type, bool retry = true}) async {
    http.Response? got;
    for (var i = 0; i < 2 && got == null; i++) {
      try {
        final req = http.Request(method, Uri.parse('$base$path'));
        req.headers['content-type'] = type ?? 'application/json';
        if (_access != null) req.headers['authorization'] = 'Bearer $_access';
        if (bytes != null) { req.bodyBytes = bytes; } else if (body != null) { req.body = jsonEncode(body); }
        got = await http.Response.fromStream(await _c.send(req).timeout(const Duration(seconds: 70)));
      } on TimeoutException {
        if (i == 1) rethrow;
      }
    }
    final res = got!;
    if (res.statusCode == 401 && retry && _refresh != null && !path.startsWith('/v1/auth/')) {
      final r = await _c.post(Uri.parse('$base/v1/auth/refresh'), headers: {'content-type': 'application/json'}, body: jsonEncode({'refresh_token': _refresh}));
      if (r.statusCode == 200) {
        await _save(jsonDecode(r.body) as Map);
        return _send(method, path, body, bytes: bytes, type: type, retry: false);
      }
      await logout();
    }
    return res;
  }

  Future<dynamic> call(String method, String path, [Object? body]) => _finish(_send(method, path, body));
  Future<dynamic> upload(String path, Uint8List bytes) => _finish(_send('POST', path, null, bytes: bytes, type: 'image/jpeg'));

  Future<dynamic> _finish(Future<http.Response> f) async {
    final res = await f;
    dynamic j;
    try { j = res.body.isEmpty ? {} : jsonDecode(res.body); } catch (_) { j = {}; }
    if (res.statusCode >= 400) throw ApiError(res.statusCode, (j is Map ? j['error'] as String? : null) ?? 'http_${res.statusCode}');
    return j;
  }

  Future<void> login(String email, String pw) async => _save(await call('POST', '/v1/auth/login', {'email': email, 'password': pw}) as Map);
  Future<void> register(String email, String pw) async => _save(await call('POST', '/v1/auth/register', {'email': email, 'password': pw}) as Map);
}

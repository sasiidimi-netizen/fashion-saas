import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

const liveBase = 'https://shopmate-workers.uw1o5j.workers.dev';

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

/// Small client for the Shopmate server. Tokens are kept in secure storage.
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
    // Screens open with the last answers saved on this phone, then refresh behind them.
    try {
      final idx = await read('cache_index');
      if (idx != null) {
        for (final p in (jsonDecode(idx) as List).cast<String>()) {
          _onDisk.add(p);
          final v = await read('c:$p');
          if (v != null) { try { _seen[p] = jsonDecode(v); } catch (_) {} }
        }
      }
    } catch (_) {}
    // A free server sleeps when idle. Waking it now, while the app opens, saves the wait on the first real screen.
    unawaited(_c.get(Uri.parse('$base/health')).timeout(const Duration(seconds: 60)).then((_) {}, onError: (_) {}));
  }

  Future<void> _save(Map j) async {
    _access = j['access_token'] as String?;
    _refresh = j['refresh_token'] as String?;
    await write('access', _access);
    await write('refresh', _refresh);
  }

  Future<void> logout() async {
    _access = _refresh = null;
    _seen.clear();
    for (final p in _onDisk.toList()) { await write('c:$p', null); }
    _onDisk.clear();
    await write('cache_index', null);
    await write('access', null);
    await write('refresh', null);
  }

  /// Called when the server says the saved session is dead, so the app can go back to the sign-in screen.
  void Function()? onSessionEnded;
  Future<bool>? _refreshing;
  // One refresh at a time: the server accepts each refresh token once, so parallel calls must share one refresh.
  Future<bool> _refreshOnce() => _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  Future<bool> _doRefresh() async {
    final used = _refresh;
    try {
      final r = await _c.post(Uri.parse('$base/v1/auth/refresh'), headers: {'content-type': 'application/json'}, body: jsonEncode({'refresh_token': used})).timeout(const Duration(seconds: 40));
      if (r.statusCode == 200) { await _save(jsonDecode(r.body) as Map); return true; }
      if (r.statusCode == 401 && _refresh == used) { await logout(); onSessionEnded?.call(); } // only a real "session is dead" answer signs him out
    } catch (_) {/* network or restart: keep the session, the next try works */}
    return false;
  }

  Future<http.Response> _send(String method, String path, Object? body, {Uint8List? bytes, String? type, bool retry = true}) async {
    http.Response? got;
    for (var i = 0; i < 2 && got == null; i++) {
      try {
        final req = http.Request(method, Uri.parse('$base$path'));
        if (bytes != null || body != null) req.headers['content-type'] = type ?? 'application/json';
        if (_access != null) req.headers['authorization'] = 'Bearer $_access';
        if (bytes != null) { req.bodyBytes = bytes; } else if (body != null) { req.body = jsonEncode(body); }
        got = await http.Response.fromStream(await _c.send(req).timeout(Duration(seconds: method == 'GET' ? 35 : 70)));
      } on TimeoutException {
        if (i == 1 || bytes != null || method != 'GET') rethrow; // only reads are repeated: never send an upload or a create twice
      }
    }
    var res = got!;
    if (method == 'GET' && (res.statusCode == 502 || res.statusCode == 503 || res.statusCode == 504)) {
      // The free server can be restarting for a minute: wait and ask once more before showing an error.
      await Future.delayed(const Duration(seconds: 4));
      try {
        final r2 = http.Request('GET', Uri.parse('$base$path'));
        if (_access != null) r2.headers['authorization'] = 'Bearer $_access';
        res = await http.Response.fromStream(await _c.send(r2).timeout(const Duration(seconds: 40)));
      } catch (_) {}
    }
    if (res.statusCode == 401 && retry && _refresh != null && !path.startsWith('/v1/auth/')) {
      if (await _refreshOnce()) return _send(method, path, body, bytes: bytes, type: type, retry: false);
    }
    return res;
  }

  // Last good answer for each GET, kept in memory: screens show it at once and refresh behind it.
  final Map<String, dynamic> _seen = {};
  dynamic peek(String path) => _seen[path];
  Future<dynamic> call(String method, String path, [Object? body]) async {
    final j = await _finish(_send(method, path, body));
    if (method == 'GET') {
      _seen[path] = j;
      if (_persist.hasMatch(path)) { _disk(path, j); }
    } else if (!path.startsWith('/v1/auth/')) { _seen.clear(); }
    return j;
  }

  static final _persist = RegExp(r'/lite(/products|/settings|/orders|/dashboard)?$');
  final Set<String> _onDisk = {};
  void _disk(String path, dynamic j) {
    try {
      write('c:$path', jsonEncode(j));
      if (_onDisk.add(path)) { write('cache_index', jsonEncode(_onDisk.toList())); }
    } catch (_) {}
  }
  Future<dynamic> upload(String path, Uint8List bytes) async => _finish(_send('POST', path, null, bytes: await photoForUpload(bytes), type: 'image/jpeg'));

  Future<dynamic> _finish(Future<http.Response> f) async {
    final res = await f;
    dynamic j;
    try { j = res.body.isEmpty ? {} : jsonDecode(res.body); } catch (_) { j = {}; }
    if (res.statusCode >= 400) throw ApiError(res.statusCode, (j is Map ? j['error'] as String? : null) ?? 'http_${res.statusCode}');
    return j;
  }

  Future<void> login(String email, String pw) async => _save(await call('POST', '/v1/auth/login', {'email': email, 'password': pw}) as Map);
  Future<void> loginGoogle(String idToken) async => _save(await call('POST', '/v1/auth/google', {'id_token': idToken}) as Map);
  Future<void> register(String email, String pw) async => _save(await call('POST', '/v1/auth/register', {'email': email, 'password': pw}) as Map);
}

/// The server accepts JPEG, PNG and WebP only. Anything else a phone gallery can hand over
/// (GIF, BMP, HEIC on some phones) is turned into a PNG at 1600 px wide first.
bool isUploadable(Uint8List b) {
  if (b.length < 12) return false;
  if (b[0] == 0xff && b[1] == 0xd8 && b[2] == 0xff) return true;
  if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4e && b[3] == 0x47) return true;
  return b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 && b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50;
}

Future<Uint8List> photoForUpload(Uint8List b) async {
  if (isUploadable(b)) return b;
  try {
    final codec = await ui.instantiateImageCodec(b, targetWidth: 1600);
    final img = (await codec.getNextFrame()).image;
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    if (d == null) throw StateError('no data');
    return d.buffer.asUint8List();
  } catch (_) {
    throw ApiError(415, 'unsupported_type');
  }
}

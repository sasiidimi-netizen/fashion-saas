import 'fixture.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show ValueNotifier;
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

/// Build number of this app. Keep in step with flutter.versionCode.
const int kBuildCode = 89; // the release constant; the next APK should report the version it was built as
/// The build code this app compares against the server. Preview builds take it from the page URL so the
/// update cases can be shown without a new APK; the release build uses the constant above.
int get buildCode => kFixture ? fixtureBuildCode() : kBuildCode;
const String kBuildName = '2.16.7';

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

  bool get signedIn => kFixture || _refresh != null;

  Future<String?> read(String k) async {
    try { return await _s.read(key: k) ?? _mem[k]; } catch (_) { return _mem[k]; }
  }
  Future<void> write(String k, String? v) async {
    if (v == null) { _mem.remove(k); } else { _mem[k] = v; }
    try { v == null ? await _s.delete(key: k) : await _s.write(key: k, value: v); } catch (_) {}
  }

  Future<void> restore() async {
    // Three reads at once (one secure-storage round trip each), and the whole answer cache is a single entry.
    final r = await Future.wait([read('access'), read('refresh'), read('cache_blob')]);
    _access = r[0];
    _refresh = r[1];
    // Screens open with the last answers saved on this phone, then refresh behind them.
    try {
      if (r[2] != null) (jsonDecode(r[2]!) as Map).forEach((k, v) { _seen[k as String] = v; });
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

  /// Forget every saved answer (memory and phone) while staying signed in, e.g. after the shop is deleted.
  void forgetCache() {
    _seen.clear();
    _onDisk.clear();
    write('cache_blob', null);
  }

  Future<void> logout() async {
    _access = _refresh = null;
    _seen.clear();
    _onDisk.clear();
    await write('cache_blob', null);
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
  /// 0 = connected, 1 = this phone has no internet, 2 = the server is not answering. Drives the "showing saved data" banner.
  final ValueNotifier<int> status = ValueNotifier(0);
  /// Bumped when the connection comes back, so screens reload by themselves.
  final ValueNotifier<int> reconnected = ValueNotifier(0);
  Timer? _probe;
  /// True while the retry probe is ticking, so a test can prove nothing keeps running.
  bool get probing => _probe != null;
  void _down(int s) {
    if (status.value != s) status.value = s;
    _probe ??= Timer.periodic(const Duration(seconds: 6), (_) => _ping());
  }
  Future<void> _ping() async {
    try {
      final r = await _c.get(Uri.parse('$base/health')).timeout(const Duration(seconds: 8));
      if (r.statusCode == 200) {
        _up();
      } else {
        status.value = 2;
      }
    } on TimeoutException { status.value = 2; } catch (_) { status.value = 1; }
  }
  void _up() {
    _probe?.cancel();
    _probe = null;
    if (status.value == 0) return;
    // An edge, not a level: this fires only when the phone was down and an answer came back. It used
    // to fire whenever any request succeeded after any failure, so one failing endpoint beside a
    // healthy one reloaded the whole app forever and it stopped drawing frames.
    status.value = 0;
    reconnected.value++;
  }

  /// A store delete running behind the screen. Every other call waits for it so a new store never races it.
  Future<void>? pendingDelete;

  Future<dynamic> call(String method, String path, [Object? body]) async {
    if (kFixture) return fixtureReply(method, path, body);
    final pd = pendingDelete;
    if (pd != null && !path.contains('/lite/delete')) await pd;
    dynamic j;
    try {
      j = await _finish(_send(method, path, body));
    } on ApiError catch (e) {
      if (e.status >= 500 && e.status < 600) {
        // The server answered, so this phone is connected: one endpoint failing is not a dead link.
        // Treating it as one is what let a single failing request and a healthy one drive the
        // reconnect signal back and forth, reloading the whole app on every pass.
        _up();
        if (method == 'GET' && _seen.containsKey(path)) return _seen[path];
        throw ApiError(e.status, method == 'GET' ? 'server_down' : 'server_down_write');
      }
      if (e.status == 0) rethrow;
      _up();
      rethrow;
    } on TimeoutException {
      _down(2);
      if (method == 'GET' && _seen.containsKey(path)) return _seen[path];
      throw ApiError(0, method == 'GET' ? 'timeout' : 'timeout_write');
    } catch (e) {
      if (e is ApiError) rethrow;
      _down(1);
      if (method == 'GET' && _seen.containsKey(path)) return _seen[path];
      throw ApiError(0, method == 'GET' ? 'no_internet' : 'no_internet_write');
    }
    _up();
    if (method == 'GET') {
      _seen[path] = j;
      if (_persist.hasMatch(path)) { _disk(path, j); }
    } else if (!path.startsWith('/v1/auth/')) { _seen.clear(); }
    return j;
  }

  static final _persist = RegExp(r'(/v1/stores|/lite(/products|/settings|/orders|/dashboard)?)$');
  final Set<String> _onDisk = {};
  bool _blobQueued = false;
  void _disk(String path, dynamic j) {
    _onDisk.add(path);
    if (_blobQueued) return; // answers that land in the same moment share one write
    _blobQueued = true;
    scheduleMicrotask(() {
      _blobQueued = false;
      try { write('cache_blob', jsonEncode({for (final p in _onDisk) if (_seen.containsKey(p)) p: _seen[p]})); } catch (_) {}
    });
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
  Future<void> register(String email, String pw, {String? otp}) async => _save(await call('POST', '/v1/auth/register', {'email': email, 'password': pw, 'otp': ?otp}) as Map);
  Future<void> otpSend(String email) async { await call('POST', '/v1/auth/otp/send', {'email': email}); }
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

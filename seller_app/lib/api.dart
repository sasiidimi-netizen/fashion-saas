import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiError implements Exception {
  final int status;
  final String code;
  ApiError(this.status, this.code);
  @override
  String toString() => code;
}

String rupees(num paise) {
  final p = paise.toInt();
  final whole = p ~/ 100, frac = p % 100;
  final s = whole.toString();
  var out = s;
  if (s.length > 3) {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    out = '${parts.join(',')},$last3';
  }
  return '₹$out${frac == 0 ? '' : '.${frac.toString().padLeft(2, '0')}'}';
}

/// Parses user-typed rupees ("1299", "1,299.50") to integer paise. Null if invalid.
int? parseRupees(String input) {
  final t = input.replaceAll(',', '').trim();
  if (!RegExp(r'^\d{1,9}(\.\d{1,2})?$').hasMatch(t)) return null;
  final parts = t.split('.');
  final frac = parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0;
  return int.parse(parts[0]) * 100 + frac;
}

class Api {
  Api(this.baseUrl, {http.Client? client, FlutterSecureStorage? storage})
      : _c = client ?? http.Client(),
        _s = storage ?? const FlutterSecureStorage();
  String baseUrl;
  final http.Client _c;
  final FlutterSecureStorage _s;
  String? _access, _refresh;
  final Map<String, String> _mem = {};
  final ValueNotifier<String?> status = ValueNotifier<String?>(null);

  Future<String?> _rd(String k) async {
    try { return await _s.read(key: k) ?? _mem[k]; } catch (_) { return _mem[k]; }
  }
  Future<void> _wr(String k, String? v) async {
    if (v == null) { _mem.remove(k); } else { _mem[k] = v; }
    try { v == null ? await _s.delete(key: k) : await _s.write(key: k, value: v); } catch (_) {}
  }

  bool get signedIn => _refresh != null;

  Future<void> restore() async {
    _access = await _rd('access');
    _refresh = await _rd('refresh');
  }

  Future<void> _save(Map j) async {
    _access = j['access_token'];
    _refresh = j['refresh_token'];
    await _wr('access', _access);
    await _wr('refresh', _refresh);
  }

  Future<void> logout() async {
    _access = _refresh = null;
    await _wr('access', null);
    await _wr('refresh', null);
  }

  Future<http.Response> _send(String method, String path, Object? body, {bool retry = true}) async {
    http.Response? got;
    for (var attempt = 0; attempt < 2 && got == null; attempt++) {
      try {
        final req = http.Request(method, Uri.parse('$baseUrl$path'));
        req.headers['content-type'] = 'application/json';
        if (_access != null) req.headers['authorization'] = 'Bearer $_access';
        if (body != null) req.body = jsonEncode(body);
        got = await http.Response.fromStream(await _c.send(req).timeout(const Duration(seconds: 70)));
      } on TimeoutException {
        if (attempt == 1) rethrow;
        status.value = 'Server is waking up, retrying...';
      }
    }
    status.value = null;
    final res = got!;
    if (res.statusCode == 401 && retry && _refresh != null && !path.startsWith('/v1/auth/')) {
      final r = await _c.post(Uri.parse('$baseUrl/v1/auth/refresh'),
          headers: {'content-type': 'application/json'}, body: jsonEncode({'refresh_token': _refresh}));
      if (r.statusCode == 200) {
        await _save(jsonDecode(r.body));
        return _send(method, path, body, retry: false);
      }
      await logout();
    }
    return res;
  }

  Future<dynamic> call(String method, String path, [Object? body]) async {
    final res = await _send(method, path, body);
    dynamic j;
    try {
      j = res.body.isEmpty ? {} : jsonDecode(res.body);
    } catch (_) {
      j = {};
    }
    if (res.statusCode >= 400) throw ApiError(res.statusCode, (j is Map ? j['error'] : null) ?? 'http_${res.statusCode}');
    return j;
  }

  /// GET that returns the raw body text (CSV exports and other non-JSON responses).
  Future<String> callText(String path) async {
    final res = await _send('GET', path, null);
    if (res.statusCode >= 400) {
      String? code;
      try { code = jsonDecode(res.body)['error'] as String?; } catch (_) {}
      throw ApiError(res.statusCode, code ?? 'http_${res.statusCode}');
    }
    return res.body;
  }

  /// Uploads raw image bytes (the server checks the real file type and size).
  Future<dynamic> upload(String path, Uint8List bytes, String contentType) async {
    Future<http.Response> go() async {
      final req = http.Request('POST', Uri.parse('$baseUrl$path'));
      req.headers['content-type'] = contentType;
      if (_access != null) req.headers['authorization'] = 'Bearer $_access';
      req.bodyBytes = bytes;
      return http.Response.fromStream(await _c.send(req).timeout(const Duration(seconds: 90)));
    }
    var res = await go();
    if (res.statusCode == 401 && _refresh != null) {
      await call('GET', '/v1/stores'); // triggers the refresh path
      res = await go();
    }
    dynamic j;
    try { j = res.body.isEmpty ? {} : jsonDecode(res.body); } catch (_) { j = {}; }
    if (res.statusCode >= 400) throw ApiError(res.statusCode, (j is Map ? j['error'] : null) ?? 'http_${res.statusCode}');
    return j;
  }

  Future<void> login(String email, String pw) async => _save(await call('POST', '/v1/auth/login', {'email': email, 'password': pw}));
  Future<void> register(String email, String pw) async => _save(await call('POST', '/v1/auth/register', {'email': email, 'password': pw}));
}

String friendly(Object e) {
  if (e is ApiError) {
    switch (e.code) {
      case 'bad_credentials': return 'Wrong email or password.';
      case 'email_taken': return 'That email is already registered.';
      case 'slug_taken': return 'That store address is taken.';
      case 'stale_version': return 'Someone else changed this. Reload and try again.';
      case 'insufficient_stock': return 'Not enough free stock for that change.';
      case 'illegal_transition': return 'That order step is not allowed now.';
      case 'duplicate_sku_or_option': return 'SKU or size/colour already exists.';
      case 'invalid': return 'Please check the values you entered.';
      case 'forbidden': return 'Your role cannot do this.';
      case 'unsupported_type': return 'Use a JPEG, PNG or WebP photo.';
      case 'too_large': return 'That photo is too large (8 MB max).';
      case 'too_many_images': return 'A product can have up to 10 photos.';
      case 'media_unavailable': return 'Photo upload is not set up on the server yet.';
      case 'media_provider_error': return 'The photo service did not respond. Try again.';
      case 'not_paid': return 'This order has no paid online payment to refund.';
      case 'exceeds_paid': return 'That is more than is left to refund.';
      case 'already_refunded': return 'This order is already fully refunded.';
      case 'not_found': return 'That item no longer exists. Go back and refresh.';
      case 'unauthorized': return 'Your session ended. Please sign in again.';
      case 'rate_limited': return 'Too many tries. Wait a moment and try again.';
      case 'out_of_stock': return 'An item just ran out of stock.';
      case 'unavailable': return 'An item is no longer available.';
      case 'cod_disabled': return 'Cash on delivery is turned off. Choose another payment method.';
      case 'delivery_unavailable': return 'This store does not deliver to that PIN code.';
      case 'online_unavailable': return 'Online payment is not set up yet.';
      case 'already_completed': return 'This draft already became an order.';
      case 'store_not_published': return 'Publish the store before creating orders.';
      case 'compare_at_below_price': return 'The original price must be higher than the selling price.';
      case 'not_in_lite_plan': return 'This is not part of the Light plan.';
      case 'reference_already_used': return 'That reference number was already sent.';
      case 'too_many_pending': return 'You already have payments waiting for confirmation.';
      case 'already_has_store': return 'This account already has a store.';
      case 'subscription_readonly': return 'Your store is paused. Pay for the Light plan in Account to continue.';
      case 'plan_limit': return 'Your plan limit is reached. Upgrade to add more.';
      case 'has_children': return 'Remove or move the items inside it first.';
      case 'has_products': return 'Move its products to another category first.';
      case 'max_depth': return 'Categories can only go one level deep.';
      case 'already_member': return 'That person is already on your team.';
      case 'invite_expired': return 'That invite has expired.';
      case 'owner_immutable': return 'The owner role cannot be changed.';
      case 'duplicate_sku': return 'That SKU is already used.';
      case 'invalid_phone': return 'Enter a valid 10-digit mobile number.';
      case 'invalid_email': return 'Enter a valid email address.';
      case 'empty_file': return 'That file is empty.';
      case 'too_many_rows': return 'That file has too many rows. Split it and try again.';
      case 'qty_too_high': return 'That quantity is more than allowed.';
      case 'pay_balance_first': return 'Pay your outstanding balance first.';
      case 'ticket_closed': return 'This ticket is closed.';
      case 'returns_off': return 'Returns are turned off in settings.';
      case 'exchanges_off': return 'Exchanges are turned off in settings.';
      case 'not_returnable': return 'This item cannot be returned.';
      case 'exchange_out_of_stock': return 'The replacement size is out of stock.';
    }
    return 'Request failed (${e.code}).';
  }
  final m = '$e'.replaceAll(RegExp(r'\s+'), ' ');
  return 'Cannot reach the server (${e.runtimeType}: ${m.length > 140 ? m.substring(0, 140) : m}). Check your internet and server address.';
}

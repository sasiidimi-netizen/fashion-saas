import 'api.dart';
// Preview-only sample shop. Compiled in only with --dart-define=FIXTURE=true; never set for the live app or the APK.
// A sample shop must never reach a seller's phone. The APK build passes REAL_APP=true, which
// switches the fixture off whatever else a build happens to define; the preview harness does not.
const bool kFixture = bool.fromEnvironment('FIXTURE') && !bool.fromEnvironment('REAL_APP');
const _w = 'https://shopmate-workers.uw1o5j.workers.dev/media/tg/';
const _saree = '${_w}289%3AAgACAgUAAxkDAAIBIWsZeCopdimPtHu-tL7ziQpw1kXTAAIXFWsbWxzJVOajAcI0Vlu7AQADAgADdwADPQQ';
const _kurta = '${_w}291%3AAgACAgUAAxkDAAIBI2sZeDqx7I4kMQQmVqsStuNpBFkJAAIZFWsbWxzJVIQ37bl3sZWLAQADAgADdwADPQQ';
const _churi = '${_w}290%3AAgACAgUAAxkDAAIBImsZeDPh3zN5mcqRIfOmqndmggYUAAIYFWsbWxzJVAjvvKLCebA_AQADAgADdwADPQQ';

// The sample shop's categories, so the category strip has real tabs to filter with.
const List<Map<String, dynamic>> _cats = [
  {'id': 'c1', 'name': 'Sarees', 'position': 1},
  {'id': 'c2', 'name': 'Kurta sets', 'position': 2},
  {'id': 'c3', 'name': 'Dupattas', 'position': 3},
];

Map<String, dynamic> _p(String id, String t, int price, int cmp, int? stock, String? img, [String? cat]) => {
      'id': id, 'title': t, 'price_paise': price * 100, 'compare_at_paise': cmp * 100, 'description': 'Sample product', 'sold_out': stock == 0,
      'stock': stock, 'options': ['S', 'M', 'L'], 'colors': [], 'category_id': cat, 'created_at': '2026-12-01T00:00:00Z',
      'image_url': img, 'image_count': img == null ? 0 : 1, 'taps_7d': 3, 'thumb_url': img,
    };

String _ago(int h) => DateTime.now().toUtc().subtract(Duration(hours: h)).toIso8601String();
Map<String, dynamic> _o(int n, String name, String st, int total, List<List<Object>> items, {String? by}) => {
      'id': 'demo-$n', 'number': n, 'customer_name': name, 'customer_phone': '9000000000', 'method': 'delivery', 'address': 'Sample Lane 1, Test Town, Demo State 000000',
      'zone_name': '', 'delivery_fee_paise': 0, 'note': '', 'items': [for (final i in items) {'title': i[0], 'qty': i[1], 'option': i[2], 'unit_price_paise': 0}],
      'total_paise': total * 100, 'status': _orderStatus['demo-$n'] ?? st, 'created_at': _ago(n * 5), 'updated_at': _ago(n * 5), 'confirm_url': 'https://example.invalid/c/demo', 'confirmed_by': by,
      'confirmed_at': null, 'cancel_reason': '', 'cancelled_by': null, 'shipped_at': null, 'delivered_at': null, 'returned_at': null, 'courier': '', 'tracking': '',
    };

// Preview-only mutable state, so the sample shop reacts to taps the way the real one does.
final Map<String, String> _orderStatus = {};
final List<Map<String, dynamic>> _products = [
  _p('1', 'Silk Cotton Blend Saree', 1899, 2399, 5, _saree, 'c1'), _p('2', 'Kalamkari Kurta', 2199, 2799, 15, _kurta, 'c2'),
  _p('3', 'Churidar Set', 1599, 1999, 2, _churi, 'c2'), _p('4', 'Cotton Kurta Set', 1299, 1699, 12, null, 'c2'),
  _p('5', 'Block Print Dupatta', 899, 1299, 3, null, 'c3'), _p('6', 'Anarkali Kurta Set', 3299, 4199, 12, null, 'c2'),
  _p('7', 'Handloom Cotton Saree', 2499, 3199, 0, null), _p('8', 'Kanjivaram Silk Saree', 7499, 8999, 6, null)];

/// The installed build code this preview pretends to run as: ?inst=81 on the page URL.
int fixtureBuildCode() => int.tryParse(Uri.base.queryParameters['inst'] ?? '') ?? 80;

Future<dynamic> fixtureReply(String method, String path, [Object? body]) async {
  final p = path.split('?').first;
  final b = body is Map ? body : const {};
  // Preview hook: ?err=1 on the page URL makes every read fail, so the load-error state
  // on Orders, Products and Settings can be seen and checked without breaking the real app.
  // ?err=1 fails every read; ?err=orders fails only the reads whose path contains "orders".
  // ?slow=1200 holds every read for that many milliseconds, so loading states can be seen.
  final slow = int.tryParse(Uri.base.queryParameters['slow'] ?? '') ?? 0;
  if (slow > 0) await Future<void>.delayed(Duration(milliseconds: slow));
  final errIn = Uri.base.queryParameters['err'];
  if (method == 'GET' && errIn != null && errIn.isNotEmpty && (errIn == '1' || p.contains(errIn))) {
    throw ApiError(503, 'server_down');
  }
  if (method == 'GET' && p.endsWith('/v1/app/version')) {
    // Preview inputs: ?upd=81 says the server offers build 81, ?inst=80 says this build is 80.
    final latest = int.tryParse(Uri.base.queryParameters['upd'] ?? '') ?? 78;
    return {
      'latest_code': latest, 'latest_name': '2.17.0', 'min_code': 0,
      'url': 'https://shopmate.in/update',
      'apk_url': 'https://apk-2169.shopmate-preview.pages.dev/shopmate.apk',
      'apk_sha256': 'abb89a51e6d703c8373b3c432d569a22adccdaec7bdd4c88b2f2b07ed168cb7f',
    };
  }
  if (method == 'POST' && p.contains('/lite/orders/') && p.endsWith('/status')) {
    final id = p.split('/lite/orders/').last.split('/').first;
    final st = b['status'];
    if (st is String) _orderStatus[id] = st;
    return {'ok': true};
  }
  if (method == 'POST' && p.endsWith('/lite/products')) {
    // Preview hook: a title containing "fail" makes the save fail, so the error and retry path can be shown.
    if ('${b['title'] ?? ''}'.toLowerCase().contains('fail')) throw ApiError(503, 'server_down_write');
    final id = b['id'] as String? ?? 'new-${_products.length}';
    _products.insert(0, {
      'id': id, 'title': b['title'], 'price_paise': b['price_paise'], 'compare_at_paise': b['compare_at_paise'],
      'description': b['description'], 'sold_out': b['sold_out'] == true, 'stock': b['stock'],
      'options': b['options'] ?? const [], 'colors': b['colors'] ?? const [], 'category_id': b['category_id'],
      'created_at': DateTime.now().toUtc().toIso8601String(), 'image_url': null, 'image_count': 0,
      'taps_7d': 0, 'thumb_url': null,
    });
    return {'ok': true, 'id': id};
  }
  if (method == 'PATCH' && p.contains('/lite/products/')) {
    if ('${b['title'] ?? ''}'.toLowerCase().contains('fail')) throw ApiError(503, 'server_down_write');
    final id = p.split('/lite/products/').last;
    final i = _products.indexWhere((x) => x['id'] == id);
    if (i >= 0) _products[i] = {..._products[i], ...b};
    return {'ok': true};
  }
  if (method == 'DELETE' && p.contains('/lite/products/')) {
    final id = p.split('/lite/products/').last;
    _products.removeWhere((x) => x['id'] == id);
    return {'ok': true};
  }
  if (method != 'GET') return {'ok': true};
  final orders = [
    _o(5, 'Demo Buyer One', 'new', 3498, [['Silk Cotton Blend Saree', 1, 'Free'], ['Churidar Set', 1, 'M']]),
    _o(4, 'Demo Buyer Two', 'preparing', 2199, [['Kalamkari Kurta', 1, 'L']], by: 'buyer'),
    _o(3, 'Demo Buyer Three', 'preparing', 1599, [['Churidar Set', 1, 'S']], by: 'seller'),
    _o(2, 'Demo Buyer Four', 'on_the_way', 1899, [['Silk Cotton Blend Saree', 1, 'Free']], by: 'buyer'),
    _o(1, 'Demo Buyer Five', 'delivered', 2199, [['Kalamkari Kurta', 1, 'M']], by: 'buyer'),
  ];
  if (p.endsWith('/lite/sales')) {
    final q = Uri.parse('x://x$path').queryParameters;
    final a = DateTime.tryParse(q['from'] ?? '') ?? DateTime.now(), b = DateTime.tryParse(q['to'] ?? '') ?? DateTime.now();
    const amt = [3498, 2199, 1899, 0, 1599, 2199, 0];
    final days = b.difference(a).inDays + 1;
    final tr = [for (var i = 0; i < days; i++) {'day': a.add(Duration(days: i)).toIso8601String().substring(0, 10), 'n': amt[(days - 1 - i) % 7] > 0 ? 1 : 0, 'total_paise': amt[(days - 1 - i) % 7] * 100}];
    return {'from': q['from'], 'to': q['to'], 'total_paise': tr.fold<int>(0, (m, x) => m + (x['total_paise'] as int)), 'orders': tr.fold<int>(0, (m, x) => m + (x['n'] as int)), 'trend': tr};
  }
  if (p == '/v1/stores') return {'stores': [{'id': 'demo-store', 'slug': 'demo-studio', 'name': 'Demo Studio', 'status': 'published', 'role': 'owner'}]};
  if (p == '/v1/app/version') return {};
  if (p.endsWith('/lite/orders')) return {'orders': orders, 'more': false, 'counts': {for (final k in ['new', 'preparing', 'ready', 'on_the_way', 'delivered', 'cancelled', 'returned']) k: orders.where((o) => o['status'] == k).length}, 'today': {'orders': 1, 'total_paise': 349800}};
  if (p.endsWith('/lite/products')) {
    return {'max': 50, 'products': _products};
  }
  if (p.endsWith('/lite/settings')) {
    return {'paused': false, 'notify': true, 'name': 'Demo Studio', 'whatsapp': '9000000000', 'brand_color': '#0D0D0D', 'tagline': 'Sample shop', 'pay_note': '', 'pickup': true, 'delivery': true,
      'hours': null, 'logo_url': null, 'hero_url': null, 'slides': [], 'slideshow': false, 'slideshow_live': false, 'zones': [], 'categories': _cats};
  }
  if (p.endsWith('/lite/dashboard')) {
    return {'week': {'total_paise': 1100000, 'orders': 5}, 'today': {'total_paise': 349800, 'orders': 1}, 'total_orders': 5,
      'trend': [for (var i = 6; i >= 0; i--) {'day': DateTime.now().subtract(Duration(days: i)).toIso8601String().substring(0, 10), 'n': [1, 0, 2, 1, 0, 1, 1][6 - i]}],
      'top_products': [{'title': 'Kalamkari Kurta', 'qty': 2}], 'recent': [for (final o in orders) {'id': o['id'], 'number': o['number'], 'customer_name': o['customer_name'], 'total_paise': o['total_paise'], 'status': o['status'], 'created_at': o['created_at']}],
      'checklist': [{'key': 'products', 'done': true}, {'key': 'brand', 'done': false, 'logo': false, 'cover': false, 'slideshow': false}, {'key': 'payments', 'done': true}, {'key': 'zones', 'done': true}, {'key': 'share', 'done': true}]};
  }
  if (p.endsWith('/lite')) {
    return {'store': {'id': 'demo-store', 'slug': 'demo-studio', 'name': 'Demo Studio', 'logo_url': null, 'whatsapp_number': '9000000000', 'status': 'published'},
      'plan': {'code': 'lite', 'price_paise': 0, 'state': 'trial', 'days_left': 30, 'renews_at': null, 'max_products': 50, 'trial_days': 30, 'paid_days': 30}, 'pay': {'upi_id': '', 'payee': '', 'amount_paise': 0}, 'payments': [], 'taps_7d': 12};
  }
  return {};
}

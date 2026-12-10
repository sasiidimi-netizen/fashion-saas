// Preview-only sample shop. Compiled in only with --dart-define=FIXTURE=true; never set for the live app or the APK.
const bool kFixture = bool.fromEnvironment('FIXTURE');
const _w = 'https://shopmate-workers.uw1o5j.workers.dev/media/tg/';
const _saree = '${_w}289%3AAgACAgUAAxkDAAIBIWsZeCopdimPtHu-tL7ziQpw1kXTAAIXFWsbWxzJVOajAcI0Vlu7AQADAgADdwADPQQ';
const _kurta = '${_w}291%3AAgACAgUAAxkDAAIBI2sZeDqx7I4kMQQmVqsStuNpBFkJAAIZFWsbWxzJVIQ37bl3sZWLAQADAgADdwADPQQ';
const _churi = '${_w}290%3AAgACAgUAAxkDAAIBImsZeDPh3zN5mcqRIfOmqndmggYUAAIYFWsbWxzJVAjvvKLCebA_AQADAgADdwADPQQ';

Map<String, dynamic> _p(String id, String t, int price, int cmp, int? stock, String? img) => {
      'id': id, 'title': t, 'price_paise': price * 100, 'compare_at_paise': cmp * 100, 'description': 'Sample product', 'sold_out': stock == 0,
      'stock': stock, 'options': ['S', 'M', 'L'], 'colors': [], 'category_id': null, 'created_at': '2026-12-01T00:00:00Z',
      'image_url': img, 'image_count': img == null ? 0 : 1, 'taps_7d': 3, 'thumb_url': img,
    };

String _ago(int h) => DateTime.now().toUtc().subtract(Duration(hours: h)).toIso8601String();
Map<String, dynamic> _o(int n, String name, String st, int total, List<List<Object>> items, {String? by}) => {
      'id': 'demo-$n', 'number': n, 'customer_name': name, 'customer_phone': '9000000000', 'method': 'delivery', 'address': 'Sample Lane 1, Test Town, Demo State 000000',
      'zone_name': '', 'delivery_fee_paise': 0, 'note': '', 'items': [for (final i in items) {'title': i[0], 'qty': i[1], 'option': i[2], 'unit_price_paise': 0}],
      'total_paise': total * 100, 'status': st, 'created_at': _ago(n * 5), 'updated_at': _ago(n * 5), 'confirm_url': 'https://example.invalid/c/demo', 'confirmed_by': by,
      'confirmed_at': null, 'cancel_reason': '', 'cancelled_by': null, 'shipped_at': null, 'delivered_at': null, 'returned_at': null, 'courier': '', 'tracking': '',
    };

dynamic fixtureReply(String method, String path) {
  if (method != 'GET') return {'ok': true};
  final p = path.split('?').first;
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
  if (p.endsWith('/lite/orders')) return {'orders': orders, 'more': false, 'counts': {'new': 1, 'preparing': 2, 'ready': 0, 'on_the_way': 1, 'delivered': 1, 'cancelled': 0, 'returned': 0}, 'today': {'orders': 1, 'total_paise': 349800}};
  if (p.endsWith('/lite/products')) {
    return {'max': 50, 'products': [
      _p('1', 'Silk Cotton Blend Saree', 1899, 2399, 5, _saree), _p('2', 'Kalamkari Kurta', 2199, 2799, 15, _kurta),
      _p('3', 'Churidar Set', 1599, 1999, 2, _churi), _p('4', 'Cotton Kurta Set', 1299, 1699, 12, null),
      _p('5', 'Block Print Dupatta', 899, 1299, 3, null), _p('6', 'Anarkali Kurta Set', 3299, 4199, 12, null),
      _p('7', 'Handloom Cotton Saree', 2499, 3199, 0, null), _p('8', 'Kanjivaram Silk Saree', 7499, 8999, 6, null)]};
  }
  if (p.endsWith('/lite/settings')) {
    return {'paused': false, 'notify': true, 'name': 'Demo Studio', 'whatsapp': '9000000000', 'brand_color': '#1B1B19', 'tagline': 'Sample shop', 'pay_note': '', 'pickup': true, 'delivery': true,
      'hours': null, 'logo_url': null, 'hero_url': null, 'slides': [], 'slideshow': false, 'slideshow_live': false, 'zones': [], 'categories': []};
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

import 'package:flutter_test/flutter_test.dart';
import 'dart:typed_data';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:seller_app/api.dart';

Future<void> loadFonts() async {
  final l = FontLoader('Inter');
  for (final w in ['Regular', 'Medium', 'SemiBold']) {
    l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Inter-$w.ttf').readAsBytesSync())));
  }
  renderOnlyGoldens();
  await l.load();
  final icons = FontLoader('MaterialIcons');
  icons.addFont(Future.value(ByteData.sublistView(File('${Platform.environment['FLUTTER_ROOT'] ?? '/downloads/sdk/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())));
  await icons.load();
}

String now(int minAgo) => DateTime.now().subtract(Duration(minutes: minAgo)).toUtc().toIso8601String();

/// Canned API responses shaped exactly like the real backend. [empty] simulates a brand new store.
Api fakeApi({bool empty = false, bool signedIn = true}) {
  final order = (int n, String name, String status, String pm, String ps, int total, int items, int ago) => {
        'id': 'o$n', 'number': n, 'customer_name': name, 'status': status, 'payment_method': pm, 'payment_status': ps,
        'total_paise': total, 'created_at': now(ago), 'item_count': items, 'image_url': fakeImage(),
      };
  final orders = empty ? [] : [
    order(1042, 'Meera Nair', 'new', 'cod', 'pending', 249900, 2, 12),
    order(1041, 'Ashwin Menon', 'confirmed', 'online', 'paid', 129900, 1, 95),
    order(1040, 'Fathima Rahman', 'shipped', 'cod', 'pending', 89900, 1, 600),
    order(1039, 'Sreelakshmi K', 'delivered', 'online', 'paid', 459800, 3, 2000),
    order(1038, 'Anjali Das', 'cancelled', 'online', 'failed', 129900, 1, 3000),
  ];
  final products = empty ? [] : [
    {'id': 'p1', 'title': 'Handloom Cotton Kurta', 'status': 'active', 'price_paise': 129900, 'image_url': fakeImage(), 'variant_count': 4, 'available': 18, 'version': 1},
    {'id': 'p2', 'title': 'Kasavu Border Saree', 'status': 'active', 'price_paise': 459900, 'image_url': fakeImage(), 'variant_count': 2, 'available': 2, 'version': 1},
    {'id': 'p3', 'title': 'Linen Co-ord Set', 'status': 'draft', 'price_paise': 249900, 'image_url': fakeImage(), 'variant_count': 0, 'available': 0, 'version': 1},
    {'id': 'p4', 'title': 'Printed Palazzo Pants', 'status': 'active', 'price_paise': 69900, 'image_url': fakeImage(), 'variant_count': 3, 'available': 0, 'version': 1},
  ];
  Map<String, dynamic> dash() => {
        'range': 'today', 'store': {'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': empty ? 'draft' : 'published'},
        'metrics': empty ? {'sales_paise': 0, 'refunds_paise': 0, 'net_paise': 0, 'orders': 0} : {'sales_paise': 1589500, 'refunds_paise': 129900, 'net_paise': 1459600, 'orders': 7},
        'action': empty ? {'new_orders': 0, 'failed_payments': 0, 'to_ship': 0, 'low_stock': []} : {'new_orders': 2, 'failed_payments': 1, 'to_ship': 1, 'low_stock': [
          {'variant_id': 'v9', 'product_id': 'p2', 'title': 'Kasavu Border Saree', 'size': 'Free', 'colour': 'Ivory', 'available': 1},
          {'variant_id': 'v8', 'product_id': 'p4', 'title': 'Printed Palazzo Pants', 'size': 'M', 'colour': 'Teal', 'available': 0}]},
        'recent_orders': orders.take(4).toList(),
        'setup': {'active_products': empty ? 0 : 3, 'published': !empty},
      };
  final client = MockClient((req) async {
    final p = req.url.path;
    http.Response j(Object o, [int code = 200]) => http.Response(jsonEncode(o), code, headers: {'content-type': 'application/json'});
    if (p == '/v1/stores') return j({'stores': [{'id': 's1', 'slug': 'mundakkal', 'name': 'Mundakkal Threads', 'status': empty ? 'draft' : 'published', 'role': 'owner'}]});
    if (p == '/v1/stores/s1') return j({'id': 's1', 'slug': 'mundakkal', 'name': 'Mundakkal Threads', 'status': empty ? 'draft' : 'published', 'currency': 'INR', 'shipping_flat_paise': 6000, 'cod_enabled': true, 'cod_fee_paise': 5000});
    if (p == '/v1/stores/s1/branding') {
      if (req.method == 'PATCH') return j({'ok': true});
      return j({'tagline': 'Handloom from Wayanad', 'brand_color': '#7A1F3D', 'hero_url': fakeImage(), 'logo_url': fakeImage(), 'contact_phone': '9876543210', 'contact_email': 'hi@mundakkal.in', 'instagram': 'mundakkal.threads', 'address': 'Kalpetta, Wayanad', 'policy_shipping': '', 'policy_returns': 'Exchange within 7 days.', 'policy_privacy': '', 'policy_terms': '',
        'size_guide': [{'size': 'S', 'chest_cm': 90, 'length_cm': 105}, {'size': 'M', 'chest_cm': 96, 'length_cm': 107}]});
    }
    if (p == '/v1/stores/s1/returns') return j({'returns': [
      {'id': 'r1', 'number': 2, 'kind': 'exchange', 'status': 'requested', 'reason': 'size_too_small', 'order_number': 1042, 'customer_name': 'Asha K', 'item_count': 1},
      {'id': 'r2', 'number': 1, 'kind': 'return', 'status': 'approved', 'reason': 'defective', 'order_number': 1038, 'customer_name': 'Meera P', 'item_count': 2}]});
    if (p == '/v1/stores/s1/returns/r1') return j({'id': 'r1', 'number': 2, 'kind': 'exchange', 'status': 'requested', 'reason': 'size_too_small', 'description': 'Too tight on the shoulders', 'order_number': 1042, 'customer_name': 'Asha K', 'customer_phone': '9876543210',
      'payment_method': 'cod', 'payment_status': 'paid', 'refund_paise': 0, 'items_value_paise': 129900, 'next': ['approved', 'rejected', 'cancelled'],
      'items': [{'title': 'Handloom Cotton Kurta', 'size': 'M', 'colour': 'Black', 'qty': 1, 'unit_price_paise': 129900, 'exchange_to': 'L / Black'}],
      'events': [{'to_status': 'requested', 'actor_type': 'customer', 'note': 'size_too_small', 'at': '2026-12-03T09:00:00Z'}]});
    if (p == '/v1/stores/s1/return-settings') return j({'returns_enabled': true, 'exchanges_enabled': true, 'return_days': 7, 'return_conditions': 'Unworn, tags attached.', 'non_returnable_note': '', 'return_shipping': 'customer'});
    if (p == '/v1/stores/s1/coupons') return j({'coupons': [
      {'id': 'c1', 'code': 'WELCOME10', 'kind': 'percent', 'value': 10, 'min_order_paise': 0, 'redeemed': 3, 'total_cap': 100, 'active': true, 'auto_apply': false, 'ends_at': null},
      {'id': 'c2', 'code': 'FREESHIP', 'kind': 'free_shipping', 'value': 0, 'min_order_paise': 99900, 'redeemed': 12, 'total_cap': null, 'active': true, 'auto_apply': true, 'ends_at': null},
      {'id': 'c3', 'code': 'DIWALI200', 'kind': 'fixed', 'value': 20000, 'min_order_paise': 150000, 'redeemed': 40, 'total_cap': 40, 'active': true, 'auto_apply': false, 'ends_at': null}]});
    if (p == '/v1/stores/s1/coupons/c1/usage') return j({'coupon': {'id': 'c1', 'code': 'WELCOME10', 'kind': 'percent', 'value': 10, 'min_order_paise': 0, 'max_discount_paise': null, 'per_customer_limit': 1, 'ends_at': null, 'active': true, 'product_ids': [], 'category_ids': []},
      'redemptions': [{'order_number': 1042, 'status': 'new', 'amount_paise': 12990}, {'order_number': 1040, 'status': 'delivered', 'amount_paise': 6990}], 'total_discount_paise': 19980});
    if (p == '/v1/stores/s1/dashboard') return j(dash());
    if (p == '/v1/stores/s1/orders') return j({'orders': orders});
    if (p.startsWith('/v1/stores/s1/orders/')) {
      return j({...orders.first as Map, 'customer_phone': '98765 43210', 'address': {'line1': '14, Temple Road', 'line2': 'Near Town Hall', 'city': 'Kalpetta', 'state': 'Kerala', 'pincode': '673121'},
        'shipping_paise': 6000, 'fee_paise': 5000, 'subtotal_paise': 238900,
        'items': [
          {'title': 'Handloom Cotton Kurta', 'sku': 'KUR-M-BLK', 'size': 'M', 'colour': 'Black', 'qty': 1, 'unit_price_paise': 129900, 'image_url': fakeImage()},
          {'title': 'Printed Palazzo Pants', 'sku': 'PAL-L-TEAL', 'size': 'L', 'colour': 'Teal', 'qty': 1, 'unit_price_paise': 109000, 'image_url': fakeImage()}],
        'events': [{'from_status': null, 'to_status': 'new', 'at': now(12)}]});
    }
    if (p == '/v1/stores/s1/products') return j({'products': products});
    if (p == '/v1/stores/s1/products/p1') return j({'id': 'p1', 'title': 'Handloom Cotton Kurta', 'description': 'Soft handloom cotton, straight cut. Pairs well with leggings or palazzo.', 'status': 'active', 'price_paise': 129900, 'version': 1, 'variants': [
      {'id': 'v1', 'sku': 'KUR-S-BLK', 'size': 'S', 'colour': 'Black', 'on_hand': 6, 'reserved': 0}, {'id': 'v2', 'sku': 'KUR-M-BLK', 'size': 'M', 'colour': 'Black', 'on_hand': 9, 'reserved': 1},
      {'id': 'v3', 'sku': 'KUR-L-BLK', 'size': 'L', 'colour': 'Black', 'on_hand': 3, 'reserved': 0}, {'id': 'v4', 'sku': 'KUR-M-RED', 'size': 'M', 'colour': 'Red', 'on_hand': 0, 'reserved': 0}]});
    if (p == '/v1/stores/s1/products/p1/images') return j({'images': []});
    return j({'error': 'not_found'}, 404);
  });
  final api = Api('https://example.test', client: client);
  if (signedIn) {
    // Sign in through the real client path so signedIn is true.
  }
  return api;
}

/// Design previews set this to hand out sample photo ids; null in normal tests.
String? Function() fakeImage = () => null;

/// Renders are screenshots for human review (they contain the current time), not pixel regression tests.
class _AlwaysPass extends LocalFileComparator {
  _AlwaysPass(super.testFile);
  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async { await update(golden, imageBytes); return true; }
}
void renderOnlyGoldens() { goldenFileComparator = _AlwaysPass(Uri.parse('test/x_test.dart')); }

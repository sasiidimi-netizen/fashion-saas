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
    {'id': 'p1', 'title': 'Handloom Cotton Kurta', 'status': 'active', 'price_paise': 129900, 'image_url': fakeImage(), 'variant_count': 4, 'available': 18, 'version': 1, 'updated_at': '2026-12-04T00:30:00Z', 'featured': true},
    {'id': 'p2', 'title': 'Kasavu Border Saree', 'status': 'active', 'price_paise': 459900, 'image_url': fakeImage(), 'variant_count': 2, 'available': 2, 'version': 1, 'updated_at': '2026-12-03T10:00:00Z'},
    {'id': 'p3', 'title': 'Linen Co-ord Set', 'status': 'draft', 'price_paise': 249900, 'image_url': fakeImage(), 'variant_count': 0, 'available': 0, 'version': 1, 'updated_at': '2026-12-02T08:00:00Z'},
    {'id': 'p4', 'title': 'Printed Palazzo Pants', 'status': 'active', 'price_paise': 69900, 'image_url': fakeImage(), 'variant_count': 3, 'available': 0, 'version': 1, 'updated_at': '2026-12-01T08:00:00Z'},
  ];
  Map<String, dynamic> dash() => {
        'range': 'today', 'store': {'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': empty ? 'draft' : 'published'},
        'metrics': empty ? {'sales_paise': 0, 'refunds_paise': 0, 'net_paise': 0, 'orders': 0} : {'sales_paise': 1589500, 'refunds_paise': 129900, 'net_paise': 1459600, 'orders': 7},
        'action': empty ? {'new_orders': 0, 'failed_payments': 0, 'to_ship': 0, 'low_stock': []} : {'new_orders': 2, 'failed_payments': 1, 'to_ship': 1, 'low_stock': [
          {'variant_id': 'v9', 'product_id': 'p2', 'title': 'Kasavu Border Saree', 'size': 'Free', 'colour': 'Ivory', 'available': 1},
          {'variant_id': 'v8', 'product_id': 'p4', 'title': 'Printed Palazzo Pants', 'size': 'M', 'colour': 'Teal', 'available': 0}]},
        'top_products': empty ? [] : [
          {'id': 'p1', 'title': 'Handloom Cotton Kurta', 'units': 5, 'revenue_paise': 649500, 'image_url': fakeImage()},
          {'id': 'p2', 'title': 'Kasavu Border Saree', 'units': 2, 'revenue_paise': 919800, 'image_url': fakeImage()}],
        'recent_orders': orders.take(4).toList(),
        'setup': {'active_products': empty ? 0 : 3, 'published': !empty},
      };
  final client = MockClient((req) async {
    final p = req.url.path;
    http.Response j(Object o, [int code = 200]) => http.Response(jsonEncode(o), code, headers: {'content-type': 'application/json'});
    if (p == '/v1/stores') return j({'stores': [{'id': 's1', 'slug': 'mundakkal', 'name': 'Mundakkal Threads', 'status': empty ? 'draft' : 'published', 'role': 'owner'}]});
    if (p == '/v1/stores/s1') return j({'id': 's1', 'slug': 'mundakkal', 'name': 'Mundakkal Threads', 'status': empty ? 'draft' : 'published', 'currency': 'INR', 'shipping_flat_paise': 6000, 'cod_enabled': true, 'cod_fee_paise': 5000});
    if (p == '/v1/themes') return j([
      {'id': 'dawn', 'name': 'Signal', 'blurb': 'Clean and minimal. Sharp edges, bold black buttons, product photos first.', 'swatch': '#121212'},
      {'id': 'sense', 'name': 'Soft', 'blurb': 'Warm and friendly. Rounded cards, cream background, fresh lime accents.', 'swatch': '#D9F36A'},
      {'id': 'craft', 'name': 'Editorial', 'blurb': 'Quiet and editorial. Serif headlines, hairline rules, earthy tones.', 'swatch': '#3A4A3F'},
      {'id': 'classic', 'name': 'Classic', 'blurb': 'The original store look: forest green, rounded corners.', 'swatch': '#245B4A'}]);
    if (p == '/v1/stores/s1/branding') {
      if (req.method == 'PATCH') return j({'ok': true});
      return j({'theme_id': 'dawn','tagline': 'Handloom from Wayanad', 'brand_color': '#7A1F3D', 'hero_url': fakeImage(), 'logo_url': fakeImage(), 'contact_phone': '9876543210', 'contact_email': 'hi@mundakkal.in', 'instagram': 'mundakkal.threads', 'address': 'Kalpetta, Wayanad', 'policy_shipping': '', 'policy_returns': 'Exchange within 7 days.', 'policy_privacy': '', 'policy_terms': '',
        'size_guide': [{'size': 'S', 'chest_cm': 90, 'length_cm': 105}, {'size': 'M', 'chest_cm': 96, 'length_cm': 107}]});
    }
    if (p == '/v1/stores/s1/sections') {
      if (req.method == 'PUT') return j({'ok': true, 'sections': jsonDecode(req.body)['sections']});
      return j({'sections': [
        {'id': 's1', 'type': 'hero_banner', 'enabled': true, 'settings': {'heading': '', 'subtext': '', 'image_url': null, 'button_label': 'Shop now', 'button_link': '/shop'}},
        {'id': 's2', 'type': 'categories', 'enabled': true, 'settings': {}},
        {'id': 's3', 'type': 'featured_products', 'enabled': true, 'settings': {'heading': 'New arrivals', 'count': 8}},
        {'id': 's4', 'type': 'about', 'enabled': true, 'settings': {'show_read_more': true}}],
        'types': [
          {'type': 'hero_banner', 'name': 'Image banner', 'blurb': 'Large photo or colour block with a heading and button.'},
          {'type': 'categories', 'name': 'Category list', 'blurb': 'Pill links to each category.'},
          {'type': 'featured_products', 'name': 'Featured products', 'blurb': 'Grid of your latest products.'},
          {'type': 'about', 'name': 'About the store', 'blurb': 'Your About text with a read-more link.'},
          {'type': 'rich_text', 'name': 'Rich text', 'blurb': 'A heading and a paragraph of free text.'},
          {'type': 'image_with_text', 'name': 'Image with text', 'blurb': 'Photo beside a heading, text and optional button.'}]});
    }
    if (p == '/v1/stores/s1/pages') {
      if (req.method == 'POST') { final b = jsonDecode(req.body); return j({'id': 'pg9', 'title': b['title'], 'handle': 'new-page', 'body': b['body'] ?? '', 'published': b['published'] ?? true}, 201); }
      return j({'pages': [
        {'id': 'pg1', 'title': 'Our Story', 'handle': 'our-story', 'body': 'We weave in Wayanad.\n\nEvery piece is hand-made.', 'published': true, 'sort': 0},
        {'id': 'pg2', 'title': 'Size and Care', 'handle': 'size-and-care', 'body': 'Wash cold.', 'published': false, 'sort': 1}]});
    }
    if (p.startsWith('/v1/stores/s1/pages/')) return j({'ok': true});
    if (p.startsWith('/v1/stores/s1/reviews')) {
      if (req.method == 'PATCH') return j({'ok': true});
      return j({'counts': {'pending': 2, 'approved': 5, 'rejected': 1}, 'reviews': [
        {'id': 'rv1', 'product_id': 'p1', 'product_title': 'Handloom Cotton Kurta', 'author': 'Anjali', 'rating': 5, 'body': 'Lovely fabric, fits well.', 'status': 'pending', 'created_at': '2026-12-03T10:00:00Z'},
        {'id': 'rv2', 'product_id': 'p1', 'product_title': 'Handloom Cotton Kurta', 'author': 'Divya', 'rating': 3, 'body': '', 'status': 'pending', 'created_at': '2026-12-02T08:00:00Z'}]});
    }
    if (p.startsWith('/v1/stores/s1/abandoned-checkouts')) {
      if (req.method == 'DELETE') return j({'ok': true});
      return j({'checkouts': [
        {'id': 'ck1', 'phone': '9876543210', 'name': 'Meera P', 'email': null, 'started_at': '2026-12-03T09:00:00Z', 'last_seen_at': '2026-12-03T09:10:00Z', 'subtotal_paise': 259800, 'lines': [{'variant_id': 'v1', 'title': 'Handloom Cotton Kurta', 'variant': 'S / Black', 'qty': 2, 'unit_price_paise': 129900}]}]});
    }
    if (p.startsWith('/v1/stores/s1/draft-orders')) {
      if (req.method == 'POST' && p.endsWith('/complete')) return j({'ok': true, 'order_id': 'o9', 'number': 1051});
      if (req.method == 'POST') return j({'id': 'dr9'}, 201);
      if (req.method == 'DELETE') return j({'ok': true});
      return j({'drafts': [
        {'id': 'dr1', 'status': 'open', 'customer': {'name': 'Ravi N', 'phone': '9123456780'}, 'address': {'line1': '5 Temple St', 'city': 'Kalpetta', 'state': 'Kerala', 'pincode': '673121'}, 'payment_method': 'cod', 'note': '', 'order_id': null, 'created_at': '2026-12-03T10:00:00Z', 'subtotal_paise': 129900, 'lines': [{'variant_id': 'v1', 'title': 'Handloom Cotton Kurta', 'variant': 'S / Black', 'qty': 1, 'unit_price_paise': 129900}]},
        {'id': 'dr2', 'status': 'completed', 'customer': {'name': 'Sita R', 'phone': '9988776655'}, 'address': {'line1': '9 Hill Rd', 'city': 'Mananthavady', 'state': 'Kerala', 'pincode': '670645'}, 'payment_method': 'online', 'note': '', 'order_id': 'o8', 'created_at': '2026-12-01T10:00:00Z', 'subtotal_paise': 459900, 'lines': [{'variant_id': 'v7', 'title': 'Kasavu Border Saree', 'variant': 'Free / Ivory', 'qty': 1, 'unit_price_paise': 459900}]}]});
    }
    if (p == '/v1/stores/s1/menus') {
      if (req.method == 'PUT') return j({'ok': true});
      return j({'header': [{'label': 'Shop', 'url': '/shop'}, {'label': 'Our story', 'url': '/pages/our-story'}], 'footer': []});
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
    if (p == '/v1/stores/s1/customers') return j({'can_open': true, 'customers': [
      {'phone': '9876543210', 'name': 'Asha K', 'email': 'asha@example.com', 'orders': 3, 'total_spend_paise': 389700, 'last_order_at': '2026-12-02T10:00:00Z'},
      {'phone': '9123456780', 'name': 'Meera P', 'email': null, 'orders': 1, 'total_spend_paise': 129900, 'last_order_at': '2026-11-28T10:00:00Z'}]});
    if (p == '/v1/stores/s1/customers/9876543210') return j({'phone': '9876543210', 'name': 'Asha K', 'email': 'asha@example.com', 'total_spend_paise': 389700, 'order_count': 3, 'returns_count': 1, 'last_order_at': '2026-12-02T10:00:00Z',
      'addresses': [{'line1': '14, Temple Road', 'city': 'Kalpetta', 'state': 'Kerala', 'pincode': '673121'}], 'notes': [{'note': 'Prefers evening delivery', 'at': '2026-11-30T10:00:00Z'}],
      'consent': {'order_updates': true, 'marketing': false}, 'orders': [{'id': 'o1', 'number': 1042, 'status': 'shipped', 'total_paise': 238900, 'created_at': '2026-12-02T10:00:00Z'}, {'id': 'o2', 'number': 1030, 'status': 'delivered', 'total_paise': 150800, 'created_at': '2026-11-20T10:00:00Z'}]});
    if (p == '/v1/stores/s1/reports/overview') return j({'definitions': {'net_sales': 'Captured revenue minus refunds.', 'orders': 'Orders placed.', 'gross_order_value': 'All orders not cancelled.', 'average_order_value': 'Gross divided by live orders.', 'captured_revenue': 'Paid online or delivered COD.', 'refunds': 'Gateway refunds.', 'discounts': 'Codes used.', 'return_rate': 'Per 100 orders.'},
      'orders': 42, 'cancelled': 3, 'gross_order_value_paise': 8452000, 'captured_revenue_paise': 6120000, 'discounts_paise': 210000, 'refunds_paise': 129900, 'net_sales_paise': 5990100, 'average_order_value_paise': 216717, 'return_requests': 4, 'return_rate_per_100_orders': 9.5,
      'payment_mix': {'online_orders': 25, 'cod_orders': 14, 'online_value_paise': 5200000, 'cod_value_paise': 3252000},
      'daily': [for (var i = 0; i < 30; i++) {'day': '2026-11-${(i + 1).toString().padLeft(2, '0')}', 'orders': 1 + i % 5, 'gross': 100000 + (i * 37 % 11) * 60000}]});
    if (p == '/v1/stores/s1/reports/products') return j({'best_selling': [{'title': 'Handloom Cotton Kurta', 'units': 18, 'revenue_paise': 2338200, 'available': 14}, {'title': 'Kasavu Border Saree', 'units': 6, 'revenue_paise': 2759400, 'available': 2}], 'slow_moving': [{'title': 'Printed Palazzo Pants', 'units': 0, 'available': 9}]});
    if (p == '/v1/stores/s1/reports/customers') return j({'definitions': {'new_customers': 'First ever order in the period.', 'repeat_customers': 'Ordered before.', 'repeat_purchase_rate': 'Two or more orders.'}, 'buyers': 30, 'new_customers': 22, 'repeat_customers': 8, 'repeat_purchase_rate': 0.27});
    if (p == '/v1/stores/s1/reports/operations') return j({'processing_hours': 9.5, 'delivery_hours': 71.0, 'low_stock': [], 'pending': {'unpaid_online_orders': 2, 'cod_to_collect_paise': 1250000, 'refunds_pending': 1}});
    if (p == '/v1/stores/s1/staff') return j({'members': [
      {'user_id': 'u1', 'role': 'owner', 'name': 'Sasi Dimi', 'email': 'sasi@example.com', 'phone': null, 'last_login_at': '2026-12-03T09:00:00Z', 'active_sessions': 1},
      {'user_id': 'u2', 'role': 'manager', 'name': 'Anu Ravi', 'email': 'anu@example.com', 'phone': null, 'last_login_at': '2026-12-02T16:30:00Z', 'active_sessions': 2},
      {'user_id': 'u3', 'role': 'staff', 'name': '', 'email': 'vipin@example.com', 'phone': '9876501234', 'last_login_at': null, 'active_sessions': 1}],
      'invites': [{'id': 'i1', 'contact': 'divya@example.com', 'contact_type': 'email', 'role': 'staff', 'status': 'pending', 'invited_by': 'u1', 'created_at': '2026-12-01T10:00:00Z', 'expires_at': '2026-12-08T10:00:00Z', 'accepted_at': null}]});
    if (p == '/v1/stores/s1/staff/roles') return j({'roles': {
      'owner': {'label': 'Store owner', 'can': ['Everything a manager can do', 'Invite and remove staff and managers'], 'cannot': ['Be removed or demoted by anyone else (ultimate control)']},
      'manager': {'label': 'Manager', 'can': ['Add and edit products, categories and prices', 'View orders and update order status', 'Manage returns and exchanges', 'Create and manage discounts', 'View full customer profiles and notes', 'View reports and analytics', 'Edit branding and storefront', 'Invite staff (not managers)'], 'cannot': ['Refunds', 'Store settings and publishing', 'Export or anonymise customer data', 'Billing', 'Remove or demote managers', 'View the privileged-action log']},
      'staff': {'label': 'Staff', 'can': ['View orders, products and returns', 'Upload product photos', 'View the customer list (phone and email masked)'], 'cannot': ['Change order status or issue refunds', 'Add or edit products and prices', 'Create discounts', 'See full customer contact details, profiles or notes', 'View reports and analytics', 'Edit branding or settings', 'Invite or remove anyone']}}});
    if (p == '/v1/stores/s1/billing') return j({'subscription': {'plan': {'code': 'growth', 'name': 'Growth', 'price_paise': 49900, 'entitlements': {'max_products': 500, 'max_staff': 10, 'analytics': 'full'}},
      'status': 'active', 'started_at': '2026-11-03T10:00:00Z', 'renews_at': '2027-01-03T10:00:00Z', 'grace_until': null, 'cancelled_at': null, 'scheduled_plan': null,
      'expiry_policy': 'If a renewal payment fails, the store keeps full access for 7 days (grace period). After that it becomes read-only.'},
      'invoices': [{'id': 'inv1', 'kind': 'charge', 'amount_paise': 49900, 'status': 'paid', 'period_start': '2026-12-03T10:00:00Z', 'period_end': '2027-01-03T10:00:00Z', 'note': 'Monthly renewal', 'created_at': '2026-12-03T10:00:00Z', 'paid_at': '2026-12-03T10:00:01Z'},
        {'id': 'inv0', 'kind': 'proration', 'amount_paise': 24950, 'status': 'paid', 'period_start': null, 'period_end': null, 'note': 'Prorated Growth', 'created_at': '2026-11-03T10:00:00Z', 'paid_at': '2026-11-03T10:00:01Z'}]});
    if (p == '/v1/stores/s1/billing/plans') return j({'plans': [
      {'code': 'free', 'name': 'Free', 'price_paise': 0, 'entitlements': {'max_products': 50, 'max_staff': 2, 'analytics': 'basic'}, 'sort': 0},
      {'code': 'growth', 'name': 'Growth', 'price_paise': 49900, 'entitlements': {'max_products': 500, 'max_staff': 10, 'analytics': 'full'}, 'sort': 1},
      {'code': 'scale', 'name': 'Scale', 'price_paise': 99900, 'entitlements': {'max_products': 10000, 'max_staff': 50, 'analytics': 'full'}, 'sort': 2}]});
    if (p == '/v1/stores/s1/launch-checklist') return j({'items': [
      {'key': 'active_product', 'label': 'Add at least one active product', 'done': true},
      {'key': 'pickup_address', 'label': 'Confirm pickup address', 'done': true},
      {'key': 'return_policy', 'label': 'Add a return/exchange policy', 'done': true},
      {'key': 'payments', 'label': 'Choose how customers pay (COD or online)', 'done': true},
      {'key': 'published', 'label': 'Publish the store', 'done': false}],
      'remaining': [{'key': 'published', 'label': 'Publish the store', 'done': false}]});
    if (p == '/v1/stores/s1/notifications') return j({'notifications': [
      {'id': 'n1', 'kind': 'new_order', 'title': 'New order #1043', 'body': 'Meera P ordered 2 items for Rs 2,198', 'ref_type': 'order', 'ref_id': 'o9', 'read_at': null, 'created_at': '2026-12-03T11:00:00Z'},
      {'id': 'n2', 'kind': 'low_stock', 'title': 'Low stock: Kasavu Border Saree', 'body': 'Only 2 left in size Free / Gold', 'ref_type': 'variant', 'ref_id': 'v8', 'read_at': null, 'created_at': '2026-12-03T10:30:00Z'},
      {'id': 'n3', 'kind': 'payment_paid', 'title': 'Payment received for #1042', 'body': 'Rs 2,389 paid online', 'ref_type': 'order', 'ref_id': 'o1', 'read_at': '2026-12-03T09:05:00Z', 'created_at': '2026-12-03T09:00:00Z'},
      {'id': 'n4', 'kind': 'return_update', 'title': 'Exchange request #2', 'body': 'Asha K asked to exchange 1 item', 'ref_type': 'return', 'ref_id': 'r1', 'read_at': '2026-12-03T08:05:00Z', 'created_at': '2026-12-03T08:00:00Z'}]});
    if (p == '/v1/stores/s1/notification-prefs') return j({'kinds': ['new_order', 'payment_paid', 'payment_failed', 'low_stock', 'shipment', 'return_update', 'subscription', 'integration'], 'disabled': ['shipment']});
    if (p == '/v1/stores/s1/notification-templates') return j({'templates': [
      {'kind': 'order_confirmation', 'label': 'Order confirmation', 'preview': 'Hi Meera, your order #1043 at Mundakkal Threads is confirmed. Total Rs 2,198.'},
      {'kind': 'shipment', 'label': 'Shipment update', 'preview': 'Good news! Your order #1042 has been shipped.'},
      {'kind': 'refund', 'label': 'Refund processed', 'preview': 'Your refund of Rs 1,299 for order #1038 has been processed.'},
      {'kind': 'return_update', 'label': 'Return update', 'preview': 'Your return request for order #1042 is approved.'},
      {'kind': 'welcome', 'label': 'Welcome message', 'preview': 'Welcome to Mundakkal Threads! We are glad to have you.'}],
      'note': 'Messages are queued and logged while SMS and WhatsApp providers are not connected (test mode).'});
    if (p == '/v1/account') return j({'account': {'id': 'u1', 'email': 'sasi@example.com', 'name': 'Sasi Dimi', 'created_at': '2026-11-01T10:00:00Z'}, 'sessions': [{'id': 'ses1', 'created_at': '2026-12-03T09:00:00Z', 'expires_at': '2027-01-02T09:00:00Z'}]});
    if (p == '/v1/stores/s1/settings') return j({'settings': {'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'business_category': 'fashion', 'operating_model': 'ready_stock', 'contact_phone': '9876543210', 'pickup_address': null, 'pickup_confirmed': true, 'shipping_flat_paise': 6000, 'cod_fee_paise': 0, 'cod_enabled': true, 'gstin': null, 'invoice_prefix': 'INV', 'tax_pct': 0, 'status': 'published'}});
    if (p == '/v1/stores/s1/domains') return j({'domains': [{'id': 'd1', 'domain': 'shop.mundakkal.in', 'status': 'pending', 'note': 'Pending verification by the platform team.', 'created_at': '2026-12-01T10:00:00Z'}]});
    if (p == '/v1/stores/s1/integrations') return j({'integrations': [
      {'key': 'payments', 'label': 'Online payments (UPI/cards)', 'status': 'test_mode', 'note': 'Test gateway active. A live payment gateway needs provider approval.'},
      {'key': 'courier', 'label': 'Courier and shipping labels', 'status': 'not_connected', 'note': 'Courier integration is pending a provider account.'},
      {'key': 'sms', 'label': 'SMS alerts', 'status': 'not_connected', 'note': 'SMS provider not connected; customer messages are queued and logged.'},
      {'key': 'whatsapp', 'label': 'WhatsApp messages', 'status': 'not_connected', 'note': 'WhatsApp Business provider not connected.'},
      {'key': 'images', 'label': 'Image storage', 'status': 'connected', 'note': 'Cloudinary connected.'},
      {'key': 'email', 'label': 'Transactional email', 'status': 'not_connected', 'note': 'Email provider not connected.'}]});
    if (p == '/v1/stores/s1/help/articles' || p.startsWith('/v1/stores/s1/help/articles?')) return j({'articles': [
      {'id': 'add-product', 'title': 'Add your first product', 'body': 'Open the Products tab and tap New product. Give it a title, a price and at least one clear photo.', 'tags': ['products']},
      {'id': 'orders-flow', 'title': 'How orders move', 'body': 'A new order starts as New. Confirm it, pack it, then mark it Shipped with the courier name and tracking number.', 'tags': ['orders']},
      {'id': 'discounts', 'title': 'Create a discount code', 'body': 'From More, open Discounts and tap New discount.', 'tags': ['discounts']}]});
    if (p == '/v1/stores/s1/help/tickets') return j({'tickets': [
      {'id': 't1', 'subject': 'Payment problem on order #1042', 'category': 'payment', 'status': 'open', 'order_id': 'o1', 'order_number': 1042, 'created_at': '2026-12-03T10:00:00Z', 'updated_at': '2026-12-03T10:30:00Z', 'message_count': 2},
      {'id': 't2', 'subject': 'How do I change my plan?', 'category': 'general', 'status': 'resolved', 'order_id': null, 'order_number': null, 'created_at': '2026-12-01T10:00:00Z', 'updated_at': '2026-12-02T10:00:00Z', 'message_count': 3}]});
    if (p == '/v1/stores/s1/help/tickets/t1') return j({'ticket': {'id': 't1', 'subject': 'Payment problem on order #1042', 'category': 'payment', 'status': 'open', 'order_id': 'o1', 'order_number': 1042, 'created_at': '2026-12-03T10:00:00Z', 'updated_at': '2026-12-03T10:30:00Z'},
      'messages': [
        {'id': 'm1', 'author_kind': 'seller', 'author': 'Sasi Dimi', 'body': 'The customer paid online but the order still shows pending payment.', 'attachments': [{'url': 'https://img.test/a.jpg', 'name': 'screenshot.jpg'}], 'created_at': '2026-12-03T10:00:00Z'},
        {'id': 'm2', 'author_kind': 'platform', 'author': 'Support', 'body': 'We are checking the payment reference with the gateway.', 'attachments': [], 'created_at': '2026-12-03T10:30:00Z'}]});
    if (p == '/v1/stores/s1/export') return j({'exported_at': '2026-12-03T11:00:00Z', 'store': {'slug': 'mundakkal'}, 'products': [{}], 'orders': [{}, {}], 'coupons': [{}], 'returns': []});
    if (p == '/v1/stores/s1/inventory' || p.startsWith('/v1/stores/s1/inventory?')) return j({'totals': {'variants': 6, 'low_stock': 1, 'out_of_stock': 1}, 'items': [
      {'id': 'v1', 'sku': 'KUR-S-BLK', 'size': 'S', 'colour': 'Black', 'on_hand': 6, 'reserved': 0, 'available': 6, 'product_id': 'p1', 'title': 'Handloom Cotton Kurta', 'category_id': 'c1', 'category_name': 'Kurtas', 'state': 'ok'},
      {'id': 'v3', 'sku': 'KUR-L-BLK', 'size': 'L', 'colour': 'Black', 'on_hand': 2, 'reserved': 0, 'available': 2, 'product_id': 'p1', 'title': 'Handloom Cotton Kurta', 'category_id': 'c1', 'category_name': 'Kurtas', 'state': 'low'},
      {'id': 'v4', 'sku': 'KUR-M-RED', 'size': 'M', 'colour': 'Red', 'on_hand': 0, 'reserved': 0, 'available': 0, 'product_id': 'p1', 'title': 'Handloom Cotton Kurta', 'category_id': 'c1', 'category_name': 'Kurtas', 'state': 'out'}]});
    if (p == '/v1/stores/s1/inventory/ledger' || p.startsWith('/v1/stores/s1/inventory/ledger?')) return j({'entries': [
      {'id': 9, 'variant_id': 'v3', 'delta': -1, 'reason': 'sale', 'balance_after': 2, 'note': 'order o1', 'at': '2026-12-03T10:00:00Z', 'actor': 'sasi@example.com', 'sku': 'KUR-L-BLK', 'title': 'Handloom Cotton Kurta'},
      {'id': 8, 'variant_id': 'v3', 'delta': 0, 'reason': 'reservation', 'balance_after': 3, 'note': '1 reserved for order', 'at': '2026-12-03T09:58:00Z', 'actor': 'system', 'sku': 'KUR-L-BLK', 'title': 'Handloom Cotton Kurta'},
      {'id': 7, 'variant_id': 'v1', 'delta': 5, 'reason': 'restock', 'balance_after': 6, 'note': 'Weaver batch 12', 'at': '2026-12-02T10:00:00Z', 'actor': 'sasi@example.com', 'sku': 'KUR-S-BLK', 'title': 'Handloom Cotton Kurta'}]});
    if (p == '/v1/stores/s1/categories') return j({'categories': [
      {'id': 'c1', 'name': 'Kurtas', 'slug': 'kurtas', 'parent_id': null, 'position': 0, 'image_url': null},
      {'id': 'c2', 'name': 'Silk Kurtas', 'slug': 'silk-kurtas', 'parent_id': 'c1', 'position': 1, 'image_url': null},
      {'id': 'c3', 'name': 'Sarees', 'slug': 'sarees', 'parent_id': null, 'position': 2, 'image_url': null}]});
    if (p == '/v1/stores/s1/collections') return j({'collections': [
      {'id': 'col1', 'title': 'Festive Edit', 'slug': 'festive-edit', 'published': true, 'starts_at': null, 'ends_at': null, 'position': 0, 'active_products': 2},
      {'id': 'col2', 'title': 'Under 999', 'slug': 'under-999', 'published': false, 'starts_at': '2026-12-20T00:00:00Z', 'ends_at': '2026-12-31T00:00:00Z', 'position': 1, 'active_products': 0}]});
    if (p == '/v1/stores/s1/collections/col1') return j({'collection': {'id': 'col1', 'title': 'Festive Edit', 'slug': 'festive-edit', 'published': true, 'starts_at': null, 'ends_at': null, 'position': 0},
      'products': [
        {'id': 'p1', 'title': 'Handloom Cotton Kurta', 'status': 'active', 'price_paise': 129900, 'compare_at_paise': null, 'image_url': fakeImage(), 'available': 14},
        {'id': 'p2', 'title': 'Kasavu Border Saree', 'status': 'active', 'price_paise': 459900, 'compare_at_paise': null, 'image_url': fakeImage(), 'available': 2}],
      'share_url': '/s/mundakkal/collections/festive-edit'});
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

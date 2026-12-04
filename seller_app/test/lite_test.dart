import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:seller_app/api.dart';
import 'package:seller_app/screens/lite.dart';
import 'package:seller_app/screens/lite2.dart';
import 'package:seller_app/theme.dart';
import 'fakes.dart';

Api liteApi({String state = 'trial', int days = 5, bool empty = false, List<Map>? sent}) {
  final prods = empty ? [] : [
    {'id': 'a', 'title': 'Cotton Kurta with a really long name that wraps around the line', 'price_paise': 49900, 'compare_at_paise': 69900, 'description': 'Soft', 'sold_out': false, 'options': ['S', 'M', 'L'], 'image_url': null, 'image_count': 0, 'taps_7d': 12},
    {'id': 'b', 'title': 'Palazzo', 'price_paise': 29900, 'compare_at_paise': null, 'description': '', 'sold_out': true, 'options': [], 'image_url': null, 'image_count': 0, 'taps_7d': 0},
  ];
  final client = MockClient((req) async {
    final p = req.url.path;
    http.Response j(Object o, [int c = 200]) => http.Response(jsonEncode(o), c, headers: {'content-type': 'application/json'});
    if (p == '/v1/stores/s1/lite') return j({
      'store': {'id': 's1', 'slug': 'kalpetta-threads-ab12', 'name': 'Kalpetta Threads', 'logo_url': null, 'whatsapp_number': '9876543210', 'status': 'published'},
      'plan': {'code': 'lite', 'price_paise': 5900, 'state': state, 'days_left': days, 'renews_at': null, 'max_products': 50, 'trial_days': 7, 'paid_days': 30},
      'pay': {'upi_id': 'owner@upi', 'payee': 'Sasi', 'amount_paise': 5900},
      'payments': [{'id': 'x', 'upi_ref': '412345678901', 'amount_paise': 5900, 'status': 'pending', 'note': '', 'created_at': '2026-12-04T10:00:00Z', 'decided_at': null}],
      'taps_7d': 12});
    if (p == '/v1/stores/s1/lite/products') return j({'products': prods, 'max': 50});
    if (p == '/v1/stores/s1/lite/dashboard') return j({'week': {'total_paise': 450000, 'orders': 6}, 'today': {'total_paise': 109800, 'orders': 2}, 'total_orders': 14,
      'trend': [for (var i = 0; i < 7; i++) {'day': '2026-12-0${i + 1}', 'n': [0, 2, 1, 0, 3, 0, 2][i]}], 'top_products': empty ? [] : [{'title': 'Cotton Kurta with a really long name that wraps around the line', 'qty': 9}, {'title': 'Palazzo', 'qty': 3}],
      'recent': empty ? [] : [{'id': 'o1', 'number': 7, 'customer_name': 'Anu Mathew', 'total_paise': 109800, 'status': 'new', 'created_at': '2026-12-04T10:00:00Z'}],
      'checklist': [{'key': 'products', 'done': !empty}, {'key': 'brand', 'done': false}, {'key': 'payments', 'done': true}, {'key': 'zones', 'done': false}, {'key': 'share', 'done': false}, {'key': 'hours', 'done': false, 'optional': true}]});
    if (p == '/v1/stores/s1/lite/orders') return j({'orders': empty ? [] : [
      {'id': 'o1', 'number': 7, 'customer_name': 'Anu Mathew', 'customer_phone': '9446012345', 'method': 'delivery', 'address': '12 Main Road, Kalpetta', 'zone_name': 'Kalpetta town', 'delivery_fee_paise': 4000, 'note': 'Call first',
        'items': [{'title': 'Cotton Kurta', 'option': 'M', 'qty': 2, 'unit_price_paise': 49900}, {'title': 'Palazzo', 'qty': 1, 'unit_price_paise': 29900}], 'total_paise': 133700, 'status': 'new', 'created_at': '2026-12-04T10:00:00Z', 'updated_at': '2026-12-04T10:00:00Z'},
      {'id': 'o2', 'number': 6, 'customer_name': 'Ravi', 'customer_phone': '9000000002', 'method': 'pickup', 'address': '', 'zone_name': '', 'delivery_fee_paise': 0, 'note': '', 'items': [{'title': 'Palazzo', 'qty': 1, 'unit_price_paise': 29900}], 'total_paise': 29900, 'status': 'preparing', 'created_at': '2026-12-03T10:00:00Z', 'updated_at': '2026-12-03T10:00:00Z'}],
      'counts': {'new': empty ? 0 : 1, 'preparing': empty ? 0 : 1, 'ready': 0, 'delivered': 0, 'cancelled': 0}, 'today': {'orders': 0, 'total_paise': 0}});
    if (p == '/v1/stores/s1/lite/orders/o1/status') { sent?.add(jsonDecode(req.body)); return j({'ok': true, 'status': 'preparing'}); }
    if (p == '/v1/stores/s1/lite/customers') return j({'customers': [{'name': 'Anu Mathew', 'phone': '9446012345', 'orders': 3, 'total_paise': 250000}, {'name': 'Ravi', 'phone': '9000000002', 'orders': 1, 'total_paise': 29900}]});
    if (p == '/v1/stores/s1/lite/settings') return j({'name': 'Kalpetta Threads', 'whatsapp': '9876543210', 'brand_color': '#1B6B4F', 'tagline': 'Everyday cotton', 'pay_note': 'Cash on delivery', 'pickup': true, 'delivery': true,
      'hours': {for (final d in ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun']) d: {'closed': d == 'sun', 'open': '09:00', 'close': '21:00'}}, 'logo_url': null, 'hero_url': null,
      'zones': [{'id': 'z1', 'name': 'Kalpetta town', 'fee_paise': 4000}], 'categories': [{'id': 'c1', 'name': 'Kurtas', 'position': 0}]});
    if (p == '/v1/stores/s1/billing/lite-payments') { sent?.add(jsonDecode(req.body)); return j({'id': 'n', 'status': 'pending'}, 201); }
    if (p.endsWith('/images')) return j({'images': []});
    return j({'error': 'not_found'}, 404);
  });
  return Api('https://example.test', client: client);
}

Future<void> show(WidgetTester t, Widget home, double w, [String? shot]) async {
  t.view.physicalSize = Size(w * 2.5, 892 * 2.5);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: home));
  for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 100)); }
  if (shot != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$shot.png'));
}

void main() {
  setUpAll(loadFonts);
  final store = {'id': 's1', 'slug': 'kalpetta-threads-ab12', 'name': 'Kalpetta Threads', 'lite': true};
  for (final w in [320.0, 360.0, 412.0]) {
    testWidgets('Lite Home, Orders, Products, More render without overflow at ${w.toInt()}px', (t) async {
      await show(t, LiteShell(liteApi(), store, logout: () async {}, reload: () async {}), w, 'lite_home_${w.toInt()}');
      expect(find.textContaining('SALES THIS WEEK'), findsOneWidget); expect(find.text('Kalpetta Threads'), findsOneWidget); expect(find.text('2/5'), findsOneWidget);
      expect(find.text('Rs 4500'), findsOneWidget);
      expect(find.textContaining('Start selling (2 of 6 done)'), findsOneWidget);
      expect(find.textContaining('Free trial'), findsWidgets);
      await t.tap(find.text('Orders').last); await t.pump(const Duration(milliseconds: 500));
      expect(find.text('New (1)'), findsOneWidget); expect(find.text('Search orders'), findsOneWidget); expect(find.textContaining('Anu Mathew'), findsOneWidget);
      if (w == 360) {
        await t.tap(find.byTooltip('Board view')); await t.pump(const Duration(milliseconds: 300));
        expect(find.text('Preparing (1)'), findsOneWidget); expect(find.text('New (1)'), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/lite_board_360.png'));
        await t.tap(find.byTooltip('New order')); for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 150)); }
        expect(find.text('Create and complete'), findsOneWidget); expect(find.text('Counter sale'), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/lite_neworder_360.png'));
        await t.pageBack(); await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.byTooltip('List view')); await t.pump(const Duration(milliseconds: 300));
      }
      if (w == 360) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/lite_orders_360.png'));
        await t.tap(find.textContaining('Anu Mathew')); for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 100)); }
        expect(find.text('Start preparing'), findsOneWidget); expect(find.textContaining('Delivery (Kalpetta town)'), findsOneWidget); expect(find.text('Call'), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/lite_order_detail_360.png'));
      }
      await t.pumpWidget(const SizedBox()); 
    });
  }
  testWidgets('Orders: confirm sends the status change', (t) async {
    final sent = <Map>[];
    await show(t, LiteShell(liteApi(sent: sent), store, logout: () async {}, reload: () async {}), 360);
    await t.tap(find.text('Orders').last); await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.textContaining('Anu Mathew')); await t.pump(const Duration(milliseconds: 600));
    for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 100)); }
    await t.tap(find.text('Start preparing'), warnIfMissed: true); for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 150)); }
    expect(sent.single['status'], 'preparing');
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Products, More, Customers, Settings render at 360px', (t) async {
    await show(t, LiteShell(liteApi(), store, logout: () async {}, reload: () async {}), 360);
    await t.tap(find.text('Products').last); await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Products (2/50)'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/lite_products_360.png'));
    await t.tap(find.text('Share').last); for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 100)); }
    expect(find.textContaining('/s/kalpetta-threads-ab12'), findsWidgets);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/lite_share_360.png'));
    await t.tap(find.text('More').last); for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 100)); }
    expect(find.text('Customers'), findsOneWidget); expect(find.text('Store design'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/lite_more_360.png'));
    await t.tap(find.text('Customers')); for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 150)); }
    expect(find.text('Anu Mathew'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/lite_customers_360.png'));
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Settings and Store design screens render at 320px', (t) async {
    await show(t, LiteSettingsHub(liteApi(), '/v1/stores/s1', account: () {}, logout: () async {}), 320, 'lite_settings_hub_320');
    expect(find.text('Delivery areas'), findsOneWidget); expect(find.text('Log out'), findsOneWidget);
    await show(t, LiteSettings(liteApi(), '/v1/stores/s1', section: 'zones'), 320, 'lite_settings_zones_320');
    expect(find.text('Kalpetta town'), findsOneWidget);
    await show(t, LiteDesign(liteApi(), '/v1/stores/s1'), 320, 'lite_design_320');
    expect(find.text('Brand colour'), findsOneWidget);
  });
  testWidgets('Setup wizard steps 2 to 5', (t) async {
    await show(t, LiteWizard(liteApi(), 's1', 'kalpetta-threads-ab12', finish: () {}), 360, 'lite_wizard_2');
    await t.enterText(find.widgetWithText(TextField, 'Product name'), 'Linen Kurta'); await t.enterText(find.widgetWithText(TextField, 'Price'), '1200'); await t.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('Rs 1200'), findsOneWidget);
    await t.tap(find.text('Continue')); await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Home delivery'), findsOneWidget);
    await t.tap(find.text('Continue')); await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Payment note'), findsOneWidget);
    await t.tap(find.text('Finish')); await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Your store is ready'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/lite_wizard_done.png'));
  });
  testWidgets('Lite empty and expired states', (t) async {
    await show(t, LiteShell(liteApi(empty: true, state: 'expired', days: 0), store, logout: () async {}, reload: () async {}), 360, 'lite_empty_expired');
    expect(find.textContaining('Your store is paused'), findsWidgets);
  });
  testWidgets('Product form validates and shows long text at 320px', (t) async {
    await show(t, LiteProductForm(liteApi(), '/v1/stores/s1', {'id': 'a', 'title': 'Cotton Kurta with a really long name that wraps around the line', 'price_paise': 49900, 'compare_at_paise': 69900, 'description': 'Soft', 'sold_out': false, 'options': ['S', 'M', 'L']}), 320, 'lite_form');
    await t.enterText(find.widgetWithText(TextField, 'Price'), '0'); await t.tap(find.text('Save')); await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Enter a price'), findsOneWidget);
  });
  testWidgets('Setup validates name and WhatsApp number', (t) async {
    await show(t, LiteSetupScreen(liteApi(), onDone: () {}, onBack: () {}), 360, 'lite_setup');
    await t.tap(find.text('Create my store')); await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('store name'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Store name'), 'Kalpetta Threads');
    await t.enterText(find.widgetWithText(TextField, 'WhatsApp number'), '12345');
    await t.tap(find.text('Create my store')); await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('10-digit'), findsOneWidget);
  });
  testWidgets('Choose screen shows both options', (t) async {
    await show(t, ChooseModeScreen(liteApi(), onDone: () {}, onLogout: () {}), 360, 'lite_choose');
    expect(find.text('Light'), findsOneWidget); expect(find.textContaining('WhatsApp Order'), findsOneWidget); expect(find.text('Pro'), findsOneWidget); expect(find.text('Full store'), findsNothing);
    expect(find.textContaining('7 days free'), findsOneWidget); expect(find.textContaining('price to be announced'), findsOneWidget);
    await t.tap(find.text('Pro')); await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Choose your plan'), findsNothing); // went into the full store wizard
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Choosing Lite opens Lite setup', (t) async {
    await show(t, ChooseModeScreen(liteApi(), onDone: () {}, onLogout: () {}), 360);
    await t.tap(find.text('Light')); await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('WhatsApp number'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });
}

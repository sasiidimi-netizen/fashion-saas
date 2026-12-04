import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:seller_app/api.dart';
import 'package:seller_app/screens/lite.dart';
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
    testWidgets('Lite tabs render without overflow at ${w.toInt()}px', (t) async {
      await show(t, LiteShell(liteApi(), store, logout: () async {}, reload: () async {}), w, 'lite_products_${w.toInt()}');
      expect(find.textContaining('Products (2/50)'), findsOneWidget);
      expect(find.textContaining('12 taps this week'), findsOneWidget);
      expect(find.textContaining('Free trial'), findsWidgets);
      await t.tap(find.text('Share').last); await t.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('/s/kalpetta-threads-ab12'), findsWidgets);
      if (w == 412) await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/lite_share.png'));
      await t.tap(find.text('Account').last); await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Waiting for confirmation'), findsOneWidget);
      if (w == 412) await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/lite_account.png'));
    });
  }
  testWidgets('Lite empty and expired states', (t) async {
    await show(t, LiteShell(liteApi(empty: true, state: 'expired', days: 0), store, logout: () async {}, reload: () async {}), 360, 'lite_empty_expired');
    expect(find.text('Add your first product'), findsOneWidget);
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
    expect(find.text('Lite'), findsOneWidget); expect(find.text('Full store'), findsOneWidget);
  });
}

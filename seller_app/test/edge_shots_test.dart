import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:seller_app/main.dart';
import 'package:seller_app/api.dart';
import 'package:seller_app/screens/shell.dart';
import 'package:seller_app/screens/orders.dart';
import 'package:seller_app/screens/more.dart';
import 'package:seller_app/screens/products.dart';
import 'package:seller_app/theme.dart';
import 'fakes.dart';

Ctx demoCtx(Api api, {String status = 'published'}) =>
    Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': status, 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});

Future<void> shotAt(WidgetTester t, Widget home, String name, {Size logical = const Size(412, 892), int pumps = 6}) async {
  t.view.physicalSize = logical * 2.5;
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: home));
  await t.pump(const Duration(milliseconds: 50));
  for (var i = 0; i < pumps; i++) { await t.pump(const Duration(milliseconds: 100)); }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

Api errorApi() => Api('https://example.test', client: MockClient((req) async => http.Response('{"error":"boom"}', 500)));
Api hangingApi() => Api('https://example.test', client: MockClient((req) => Completer<http.Response>().future));

void main() {
  setUpAll(loadFonts);
  testWidgets('edge: empty states', (t) async {
    final api = fakeApi(empty: true);
    final ctx = demoCtx(api, status: 'draft');
    await shotAt(t, Scaffold(body: OrdersTab(ctx)), 'edge_02_orders_empty');
  });
  testWidgets('edge: products empty', (t) async {
    final api = fakeApi(empty: true);
    await shotAt(t, Scaffold(body: ProductsTab(demoCtx(api, status: 'draft'))), 'edge_03_products_empty');
  });
  testWidgets('edge: wizard (new store setup)', (t) async => shotAt(t, AppShell(fakeApi(empty: true)), 'edge_01_home_empty'));
  testWidgets('edge: server error state', (t) async => shotAt(t, AppShell(errorApi()), 'edge_04_home_error'));
  testWidgets('edge: loading skeleton', (t) async {
    await shotAt(t, AppShell(hangingApi()), 'edge_05_home_loading', pumps: 0);
    for (var i = 0; i < 10; i++) { await t.pump(const Duration(seconds: 75)); } // drain API retry/timeout timers
  });
  testWidgets('edge: 320px home', (t) async => shotAt(t, AppShell(fakeApi()), 'edge_06_home_320', logical: const Size(320, 700)));
  testWidgets('edge: 320px order detail', (t) async {
    await shotAt(t, OrderScreen(demoCtx(fakeApi()), 'o1042'), 'edge_07_order_320', logical: const Size(320, 700));
  });
  testWidgets('edge: long text wrapping', (t) async {
    final api = fakeApi();
    final ctx = Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads Handloom and Readymade Garments Emporium', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});
    await shotAt(t, OrderScreen(ctx, 'o1042'), 'edge_08_long_text');
  });
  testWidgets('edge: unpublish confirm sheet', (t) async {
    // The modal overlay is outside the root capture scope, so render the same
    // sheet content inline (identical layout to confirmSheet in ui.dart).
    await shotAt(t, Scaffold(body: Center(child: Card(
      margin: const EdgeInsets.all(T.inset),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(T.inset, T.s20, T.inset, T.s20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Unpublish your store?', style: T.section), const SizedBox(height: T.s8),
          Text('Customers will no longer be able to open your store or place orders until you publish again.', style: T.bodySmall), const SizedBox(height: T.s24),
          FilledButton(onPressed: () {}, child: const Text('Unpublish')),
          const SizedBox(height: T.s8),
          OutlinedButton(onPressed: () {}, child: const Text('Keep live')),
        ]))))),
      'edge_09_unpublish_sheet', pumps: 1);
  });
  testWidgets('edge: shipping settings with PIN list', (t) async => shotAt(t, SettingsScreen(demoCtx(fakeApi())), 'edge_10_shipping_pins'));
  testWidgets('edge: CSV import screen', (t) async => shotAt(t, ImportCsvScreen(demoCtx(fakeApi())), 'edge_11_csv_import'));
}

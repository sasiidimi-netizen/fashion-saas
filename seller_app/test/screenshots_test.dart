import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seller_app/main.dart';
import 'package:seller_app/api.dart';
import 'package:seller_app/screens/auth.dart';
import 'package:seller_app/screens/shell.dart';
import 'package:seller_app/screens/create_store.dart';
import 'package:seller_app/screens/orders.dart';
import 'package:seller_app/screens/products.dart';
import 'package:seller_app/theme.dart';
import 'package:seller_app/screens/theme_editor.dart';
import 'package:seller_app/screens/pages.dart';
import 'package:seller_app/screens/menus.dart';
import 'package:seller_app/screens/reviews.dart';
import 'package:seller_app/screens/abandoned.dart';
import 'package:seller_app/screens/drafts.dart';
import 'fakes.dart';

Future<void> shot(WidgetTester t, Widget home, String name) async {
  t.view.physicalSize = const Size(412 * 2.5, 892 * 2.5);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: home));
  await t.pump(const Duration(milliseconds: 50));
  for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 100)); }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

Future<Api> signedIn({bool empty = false}) async {
  final api = fakeApi(empty: empty);
  return api;
}

void main() {
  setUpAll(loadFonts);
  testWidgets('login', (t) async => shot(t, LoginScreen(fakeApi()), '01_login'));
  testWidgets('create store', (t) async => shot(t, CreateStoreScreen(fakeApi(), onDone: () {}, onLogout: () {}), '02_create_store'));
  testWidgets('home', (t) async => shot(t, AppShell(fakeApi()), '03_home'));
  testWidgets('home empty', (t) async => shot(t, AppShell(fakeApi(empty: true)), '04_home_new_store'));
  testWidgets('orders', (t) async {
    final api = fakeApi();
    await shot(t, AppShell(api), '03_home');
    await t.tap(find.text('Orders').last); await t.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/05_orders.png'));
    await t.tap(find.text('Products').last); await t.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/07_products.png'));
    await t.tap(find.text('Store').last); await t.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/09_store.png'));
    await t.tap(find.text('More').last); await t.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/10_more.png'));
  });
  testWidgets('order detail', (t) async {
    final api = fakeApi();
    late Ctx ctx;
    ctx = Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});
    await shot(t, OrderScreen(ctx, 'o1042'), '06_order_detail');
  });
  testWidgets('product detail', (t) async {
    final api = fakeApi();
    final ctx = Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});
    await shot(t, ProductScreen(ctx, 'p1'), '08_product_detail');
  });
  testWidgets('home sections editor', (t) async {
    final api = fakeApi();
    final ctx = Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});
    await shot(t, HomeSectionsScreen(ctx), '11_home_sections');
  });
  testWidgets('pages and menus', (t) async {
    final api = fakeApi();
    final ctx = Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});
    await shot(t, PagesScreen(ctx), '12_pages');
    await shot(t, MenusScreen(ctx), '13_menus');
  });
  testWidgets('reviews, drafts, abandoned', (t) async {
    final api = fakeApi();
    final ctx = Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});
    await shot(t, ReviewsScreen(ctx), '14_reviews');
    await shot(t, DraftsScreen(ctx), '15_drafts');
    await shot(t, AbandonedScreen(ctx), '16_abandoned');
  });
}

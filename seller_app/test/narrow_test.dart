import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seller_app/screens/shell.dart';
import 'package:seller_app/screens/orders.dart';
import 'package:seller_app/screens/products.dart';
import 'package:seller_app/theme.dart';
import 'fakes.dart';

// 12.4: the minimum supported viewport is 320px. Render every primary tab
// and the two deepest detail screens at 320x800 and fail on any layout error
// (RenderFlex overflow throws in debug tests).
Future<void> narrow(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(320 * 2.0, 800 * 2.0);
  t.view.devicePixelRatio = 2.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: home));
  await t.pump(const Duration(milliseconds: 50));
  for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 100)); }
}

void main() {
  setUpAll(loadFonts);
  testWidgets('320px: all primary tabs render without overflow', (t) async {
    final api = fakeApi();
    await narrow(t, AppShell(api));
    for (final tab in ['Orders', 'Products', 'Store', 'More']) {
      await t.tap(find.text(tab).last);
      await t.pump(const Duration(milliseconds: 600));
    }
  });
  testWidgets('320px: order detail renders without overflow', (t) async {
    final api = fakeApi();
    final ctx = Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});
    await narrow(t, OrderScreen(ctx, 'o1042'));
  });
  testWidgets('320px: product detail renders without overflow', (t) async {
    final api = fakeApi();
    final ctx = Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});
    await narrow(t, ProductScreen(ctx, 'p1'));
  });
}

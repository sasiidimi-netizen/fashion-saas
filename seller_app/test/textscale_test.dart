import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seller_app/screens/shell.dart';
import 'package:seller_app/screens/orders.dart';
import 'package:seller_app/theme.dart';
import 'fakes.dart';

// Studio Signal QA: every screen must survive 1.3x text scale without overflow
// (RenderFlex overflow throws in debug tests).
Future<void> scaled(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(360 * 2.0, 800 * 2.0);
  t.view.devicePixelRatio = 2.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(MediaQuery(
    data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
    child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: home),
  ));
  await t.pump(const Duration(milliseconds: 50));
  for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 100)); }
}

void main() {
  setUpAll(loadFonts);
  testWidgets('1.3x text: all primary tabs render without overflow', (t) async {
    final api = fakeApi();
    await scaled(t, AppShell(api));
    for (final tab in ['Orders', 'Products', 'Store', 'More']) {
      await t.tap(find.text(tab).last);
      await t.pump(const Duration(milliseconds: 600));
    }
  });
  testWidgets('1.3x text: order detail renders without overflow', (t) async {
    final api = fakeApi();
    final ctx = Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});
    await scaled(t, OrderScreen(ctx, 'o1042'));
  });
}

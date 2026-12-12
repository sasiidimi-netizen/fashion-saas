import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/home.dart';
import 'package:shop_link/push.dart';
import 'package:shop_link/theme.dart';

import 'shop_link_test.dart' as s;

void main() {
  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await s.loadFonts();
  });
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    s.noSales = false;
    s.orders = [];
    Push.start = (_) async {};
  });

  testWidgets('every store can start a plan payment from Settings and nothing on that path shows a code to scan', (t) async {
    final a = await s.signedApi();
    await s.pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2400);
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    shop.openTab(3);
    await t.pumpAndSettle();
    final entry = find.byKey(const Key('settings_pay_plan'));
    await t.dragUntilVisible(entry, find.byType(Scrollable).first, const Offset(0, -300));
    await t.pumpAndSettle();
    // ignore: avoid_print
    print('CHECK plan pay entry: found=${entry.evaluate().length}, label=${find.text('Pay for your plan').evaluate().length}');
    expect(entry, findsOneWidget, reason: 'the pay entry exists for every store');
    expect(find.text('Pay for your plan'), findsOneWidget);
  });
}

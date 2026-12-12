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

  testWidgets('a new seller is held on the AutoPay setup step and cannot reach the shop until it is confirmed', (t) async {
    final a = await s.signedApi();
    await s.pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2400);
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    shop.needsSetup.value = true;
    await t.pumpAndSettle();
    // ignore: avoid_print
    print('CHECK plan setup: title=${find.byKey(const Key('plan_setup_title')).evaluate().length}, button=${find.byKey(const Key('plan_setup_pay')).evaluate().length}, products=${find.text('Products').evaluate().length}');
    expect(find.byKey(const Key('plan_setup_title')), findsOneWidget, reason: 'the setup step is shown');
    expect(find.byKey(const Key('plan_setup_pay')), findsOneWidget, reason: 'one way forward');
    expect(find.text('Start with Rs 2'), findsOneWidget, reason: 'the amount is the thing he taps');
    expect(find.textContaining('AutoPay'), findsNothing, reason: 'the screen does not say AutoPay');
    // confirmed: the gate lifts
    shop.needsSetup.value = false;
    await t.pumpAndSettle();
    expect(find.byKey(const Key('plan_setup_title')), findsNothing, reason: 'the shop opens once the mandate is confirmed');
  });
}

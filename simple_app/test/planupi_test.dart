import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shop_link/home.dart';
import 'package:shop_link/planlock.dart';
import 'package:shop_link/theme.dart';
import 'package:shop_link/upi.dart';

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
  });

  testWidgets('the plan screen shows the plan price as a UPI code the seller can pay', (t) async {
    final a = await s.signedApi();
    await s.pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2400);
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    shop.priceRupees = 69;
    shop.planState = 'locked';
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Scaffold(body: PlanLock(shop))));
    await t.pumpAndSettle();
    final qr = find.byType(QrImageView);
    // ignore: avoid_print
    print('CHECK plan upi: price text=${find.text('Rs 69').evaluate().length}, qr=${qr.evaluate().length}, vpa=${find.text(upiVpa).evaluate().length}, open=${find.text('Open UPI app').evaluate().length}');
    expect(find.text('Rs 69'), findsWidgets, reason: 'the plan price comes from config, in rupees');
    expect(qr, findsOneWidget, reason: 'a scannable code for the plan amount');
    expect(find.text(upiVpa), findsOneWidget, reason: 'the UPI ID is shown under the code');
    expect(find.text('Open UPI app'), findsOneWidget, reason: 'one tap opens the seller\'s UPI app');
    expect(find.text('Continue to payment'), findsOneWidget, reason: 'the reference-number step stays');
  });
}

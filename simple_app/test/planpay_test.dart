import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shop_link/home.dart';
import 'package:shop_link/push.dart';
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
    Push.start = (_) async {};
  });

  testWidgets('every store can open the plan payment screen from Settings and see amount, code, UPI ID and the reference field', (t) async {
    final a = await s.signedApi();
    await s.pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2400);
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    shop.openTab(3);
    await t.pumpAndSettle();
    final entry = find.byKey(const Key('settings_pay_upi'));
    await t.dragUntilVisible(entry, find.byType(Scrollable).first, const Offset(0, -300));
    await t.pumpAndSettle();
    // ignore: avoid_print
    print('CHECK plan pay: entry=${entry.evaluate().length}, upi id on screen before tap=${find.text(upiVpa).evaluate().length}');
    expect(entry, findsOneWidget, reason: 'the payment screen is reachable from Settings for every store');
    await t.tap(entry);
    await t.pumpAndSettle();
    final qr = find.byType(QrImageView);
    // ignore: avoid_print
    print('TEXTS: ' + t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').where((x) => x.isNotEmpty).join(' | '));
    // ignore: avoid_print
    print('CHECK plan pay screen: amount=${find.textContaining('Rs ').evaluate().length}, qr=${qr.evaluate().length}, vpa=${find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('@')).evaluate().length}, open=${find.text('Open UPI app').evaluate().length}, ref=${find.byKey(const Key('plan_pay_ref')).evaluate().length}, paid=${find.byKey(const Key('plan_pay_send')).evaluate().length}');
    expect(find.textContaining('Rs '), findsWidgets, reason: 'the plan amount is shown in rupees');
    expect(qr, findsOneWidget, reason: 'a scannable code');
    expect(find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('@')), findsOneWidget, reason: 'a UPI ID is shown under the code even with no server setting');
    expect(find.text('Open UPI app'), findsOneWidget, reason: 'one tap opens a UPI app');
    expect(find.byKey(const Key('plan_pay_ref')), findsOneWidget, reason: 'where to send the reference');
    expect(find.byKey(const Key('plan_pay_send')), findsOneWidget, reason: 'the I-have-paid action');
  });
}

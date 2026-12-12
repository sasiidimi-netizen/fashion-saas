import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shop_link/upi.dart';

import 'shop_link_test.dart' as s;

void main() {
  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await s.loadFonts();
  });
  setUp(() {
    upiVpa = 'sabeelckd4@okicici';
    upiPayee = 'Shopmate';
  });
  tearDown(() {
    upiVpa = '';
    upiPayee = '';
  });

  test('the UPI intent carries the shop, the amount in rupees and the note', () {
    final link = upiIntent(amountPaise: 129900, note: 'Order 12 & 3');
    expect(link, startsWith('upi://pay?'));
    final q = Uri.parse(link).queryParameters;
    expect(q['pa'], 'sabeelckd4@okicici');
    expect(q['pn'], 'Shopmate');
    expect(q['am'], '1299.00', reason: 'rupees with two decimals, never paise');
    expect(q['cu'], 'INR');
    expect(q['tn'], 'Order 12 & 3', reason: 'a note with an ampersand must survive the round trip');
  });

  test('a VPA that is not the right shape counts as not set up', () {
    upiVpa = 'sabeelckd4';
    expect(upiReady, isFalse);
    upiVpa = 'sabeel ckd@okicici';
    expect(upiReady, isFalse);
    upiVpa = 'sabeelckd4@okicici';
    expect(upiReady, isTrue);
  });

  testWidgets('with no UPI ID the step says payments are not set up', (t) async {
    upiVpa = '';
    await s.pumpApp(t, const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: PayByUpi(amountPaise: 129900)))), h: 1600);
    expect(find.text('Payments are not set up yet'), findsOneWidget);
    expect(find.byType(QrImageView), findsNothing, reason: 'no code to scan before the shop has a UPI ID');
  });

  testWidgets('with a UPI ID the step shows the amount, the code and the way into a UPI app', (t) async {
    await s.pumpApp(
      t,
      const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: PayByUpi(amountPaise: 129900, orderNumber: 12)))),
      h: 1600,
    );
    expect(find.text('Rs 1,299'), findsOneWidget);
    expect(find.text('sabeelckd4@okicici'), findsOneWidget);
    expect(find.text('Open UPI app'), findsOneWidget);
    final qr = t.widget<QrImageView>(find.byType(QrImageView));
    expect((qr.key as ValueKey<String>).value, upiIntent(amountPaise: 129900, note: 'Order 12'),
        reason: 'the code has to encode the same intent the button opens');
    expect(find.textContaining('does not tell the app'), findsOneWidget,
        reason: 'the step has to say a UPI code gives no confirmation');
  });
}

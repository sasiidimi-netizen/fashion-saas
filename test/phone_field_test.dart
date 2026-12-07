import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop_link/countries.dart';
import 'package:shop_link/phone_field.dart';

void main() {
  test('legacy 10 digit is India', () {
    final (c, n) = splitStored('9876543210');
    expect(c.iso, 'IN'); expect(n, '9876543210');
    final (c2, n2) = splitStored('971501234567');
    expect(c2.iso, 'AE'); expect(n2, '501234567');
  });
  test('per country checks', () {
    expect(checkNational(countryOf('IN'), '5876543210'), isNotNull);
    expect(checkNational(countryOf('IN'), '98765 43210'), isNull);
    expect(checkNational(countryOf('AE'), '501234567'), isNull);
    expect(checkNational(countryOf('AE'), '5012345'), isNotNull);
    expect(fullNumber(countryOf('AE'), '50 123 4567'), '971501234567');
  });
  testWidgets('picker search and select', (t) async {
    final c = TextEditingController(); final cc = ValueNotifier(countryOf('IN'));
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: PhoneField(controller: c, country: cc)))));
    expect(find.text('+91'), findsOneWidget);
    await t.tap(find.byKey(const Key('country_chip'))); await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('country_search')), 'emirates'); await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('country_AE'))); await t.pumpAndSettle();
    expect(cc.value.iso, 'AE'); expect(find.text('+971'), findsOneWidget);
    await t.enterText(find.byType(TextField), '12345'); await t.pump();
    expect(find.textContaining('9 digits'), findsOneWidget);
  });
}

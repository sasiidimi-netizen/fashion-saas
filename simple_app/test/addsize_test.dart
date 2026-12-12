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

  testWidgets('a size that is not in the presets can be added and is saved', (t) async {
    final a = await s.signedApi();
    await s.pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2400);
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    shop.openTab(1);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product').first);
    await t.pumpAndSettle();
    await t.dragUntilVisible(find.text('XS'), find.byType(Scrollable).first, const Offset(0, -300));
    await t.pumpAndSettle();
    expect(find.text('XS'), findsOneWidget, reason: 'XS is in the preset row');
    await t.dragUntilVisible(find.text('+ Add size'), find.byType(Scrollable).first, const Offset(0, -200));
    await t.pumpAndSettle();
    await t.tap(find.text('+ Add size'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('add_size_field')), '3xl');
    await t.tap(find.byKey(const Key('add_size_save')));
    await t.pumpAndSettle();
    // ignore: avoid_print
    print('CHECK add size: chip after adding=${find.text('3XL').evaluate().length}');
    // the chip and, once picked, its row with the delete control
    expect(find.text('3XL'), findsWidgets, reason: 'the typed size becomes a chip, uppercased');
    await t.tap(find.text('3XL').first);
    await t.pump();
    expect(find.text('3XL'), findsWidgets);
  });
}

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

  testWidgets('each size carries the same Delete this size control as the category, with its confirm', (t) async {
    final a = await s.signedApi();
    await s.pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2400);
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    shop.openTab(1);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product').first);
    await t.pumpAndSettle();

    await t.dragUntilVisible(find.text('+ Add size'), find.byType(Scrollable).first, const Offset(0, -200));
    await t.pumpAndSettle();
    await t.tap(find.text('+ Add size'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('add_size_field')), '4xl');
    await t.tap(find.byKey(const Key('add_size_save')));
    await t.pumpAndSettle();
    await t.tap(find.text('4XL').first);
    await t.pumpAndSettle();

    // ignore: avoid_print
    print('CHECK delete size: chip=${find.text('4XL').evaluate().length}, delete controls=${find.text('Delete this size').evaluate().length}, old remove chip=${find.text('- Remove size').evaluate().length}');
    expect(find.text('4XL'), findsNWidgets(2), reason: 'the chip and its row');
    expect(find.text('Delete this size'), findsWidgets, reason: 'one delete control per size on the product');
    expect(find.text('- Remove size'), findsNothing, reason: 'the chip-style removal is gone');

    // a second tap on a picked chip must not delete anything
    await t.tap(find.text('4XL').first);
    await t.pumpAndSettle();
    expect(find.text('4XL'), findsNWidgets(2), reason: 'tapping a picked chip is not a delete');

    final del = find.byKey(const Key('del_size_4XL'));
    await t.dragUntilVisible(del, find.byType(Scrollable).first, const Offset(0, -200));
    await t.pumpAndSettle();
    await t.tap(del);
    await t.pumpAndSettle();
    // ignore: avoid_print
    print('CHECK delete size: confirm title=${find.text('Delete this size?').evaluate().length}');
    expect(find.text('Delete this size?'), findsOneWidget, reason: 'the same confirm the category delete uses');
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    // ignore: avoid_print
    print('CHECK delete size: chip after delete=${find.text('4XL').evaluate().length}');
    expect(find.text('4XL'), findsNothing, reason: 'the size and its row are gone');
  });
}

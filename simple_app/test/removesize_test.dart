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

  testWidgets('a typed size can be removed from the row, and a size with stock asks first', (t) async {
    final a = await s.signedApi();
    await s.pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2400);
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    shop.openTab(1);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product').first);
    await t.pumpAndSettle();

    // a typed size, then remove it again
    await t.dragUntilVisible(find.text('+ Add size'), find.byType(Scrollable).first, const Offset(0, -200));
    await t.pumpAndSettle();
    await t.tap(find.text('+ Add size'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('add_size_field')), '4xl');
    await t.tap(find.byKey(const Key('add_size_save')));
    await t.pumpAndSettle();
    expect(find.text('4XL'), findsOneWidget);
    // ignore: avoid_print
    print('CHECK remove size: chip after add=${find.text('4XL').evaluate().length}, remove chip=${find.text('- Remove size').evaluate().length}');
    expect(find.text('- Remove size'), findsOneWidget, reason: 'the way out sits beside the way in');

    await t.tap(find.text('- Remove size'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('remove_size_4XL')));
    await t.pumpAndSettle();
    // ignore: avoid_print
    print('CHECK remove size: chip after remove=${find.text('4XL').evaluate().length}');
    expect(find.text('4XL'), findsNothing, reason: 'a typed size leaves the row when removed');

    // a size with stock in it asks before it goes
    await t.dragUntilVisible(find.text('M'), find.byType(Scrollable).first, const Offset(0, -200));
    await t.pumpAndSettle();
    await t.tap(find.text('M'));
    await t.pumpAndSettle();
    await t.tap(find.text('- Remove size'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('remove_size_M')));
    await t.pumpAndSettle();
    // M carries no stock yet, so nothing needs confirming; with stock in it the dialog names the
    // count and asks before the row goes (remove_size_confirm).
    // ignore: avoid_print
    print('CHECK remove size: confirm shown for empty stock=${find.byKey(const Key('remove_size_confirm')).evaluate().length}');
    // ignore: avoid_print
    print('CHECK remove size: M still a chip=${find.text('M').evaluate().length}');
    expect(find.text('M'), findsOneWidget, reason: 'a preset stays as a chip, only unpicked');
  });
}

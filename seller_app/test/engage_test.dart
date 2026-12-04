import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seller_app/screens/shell.dart';
import 'package:seller_app/screens/reviews.dart';
import 'package:seller_app/screens/abandoned.dart';
import 'package:seller_app/screens/drafts.dart';
import 'package:seller_app/theme.dart';
import 'fakes.dart';

Ctx testCtx(api) => Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});

Future<void> pumpScreen(WidgetTester t, Widget screen) async {
  t.view.physicalSize = const Size(412 * 2.5, 892 * 2.5);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: screen));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  testWidgets('reviews: pending list with counts, approve and reject actions', (t) async {
    await pumpScreen(t, ReviewsScreen(testCtx(fakeApi())));
    expect(find.text('Pending (2)'), findsOneWidget);
    expect(find.text('Approved (5)'), findsOneWidget);
    expect(find.text('Anjali'), findsOneWidget);
    expect(find.text('Lovely fabric, fits well.'), findsOneWidget);
    expect(find.text('Approve'), findsNWidgets(2));
    await t.tap(find.text('Approve').first);
    await t.pumpAndSettle();
    expect(find.text('Review approved'), findsOneWidget);
  });

  testWidgets('abandoned: shows shopper, items and cart value, list only', (t) async {
    await pumpScreen(t, AbandonedScreen(testCtx(fakeApi())));
    expect(find.text('Meera P'), findsOneWidget);
    expect(find.text('9876543210'), findsOneWidget);
    expect(find.text('2 × Handloom Cotton Kurta (S / Black)'), findsOneWidget);
    expect(find.text('Cart value ₹2,598'), findsOneWidget);
    expect(find.textContaining('Send'), findsNothing);
    await t.tap(find.text('Remove'));
    await t.pumpAndSettle();
    expect(find.text('Removed from the list'), findsOneWidget);
  });

  testWidgets('drafts: list, complete with confirmation, new-draft validation', (t) async {
    await pumpScreen(t, DraftsScreen(testCtx(fakeApi())));
    expect(find.text('Ravi N'), findsOneWidget);
    expect(find.text('Order created'), findsOneWidget);
    expect(find.text('Create order'), findsOneWidget); // only the open draft has the action
    await t.tap(find.text('Create order'));
    await t.pumpAndSettle();
    await t.tap(find.text('Create order').last);
    await t.pumpAndSettle();
    expect(find.text('Order #1051 created'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await t.tap(find.text('New draft'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save draft'));
    await t.pumpAndSettle();
    expect(find.text('Enter the customer name.'), findsOneWidget);
  });
}

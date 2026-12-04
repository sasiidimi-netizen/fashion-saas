import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seller_app/screens/shell.dart';
import 'package:seller_app/screens/pages.dart';
import 'package:seller_app/screens/menus.dart';
import 'package:seller_app/theme.dart';
import 'fakes.dart';

Ctx testCtx(api) => Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});

Future<void> pumpScreen(WidgetTester t, api, Widget screen) async {
  t.view.physicalSize = const Size(412 * 2.5, 892 * 2.5);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: screen));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  testWidgets('pages: list shows title, handle and hidden state', (t) async {
    await pumpScreen(t, fakeApi(), PagesScreen(testCtx(fakeApi())));
    expect(find.text('Our Story'), findsOneWidget);
    expect(find.text('/pages/our-story'), findsOneWidget);
    expect(find.text('/pages/size-and-care · hidden'), findsOneWidget);
    expect(find.text('Add page'), findsOneWidget);
  });

  testWidgets('pages: new page sheet validates title and posts', (t) async {
    final api = fakeApi();
    await pumpScreen(t, api, PagesScreen(testCtx(api)));
    await t.tap(find.text('Add page'));
    await t.pumpAndSettle();
    await t.tap(find.text('Add page').last); // sheet submit without a title
    await t.pumpAndSettle();
    expect(find.text('Give the page a title.'), findsOneWidget);
    await t.pump(const Duration(seconds: 5)); // let the error toast clear the submit button
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Title'), 'Our Looms');
    await t.enterText(find.widgetWithText(TextField, 'Content'), 'Three generations of weavers.');
    await t.tap(find.text('Add page').last);
    await t.pumpAndSettle();
    expect(find.text('Page added'), findsOneWidget);
  });

  testWidgets('menus: header list loads, footer starts on built-in links', (t) async {
    await pumpScreen(t, fakeApi(), MenusScreen(testCtx(fakeApi())));
    expect(find.text('Header menu'), findsOneWidget);
    expect(find.text('Footer menu'), findsOneWidget);
    expect(find.text('Shop'), findsOneWidget);
    expect(find.text('/pages/our-story'), findsOneWidget);
    expect(find.text('No custom links: the built-in links are used.'), findsOneWidget);
    expect(t.widget<FilledButton>(find.byType(FilledButton).first).onPressed, isNull); // no edits yet
  });

  testWidgets('menus: add link validates the url and enables save', (t) async {
    final api = fakeApi();
    await pumpScreen(t, api, MenusScreen(testCtx(api)));
    await t.tap(find.text('Add link').first);
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Label'), 'Instagram');
    await t.enterText(find.widgetWithText(TextField, 'Link'), 'instagram.com/mundakkal');
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(find.text('The link must start with / or https://'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Link'), 'https://instagram.com/mundakkal');
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(find.text('Instagram'), findsOneWidget);
    expect(t.widget<FilledButton>(find.byType(FilledButton).first).onPressed, isNotNull);
  });
}

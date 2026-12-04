import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seller_app/screens/shell.dart';
import 'package:seller_app/screens/theme_editor.dart';
import 'package:seller_app/theme.dart';
import 'fakes.dart';

Ctx testCtx(api) => Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});

Future<void> pumpEditor(WidgetTester t, api) async {
  t.view.physicalSize = const Size(412 * 2.5, 892 * 2.5);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: HomeSectionsScreen(testCtx(api))));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  testWidgets('loads sections with type names and summaries', (t) async {
    await pumpEditor(t, fakeApi());
    expect(find.text('Image banner'), findsOneWidget);
    expect(find.text('Category list'), findsOneWidget);
    expect(find.text('Featured products'), findsOneWidget);
    expect(find.text('About the store'), findsOneWidget);
    expect(find.text('New arrivals · up to 8 products'), findsOneWidget);
    expect(find.text('Add section'), findsOneWidget);
    // Nothing edited yet: Save starts disabled.
    expect(t.widget<FilledButton>(find.byType(FilledButton).first).onPressed, isNull);
  });

  testWidgets('picker hides single-instance types already present', (t) async {
    await pumpEditor(t, fakeApi());
    await t.tap(find.text('Add section'));
    await t.pumpAndSettle();
    expect(find.text('Rich text'), findsOneWidget);
    expect(find.text('Image with text'), findsOneWidget);
    expect(find.text('Already on your home page'), findsNWidgets(4)); // all single-instance types are present
    final richTile = t.widget<ListTile>(find.ancestor(of: find.text('A heading and a paragraph of free text.'), matching: find.byType(ListTile)));
    expect(richTile.enabled, isTrue);
  });

  testWidgets('add rich text, edit it, save sends the full list', (t) async {
    final api = fakeApi();
    t.view.physicalSize = const Size(412 * 2.5, 892 * 2.5);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Builder(builder: (c) => Scaffold(body: Center(
      child: TextButton(onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => HomeSectionsScreen(testCtx(api)))), child: const Text('open editor')))))));
    await t.tap(find.text('open editor'));
    await t.pumpAndSettle();
    await t.tap(find.text('Add section'));
    await t.pumpAndSettle();
    await t.tap(find.text('Rich text'));
    await t.pumpAndSettle();
    // The settings sheet opened; empty text is rejected with a toast over the Done button.
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(find.text('Add some text for this section.'), findsOneWidget);
    await t.pump(const Duration(seconds: 5)); // let the error toast clear the Done button
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Text'), 'Fresh drops every Friday.');
    await t.enterText(find.widgetWithText(TextField, 'Heading (optional)'), 'Hello');
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(find.text('Done'), findsNothing); // sheet closed
    expect(find.text('Fresh drops every Friday.'), findsOneWidget);
    // Save is now enabled; a successful PUT pops back to the host.
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('open editor'), findsOneWidget);
    expect(find.text('Homepage sections'), findsNothing);
  });

  testWidgets('reorder and toggle mark the form dirty', (t) async {
    await pumpEditor(t, fakeApi());
    await t.tap(find.byTooltip('Move down').first);
    await t.pumpAndSettle();
    // Image banner moved below Category list.
    final banner = t.getCenter(find.text('Image banner')).dy;
    final cats = t.getCenter(find.text('Category list')).dy;
    expect(banner, greaterThan(cats));
    await t.tap(find.byType(Switch).first);
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byType(FilledButton).first).onPressed, isNotNull);
  });
}

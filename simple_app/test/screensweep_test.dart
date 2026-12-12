// Screen sweep: walk the seller app's remaining screens on a phone viewport and capture each one.
// Prints the visible text before every shot so a frame can be matched to a screen.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/api.dart';
import 'package:shop_link/home.dart';
import 'package:shop_link/theme.dart';

import 'shop_link_test.dart' as s;

const base = 'https://shopmate-workers.uw1o5j.workers.dev';

Future<void> settle(WidgetTester t, {int rounds = 8}) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    for (var j = 0; j < 3; j++) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }
}

String seen(WidgetTester t, [int n = 14]) => t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').where((x) => x.isNotEmpty).take(n).join(' | ');

Future<void> snap(WidgetTester t, String name) async {
  await settle(t, rounds: 3);
  final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
  await t.runAsync(() async {
    final img = await ro.toImage(pixelRatio: 3);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);

    File('/downloads/shots/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
    img.dispose();
  });
  print('SNAP $name :: ${seen(t)}');
}

Future<Api> liveApi() async {
  final pw = File('/downloads/shop_temp_password.txt').readAsStringSync().trim();
  final r = await http.post(Uri.parse('$base/v1/auth/login'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({'email': 'sasiidimi+shoptest@gmail.com', 'password': pw}));
  if (r.statusCode != 200) throw StateError('login ${r.statusCode} ${r.body}');
  final j = jsonDecode(r.body) as Map;
  final a = Api(base);
  await a.write('access', j['access_token'] as String);
  await a.write('refresh', j['refresh_token'] as String?);
  await a.restore();
  return a;
}

void main() {
  setUpAll(() async {
    await s.loadFonts();
  });

  testWidgets('screen sweep', (t) async {
    HttpOverrides.global = null;
    FlutterSecureStorage.setMockInitialValues({});
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final a = (await t.runAsync(liveApi))!;
    await t.pumpWidget(RepaintBoundary(
      key: const Key('shot'),
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)),
    ));
    await settle(t, rounds: 16);

    // Store tab (the dashboard)
    await snap(t, 's_store');
    // a second range: if the card fills in now, the first request only needed a warm socket
    if (find.text('7 days').evaluate().isNotEmpty) {
      await t.tap(find.text('7 days').first);
      await settle(t, rounds: 8);
      await snap(t, 's_store_7d');
    }

    // Settings
    if (find.text('Settings').evaluate().isNotEmpty) {
      await t.tap(find.text('Settings').last);
      await settle(t);
      await snap(t, 's_settings');
      final lv = find.byType(Scrollable);
      if (lv.evaluate().isNotEmpty) {
        await t.drag(lv.first, const Offset(0, -500));
        await settle(t, rounds: 3);
        await snap(t, 's_settings_more');
      }
    }

    // Add product form
    if (find.text('Products').evaluate().isNotEmpty) {
      await t.tap(find.text('Products').last);
      await settle(t);
      final add = find.textContaining('Add product');
      if (add.evaluate().isNotEmpty) {
        await t.tap(add.last);
        await settle(t);
        await snap(t, 's_product_form');
        final sc = find.byType(Scrollable);
        if (sc.evaluate().isNotEmpty) {
          await t.drag(sc.first, const Offset(0, -600));
          await settle(t, rounds: 3);
          await snap(t, 's_product_form_more');
        }
        // leave the form without saving
        if (find.byIcon(Icons.arrow_back).evaluate().isNotEmpty) {
          await t.tap(find.byIcon(Icons.arrow_back).first);
          await settle(t, rounds: 3);
        } else if (find.byType(BackButton).evaluate().isNotEmpty) {
          await t.tap(find.byType(BackButton).first);
          await settle(t, rounds: 3);
        }
      }
      // category manager
      final tune = find.byKey(const Key('cats_manage'));
      if (tune.evaluate().isNotEmpty) {
        await t.tap(tune.first);
        await settle(t);
        await snap(t, 's_categories');
        if (find.byIcon(Icons.arrow_back).evaluate().isNotEmpty) {
          await t.tap(find.byIcon(Icons.arrow_back).first);
          await settle(t, rounds: 3);
        }
      }
    }

    // Order detail
    if (find.text('Orders').evaluate().isNotEmpty) {
      await t.tap(find.text('Orders').last);
      await settle(t);
      await snap(t, 's_orders_list');
      // open the order card by the buyer's name, then by the card's own tap target
      final byName = find.text('Nithya Raj');
      if (byName.evaluate().isNotEmpty) {
        await t.tap(byName.first);
        await settle(t);
        await snap(t, 's_order_detail');
        if (t.widgetList<Text>(find.byType(Text)).every((w) => (w.data ?? '') != 'Order #3')) {
          // still on the list: try the card container itself
          final cards = find.byType(InkWell);
          if (cards.evaluate().isNotEmpty) {
            await t.tap(cards.first);
            await settle(t);
            await snap(t, 's_order_detail2');
          }
        }
      }
    }
  });
}

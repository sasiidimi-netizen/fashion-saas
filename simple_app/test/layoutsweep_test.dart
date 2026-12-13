// Tablet (desk) layout and a large system text size: the two places a phone layout usually breaks.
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

Future<void> settle(WidgetTester t, {int rounds = 10}) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    for (var j = 0; j < 3; j++) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }
}

Future<void> snap(WidgetTester t, String name) async {
  await settle(t, rounds: 3);
  final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
  await t.runAsync(() async {
    final img = await ro.toImage(pixelRatio: 2);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/shots/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
    img.dispose();
  });
  print('SNAP $name :: ' + t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').where((x) => x.isNotEmpty).take(16).join(' | '));
}

Future<Api> liveApi() async {
  final pw = File('/downloads/shop_temp_password.txt').readAsStringSync().trim();
  final r = await http.post(Uri.parse('$base/v1/auth/login'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({'email': 'sasiidimi+shoptest@gmail.com', 'password': pw}));
  if (r.statusCode != 200) throw StateError('login ${r.statusCode}');
  final j = jsonDecode(r.body) as Map;
  final a = Api(base);
  await a.write('access', j['access_token'] as String);
  await a.write('refresh', j['refresh_token'] as String?);
  await a.restore();
  return a;
}

Future<void> boot(WidgetTester t, {required Size size, required double dpr, double textScale = 1.0}) async {
  HttpOverrides.global = null;
  FlutterSecureStorage.setMockInitialValues({});
  debugDisableShadows = false;
  addTearDown(() => debugDisableShadows = true);
  t.view.physicalSize = size;
  t.view.devicePixelRatio = dpr;
  addTearDown(t.view.reset);
  final a = (await t.runAsync(liveApi))!;
  await t.pumpWidget(RepaintBoundary(
    key: const Key('shot'),
    child: MediaQuery(
      data: MediaQueryData(size: size / dpr, textScaler: TextScaler.linear(textScale), devicePixelRatio: dpr),
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)),
    ),
  ));
  await settle(t, rounds: 16);
}

void main() {
  setUpAll(() async {
    await s.loadFonts();
  });

  testWidgets('tablet desk layout', (t) async {
    await boot(t, size: const Size(2048, 2732), dpr: 2); // 1024 x 1366 logical
    await snap(t, 'd_store');
    if (find.text('Products').evaluate().isNotEmpty) {
      await t.tap(find.text('Products').last);
      await settle(t);
      await snap(t, 'd_products');
    }
    if (find.text('Orders').evaluate().isNotEmpty) {
      await t.tap(find.text('Orders').last);
      await settle(t);
      await snap(t, 'd_orders');
    }
  });

  testWidgets('large text', (t) async {
    await boot(t, size: const Size(1080, 2400), dpr: 3, textScale: 1.3);
    if (find.text('Products').evaluate().isNotEmpty) {
      await t.tap(find.text('Products').last);
      await settle(t);
      await snap(t, 'x_products');
    }
    if (find.text('Orders').evaluate().isNotEmpty) {
      await t.tap(find.text('Orders').last);
      await settle(t);
      await snap(t, 'x_orders');
    }
  });
}

// The plan gate: what a seller sees before the shop opens. Captured on a phone viewport.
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

Future<void> snap(WidgetTester t, String name) async {
  await settle(t, rounds: 3);
  final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
  await t.runAsync(() async {
    final img = await ro.toImage(pixelRatio: 3);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/shots/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
    img.dispose();
  });
  print('SNAP $name :: ' + t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').where((x) => x.isNotEmpty).take(14).join(' | '));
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

void main() {
  setUpAll(() async {
    await s.loadFonts();
  });

  testWidgets('offline state', (t) async {
    HttpOverrides.global = null;
    FlutterSecureStorage.setMockInitialValues({});
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    // a host that does not resolve: the app must say so, not spin forever
    final a = (await t.runAsync(liveApi))!;
    final dead = Api('https://shopmate-nope.invalid');
    await dead.write('access', 'x');
    await dead.restore();
    await t.pumpWidget(RepaintBoundary(
      key: const Key('shot'),
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(dead)),
    ));
    await settle(t, rounds: 14);
    await snap(t, 'g_offline');
  });

  testWidgets('plan gate', (t) async {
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
    await settle(t, rounds: 18);
    await snap(t, 'g_plan');
  });
}

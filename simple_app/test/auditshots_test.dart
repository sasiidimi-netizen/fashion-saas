// Audit capture harness: the real app against the real backend on a phone-sized viewport
// (360 x 800 logical, 3x). One frame per named state, written to /downloads/shots/.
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
// b_ captures the shipped code, a_ the fixed code, so every pair is the same build settings.
const pfx = String.fromEnvironment('SHOT_PREFIX', defaultValue: 'a_');

Future<void> settle(WidgetTester t, {int rounds = 10}) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    for (var j = 0; j < 3; j++) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }
}

Future<void> snap(WidgetTester t, String name) async {
  await settle(t, rounds: 4);
  final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
  await t.runAsync(() async {
    final img = await ro.toImage(pixelRatio: 3);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('/downloads/shots').createSync(recursive: true);
    File('/downloads/shots/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
    img.dispose();
  });
  print('SNAP $name');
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

Future<void> warmPhotos(WidgetTester t) async {
  await t.runAsync(() async {
    final pw = File('/downloads/shop_temp_password.txt').readAsStringSync().trim();
    final lr = await http.post(Uri.parse('$base/v1/auth/login'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'email': 'sasiidimi+shoptest@gmail.com', 'password': pw}));
    final tok = (jsonDecode(lr.body) as Map)['access_token'] as String;
    final r = await http.get(Uri.parse('$base/public/aarohi-test-studio-3198/products'));
    final j = jsonDecode(r.body) as Map;
    for (final p in (j['products'] as List)) {
      final imgs = ((p['images'] as List?) ?? const []);
      final url = (p['thumb_url'] as String?) ?? (imgs.isEmpty ? null : imgs.first as String);
      if (url == null) continue;
      final res = await http.get(Uri.parse(url));
      if (res.statusCode != 200) continue;
      final codec = await ui.instantiateImageCodec(res.bodyBytes, targetWidth: 600);
      final frame = await codec.getNextFrame();
      final provider = ResizeImage(NetworkImage(url), width: 600);
      final key = await provider.obtainKey(ImageConfiguration.empty);
      PaintingBinding.instance.imageCache.putIfAbsent(
        key,
        () => OneFrameImageStreamCompleter(Future<ImageInfo>.value(ImageInfo(image: frame.image))),
      );
    }
    print('WARMED');
  });
}

Future<void> boot(WidgetTester t) async {
  HttpOverrides.global = null;
  FlutterSecureStorage.setMockInitialValues({});
  debugDisableShadows = false;
  addTearDown(() => debugDisableShadows = true);
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await warmPhotos(t);
  final a = (await t.runAsync(liveApi))!;
  await t.pumpWidget(RepaintBoundary(
    key: const Key('shot'),
    child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)),
  ));
  await settle(t, rounds: 16);
}

void main() {
  setUpAll(() async {
    await s.loadFonts();
  });

  testWidgets('products and orders: chip strip and bottom edge', (t) async {
    await boot(t);

    // ---------- Products ----------
    await t.tap(find.text('Products').last);
    await settle(t, rounds: 8);
    print('PROD: ' + t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').where((x) => x.isNotEmpty).take(16).join(' | '));
    await snap(t, pfx + 'prod_rest');
    // the same state again after five quiet seconds: a patch that disappears was animation residue
    await t.pump(const Duration(seconds: 5));
    await snap(t, pfx + 'prod_rest_late');

    // the grid: a row of cards parked under the action button, then the very end of the list
    final grid = find.byType(GridView);
    if (grid.evaluate().isNotEmpty) {
      await t.drag(grid.first, const Offset(0, -900));
      await snap(t, pfx + 'prod_grid_mid');
      for (var i = 0; i < 5; i++) {
        await t.drag(grid.first, const Offset(0, -600));
        await settle(t, rounds: 2);
      }
      await snap(t, pfx + 'prod_grid_bottom');
      for (var i = 0; i < 8; i++) {
        await t.drag(grid.first, const Offset(0, 600));
        await settle(t, rounds: 1);
      }
    }

    // the chip row: dragged sideways, then a chip tapped that started off-screen
    final all = find.text('All');
    if (all.evaluate().isNotEmpty) {
      await t.drag(all.first, const Offset(-260, 0));
      await snap(t, pfx + 'prod_strip_dragged');
    }
    final gadget = find.text('Gadgets');
    if (gadget.evaluate().isNotEmpty) {
      await t.tap(gadget.first);
      await settle(t, rounds: 6);
      print('PRODCHIP: ' + t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').where((x) => x.isNotEmpty).take(16).join(' | '));
      await snap(t, pfx + 'prod_chip_gadgets');
    }

    // ---------- Orders ----------
    await t.tap(find.text('Orders').last);
    await settle(t, rounds: 8);
    print('ORD: ' + t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').where((x) => x.isNotEmpty).take(18).join(' | '));
    await snap(t, pfx + 'orders_rest');

    final ordAll = find.text('All');
    if (ordAll.evaluate().isNotEmpty) {
      await t.drag(ordAll.first, const Offset(-320, 0));
      await snap(t, pfx + 'orders_strip_dragged');
    }
    final ret = find.text('Returned');
    if (ret.evaluate().isNotEmpty) {
      await t.tap(ret.first);
      await settle(t, rounds: 6);
      print('ORDTAB: ' + t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').where((x) => x.isNotEmpty).take(18).join(' | '));
      await snap(t, pfx + 'orders_tab_returned');
    }
  });
}

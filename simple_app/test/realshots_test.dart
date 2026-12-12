// Capture harness: the real app, real backend, the Fairy Fashion demo shop's real data.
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
import 'package:shop_link/imgcache.dart';
import 'package:shop_link/onboarding.dart';
import 'package:shop_link/theme.dart';

import 'shop_link_test.dart' as s;

const base = 'https://shopmate-workers.uw1o5j.workers.dev';

Future<void> settle(WidgetTester t, {int rounds = 10}) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 700)));
    for (var j = 0; j < 3; j++) { await t.pump(const Duration(milliseconds: 200)); }
  }
}

Future<void> snap(WidgetTester t, String name) async {
  await settle(t);
  final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
  await t.runAsync(() async {
    final img = await ro.toImage(pixelRatio: 3);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/shots/real_$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
    img.dispose();
  });
  print('SNAP real_$name written');
}

Future<Api> liveApi() async {
  final m = jsonDecode(File('/tmp/demo_creds.json').readAsStringSync()) as Map;
  final r = await http.post(Uri.parse('$base/v1/auth/login'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({'email': m['email'], 'password': m['password']}));
  if (r.statusCode != 200) throw StateError('login ${r.statusCode} ${r.body}');
  final j = jsonDecode(r.body) as Map;
  final a = Api(base);
  await a.write('access', j['access_token'] as String);
  await a.write('refresh', j['refresh_token'] as String?);
  await a.restore();
  return a;
}

Future<void> preloadPhotos(WidgetTester t) async {
  await t.runAsync(() async {
    final r = await http.get(Uri.parse('$base/public/fairy-fashion/products'));
    final j = jsonDecode(r.body) as Map;
    for (final p in (j['products'] as List)) {
      final all = <String>[for (final u in ((p['images'] as List?) ?? const [])) u as String];
      if (p['thumb_url'] is String) all.add(p['thumb_url'] as String);
      for (final url in all) {
        if (photoMem.containsKey(url)) continue;
        final res = await http.get(Uri.parse(url));
        if (res.statusCode == 200) photoMem[url] = res.bodyBytes;
      }
    }
  });
}

Future<void> preloadImageCache(WidgetTester t) async {
  await t.runAsync(() async {
    final r = await http.get(Uri.parse('$base/public/fairy-fashion/products'));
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
  });
}

void main() {
  setUpAll(() async { await s.loadFonts(); });

  testWidgets('welcome', (t) async {
    HttpOverrides.global = null;
    FlutterSecureStorage.setMockInitialValues({});
    debugDisableShadows = false;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(RepaintBoundary(
      key: const Key('shot'),
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: OnboardingScreen(Api(base))),
    ));
    for (var i = 0; i < 12; i++) { await t.pump(const Duration(milliseconds: 250)); }
    final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
    await t.runAsync(() async {
      final img = await ro.toImage(pixelRatio: 3);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/shots/real_welcome.png').writeAsBytesSync(bd!.buffer.asUint8List());
      img.dispose();
    });
    print('SNAP real_welcome written');
  });

  testWidgets('real seller screens', (t) async {
    HttpOverrides.global = null;
    FlutterSecureStorage.setMockInitialValues({});
    debugDisableShadows = false;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await preloadPhotos(t);
    await preloadImageCache(t);
    print('PHOTOS: ' + photoMem.length.toString());
    final a = (await t.runAsync(liveApi))!;
    await t.pumpWidget(RepaintBoundary(
      key: const Key('shot'),
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)),
    ));
    await settle(t, rounds: 20);
    print('TEXTS: ' + t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').where((x) => x.isNotEmpty).take(25).join(' | '));
    await snap(t, 'mystore');
    final wk = find.text('7 days');
    if (wk.evaluate().isNotEmpty) { await t.tap(wk.first); await settle(t, rounds: 10); await snap(t, 'mystore_7d'); } else { print('NO 7 DAYS TAB'); }
    await t.tap(find.text('Products').last);
    await snap(t, 'products');
    final card = find.textContaining('Saree').first;
    if (card.evaluate().isNotEmpty) { await t.tap(card); await snap(t, 'product'); await t.pageBack(); await settle(t, rounds: 4); }
    await t.tap(find.text('Orders').last);
    await settle(t, rounds: 8);
    print('ORDTEXTS: ' + t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').where((x) => x.isNotEmpty).take(20).join(' | '));
    final all = find.text('Aiswarya Menon');
    if (all.evaluate().isEmpty) { final a2 = find.text('All'); if (a2.evaluate().isNotEmpty) { await t.tap(a2.first); await settle(t, rounds: 6); } }
    print('ORDTEXTS2: ' + t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').where((x) => x.isNotEmpty).take(24).join(' | '));
    await snap(t, 'orders');
    final ordCard = find.text('Aiswarya Menon');
    if (ordCard.evaluate().isNotEmpty) { await t.tap(ordCard.first); await settle(t, rounds: 6); await snap(t, 'order'); } else { print('NO ORDER CARD'); }
  });
}

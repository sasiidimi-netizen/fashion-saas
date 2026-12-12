// One-off marketing capture: full-resolution (1080x2400) renders of the main
// screens with the demo data from shop_link_test.dart. Not part of CI runs.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/api.dart';
import 'package:shop_link/home.dart';
import 'package:shop_link/onboarding.dart';
import 'package:shop_link/theme.dart';

import 'shop_link_test.dart' as s;

class _ImgClient implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation i) => null;
  @override
  Future<HttpClientRequest> getUrl(Uri u) async => _ImgReq(u);
  @override
  Future<HttpClientRequest> openUrl(String m, Uri u) async => _ImgReq(u);
  @override
  set autoUncompress(bool v) {}
}

class _ImgReq implements HttpClientRequest {
  _ImgReq(this.u);
  final Uri u;
  @override
  dynamic noSuchMethod(Invocation i) => null;
  @override
  HttpHeaders get headers => _H();
  @override
  Future<HttpClientResponse> close() async => _ImgRes(File('/tmp/shotimgs/${u.pathSegments.last}').readAsBytesSync());
}

class _H implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _ImgRes extends Stream<List<int>> implements HttpClientResponse {
  _ImgRes(this.b);
  final List<int> b;
  @override
  int get statusCode => 200;
  @override
  int get contentLength => b.length;
  @override
  HttpClientResponseCompressionState get compressionState => HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData, {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream<List<int>>.value(b).listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

Future<void> snap(WidgetTester t, String name) async {
  print('SNAP $name start');
  final sw = DateTime.now();
  for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 250)); }
  await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
  for (var i = 0; i < 4; i++) { await t.pump(const Duration(milliseconds: 250)); }
  print('SNAP $name settled at ${DateTime.now().difference(sw).inMilliseconds}ms');
  final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
  await t.runAsync(() async {
    final img = await ro.toImage(pixelRatio: 3);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/shots/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
    img.dispose();
  });
  print('SNAP $name written, toImage+write ${DateTime.now().difference(sw).inMilliseconds}ms total');
}

Future<void> boot(WidgetTester t) async {
  FlutterSecureStorage.setMockInitialValues({});
  await s.loadFonts();
  s.shotThumb = 'https://img.test';
  debugDisableShadows = false;
  addTearDown(() { s.shotThumb = null; debugDisableShadows = true; });
  final a = await s.signedApi();
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(
    key: const Key('shot'),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Gate(a),
    ),
  ));
  await t.pumpAndSettle(const Duration(milliseconds: 150));
}


void main() {
  testWidgets('welcome', (t) async {
    FlutterSecureStorage.setMockInitialValues({});
    await s.loadFonts();
    debugDisableShadows = false;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final a = Api('https://x.test', client: s.server(hasShop: true));
    await t.pumpWidget(RepaintBoundary(
      key: const Key('shot'),
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: OnboardingScreen(a)),
    ));
    for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 250)); }
    await snap(t, 'welcome');
  });

  testWidgets('seller screens', (t) async {
    await HttpOverrides.runZoned(() async {
      await boot(t);
      await snap(t, 'mystore');
      await t.tap(find.text('Products').last);
      await snap(t, 'products');
      await t.tap(find.text('Cotton Kurta'));
      await snap(t, 'product');
    }, createHttpClient: (_) => _ImgClient());
  });

  testWidgets('order open', (t) async {
    await HttpOverrides.runZoned(() async {
      await boot(t);
      s.orders = [s.order('o1', 'new'), {...s.order('o2', 'preparing'), 'confirmed_by': 'customer'}];
      await t.tap(find.text('Orders').last);
      await t.pumpAndSettle(const Duration(milliseconds: 200));
      await t.tap(find.text('Anu Mathew').first);
      await snap(t, 'order');
    }, createHttpClient: (_) => _ImgClient());
  });

  testWidgets('desktop', (t) async {
    await HttpOverrides.runZoned(() async {
      FlutterSecureStorage.setMockInitialValues({});
      await s.loadFonts();
      s.shotThumb = 'https://img.test';
      debugDisableShadows = false;
      final a = await s.signedApi();
      t.view.physicalSize = const Size(1440, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(
        key: const Key('shot'),
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)),
      ));
      await t.pumpAndSettle(const Duration(milliseconds: 150));
      await snap(t, 'desktop_mystore');
    }, createHttpClient: (_) => _ImgClient());
  });
}

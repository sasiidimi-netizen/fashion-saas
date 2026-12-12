// Throwaway capture of the two plan screens at 1080x2400, same harness as igshots_test.dart.
// Not part of CI and not committed.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/home.dart';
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
  for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 250)); }
  await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
  for (var i = 0; i < 4; i++) { await t.pump(const Duration(milliseconds: 250)); }
  final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
  await t.runAsync(() async {
    final img = await ro.toImage(pixelRatio: 3);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/ig/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
    img.dispose();
  });
  print('WROTE /downloads/ig/$name.png');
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
  // the trial hero animates forever, so settling can never finish: pump a fixed beat instead
  try {
    await t.pumpAndSettle(const Duration(milliseconds: 150), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2));
  } catch (_) {
    await t.pump(const Duration(milliseconds: 600));
  }
}

void main() {
  tearDown(() {
    s.planLocked = false;
    s.planSubscribe = false;
    s.planStateOverride = '';
    s.planExtra = const {};
  });

  testWidgets('plan: trial start', (t) async {
    await HttpOverrides.runZoned(() async {
      s.planLocked = true;
      s.planSubscribe = true;
      s.planStateOverride = 'pending';
      await boot(t);
      await snap(t, 'phone_plan_trial');
    }, createHttpClient: (_) => _ImgClient());
  });

  testWidgets('plan: choose a plan', (t) async {
    await HttpOverrides.runZoned(() async {
      s.planLocked = true;
      s.planSubscribe = true;
      await boot(t);
      await snap(t, 'phone_plan_choose');
    }, createHttpClient: (_) => _ImgClient());
  });
}

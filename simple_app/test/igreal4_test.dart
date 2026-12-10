// Local marketing capture: real RETRO data, replayed from the live API payloads in /tmp/replay,
// with the real product photos served from /tmp/shotimgs. Not part of CI and never pushed.
// Run: flutter test test/igreal_test.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/api.dart';
import 'package:shop_link/home.dart';
import 'package:shop_link/push.dart';
import 'package:shop_link/theme.dart';

import 'shop_link_test.dart' as s;

void log(String m) => File('/tmp/ig.log').writeAsStringSync('$m\n', mode: FileMode.append, flush: true);

String _fileFor(Uri u) {
  if (u.path.startsWith('/v1/')) return '/tmp/replay${u.path.replaceAll('/', '_')}.json';
  final raw = u.toString().split('/').last.split('?').first;
  return '/tmp/shotimgs/$raw';
}

class _Client implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation i) => null;
  @override
  Future<HttpClientRequest> getUrl(Uri u) async => _Req(u);
  @override
  Future<HttpClientRequest> openUrl(String m, Uri u) async => _Req(u);
  @override
  set autoUncompress(bool v) {}
}

class _Req implements HttpClientRequest {
  _Req(this.u) { log('OPEN ${u.path}'); }
  final Uri u;
  @override
  dynamic noSuchMethod(Invocation i) => null;
  @override
  final HttpHeaders headers = _H();
  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.drain<void>();
  @override
  void add(List<int> data) {}
  @override
  Future<void> flush() async {}
  @override
  Future<HttpClientResponse> get done => close();
  @override
  Future<HttpClientResponse> close() async {
    if (u.path == '/health') { log('REQ /health -> 200 ok'); return _Res(Uint8List.fromList('{"ok":true}'.codeUnits), 200); }
    final f = File(_fileFor(u));
    final ok = f.existsSync();
    final bytes = ok ? f.readAsBytesSync() : Uint8List(0);
    log('REQ ${u.path} -> ${ok ? '${bytes.length}b' : 'MISS ${_fileFor(u)}'}');
    return _Res(bytes, ok ? 200 : 404);
  }
}

class _H implements HttpHeaders {
  @override
  void forEach(void Function(String name, List<String> values) f) {}
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  List<String>? operator [](String name) => null;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Res extends Stream<List<int>> implements HttpClientResponse {
  _Res(this.b, this.statusCode);
  final Uint8List b;
  @override
  final int statusCode;
  @override
  final HttpHeaders headers = _H();
  @override
  bool get isRedirect => false;
  @override
  bool get persistentConnection => false;
  @override
  String get reasonPhrase => 'OK';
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

class FileClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final u = request.url;
    if (u.path == '/health') {
      final b = utf8.encode('{"ok":true}');
      return http.StreamedResponse(Stream.value(b), 200, contentLength: b.length, headers: {'content-type': 'application/json'}, request: request);
    }
    final f = File(_fileFor(u));
    final ok = f.existsSync();
    final bytes = ok ? f.readAsBytesSync() : <int>[];
    log('API ${u.toString().replaceFirst('https://shopmate-workers.uw1o5j.workers.dev', '')} -> ${ok ? '${bytes.length}b' : 'MISS'}');
    return http.StreamedResponse(Stream.value(bytes), ok ? 200 : 404, contentLength: bytes.length, headers: {'content-type': 'application/json'}, request: request);
  }
}

Future<void> snap(WidgetTester t, String name) async {
  for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 200)); }
  await t.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
  for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 200)); }
  final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
  await t.runAsync(() async {
    final img = await ro.toImage(pixelRatio: 3);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/ig_real/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
    img.dispose();
  });
  log('SNAP $name written');
}

Future<void> boot(WidgetTester t) async {
  FlutterSecureStorage.setMockInitialValues({'access': 'a', 'refresh': 'r'});
  await s.loadFonts();
  debugDisableShadows = false;
  Push.start = (_) async {};
  final a = Api(liveBase, client: FileClient());
  await a.restore();
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(
    key: const Key('shot'),
    child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)),
  ));
  for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 200)); }
  await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
  for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 200)); }
}

void main() {
  testWidgets('four photo capture', (t) async {
    File('/tmp/ig.log').writeAsStringSync('start4\n');
    await HttpOverrides.runZoned(() async {
      await boot(t);
      // cover flow: My Store -> Edit look -> slideshow card with the four cover photos
      await t.tap(find.text('Edit look').first);
      for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 250)); }
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
      await snap(t, '5_cover_four');
      // back to My Store, then the product editor at the four-photo cap
      await t.tap(find.byType(BackButton).first);
      for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 250)); }
      await t.tap(find.text('Products').last);
      for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 250)); }
      await t.tap(find.text('Cotton Kurta Set').first);
      for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 250)); }
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
      await snap(t, '6_photos_cap');
      // scroll the photo strip to its end: the fourth photo is there and no add slot follows it
      await t.dragFrom(const Offset(300, 97), const Offset(-320, 0));
      await snap(t, '8_photos_cap_end');
      await t.tap(find.byType(BackButton).first);
      for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 250)); }
      await t.tap(find.text('Cotton Dupatta').first);
      for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 250)); }
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
      await snap(t, '9_add_photos_entry');
      await t.tap(find.byType(BackButton).first);
      for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 250)); }
      await t.tap(find.text('Cotton Kurta').first);
      for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 250)); }
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
      await snap(t, '7_photos_add');
    }, createHttpClient: (_) => _Client());
  });
}

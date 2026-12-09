// Local capture: does the cover tile row paint from the phone before the network answers?
// Same replay harness as igcache2_test.dart. Not part of CI and never pushed.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/api.dart';
import 'package:shop_link/home.dart';
import 'package:shop_link/imgcache.dart';
import 'package:shop_link/push.dart';
import 'package:shop_link/theme.dart';

import 'shop_link_test.dart' as s;
import 'fake_device.dart';

const sid = '49d69af8-e351-4eac-90ba-5ebf5a4edb98';
const settingsJson = '/tmp/replay_v1_stores_${sid}_lite_settings.json';

void log(String m) =>
    File('/tmp/ig.log').writeAsStringSync('$m\n', mode: FileMode.append, flush: true);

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
  _Req(this.u);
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
    final f = File(_fileFor(u));
    if (!f.existsSync()) return _Res(404, const <int>[]);
    final body = f.readAsBytesSync();
    if (u.path.startsWith('/images') || u.path.contains('/media/')) {
      await Future<void>.delayed(const Duration(milliseconds: 1200));
    }
    return _Res(200, body);
  }
}

class _Res implements HttpClientResponse {
  _Res(this.statusCode, this.body);
  @override
  final int statusCode;
  final List<int> body;
  @override
  dynamic noSuchMethod(Invocation i) => null;
  @override
  int get contentLength => body.length;
  @override
  HttpHeaders get headers => _H();
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData,
      {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream<List<int>>.fromIterable([body]).listen(onData,
          onError: onError, onDone: onDone, cancelOnError: cancelOnError);
}

class _H implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class FileClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final u = request.url;
    if (u.path == '/health') {
      final b = utf8.encode('{"ok":true}');
      return http.StreamedResponse(Stream.value(b), 200,
          contentLength: b.length,
          headers: {'content-type': 'application/json'},
          request: request);
    }
    final f = File(_fileFor(u));
    final ok = f.existsSync();
    final bytes = ok ? f.readAsBytesSync() : <int>[];
    log('API ${u.toString().replaceFirst('https://shopmate-workers.uw1o5j.workers.dev', '')} -> ${ok ? '${bytes.length}b' : 'MISS'}');
    return http.StreamedResponse(Stream.value(bytes), ok ? 200 : 404,
        contentLength: bytes.length,
        headers: {'content-type': 'application/json'},
        request: request);
  }
}

Future<void> snapNow(WidgetTester t, String name) async {
  final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
  await t.runAsync(() async {
    final img = await ro.toImage(pixelRatio: 3);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/ig_real/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
    img.dispose();
  });
  log('SNAP $name written');
}

List<String> slideUrls() {
  final d = jsonDecode(File(settingsJson).readAsStringSync()) as Map;
  return [for (final u in (d['slides'] as List? ?? const [])) '$u'];
}

/// What a previous visit to this shop would have left on the phone.
void seedSlides(List<String> urls) {
  final dir = Directory('$cacheRoot/photos')..createSync(recursive: true);
  for (final u in urls) {
    final name = u.split('/').last.split('?').first;
    final src = File('/tmp/shotimgs/$name');
    if (!src.existsSync()) continue;
    src.copySync('${dir.path}/${sha1.convert(utf8.encode(u))}');
  }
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
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void> openLook(WidgetTester t) async {
  await t.ensureVisible(find.text('Edit look'));
  await t.pumpAndSettle();
  await t.tap(find.text('Edit look'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 320));
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
  await t.pump();
}

void main() {
  testWidgets('cover tiles with a device copy', (t) async {
    File('/tmp/ig.log').writeAsStringSync('start-cover-seeded\n');
    cacheRoot = '/tmp/pcache';
    PathProviderPlatform.instance = FakePathProvider();
    Directory(cacheRoot).createSync(recursive: true);
    final urls = slideUrls();
    log('slides ${urls.length}');
    seedSlides(urls);
    photoMem.clear();
    await HttpOverrides.runZoned(() async {
      await boot(t);
      await openLook(t);
      await snapNow(t, 'C1_cover_first_frame_seeded');
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await snapNow(t, 'C2_cover_settled_seeded');
    }, createHttpClient: (_) => _Client());
  });

  testWidgets('cover tiles with nothing on the phone', (t) async {
    cacheRoot = '/tmp/pcache_clear';
    PathProviderPlatform.instance = FakePathProvider();
    final dir = Directory('$cacheRoot/photos');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    photoMem.clear();
    await HttpOverrides.runZoned(() async {
      await boot(t);
      await openLook(t);
      await snapNow(t, 'C3_cover_first_frame_network');
    }, createHttpClient: (_) => _Client());
  });
}

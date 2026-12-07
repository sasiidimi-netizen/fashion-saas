import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/theme.dart';
import 'package:shop_link/updater.dart';

Uint8List fakeApk([int n = 1200000]) {
  final b = Uint8List(n);
  b[0] = 0x50; b[1] = 0x4B;
  for (var i = 2; i < n; i++) { b[i] = i % 251; }
  return b;
}

void main() {
  late Directory tmp;
  setUp(() { tmp = Directory.systemTemp.createTempSync('upd'); updateDir = () async => tmp; });
  tearDown(() => tmp.deleteSync(recursive: true));
  final url = Uri.parse('https://example.test/Shopmate.apk');

  test('a complete download with the right hash is kept and reports progress', () async {
    final apk = fakeApk();
    final seen = <double>[];
    final f = await downloadApk(url, sha256Hex: sha256.convert(apk).toString(), onProgress: seen.add, client: MockClient((r) async => http.Response.bytes(apk, 200)));
    expect(f.path.endsWith('Shopmate.apk'), isTrue);
    expect(f.lengthSync(), apk.length);
    expect(seen.last, 1);
    expect(File('${f.path}.part').existsSync(), isFalse);
  });

  test('a wrong hash, a web page, a tiny file and a 404 are all refused and leave no apk', () async {
    final apk = fakeApk();
    final cases = <String, MockClient>{
      'hash': MockClient((r) async => http.Response.bytes(apk, 200)),
      'html': MockClient((r) async => http.Response.bytes(Uint8List.fromList(List.filled(1200000, 0x3C)), 200)),
      'tiny': MockClient((r) async => http.Response.bytes(Uint8List.fromList([0x50, 0x4B, 1, 2]), 200)),
      '404': MockClient((r) async => http.Response('nope', 404)),
    };
    for (final e in cases.entries) {
      await expectLater(downloadApk(url, sha256Hex: e.key == 'hash' ? 'abc123' : '', client: e.value), throwsA(isA<UpdateFailed>()), reason: e.key);
      expect(File('${tmp.path}/update/Shopmate.apk').existsSync(), isFalse, reason: e.key);
    }
  });

  test('a dropped connection is a clear failure, not a crash', () async {
    await expectLater(downloadApk(url, client: MockClient((r) async => throw const SocketException('down'))), throwsA(isA<UpdateFailed>()));
  });

  group('update box', () {
    final calls = <String>[];
    var can = false;
    var installOk = true;
    setUp(() {
      calls.clear(); can = false; installOk = true;
      updateHttp = () => MockClient((r) async => http.Response.bytes(fakeApk(), 200));
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(updateChannel, (c) async {
        calls.add(c.method);
        if (c.method == 'canInstall') return can;
        if (c.method == 'install') return installOk;
        return true;
      });
    });
    tearDown(() { updateHttp = http.Client.new; TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(updateChannel, null); });

    Future<void> open(WidgetTester t, {bool force = false}) async {
      await t.pumpWidget(MaterialApp(theme: buildTheme(), home: Builder(builder: (c) => TextButton(onPressed: () => showDialog(context: c, barrierDismissible: false, builder: (_) => UpdateDialog(UpdateInfo(page: Uri.parse('https://example.test'), apk: url, sha256: '', name: '9.9.9', force: force))), child: const Text('open')))));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
    }

    testWidgets('first time: asks Android to allow installs, then installs after Install is tapped', (t) async {
      await t.runAsync(() async {
        await open(t);
        await t.tap(find.byKey(const Key('update_go')));
        for (var i = 0; i < 40 && !calls.contains('openAllowSettings'); i++) { await Future<void>.delayed(const Duration(milliseconds: 50)); await t.pump(); }
      });
      expect(calls, ['canInstall', 'openAllowSettings']);
      expect(find.text('Install'), findsOneWidget);
      expect(find.byKey(const Key('update_msg')), findsOneWidget);
      can = true;
      await t.runAsync(() async {
        await t.tap(find.byKey(const Key('update_go')));
        for (var i = 0; i < 20 && !calls.contains('install'); i++) { await Future<void>.delayed(const Duration(milliseconds: 50)); await t.pump(); }
      });
      expect(calls.last, 'install');
    });

    testWidgets('already allowed: goes straight to the install screen', (t) async {
      can = true;
      await t.runAsync(() async {
        await open(t);
        await t.tap(find.byKey(const Key('update_go')));
        for (var i = 0; i < 40 && !calls.contains('install'); i++) { await Future<void>.delayed(const Duration(milliseconds: 50)); await t.pump(); }
      });
      expect(calls, ['canInstall', 'install']);
    });

    testWidgets('install screen cannot start: says so and offers the page', (t) async {
      can = true; installOk = false;
      await t.runAsync(() async {
        await open(t);
        await t.tap(find.byKey(const Key('update_go')));
        for (var i = 0; i < 40 && find.byKey(const Key('update_msg')).evaluate().isEmpty; i++) { await Future<void>.delayed(const Duration(milliseconds: 50)); await t.pump(); }
      });
      expect(find.textContaining('download page'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('required update has no Later button', (t) async {
      await open(t, force: true);
      expect(find.text('Later'), findsNothing);
      expect(find.text('Update required'), findsOneWidget);
    });
  });
}

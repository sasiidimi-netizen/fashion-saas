// Local capture for the logo colour check. Not part of CI.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/home.dart';
import 'package:shop_link/push.dart';
import 'package:shop_link/theme.dart';

import 'shop_link_test.dart' as s;

void main() {
  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await s.loadFonts();
  });
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    s.noSales = false;
    s.orders = [];
    Push.start = (_) async {};
  });

  testWidgets('capture the app header with the new logo colours', (t) async {
    final a = await s.signedApi();
    await t.pumpWidget(RepaintBoundary(
      key: const Key('shot'),
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)),
    ));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
    await t.runAsync(() async {
      final img = await ro.toImage(pixelRatio: 3);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/logo_header_360.png').writeAsBytesSync(bd!.buffer.asUint8List());
      img.dispose();
    });
    // ignore: avoid_print
    print('SHOT header written');
  });
}

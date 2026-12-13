import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/api.dart';
import 'package:shop_link/home.dart';
import 'package:shop_link/theme.dart';
import 'shop_link_test.dart' as s;

void main() {
  setUpAll(() async { await s.loadFonts(); });
  testWidgets('day 20 nudge', (t) async {
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(RepaintBoundary(key: const Key('shot'),
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(Api('https://x')))));
    for (var i = 0; i < 8; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      for (var j = 0; j < 3; j++) { await t.pump(const Duration(milliseconds: 200)); }
    }
    Future<void> snap(String name) async {
      final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
      await t.runAsync(() async {
        final img = await ro.toImage(pixelRatio: 3);
        final bd = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/downloads/shots/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
        img.dispose();
      });
      print('SNAP $name :: ' + t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').where((x) => x.isNotEmpty).take(20).join(' | '));
    }
    await snap('nudge_store');
    if (find.text('Products').evaluate().isNotEmpty) {
      await t.tap(find.text('Products').last);
      for (var i = 0; i < 4; i++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
        for (var j = 0; j < 3; j++) { await t.pump(const Duration(milliseconds: 200)); }
      }
      await snap('nudge_products');
    }
  });
}

// Local capture of the Shopmate mark itself, at the size the onboarding screen uses.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/logo.dart';
import 'package:shop_link/theme.dart';

void main() {
  testWidgets('capture the mark', (t) async {
    await t.pumpWidget(RepaintBoundary(
      key: const Key('shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const ColoredBox(
          color: Colors.white,
          child: Center(child: ShopLogo(size: 120)),
        ),
      ),
    ));
    await t.pumpAndSettle();
    final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
    await t.runAsync(() async {
      final img = await ro.toImage(pixelRatio: 2);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/logo_mark_120.png').writeAsBytesSync(bd!.buffer.asUint8List());
      img.dispose();
    });
    // ignore: avoid_print
    print('SHOT mark written');
  });
}

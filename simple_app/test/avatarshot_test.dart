// Local capture of the S avatar tile as it appears on the brand panel.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/theme.dart';

import 'shop_link_test.dart' as s;

void main() {
  setUpAll(() async { await s.loadFonts(); });

  testWidgets('capture the S avatar', (t) async {
    await t.pumpWidget(RepaintBoundary(
      key: const Key('shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: ColoredBox(
          color: const Color(0xFF0D0D0D),
          child: Center(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 38, height: 38, decoration: BoxDecoration(color: shopGreen, borderRadius: BorderRadius.circular(10)), alignment: Alignment.center, child: const Text('S', style: TextStyle(color: Colors.white, fontSize: Tx.dlg, fontWeight: FontWeight.w800, fontFamily: 'Inter', decoration: TextDecoration.none))),
              const SizedBox(width: 12),
              const Text('SHOPMATE', style: TextStyle(color: Colors.white, fontSize: Tx.h3, fontWeight: FontWeight.w800, letterSpacing: 2.4, fontFamily: 'Inter', decoration: TextDecoration.none)),
            ]),
          ),
        ),
      ),
    ));
    await t.pumpAndSettle();
    final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
    await t.runAsync(() async {
      final img = await ro.toImage(pixelRatio: 3);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/logo_s_avatar.png').writeAsBytesSync(bd!.buffer.asUint8List());
      img.dispose();
    });
    // ignore: avoid_print
    print('SHOT avatar written');
  });
}

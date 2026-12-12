// Isolated capture of the shared chip row: no app shell, no network, no taps unless stated.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/controls.dart';
import 'package:shop_link/theme.dart';

import 'shop_link_test.dart' as s;

Future<void> snap(WidgetTester t, String name) async {
  await t.pump(const Duration(milliseconds: 400));
  final ro = t.renderObject(find.byKey(const Key('shot'))) as RenderRepaintBoundary;
  await t.runAsync(() async {
    final img = await ro.toImage(pixelRatio: 3);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/shots/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
    img.dispose();
  });
  print('SNAP $name');
}

void main() {
  setUpAll(() async {
    await s.loadFonts();
  });

  testWidgets('strip alone', (t) async {
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    t.view.physicalSize = const Size(1080, 400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    String sel = 'all';
    late StateSetter setSel;
    await t.pumpWidget(RepaintBoundary(
      key: const Key('shot'),
      child: MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          backgroundColor: Colors.white,
          body: StatefulBuilder(builder: (c, setState) {
            setSel = setState;
            return Column(children: [
              const SizedBox(height: 12),
              TabStrip(
                tabs: const [
                  TabItem('all', 'All'),
                  TabItem('unc', 'Uncategorised'),
                  TabItem('specs', 'specs'),
                  TabItem('ddd', 'ddd'),
                  TabItem('gad', 'Gadgets'),
                  TabItem('sar', 'Sarees'),
                  TabItem('kur', 'Kurtas'),
                  TabItem('home', 'Home'),
                ],
                selected: sel,
                onSelect: (v) => setSel(() => sel = v),
                keyPrefix: 'k',
                trailingLabel: '+ New',
              ),
            ]);
          }),
        ),
      ),
    ));
    await t.pumpAndSettle();
    await snap(t, 'strip_alone_rest');
    await t.tap(find.byKey(const Key('k_gad')));
    await t.pumpAndSettle();
    await snap(t, 'strip_alone_gadgets');
    // the same chip after the row scrolled it in, then a long quiet wait: does the pill stay clean?
    await t.drag(find.text('All').first, const Offset(-260, 0));
    await t.pumpAndSettle();
    await snap(t, 'strip_alone_scrolled');
    await t.pump(const Duration(seconds: 4));
    await snap(t, 'strip_alone_scrolled_late');
  });
}

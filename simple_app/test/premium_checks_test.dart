import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/controls.dart';
import 'package:shop_link/theme.dart';

/// Rubric checks that are numbers, not opinions: tap target size (item 2) and "no animation
/// runs on a rebuild" (item 13).
void main() {
  testWidgets('item 2: every tap target is at least 44dp both ways', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: TabStrip(
          tabs: const [TabItem('all', 'All'), TabItem('active', 'Active'), TabItem('draft', 'Draft'), TabItem('arch', 'Archived')],
          selected: 'all',
          onSelect: (_) {},
          keyPrefix: 'k',
        ),
      ),
    ));
    await t.pumpAndSettle();
    final small = <String>[];
    for (final e in find.byType(GestureDetector).evaluate()) {
      final box = e.renderObject as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final s = box.size;
      if (s.width < 44 - 0.01 || s.height < 44 - 0.01) small.add('${s.width.toStringAsFixed(1)}x${s.height.toStringAsFixed(1)}');
    }
    // ignore: avoid_print
    print('CHECK item2 tap targets under 44dp: ${small.length} $small');
    expect(small, isEmpty);
  });

  testWidgets('item 13: nothing animates without input', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: TabStrip(
          tabs: const [TabItem('all', 'All'), TabItem('active', 'Active')],
          selected: 'all',
          onSelect: (_) {},
          keyPrefix: 'k',
        ),
      ),
    ));
    await t.pumpAndSettle();
    var frames = 0;
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 50));
      if (t.binding.hasScheduledFrame) frames++;
    }
    // ignore: avoid_print
    print('CHECK item13 frames scheduled while idle: $frames of 20');
    expect(frames, 0);
  });
}

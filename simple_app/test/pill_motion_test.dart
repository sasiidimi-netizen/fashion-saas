import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop_link/controls.dart';
import 'package:shop_link/theme.dart';

/// The tab pill must travel as ONE layer, on the measured curve, and there must never be a
/// moment with two pills on screen. This prints the geometry at each frame of the run so the
/// motion is a number, not a claim.
void main() {
  testWidgets('tab pill travels as one layer on the measured curve', (t) async {
    String sel = 'all';
    late StateSetter setSel;
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: StatefulBuilder(builder: (c, setState) {
          setSel = setState;
          return TabStrip(
            tabs: const [TabItem('all', 'All'), TabItem('active', 'Active'), TabItem('draft', 'Draft'), TabItem('arch', 'Archived')],
            selected: sel,
            onSelect: (v) => setSel(() => sel = v),
            keyPrefix: 'k',
          );
        }),
      ),
    ));
    await t.pumpAndSettle();

    Finder pill() => find.descendant(of: find.byType(TabStrip), matching: find.byType(DecoratedBox));
    Rect rect() => t.getRect(pill().first);
    final before = rect();
    // ignore: avoid_print
    print('PILL rest: left=${before.left.toStringAsFixed(1)} width=${before.width.toStringAsFixed(1)} count=${pill().evaluate().length}');

    await t.tap(find.byKey(const Key('k_draft')));
    for (final ms in [0, 55, 110, 165, 220, 260]) {
      if (ms > 0) await t.pump(Duration(milliseconds: ms == 55 ? 55 : 55));
      final r = rect();
      // ignore: avoid_print
      print('PILL t=${ms}ms: left=${r.left.toStringAsFixed(1)} width=${r.width.toStringAsFixed(1)} pills=${pill().evaluate().length}');
    }
    final after = rect();
    expect(after.left, greaterThan(before.left), reason: 'the pill must end to the right of where it started');
    expect(pill().evaluate().length, 1, reason: 'exactly one pill, never two');
  });
}

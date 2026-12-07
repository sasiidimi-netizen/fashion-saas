import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/dash.dart';
import 'package:shop_link/theme.dart';

DateTime istToday() {
  final n = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateTime(n.year, n.month, n.day);
}

String ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Known data: [perDay] gives the paise sold on each day offset from today (0 = today, -1 = yesterday ...).
Future<Map> Function(String, String) fake(int Function(int) perDay, {bool failPrior = false}) => (from, to) async {
      final f = DateTime.parse(from), e = DateTime.parse(to);
      final t0 = istToday();
      if (failPrior && e.isBefore(t0.subtract(const Duration(days: 6)))) throw Exception('down');
      final n = e.difference(f).inDays + 1;
      final days = [
        for (var i = 0; i < n; i++)
          () {
            final d = f.add(Duration(days: i));
            final v = perDay(d.difference(t0).inDays);
            return {'day': ymd(d), 'n': v > 0 ? 1 : 0, 'total_paise': v};
          }(),
      ];
      return {'total_paise': days.fold<int>(0, (m, x) => m + (x['total_paise'] as int)), 'orders': days.fold<int>(0, (m, x) => m + (x['n'] as int)), 'trend': days};
    };

Future<void> pump(WidgetTester t, Future<Map> Function(String, String) f) async {
  await t.pumpWidget(MaterialApp(theme: buildTheme(), home: Scaffold(body: ListView(children: [SalesCard(f)]))));
  await t.pumpAndSettle();
}

void main() {
  bestSellerTests();
  test('growthPct: known numbers', () {
    expect(growthPct(150, 100), 50);
    expect(growthPct(50, 100), -50);
    expect(growthPct(0, 100), -100);
    expect(growthPct(133, 100), 33);
    expect(growthPct(10, 0), isNull); // nothing before, nothing to compare
  });

  test('previousRange: same length, ends the day before', () {
    expect(previousRange(DateTime(2026, 12, 1), DateTime(2026, 12, 7)), ('2026-11-24', '2026-11-30'));
    expect(previousRange(DateTime(2026, 12, 5), DateTime(2026, 12, 5)), ('2026-12-04', '2026-12-04'));
    expect(previousRange(DateTime(2026, 3, 1), DateTime(2026, 3, 3)), ('2026-02-26', '2026-02-28'));
  });

  testWidgets('today: Rs 300 against yesterday Rs 200 shows +50%', (t) async {
    await pump(t, fake((d) => d == 0 ? 30000 : d == -1 ? 20000 : 0));
    expect(find.text('Rs 300'), findsOneWidget);
    expect(find.text('+50%'), findsOneWidget);
    expect(find.textContaining('Today  |  1 order'), findsOneWidget);
  });

  testWidgets('today: a drop shows a minus sign', (t) async {
    await pump(t, fake((d) => d == 0 ? 10000 : d == -1 ? 40000 : 0));
    expect(find.text('-75%'), findsOneWidget);
  });

  testWidgets('today: no sales yesterday means no chip (nothing to compare)', (t) async {
    await pump(t, fake((d) => d == 0 ? 30000 : 0));
    expect(find.text('Rs 300'), findsOneWidget);
    expect(find.byKey(const Key('growth_chip')), findsNothing);
  });

  testWidgets('7 days: this week against the 7 days before', (t) async {
    // this week: 7 x Rs 100 = Rs 700. week before: 7 x Rs 50 = Rs 350. Growth +100%.
    await pump(t, fake((d) => d >= -6 ? 10000 : d >= -13 ? 5000 : 0));
    await t.tap(find.text('7 days'));
    await t.pumpAndSettle();
    expect(find.text('Rs 700'), findsOneWidget);
    expect(find.text('+100%'), findsOneWidget);
    expect(find.textContaining('Last 7 days  |  7 orders'), findsOneWidget);
  });

  testWidgets('7 days: empty week before means no chip', (t) async {
    await pump(t, fake((d) => d >= -6 ? 10000 : 0));
    await t.tap(find.text('7 days'));
    await t.pumpAndSettle();
    expect(find.text('Rs 700'), findsOneWidget);
    expect(find.byKey(const Key('growth_chip')), findsNothing);
  });

  testWidgets('7 days: the comparison failing hides the chip and keeps the numbers', (t) async {
    await pump(t, fake((d) => d >= -6 ? 10000 : 5000, failPrior: true));
    await t.tap(find.text('7 days'));
    await t.pumpAndSettle();
    expect(find.text('Rs 700'), findsOneWidget);
    expect(find.byKey(const Key('growth_chip')), findsNothing);
  });
}

Future<void> pumpTop(WidgetTester t, int orders) async {
  final top = [for (var i = 0; i < 10; i++) {'title': 'Item $i', 'qty': 20 - i}];
  await t.pumpWidget(MaterialApp(theme: buildTheme(), home: Scaffold(body: ListView(children: [TopSellers(top, const [], orders: orders)]))));
  await t.pumpAndSettle();
}

void bestSellerTests() {
  testWidgets('best sellers: hidden with 7 orders', (t) async {
    await pumpTop(t, 7);
    expect(find.text('Best sellers'), findsNothing);
  });
  testWidgets('best sellers: shown with 8 orders', (t) async {
    await pumpTop(t, 8);
    expect(find.text('Best sellers'), findsOneWidget);
    expect(find.text('Item 0'), findsOneWidget);
  });
  testWidgets('best sellers: 20 orders and 10 products list only the top 6', (t) async {
    await pumpTop(t, 20);
    expect(find.text('Best sellers'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Text && (w.data ?? '').startsWith('Item ')).evaluate().length, lessThanOrEqualTo(6));
    expect(find.text('Item 0'), findsOneWidget);
    expect(find.text('Item 9'), findsNothing);
  });
}

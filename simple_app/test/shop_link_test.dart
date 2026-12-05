import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:shop_link/api.dart';
import 'package:shop_link/auth.dart';
import 'package:shop_link/home.dart';
import 'package:shop_link/i18n.dart';
import 'package:shop_link/main.dart';
import 'package:shop_link/push.dart';
import 'package:shop_link/qr.dart';
import 'package:shop_link/theme.dart';

final calls = <String>[];
int pushStarts = 0;
final bodies = <String, Object?>{};
List orders = [];
bool noSales = false;

http.Response j(Object o, [int code = 200]) => http.Response(jsonEncode(o), code, headers: {'content-type': 'application/json'});

Map order(String id, String status, {String method = 'delivery'}) => {
      'id': id, 'number': 12, 'customer_name': id == 'o1' ? 'Anu Mathew' : 'Ravi', 'customer_phone': '9876543210', 'method': method, 'address': '12 Main Road', 'zone_name': 'Kalpetta town',
      'delivery_fee_paise': 4000, 'note': 'After 5 pm please', 'status': status, 'total_paise': id == 'o1' ? 133700 : 29900,
      'items': id == 'o1'
          ? [{'title': 'Cotton Kurta', 'option': 'M', 'color': 'Blue', 'qty': 2, 'unit_price_paise': 49900}, {'title': 'Palazzo', 'qty': 1, 'unit_price_paise': 29900}]
          : [{'title': 'Palazzo', 'option': 'L', 'qty': 1, 'unit_price_paise': 29900}],
    };

class FakeLauncher extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final urls = <String>[];
  @override
  dynamic noSuchMethod(Invocation i) => null;
  @override
  Future<bool> canLaunch(String url) async => true;
  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async { urls.add(url); return true; }
}

MockClient server({bool hasShop = true}) => MockClient((r) async {
      final p = r.url.path;
      calls.add('${r.method} $p');
      if (r.body.isNotEmpty && r.headers['content-type'] == 'application/json') bodies['${r.method} $p'] = jsonDecode(r.body);
      if (p == '/v1/auth/register' || p == '/v1/auth/login') return j({'access_token': 'a', 'refresh_token': 'r'});
      if (p == '/v1/lite/stores') return j({'id': 's1', 'slug': 'kalpetta-threads-ab12'}, 201);
      if (p == '/v1/stores') return j({'stores': hasShop ? [{'id': 's1', 'slug': 'kalpetta-threads-ab12', 'name': 'Kalpetta Threads'}] : []});
      if (p == '/v1/stores/s1/lite') {
        return j({'store': {'id': 's1', 'slug': 'kalpetta-threads-ab12', 'name': 'Kalpetta Threads', 'logo_url': null}, 'plan': {'state': 'trial', 'days_left': 6, 'price_paise': 5900}, 'pay': {'upi_id': 'shop@upi', 'payee': 'Shop Link'}, 'payments': []});
      }
      if (p == '/v1/stores/s1/lite/sales') {
        final f = DateTime.parse(r.url.queryParameters['from']!), e = DateTime.parse(r.url.queryParameters['to']!);
        final n = e.difference(f).inDays + 1;
        final days = [for (var i = 0; i < n; i++) {'day': f.add(Duration(days: i)).toIso8601String().substring(0, 10), 'n': (i * 3 + 1) % 5, 'total_paise': ((i * 3 + 1) % 5) * 54900}];
        return j({'total_paise': days.fold<int>(0, (m, x) => m + (x['total_paise'] as int)), 'orders': days.fold<int>(0, (m, x) => m + (x['n'] as int)), 'trend': days});
      }
      if (p == '/v1/stores/s1/lite/dashboard') return j({'today': {'total_paise': 133700, 'orders': 2}, 'week': {'total_paise': 482500, 'orders': 9}, 'total_orders': 14, 'checklist': [{'key': 'products', 'done': true}, {'key': 'brand', 'done': false}, {'key': 'share', 'done': true}], 'trend': [for (var i = 0; i < 7; i++) {'day': '2026-12-0${i + 1}', 'n': [1, 3, 2, 5, 0, 4, 2][i]}], 'top_products': noSales ? [] : [{'title': 'Cotton Kurta', 'qty': 12}, {'title': 'Palazzo', 'qty': 7}, {'title': 'Silk Dupatta', 'qty': 3}, {'title': 'Linen Shirt', 'qty': 2}], 'recent': [{'id': 'o1', 'number': 12, 'customer_name': 'Anu Mathew', 'total_paise': 133700, 'status': 'new'}, {'id': 'o2', 'number': 11, 'customer_name': 'Ravi', 'total_paise': 29900, 'status': 'preparing'}]});
      if (p == '/v1/stores/s1/lite/orders') return j({'orders': orders, 'counts': {'new': 1, 'preparing': 2, 'on_the_way': 1}, 'today': {}});
      if (p.startsWith('/v1/stores/s1/lite/orders/') && p.endsWith('/status')) {
        final id = p.split('/')[6];
        final st = (jsonDecode(r.body) as Map)['status'];
        orders = [for (final o in orders) (o as Map)['id'] == id ? {...o, 'status': st} : o];
        return j({'ok': true});
      }
      if (p == '/v1/stores/s1/lite/products' && r.method == 'GET') {
        return j({'products': [
          {'id': 'p1', 'title': 'Cotton Kurta', 'price_paise': 49900, 'sold_out': false, 'stock': 3, 'options': ['M', 'L'], 'colors': ['Blue'], 'thumb_url': null, 'category_id': null},
          {'id': 'p2', 'title': 'Palazzo', 'price_paise': 29900, 'sold_out': true, 'options': [], 'colors': [], 'thumb_url': null, 'category_id': null},
        ]});
      }
      if (p == '/v1/stores/s1/lite/products' && r.method == 'POST') return j({'id': 'p9'}, 201);
      if (p == '/v1/stores/s1/lite/settings' && r.method == 'GET') {
        return j({'name': 'Kalpetta Threads', 'whatsapp': '9876543210', 'brand_color': '#B3214F', 'tagline': '', 'about': '', 'delivery': true, 'pickup': true, 'zones': [{'id': 'z1', 'name': 'Delivery', 'fee_paise': 4000}], 'categories': [{'id': 'c1', 'name': 'Kurtis'}]});
      }
      if (p == '/v1/stores/s1/lite/settings' && r.method == 'PATCH') return j({'ok': true});
      if (p.startsWith('/v1/stores/s1/lite/zones/')) return j({'ok': true});
      return j({'error': 'not_found'}, 404);
    });

Future<void> loadFonts() async {
  Future<void> reg(String fam, String path) async {
    final f = File(path);
    if (!f.existsSync()) return;
    final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
  await reg('Inter', 'assets/fonts/Inter-Regular.ttf');
  await reg('Noto Sans Malayalam', '/usr/share/fonts/truetype/noto/NotoSansMalayalam-Regular.ttf');
  await reg('Noto Sans', '/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf');
  await reg('MaterialIcons', '/downloads/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
}

Future<Api> signedApi({bool hasShop = true}) async {
  final a = Api('https://x.test', client: server(hasShop: hasShop));
  await a.write('access', 'a');
  await a.write('refresh', 'r');
  await a.restore();
  return a;
}

Future<void> pumpApp(WidgetTester t, Widget w, {double h = 2160}) async {
  t.view.physicalSize = Size(1080, h);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(key: const Key('shot'), child: w));
  await t.pumpAndSettle(const Duration(milliseconds: 200));
}

void main() {
  setUpAll(() async { FlutterSecureStorage.setMockInitialValues({}); await loadFonts(); });
  setUp(() { noSales = false; pushStarts = 0; Push.start = (_) async { pushStarts++; }; Push.stop = (_) async {}; calls.clear(); bodies.clear(); lang.value = 'en'; orders = [order('o1', 'new'), {...order('o2', 'preparing'), 'confirmed_by': 'customer'}]; });

  test('rupees and parseRupees', () {
    expect(rupees(133700), 'Rs 1,337');
    expect(rupees(2990050), 'Rs 29,900.50');
    expect(parseRupees('1,299'), 129900);
    expect(parseRupees('0'), isNull);
    expect(parseRupees('abc'), isNull);
  });

  testWidgets('sign up: register then create shop with 10 digit number', (t) async {
    final a = Api('https://x.test', client: server());
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: AuthScreen(a)));
    await t.enterText(find.byType(TextField).at(0), 'Kalpetta Threads');
    await t.enterText(find.byType(TextField).at(1), '98765 43210');
    await t.enterText(find.byType(TextField).at(2), 'me@x.in');
    await t.enterText(find.byType(TextField).at(3), 'password1');
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/1_signup.png'));
    await t.tap(find.text('Create my shop'));
    await t.pumpAndSettle();
    expect(bodies['POST /v1/lite/stores'], {'name': 'Kalpetta Threads', 'whatsapp': '9876543210'});
    expect(calls, contains('POST /v1/auth/register'));
    expect(find.text('My Store'), findsWidgets);
  });

  testWidgets('sign up rejects a bad phone number without calling the server', (t) async {
    final a = Api('https://x.test', client: server());
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: AuthScreen(a)));
    await t.enterText(find.byType(TextField).at(0), 'Shop');
    await t.enterText(find.byType(TextField).at(1), '12345');
    await t.enterText(find.byType(TextField).at(2), 'me@x.in');
    await t.enterText(find.byType(TextField).at(3), 'password1');
    await t.tap(find.text('Create my shop'));
    await t.pumpAndSettle();
    expect(calls.where((c) => c.contains('register')), isEmpty);
  });

  testWidgets('four tabs and orders: confirm then done walks Pending, Confirmed, Shipped, Delivered', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2800);
    for (final l in ['My Store', 'Products', 'Orders', 'Settings']) { expect(find.text(l), findsWidgets); }
    await t.tap(find.text('Orders').last);
    await t.pumpAndSettle();
    expect(find.text('Anu Mathew'), findsOneWidget);
    expect(find.text('2 x Cotton Kurta (M, Blue)'), findsOneWidget);
    expect(find.textContaining('Waiting for the buyer'), findsOneWidget);
    expect(find.text('Ask to confirm'), findsOneWidget);
    expect(find.text('Pending (1)'), findsOneWidget);
    expect(find.text('Returned (0)'), findsOneWidget);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/2_orders.png'));
    await t.tap(find.text('Mark confirmed'));
    await t.pumpAndSettle();
    expect(bodies['POST /v1/stores/s1/lite/orders/o1/status'], {'status': 'preparing'});
    await t.tap(find.textContaining('Confirmed ('));
    await t.pumpAndSettle();
    expect(find.text('Mark shipped'), findsNWidgets(2));
    await t.tap(find.text('Mark shipped').first);
    await t.pumpAndSettle();
    await t.pumpAndSettle();
    expect(bodies['POST /v1/stores/s1/lite/orders/o1/status'], {'status': 'on_the_way'});
    await t.tap(find.textContaining('Shipped ('));
    await t.pumpAndSettle();
    expect(find.text('Send update on WhatsApp'), findsOneWidget);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/9_orders_shipped.png'));
    await t.tap(find.text('Mark delivered'));
    await t.pumpAndSettle();
    expect(orders.where((o) => (o as Map)['status'] == 'delivered').length, 1);
  });

  final waMsgs = <String, String>{};
  for (final c in [['new', 'Pending (', 'Ask to confirm'], ['preparing', 'Confirmed (', 'Send update on WhatsApp'], ['on_the_way', 'Shipped (', 'Send update on WhatsApp'], ['delivered', 'Delivered (', 'Send update on WhatsApp'], ['returned', 'Returned (', 'Send update on WhatsApp']]) {
    testWidgets('WhatsApp message for ${c[0]}', (t) async {
      final fl = FakeLauncher();
      UrlLauncherPlatform.instance = fl;
      orders = [{...order('o1', c[0]), 'confirm_url': 'https://fashion-saas.onrender.com/c/AbCdEf123456', 'courier': 'DTDC', 'tracking': 'D123456'}];
      final a = await signedApi();
      await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2800);
      await t.tap(find.text('Orders').last);
      await t.pumpAndSettle();
      await t.ensureVisible(find.textContaining(c[1]).first);
      await t.pumpAndSettle();
      await t.tap(find.textContaining(c[1]).first);
      await t.pumpAndSettle();
      await t.tap(find.text(c[2]).first);
      await t.pumpAndSettle();
      expect(fl.urls.length, 1);
      waMsgs[c[0]] = Uri.parse(fl.urls.single).queryParameters['text']!;
    });
  }

  test('WhatsApp messages are clean, short, one fact per line, no emoji', () {
    File('/tmp/wa_msgs.json').writeAsStringSync(jsonEncode(waMsgs));
    final msgs = waMsgs;
    for (final m in msgs.values) {
      expect(m.startsWith('Hello Anu Mathew,\n\n'), true);
      expect(RegExp(r'[\u{1F300}-\u{1FAFF}\u2600-\u27BF]', unicode: true).hasMatch(m), false);
    }
    expect(msgs['new'], contains('2 x Cotton Kurta (M, Blue)\n1 x Palazzo\nTotal: Rs 1,337'));
    expect(msgs['new'], contains('Please confirm your order here:\nhttps://fashion-saas.onrender.com/c/AbCdEf123456'));
    expect(msgs['on_the_way'], isNot(contains('Courier')));
    expect(msgs['delivered'], contains('has been delivered.'));
    expect(msgs['returned'], contains('has come back to us.'));
  });

  testWidgets('orders: a shipped parcel can be marked returned (RTO) after a yes', (t) async {
    orders = [order('o1', 'on_the_way')];
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2800);
    await t.tap(find.text('Orders').last);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Shipped ('));
    await t.pumpAndSettle();
    await t.tap(find.text('Returned (RTO)'));
    await t.pumpAndSettle();
    await t.tap(find.text('Yes'));
    await t.pumpAndSettle();
    expect(bodies['POST /v1/stores/s1/lite/orders/o1/status'], {'status': 'returned'});
  });

  testWidgets('orders: cancel', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2800);
    await t.tap(find.text('Orders').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel order'));
    await t.pumpAndSettle();
    expect(find.text('Why cancel?'), findsOneWidget);
    await t.tap(find.text('Customer did not reply'));
    await t.pumpAndSettle();
    expect(bodies['POST /v1/stores/s1/lite/orders/o1/status'], {'status': 'cancelled', 'reason': 'Customer did not reply'});
  });

  testWidgets('products list shows sold out and add product sends sizes, no colour picker', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    expect(find.text('Sold out'), findsOneWidget);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/3_products.png'));
    await t.tap(find.textContaining('Add product'));
    await t.pumpAndSettle();
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/4_add_product.png'));
    await t.enterText(find.byType(TextField).at(0), 'Linen Shirt');
    await t.enterText(find.byType(TextField).at(1), '649');
    await t.enterText(find.byType(TextField).at(2), '499');
    await t.pump();
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/4b_add_offer.png'));
    await t.ensureVisible(find.text('M').first);
    await t.pumpAndSettle();
    await t.tap(find.text('M').first);
    await t.tap(find.text('L').first);
    expect(find.text('Colours'), findsNothing);
    await t.scrollUntilVisible(find.text('Save'), 300, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    final b = bodies['POST /v1/stores/s1/lite/products'] as Map;
    expect(b['title'], 'Linen Shirt');
    expect(b['price_paise'], 49900);
    expect(b['compare_at_paise'], 64900);
    expect(b['options'], ['M', 'L']);
    expect(b['colors'], isEmpty);
    expect(b['sold_out'], false);
  });

  testWidgets('duplicate product: copy keeps name, price and sizes, drops colours, saves as a new product', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Cotton Kurta'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.textContaining('copy this product'), 300, scrollable: find.byType(Scrollable).first);
    await t.tap(find.textContaining('copy this product'));
    await t.pumpAndSettle();
    expect(find.text('Cotton Kurta'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(0), 'Cotton Kurta - Red');
    await t.scrollUntilVisible(find.text('Save'), 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Save'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    final b = bodies['POST /v1/stores/s1/lite/products'] as Map;
    expect([b['title'], b['price_paise'], b['options'], b['colors']], ['Cotton Kurta - Red', 49900, ['M', 'L'], []]);
  });

  testWidgets('add product rejects a bad price', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'Shirt');
    await t.enterText(find.byType(TextField).at(1), 'abc');
    await t.scrollUntilVisible(find.text('Save'), 300, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(calls.where((c) => c == 'POST /v1/stores/s1/lite/products'), isEmpty);
  });

  testWidgets('my store full length and alerts', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 4500);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/5b_store_full.png'));
    await t.tap(find.byKey(const Key('bell')));
    await t.pumpAndSettle();
    expect(find.text('Order #12 from Anu Mathew'), findsOneWidget);
    expect(find.text('Ravi confirmed order #12'), findsOneWidget);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/5c_alerts.png'));
    await t.tap(find.text('Order #12 from Anu Mathew'));
    await t.pumpAndSettle();
    expect(find.textContaining('Pending ('), findsWidgets);
    expect(t.widgetList<Card1>(find.byType(Card1)).where((c) => c.hi).length, 1);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/5d_order_opened.png'));
    expect(find.text('Anu Mathew'), findsOneWidget);
  });

  testWidgets('best sellers are hidden until there is a real sale', (t) async {
    noSales = true;
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 3000);
    expect(find.text('Best sellers'), findsNothing);
  });

  testWidgets('sales card: 7 days and a custom date range', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2160);
    expect(find.textContaining('Today  |  '), findsOneWidget);
    await t.tap(find.text('7 days'));
    await t.pumpAndSettle();
    expect(find.textContaining('Last 7 days  |  '), findsOneWidget);
    expect(calls.where((c) => c == 'GET /v1/stores/s1/lite/sales').length, greaterThanOrEqualTo(2));
    await t.tap(find.text('Custom'));
    await t.pumpAndSettle();
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/5e_calendar.png'));
    await t.tap(find.text('10').first);
    await t.pump();
    await t.tap(find.text('17').first);
    await t.pumpAndSettle();
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/5f_calendar_range.png'));
    await t.tap(find.text('Apply'));
    await t.pumpAndSettle();
    expect(find.textContaining('10 Nov - 17 Nov  |  '), findsOneWidget);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/5g_sales_custom.png'));
  });

  testWidgets('QR poster sheet: shows the card, Download and Share make a PNG', (t) async {
    final saved = <String, int>{}, shared = <String, int>{};
    final oldS = saveToGallery, oldP = sharePng;
    saveToGallery = (b, n) async { expect(b.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]); saved[n] = b.length; };
    sharePng = (b, n) async { expect(b.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]); shared[n] = b.length; };
    addTearDown(() { saveToGallery = oldS; sharePng = oldP; });
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2400);
    await t.ensureVisible(find.text('Show QR code'));
    await t.pumpAndSettle();
    await t.tap(find.text('Show QR code'));
    await t.pumpAndSettle();
    expect(find.text('Scan to shop'), findsOneWidget);
    expect(find.text('Kalpetta Threads'), findsWidgets);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/5h_qr_sheet.png'));
    await t.runAsync(() async { await t.tap(find.text('Download')); await Future<void>.delayed(const Duration(milliseconds: 600)); });
    await t.pump(const Duration(milliseconds: 200));
    expect(saved.keys.single, 'shop-link-qr-kalpetta-threads');
    expect(saved.values.single, greaterThan(5000));
    await t.runAsync(() async { await t.tap(find.text('Share').last); await Future<void>.delayed(const Duration(milliseconds: 600)); });
    await t.pump(const Duration(milliseconds: 200));
    expect(shared.length, 1);
  });

  testWidgets('live refresh: polls while open, refreshes on resume, on a push and on pull down', (t) async {
    orders = [];
    final a = await signedApi();
    late Shop shop;
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2160);
    shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    expect(find.byKey(const Key('bell')), findsOneWidget);
    int n(String path) => calls.where((c) => c == 'GET $path').length;
    // 1. a new order arrives on the server: the bell and the order badge pick it up by themselves within 20 s
    final before = n('/v1/stores/s1/lite/orders');
    orders = [order('o1', 'new')];
    await t.pump(const Duration(seconds: 21));
    await t.pumpAndSettle();
    expect(n('/v1/stores/s1/lite/orders'), greaterThan(before));
    expect(find.descendant(of: find.byKey(const Key('bell')), matching: find.text('1')), findsOneWidget);
    expect(find.text('Order #12 from Anu Mathew'), findsNothing);
    // 2. coming back to the app refreshes at once
    final b2 = n('/v1/stores/s1/lite/dashboard');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(n('/v1/stores/s1/lite/dashboard'), greaterThan(b2));
    // 3. a push while open refreshes at once
    final b3 = n('/v1/stores/s1/lite/sales');
    shop.orderPing.value++;
    await t.pumpAndSettle();
    expect(n('/v1/stores/s1/lite/sales'), greaterThan(b3));
    // 4. pulling down on My Store reloads too
    final b4 = n('/v1/stores/s1/lite/dashboard');
    await t.fling(find.text('Kalpetta Threads').first, const Offset(0, 400), 1000);
    await t.pumpAndSettle();
    expect(n('/v1/stores/s1/lite/dashboard'), greaterThan(b4));
    // 5. while the app is in the background nothing is polled
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    final b5 = calls.length;
    await t.pump(const Duration(seconds: 60));
    expect(calls.length, b5);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
  });

  testWidgets('my store shows link and share buttons', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    expect(find.textContaining('x.test/s/kalpetta-threads-ab12'), findsNothing);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('Copy link'), findsOneWidget);
    expect(find.textContaining('Confirm 1'), findsNothing);
    expect(find.text('Ship 2 confirmed orders'), findsOneWidget);
    expect(find.text('Palazzo is sold out'), findsOneWidget);
    expect(find.textContaining('only 3 left'), findsNothing);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/5_store.png'));
  });

  testWidgets('push: the phone registers for new-order notifications once the shop loads', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    expect(pushStarts, 1);
    expect(find.text('Orders'), findsWidgets);
  });

  testWidgets('edit shop look saves instagram, address and returns note', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.ensureVisible(find.text('Edit look'));
    await t.pumpAndSettle();
    await t.tap(find.text('Edit look'));
    await t.pumpAndSettle();
    for (final e in {'f_addr': 'Main Road, Kalpetta', 'f_insta': '@kalpetta.threads'}.entries) {
      await t.dragUntilVisible(find.byKey(Key(e.key)), find.byType(Scrollable).first, const Offset(0, -200));
      await t.enterText(find.byKey(Key(e.key)), e.value);
    }
    await t.ensureVisible(find.text('Save').first);
    await t.tap(find.text('Save').first);
    await t.pumpAndSettle();
    final m = bodies['PATCH /v1/stores/s1/lite/settings'] as Map;
    expect([m['address'], m['instagram']], ['Main Road, Kalpetta', '@kalpetta.threads']);
  });

  testWidgets('settings saves delivery fee', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Settings').last);
    await t.pumpAndSettle();
    expect(find.text('Save'), findsNothing); // no page-level Save button
    await t.tap(find.text('Delivery fee'));
    await t.pumpAndSettle();
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/6b_popup.png'));
    await t.enterText(find.byKey(const Key('dlg_field')), '60');
    await t.tap(find.byKey(const Key('dlg_save')));
    await t.pumpAndSettle();
    expect(bodies['PATCH /v1/stores/s1/lite/zones/z1'], {'fee_paise': 6000});
    await t.tap(find.text('Return days'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('dlg_field')), '10');
    await t.tap(find.byKey(const Key('dlg_save')));
    await t.pumpAndSettle();
    expect((bodies['PATCH /v1/stores/s1/lite/settings'] as Map)['returns'], '10 days return');
    await t.tap(find.text('WhatsApp'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('dlg_field')), '123');
    await t.tap(find.byKey(const Key('dlg_save')));
    await t.pumpAndSettle();
    expect(find.text('Please check what you typed.'), findsOneWidget); // bad number keeps the popup open
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/6_settings.png'));
  });

  testWidgets('settings: pause switch and order alerts save at once', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Settings').last);
    await t.pumpAndSettle();
    expect(find.text('Shop open'), findsOneWidget);
    expect(find.text('Order alerts'), findsOneWidget);
    await t.tap(find.byType(Switch).first);
    await t.pumpAndSettle();
    expect(bodies['PATCH /v1/stores/s1/lite/settings'], {'paused': true});
    expect(find.text('Paused'), findsOneWidget);
    await t.tap(find.byType(Switch).at(1));
    await t.pumpAndSettle();
    expect(bodies['PATCH /v1/stores/s1/lite/settings'], {'notify': false});
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/7_settings_top.png'));
  });

  testWidgets('The app is English only: no language switch and no Malayalam text', (t) async {
    final a = await signedApi();
    await pumpApp(t, ShopLinkApp(a), h: 2800);
    await t.pumpAndSettle();
    await t.tap(find.text('Orders').last);
    await t.pumpAndSettle();
    expect(find.text('Orders'), findsWidgets);
    expect(find.textContaining(RegExp(r'[\u0D00-\u0D7F]')), findsNothing);
    expect(find.text('EN'), findsNothing);
  });

  testWidgets('no shop yet shows the create screen without email and password', (t) async {
    final a = await signedApi(hasShop: false);
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    expect(find.text('Create my shop'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
  });

  testWidgets('orders screen has no overflow or clipping at 1.4x font, English', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), builder: (c, ch) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.4)), child: ch!), home: Gate(a)), h: 2800);
    await t.tap(find.text('Orders').last);
    await t.pumpAndSettle();
    expect(find.text('Ask to confirm'), findsOneWidget);
    expect(t.takeException(), isNull);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/8_orders_large.png'));
  });
}

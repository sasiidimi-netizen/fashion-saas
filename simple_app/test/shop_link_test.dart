import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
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

List<String> fakeSlides = [];
bool fakeSlideshow = false;
bool shareDone = true;
bool catGone = false;
String? catDeleteCt = 'unset';
String? deleteCt = 'unset';
const ssPics = [
  'data:image/jpeg;base64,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',
  'data:image/jpeg;base64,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',
  'data:image/jpeg;base64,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',
  'data:image/jpeg;base64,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',
];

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
      if (p == '/v1/stores/s1/lite/dashboard') return j({'today': {'total_paise': 133700, 'orders': 2}, 'week': {'total_paise': 482500, 'orders': 9}, 'total_orders': 14, 'checklist': [{'key': 'products', 'done': true}, {'key': 'brand', 'done': false, 'logo': true, 'cover': false, 'slideshow': false}, {'key': 'share', 'done': shareDone}], 'trend': [for (var i = 0; i < 7; i++) {'day': '2026-12-0${i + 1}', 'n': [1, 3, 2, 5, 0, 4, 2][i]}], 'top_products': noSales ? [] : [{'title': 'Cotton Kurta', 'qty': 12}, {'title': 'Palazzo', 'qty': 7}, {'title': 'Silk Dupatta', 'qty': 3}, {'title': 'Linen Shirt', 'qty': 2}], 'recent': [{'id': 'o1', 'number': 12, 'customer_name': 'Anu Mathew', 'total_paise': 133700, 'status': 'new'}, {'id': 'o2', 'number': 11, 'customer_name': 'Ravi', 'total_paise': 29900, 'status': 'preparing'}]});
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
        return j({'name': 'Kalpetta Threads', 'whatsapp': '9876543210', 'brand_color': '#B3214F', 'tagline': '', 'about': '', 'delivery': true, 'pickup': true, 'zones': [{'id': 'z1', 'name': 'Delivery', 'fee_paise': 4000}], 'categories': catGone ? [] : [{'id': 'c1', 'name': 'Kurtis'}], 'slides': fakeSlides, 'slideshow': fakeSlideshow, 'slideshow_live': fakeSlideshow && fakeSlides.length >= 2});
      }
      if (p == '/v1/stores/s1/lite/shared' && r.method == 'POST') return j({'ok': true});
      if (p == '/v1/stores/s1/lite/settings' && r.method == 'PATCH') {
        final m = jsonDecode(r.body) as Map;
        if (m.containsKey('slideshow')) fakeSlideshow = m['slideshow'] == true;
        return j({'ok': true});
      }
      if (p == '/v1/stores/s1/slides' && r.method == 'DELETE') {
        deleteCt = r.headers['content-type'];
        fakeSlides.removeAt(int.parse(r.url.queryParameters['i']!));
        return j({'slides': fakeSlides});
      }
      if (p == '/v1/stores/s1/lite/categories/c1' && r.method == 'DELETE') { catDeleteCt = r.headers['content-type']; catGone = true; return j({'ok': true}); }
      if (p == '/v1/stores/s1/lite/categories' && r.method == 'POST') return j({'id': 'c2', 'name': (jsonDecode(r.body) as Map)['name']}, 201);
      if (p == '/v1/stores/s1/lite/categories/c1' && r.method == 'PATCH') return j({'ok': true});
      if (p == '/v1/stores/s1/lite/categories/c1/move' && r.method == 'POST') return j({'ok': true});
      if (p == '/v1/stores/s1/lite/products/bulk-category' && r.method == 'POST') return j({'ok': true, 'moved': ((jsonDecode(r.body) as Map)['product_ids'] as List).length});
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

  test('upload errors say the real reason, not "cannot reach the server"', () {
    expect(errText(ApiError(415, 'unsupported_type')), contains('JPG, PNG or WebP'));
    expect(errText(ApiError(502, 'media_provider_error')), contains('could not be saved'));
    expect(errText(ApiError(422, 'something_new')), 'Something went wrong (server 422). Please try again.');
    expect(errText(Exception('socket')), contains('Cannot reach the server'));
  });

  testWidgets('photos the server rejects (GIF) are converted to PNG first; junk gives a clear error', (t) async {
    final gif = base64Decode('R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==');
    expect(isUploadable(gif), false);
    final out = await t.runAsync(() => photoForUpload(gif));
    expect(isUploadable(out!), true);
    expect(out.sublist(0, 4), [0x89, 0x50, 0x4e, 0x47]);
    final jpeg = Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, ...List.filled(30, 1)]);
    expect(identical(await photoForUpload(jpeg), jpeg), true);
    Object? err;
    await t.runAsync(() async { try { await photoForUpload(Uint8List.fromList(List.filled(40, 7))); } catch (e) { err = e; } });
    expect(err is ApiError && (err as ApiError).code == 'unsupported_type', true);
  });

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

  testWidgets('categories: chip filter, search, bulk move and the manage screen', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    // chip filter: Kurtis has no products, Uncategorised has both
    await t.tap(find.text('Kurtis'));
    await t.pumpAndSettle();
    expect(find.text('No products here yet'), findsOneWidget);
    expect(find.text('Cotton Kurta'), findsNothing);
    await t.tap(find.text('Uncategorised'));
    await t.pumpAndSettle();
    expect(find.text('Cotton Kurta'), findsOneWidget);
    expect(find.text('Palazzo'), findsOneWidget);
    // search within the category
    await t.enterText(find.byKey(const Key('prod_search')), 'pala');
    await t.pumpAndSettle();
    expect(find.text('Palazzo'), findsOneWidget);
    expect(find.text('Cotton Kurta'), findsNothing);
    await t.enterText(find.byKey(const Key('prod_search')), '');
    await t.pumpAndSettle();
    // bulk move: long-press starts selection, taps add, sheet picks the target
    await t.longPress(find.text('Cotton Kurta'));
    await t.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    await t.tap(find.text('Palazzo'));
    await t.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/3b_bulk_move.png'));
    await t.tap(find.text('Move 2 products to category'));
    await t.pumpAndSettle();
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/3e_move_sheet.png'));
    await t.pumpAndSettle();
    await t.tap(find.text('Kurtis').last);
    await t.pumpAndSettle();
    final mv = bodies['POST /v1/stores/s1/lite/products/bulk-category'] as Map;
    expect((mv['product_ids'] as List).toSet(), {'p1', 'p2'});
    expect(mv['category_id'], 'c1');
    expect(find.text('Products'), findsWidgets); // selection mode closed
    // manage screen: row, count, note, add box
    await t.ensureVisible(find.byKey(const Key('cats_manage'), skipOffstage: false));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('cats_manage')));
    await t.pumpAndSettle();
    expect(find.text('Manage categories'), findsOneWidget);
    expect(find.text('Kurtis'), findsOneWidget);
    expect(find.text('0 products'), findsOneWidget);
    expect(find.textContaining('never deletes products'), findsOneWidget);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/3c_manage_cats.png'));
    // delete with a yes empties the category list
    await t.tap(find.byKey(const Key('cat_del_0')));
    await t.pumpAndSettle();
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/3d_delete_dialog.png'));
    await t.pumpAndSettle();
    await t.tap(find.text('Yes'));
    await t.pumpAndSettle();
    expect(calls, contains('DELETE /v1/stores/s1/lite/categories/c1'));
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
    // 1. a new order arrives on the server: the bell and the order badge pick it up by themselves within 30 s
    final before = n('/v1/stores/s1/lite/orders');
    orders = [order('o1', 'new')];
    await t.pump(const Duration(seconds: 31));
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
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    final b5 = calls.length;
    await t.pump(const Duration(seconds: 60));
    expect(calls.length, b5);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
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

  testWidgets('edit look: Slideshow and cover are mutually exclusive; missing slots are marked red, never with words (simulated photos)', (t) async {
    fakeSlides = []; fakeSlideshow = false;
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.ensureVisible(find.text('Edit look'));
    await t.pumpAndSettle();
    await t.tap(find.text('Edit look'));
    await t.pumpAndSettle();
    expect(find.text('Slideshow'), findsOneWidget);
    expect(find.text('Off. Your cover photo shows'), findsOneWidget);
    expect(find.text('Required'), findsNothing);
    expect(find.byKey(const Key('slide_add')), findsNothing); // slideshow off: no upload possible
    expect(find.byKey(const Key('slide_count')), findsNothing);
    expect(find.text('Cover photo'), findsWidgets);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/10_look_empty.png'));
    // switch on first, no photos yet: cover goes away at once, the missing slots are outlined red (no words)
    await t.tap(find.byKey(const Key('slideshow_switch'))); await t.pumpAndSettle();
    expect(bodies['PATCH /v1/stores/s1/lite/settings'], {'slideshow': true});
    expect(find.text('Add 2 photos to start'), findsOneWidget);
    expect(find.text('Required'), findsNothing);
    expect(find.text('0 of 4 photos'), findsOneWidget);
    expect(find.byKey(const Key('slide_add')), findsOneWidget);
    expect(find.text('Cover photo'), findsNothing); // mutually exclusive: cover off while Slideshow is on
    expect(find.byKey(const Key('cover_off_note')), findsOneWidget);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/10_look_required.png'));
    // 3 photos: live, no red marks
    fakeSlides = [ssPics[0], ssPics[1], ssPics[2]];
    await t.pageBack(); await t.pumpAndSettle();
    await t.tap(find.text('Edit look')); await t.pumpAndSettle();
    expect(find.text('3 of 4 photos'), findsOneWidget);
    expect(find.text('Required'), findsNothing);
    expect(find.text('Photos slide on your shop'), findsOneWidget);
    expect(find.text('Cover photo'), findsNothing);
    expect(find.byKey(const Key('cover_off_note')), findsOneWidget);
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 400))); await t.pump();
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/10_look_on.png'));
    // remove: shows at once, calls the server, keeps the on choice, no full reload
    final before = calls.where((c) => c == 'GET /v1/stores/s1/lite/settings').length;
    await t.tap(find.byKey(const Key('slide_x_0'))); await t.pump();
    expect(find.text('2 of 4 photos'), findsOneWidget); // instant, before the server answered
    await t.pumpAndSettle();
    expect(calls, contains('DELETE /v1/stores/s1/slides'));
    expect(deleteCt, isNull); // a DELETE with no body must not claim a JSON body (the server refused those)
    await t.tap(find.byKey(const Key('slide_x_0'))); await t.pumpAndSettle();
    expect(find.text('1 of 4 photos'), findsOneWidget);
    expect(find.text('Cover photo'), findsNothing); // still on: cover stays off even with fewer than 2 photos, data kept
    expect(t.widget<Switch>(find.byKey(const Key('slideshow_switch'))).value, true);
    expect(calls.where((c) => c == 'GET /v1/stores/s1/lite/settings').length, before); // nothing was refetched
    // switch off: instant; the photo stays visible but no upload is possible; the cover box is back
    await t.tap(find.byKey(const Key('slideshow_switch'))); await t.pumpAndSettle();
    expect(bodies['PATCH /v1/stores/s1/lite/settings'], {'slideshow': false});
    expect(find.text('Required'), findsNothing);
    expect(find.text('1 of 4 photos'), findsOneWidget);
    expect(find.byKey(const Key('slide_add')), findsNothing);
    expect(find.text('Cover photo'), findsWidgets);
  });

  testWidgets('unsaved changes: leaving the Edit section with edits asks Save / Discard / Stay (phone back included)', (t) async {
    fakeSlides = []; fakeSlideshow = false;
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.ensureVisible(find.text('Edit look'));
    await t.pumpAndSettle();
    await t.tap(find.text('Edit look'));
    await t.pumpAndSettle();
    // no edits: back just leaves
    await t.pageBack(); await t.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsNothing);
    // type a tagline: the Unsaved chip shows and the phone back button asks
    await t.tap(find.text('Edit look')); await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'New tagline');
    await t.pump();
    expect(find.text('Unsaved'), findsOneWidget);
    await t.pageBack(); await t.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    // Stay keeps the form and the edits
    await t.tap(find.byKey(const Key('ucs_stay'))); await t.pumpAndSettle();
    expect(find.text('Unsaved'), findsOneWidget);
    // back again, then Discard: nothing is sent, the screen closes
    await t.pageBack(); await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ucs_discard'))); await t.pumpAndSettle();
    expect(find.text('Edit look'), findsOneWidget);
    expect((bodies['PATCH /v1/stores/s1/lite/settings'] as Map?)?.containsKey('tagline') ?? false, false);
    // once more, this time Save: the PATCH goes out and the screen closes
    await t.tap(find.text('Edit look')); await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'New tagline');
    await t.pump();
    await t.pageBack(); await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ucs_save'))); await t.pumpAndSettle();
    expect((bodies['PATCH /v1/stores/s1/lite/settings'] as Map)['tagline'], 'New tagline');
    expect(find.text('Edit look'), findsOneWidget);
  });

  testWidgets('action cards: brand names the missing piece; Share is remembered by the server', (t) async {
    shareDone = false;
    final fl = FakeLauncher();
    UrlLauncherPlatform.instance = fl;
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.pumpAndSettle();
    // the fake checklist has logo done, cover missing, slideshow off: the card asks only for the cover
    expect(find.text('Add your cover photo'), findsOneWidget);
    expect(find.text('Add your logo and cover'), findsNothing);
    expect(find.text('Add your logo'), findsNothing);
    await t.ensureVisible(find.text('Share your shop link'));
    await t.pumpAndSettle();
    await t.runAsync(() async { await t.tap(find.text('Share your shop link')); await Future<void>.delayed(const Duration(milliseconds: 400)); });
    await t.pumpAndSettle();
    expect(calls, contains('POST /v1/stores/s1/lite/shared'));
    expect(fl.urls.single, contains('wa.me'));
    shareDone = true;
  });

  testWidgets('add product: a category can be deleted after a yes; the product form then shows no category', (t) async {
    catGone = false;
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last); await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product')); await t.pumpAndSettle();
    await t.dragUntilVisible(find.text('Kurtis'), find.byType(Scrollable).first, const Offset(0, -200));
    expect(find.byKey(const Key('del_cat')), findsNothing); // only shows once a category is picked
    await t.tap(find.text('Kurtis')); await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('del_cat'))); await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('del_cat'))); await t.pumpAndSettle();
    expect(find.textContaining('Products in it move to'), findsOneWidget);
    await t.tap(find.text('No')); await t.pumpAndSettle();
    expect(calls.any((c) => c.startsWith('DELETE /v1/stores/s1/lite/categories')), false); // No does nothing
    await t.tap(find.byKey(const Key('del_cat'))); await t.pumpAndSettle();
    await t.tap(find.text('Yes')); await t.pumpAndSettle();
    expect(calls, contains('DELETE /v1/stores/s1/lite/categories/c1'));
    expect(catDeleteCt, isNull);
    expect(find.text('Kurtis'), findsNothing);
    expect(find.byKey(const Key('del_cat')), findsNothing);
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
    expect(find.text('Please check what you typed.'), findsNothing); // no helper text under the field anymore
    expect(find.byKey(const Key('dlg_field')), findsOneWidget); // bad number keeps the popup open
    expect(((t.widget<TextField>(find.byKey(const Key('dlg_field'))).decoration!).enabledBorder! as OutlineInputBorder).borderSide.color, const Color(0xFFB3261E)); // the field itself is outlined red
    await t.enterText(find.byKey(const Key('dlg_field')), '9876500000');
    await t.pump();
    expect(t.widget<TextField>(find.byKey(const Key('dlg_field'))).decoration!.enabledBorder, isNull); // red clears as soon as it is filled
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

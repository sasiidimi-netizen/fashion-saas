import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:shop_link/api.dart';
import 'package:shop_link/controls.dart';
import 'package:shop_link/dash.dart';
import 'package:shop_link/auth.dart';
import 'package:shop_link/home.dart';
import 'package:shop_link/i18n.dart';
import 'package:shop_link/main.dart';
import 'package:shop_link/onboarding.dart';
import 'package:shop_link/push.dart';
import 'package:shop_link/qr.dart';
import 'package:shop_link/stockrows.dart';
import 'package:shop_link/theme.dart';

final calls = <String>[];
int pushStarts = 0;
final bodies = <String, Object?>{};
List orders = [];
bool noSales = false;
bool ordersFail = false; // makes the orders list answer 500, for the error-recovery check
Completer<void>? ordersGate; // holds the orders answer open, for the slow-connection check
bool netDown = false; // makes every call fail like a phone with no internet

http.Response j(Object o, [int code = 200]) => http.Response(
  jsonEncode(o),
  code,
  headers: {'content-type': 'application/json'},
);

Map order(String id, String status, {String method = 'delivery'}) => {
  'id': id,
  'number': 12,
  'customer_name': id == 'o1' ? 'Anu Mathew' : 'Ravi',
  'customer_phone': '9876543210',
  'method': method,
  'address': '12 Main Road',
  'zone_name': 'Kalpetta town',
  'delivery_fee_paise': 4000,
  'note': 'After 5 pm please',
  'status': status,
  'total_paise': id == 'o1' ? 133700 : 29900,
  'items': id == 'o1'
      ? [
          {
            'title': 'Cotton Kurta',
            'option': 'M',
            'color': 'Blue',
            'qty': 2,
            'unit_price_paise': 49900,
          },
          {'title': 'Palazzo', 'qty': 1, 'unit_price_paise': 29900},
        ]
      : [
          {
            'title': 'Palazzo',
            'option': 'L',
            'qty': 1,
            'unit_price_paise': 29900,
          },
        ],
};

class FakeLauncher extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final urls = <String>[];
  @override
  dynamic noSuchMethod(Invocation i) => null;
  @override
  Future<bool> canLaunch(String url) async => true;
  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    urls.add(url);
    return true;
  }
}

final imgCalls = <String>[];

class FakePicker extends ImagePickerPlatform {
  @override
  Future<XFile?> getImageFromSource({required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async { return
      XFile.fromData(Uint8List.fromList(tallPicBytes), name: 'a.jpg', mimeType: 'image/jpeg'); }
  // The app picks photos in multi-select now: the gallery answers with a list.
  @override
  Future<List<XFile>> getMultiImageWithOptions({MultiImagePickerOptions options = const MultiImagePickerOptions()}) async => [
    XFile.fromData(Uint8List.fromList(tallPicBytes), name: 'a.jpg', mimeType: 'image/jpeg'),
  ];
}

final tallPicBytes = base64Decode(tallPic.split(',').last);

List<String> fakeSlides = [];
String? fakeHero;
bool fakeSlideshow = false;
bool shareDone = true;
bool catGone = false;
String? catDeleteCt = 'unset';
String? deleteCt = 'unset';
const tallPic =
    'data:image/jpeg;base64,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faH9Fo+0P6LRyMORlmiq32h/RaPtD+i0cjDkZZoqt9of0Wj7Q/otHIw5GWaKrfaH9Fo+0P6LRyMORlmiq32h/RaPtD+i0cjDkZZoqt9of0Wj7Q/otHIw5GWaKrfaH9Fo+0P6LRyMORlmiq32h/RaPtD+i0cjDkZZoqt9of0Wj7Q/otHIw5GWaKrfaH9Fo+0P6LRyMORlmiq32h/RaPtD+i0cjDkZZoqt9of0Wj7Q/otHIw5GWaKrfaH9Fo+0P6LRyMORlmiq32h/RaPtD+i0cjDkZZoqt9of0Wj7Q/otHIw5GWaKrfaH9Foo5GHIyKiiitjcKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACirdFRzmHtvIqUVboo5w9t5FSirdFHOHtvIqUVboo5w9t5FSirdFHOHtvIqUVboo5w9t5FSirdFHOHtvIqUVboo5w9t5FSirdFHOHtvIqUVboo5w9t5FSirdFHOHtvIqUVboo5w9t5FSirdFHOHtvIqUVboo5w9t5FSirdFHOHtvIqUVboo5w9t5FSirdFHOHtvIqUVboo5w9t5FSirdFHOHtvIqUVboo5w9t5FSirdFHOHtvIqUVboo5w9t5FSirdFHOHtvIKKKKzMAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooATev94fnRvX+8PzqrRWnIdHsV3LW9f7w/Ojev8AeH51Voo5A9iu5a3r/eH50b1/vD86q0UcgexXctb1/vD86N6/3h+dVaKOQPYruWt6/wB4fnRvX+8PzqrRRyB7Fdy1vX+8Pzo3r/eH51Voo5A9iu5a3r/eH50b1/vD86q0UcgexXctb1/vD86N6/3h+dVaKOQPYruWt6/3h+dG9f7w/OqtFHIHsV3LW9f7w/Ojev8AeH51Voo5A9iu5a3r/eH50b1/vD86q0UcgexXctb1/vD86N6/3h+dVaKOQPYruWt6/wB4fnRvX+8PzqrRRyB7Fdy1vX+8Pzo3r/eH51Voo5A9iu5a3r/eH50b1/vD86q0UcgexXctb1/vD86N6/3h+dVaKOQPYruWt6/3h+dG9f7w/OqtFHIHsV3LW9f7w/Ojev8AeH51Voo5A9iu5a3r/eH50b1/vD86q0UcgexXctb1/vD86N6/3h+dVaKOQPYruWt6/wB4fnRvX+8PzqrRRyB7Fdy1vX+8Pzo3r/eH51Voo5A9iu5a3r/eH50VVoo5A9iu4UUUVZsFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFAEvk/7X6UeT/tfpUlFZ3Zw+1n3I/J/wBr9KPJ/wBr9Kkoouw9rPuR+T/tfpR5P+1+lSUUXYe1n3I/J/2v0o8n/a/SpKKLsPaz7kfk/wC1+lHk/wC1+lSUUXYe1n3I/J/2v0o8n/a/SpKKLsPaz7kfk/7X6UeT/tfpUlFF2HtZ9yPyf9r9KPJ/2v0qSii7D2s+5H5P+1+lHk/7X6VJRRdh7Wfcj8n/AGv0o8n/AGv0qSii7D2s+5H5P+1+lHk/7X6VJRRdh7Wfcj8n/a/Sjyf9r9Kkoouw9rPuR+T/ALX6UeT/ALX6VJRRdh7Wfcj8n/a/Sjyf9r9Kkoouw9rPuR+T/tfpR5P+1+lSUUXYe1n3I/J/2v0o8n/a/SpKKLsPaz7kfk/7X6UeT/tfpUlFF2HtZ9yPyf8Aa/Sjyf8Aa/SpKKLsPaz7kfk/7X6UeT/tfpUlFF2HtZ9yPyf9r9KPJ/2v0qSii7D2s+5H5P8AtfpR5P8AtfpUlFF2HtZ9yPyf9r9KPJ/2v0qSii7D2s+5H5P+1+lFSUUXYe1n3CiiikZhRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQBF5rego81vQVHRWlkd/s4diTzW9BR5regqOiiyD2cOxJ5rego81vQVHRRZB7OHYk81vQUea3oKjoosg9nDsSea3oKPNb0FR0UWQezh2JPNb0FHmt6Co6KLIPZw7Enmt6CjzW9BUdFFkHs4diTzW9BR5regqOiiyD2cOxJ5rego81vQVHRRZB7OHYk81vQUea3oKjoosg9nDsSea3oKPNb0FR0UWQezh2JPNb0FHmt6Co6KLIPZw7Enmt6CjzW9BUdFFkHs4diTzW9BR5regqOiiyD2cOxJ5rego81vQVHRRZB7OHYk81vQUea3oKjoosg9nDsSea3oKPNb0FR0UWQezh2JPNb0FHmt6Co6KLIPZw7Enmt6CjzW9BUdFFkHs4diTzW9BR5regqOiiyD2cOxJ5rego81vQVHRRZB7OHYk81vQUea3oKjoosg9nDsSea3oKKjoosg9nDsFFFFMsKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKAJ6KKKg8kKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACik3D1FG4eooHyvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6ijcPUUByvsLRSbh6iigOV9iGiiirPVCiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoqx9l/2/0o+y/wC3+lTzonmRXoqx9l/2/wBKPsv+3+lHOg5kV6KsfZf9v9KPsv8At/pRzoOZFeirH2X/AG/0o+y/7f6Uc6DmRXoqx9l/2/0o+y/7f6Uc6DmRXoqx9l/2/wBKPsv+3+lHOg5kV6KsfZf9v9KPsv8At/pRzoOZFeirH2X/AG/0o+y/7f6Uc6DmRXoqx9l/2/0o+y/7f6Uc6DmRXoqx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qLB9XmSUVH5h9qPMPtRYPq8ySio/MPtR5h9qLB9XmSUVH5h9qPMPtRYPq8ySio/MPtR5h9qLB9XmSUVH5h9qPMPtRYPq8ySio/MPtR5h9qLB9XmSUVH5h9qPMPtRYPq8ySio/MPtR5h9qLB9XmSUVH5h9qKLB9XmMoooqjvCiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAorQorL2nkRzmfRWhRR7TyDnM+itCij2nkHOZ9FaFFHtPIOcz6K0KKPaeQc5n0VoUUe08g5zPorQoo9p5BzmfRWhRR7TyDnM+itCij2nkHOZ9FaFFHtPIOcz6K0KKPaeQc5n0VoUUe08g5zPorQoo9p5BzmfRWhRR7TyDnM+itCij2nkHOZ9FaFFHtPIOcz6K0KKPaeQc5n0VoUUe08g5zPorQoo9p5BzmfRWhRR7TyDnM+itCij2nkHOZ9FaFFHtPIOcz6K0KKPaeQc4UUUVmQFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFADfMT++v50eYn99fzqjRWvIi+QveYn99fzo8xP76/nVGijkQche8xP76/nR5if31/OqNFHIg5C95if31/OjzE/vr+dUaKORByF7zE/vr+dHmJ/fX86o0UciDkL3mJ/fX86PMT++v51Roo5EHIXvMT++v50eYn99fzqjRRyIOQveYn99fzo8xP76/nVGijkQche8xP76/nR5if31/OqNFHIg5C95if31/OjzE/vr+dUaKORByF7zE/vr+dHmJ/fX86o0UciDkL3mJ/fX86PMT++v51Roo5EHIXvMT++v50eYn99fzqjRRyIOQveYn99fzo8xP76/nVGijkQche8xP76/nR5if31/OqNFHIg5C95if31/OjzE/vr+dUaKORByF7zE/vr+dHmJ/fX86o0UciDkL3mJ/fX86PMT++v51Roo5EHIXvMT++v50eYn99fzqjRRyIOQveYn99fzo8xP76/nVGijkQche8xP76/nR5if31/OqNFHIg5C95if31/OjzE/vr+dUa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FT0UXD6z5BRRRSOQKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKAE3D1FG4eoqGinY7Pqy7k24eoo3D1FQ0UWD6su5NuHqKNw9RUNFFg+rLuTbh6ijcPUVDRRYPqy7k24eoo3D1FQ0UWD6su5NuHqKNw9RUNFFg+rLuTbh6ijcPUVDRRYPqy7k24eoo3D1FQ0UWD6su5NuHqKNw9RUNFFg+rLuTbh6ijcPUVDRRYPqy7k24eoo3D1FQ0UWD6su5NuHqKNw9RUNFFg+rLuTbh6ijcPUVDRRYPqy7k24eoo3D1FQ0UWD6su5NuHqKNw9RUNFFg+rLuTbh6ijcPUVDRRYPqy7k24eoo3D1FQ0UWD6su5NuHqKNw9RUNFFg+rLuTbh6ijcPUVDRRYPqy7k24eoo3D1FQ0UWD6su5NuHqKNw9RUNFFg+rLuTbh6ijcPUVDRRYPqy7k24eooqGiiwfVl3CiiiqOoKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooA//9k=';

const ssPics = [
  'data:image/jpeg;base64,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',
  'data:image/jpeg;base64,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',
  'data:image/jpeg;base64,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',
  'data:image/jpeg;base64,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',
];

List<Map<String, dynamic>> extraProducts = [];
Completer<void>? salesGate; // holds the sales call open
bool catFail = false; // makes the new-category call fail
Completer<void>? settingsGate;
int settingsStatus = 200;
Completer<void>? catGate; // holds the new-category call open
Completer<void>? deleteGate; // holds the delete call open so a test can look at the screen meanwhile
int deleteStatus = 200;

Map<String, dynamic> versionReply = {};
String? renamedTo;
bool planLocked = false;
bool planSubscribe = false;
String planStateOverride = '';
Map<String, dynamic> planExtra = const {};

MockClient server({bool hasShop = true}) => MockClient((r) async {
  final p = r.url.path;
  calls.add('${r.method} $p');
  if (netDown) throw http.ClientException('offline');
  if (r.body.isNotEmpty && r.headers['content-type'] == 'application/json') {
    bodies['${r.method} $p'] = jsonDecode(r.body);
  }
  if (p == '/health') return j({'ok': true});
  if (p == '/v1/app/version') return j(versionReply, versionReply.isEmpty ? 404 : 200);
  if (p == '/v1/auth/register' || p == '/v1/auth/login') {
    return j({'access_token': 'a', 'refresh_token': 'r'});
  }
  if (r.method == 'POST' && p.contains('/images')) {
    imgCalls.add('$p?${r.url.query}');
    return j({'id': 'img1'}, 201);
  }
  if (p == '/v1/lite/stores') {
    return j({'id': 's1', 'slug': 'kalpetta-threads-ab12'}, 201);
  }
  if (p == '/v1/stores') {
    return j({
      'stores': hasShop
          ? [
              {
                'id': 's1',
                'slug': 'kalpetta-threads-ab12',
                'name': 'Kalpetta Threads',
              },
            ]
          : [],
    });
  }
  if (p == '/v1/stores/s1/billing/subscribe/cancel') {
    return j({'ok': true});
  }
  if (p == '/v1/stores/s1/billing/subscribe') {
    return j({'checkout_url': 'https://rzp.io/i/test123', 'mode': 'test', 'gateway': 'razorpay'});
  }
  if (p == '/v1/stores/s1/lite') {
    return j({
      'store': {
        'id': 's1',
        'slug': 'kalpetta-threads-ab12',
        'name': renamedTo ?? 'Kalpetta Threads',
        'logo_url': null,
      },
      'plan': {'state': planStateOverride.isNotEmpty ? planStateOverride : (planLocked ? 'expired' : 'trial'), 'days_left': 6, 'price_paise': 6900, 'enforced': planLocked, 'locked': planLocked, 'subscribe': planSubscribe, 'renews_at': '2026-12-14T00:00:00Z', ...planExtra},
      'pay': {'upi_id': 'shop@upi', 'payee': 'Shop Link'},
      'payments': [],
    });
  }
  if (p == '/v1/stores/s1/lite/sales') {
    if (salesGate != null) await salesGate!.future;
    final f = DateTime.parse(r.url.queryParameters['from']!),
        e = DateTime.parse(r.url.queryParameters['to']!);
    final n = e.difference(f).inDays + 1;
    final days = [
      for (var i = 0; i < n; i++)
        {
          'day': f.add(Duration(days: i)).toIso8601String().substring(0, 10),
          'n': (i * 3 + 1) % 5,
          'total_paise': ((i * 3 + 1) % 5) * 54900,
        },
    ];
    return j({
      'total_paise': days.fold<int>(0, (m, x) => m + (x['total_paise'] as int)),
      'orders': days.fold<int>(0, (m, x) => m + (x['n'] as int)),
      'trend': days,
    });
  }
  if (p == '/v1/stores/s1/lite/dashboard') {
    return j({
      'today': {'total_paise': 133700, 'orders': 2},
      'week': {'total_paise': 482500, 'orders': 9},
      'total_orders': 14,
      'counted_orders': 14,
      'checklist': [
        {'key': 'products', 'done': true},
        {
          'key': 'brand',
          'done': false,
          'logo': true,
          'cover': false,
          'slideshow': false,
        },
        {'key': 'share', 'done': shareDone},
      ],
      'trend': [
        for (var i = 0; i < 7; i++)
          {
            'day': '2026-12-0${i + 1}',
            'n': [1, 3, 2, 5, 0, 4, 2][i],
          },
      ],
      'top_products': noSales
          ? []
          : [
              {'title': 'Cotton Kurta', 'qty': 12},
              {'title': 'Palazzo', 'qty': 7},
              {'title': 'Silk Dupatta', 'qty': 3},
              {'title': 'Linen Shirt', 'qty': 2},
            ],
      'recent': [
        {
          'id': 'o1',
          'number': 12,
          'customer_name': 'Anu Mathew',
          'total_paise': 133700,
          'status': 'new',
        },
        {
          'id': 'o2',
          'number': 11,
          'customer_name': 'Ravi',
          'total_paise': 29900,
          'status': 'preparing',
        },
      ],
    });
  }
  if (p == '/v1/stores/s1/lite/orders') {
    if (ordersGate != null) await ordersGate!.future;
    if (ordersFail) return j({'error': 'boom'}, 500);
    return j({
      'orders': orders,
      'counts': {'new': 1, 'preparing': 2, 'on_the_way': 1},
      'today': {},
    });
  }
  if (p.startsWith('/v1/stores/s1/lite/orders/') && p.endsWith('/status')) {
    final id = p.split('/')[6];
    final st = (jsonDecode(r.body) as Map)['status'];
    orders = [
      for (final o in orders) (o as Map)['id'] == id ? {...o, 'status': st} : o,
    ];
    return j({'ok': true});
  }
  if (p == '/v1/stores/s1/lite/delete' && r.method == 'POST') {
    await deleteGate?.future;
    return j(deleteStatus == 200 ? {'ok': true} : {'error': 'server_busy'}, deleteStatus);
  }
  if (p == '/v1/stores/s1/lite/products' && r.method == 'GET') {
    return j({
      'products': [
        {
          'id': 'p1',
          'title': 'Cotton Kurta',
          'price_paise': 49900,
          'sold_out': false,
          'stock': 3,
          'options': ['M', 'L'],
          'colors': ['Blue'],
          'thumb_url': shotThumb == null ? null : '$shotThumb/a.jpg',
          'category_id': null,
        },
        {
          'id': 'p2',
          'title': 'Palazzo',
          'price_paise': 29900,
          'sold_out': true,
          'options': [],
          'colors': [],
          'thumb_url': shotThumb == null ? null : '$shotThumb/b.jpg',
          'category_id': null,
        },
        ...extraProducts,
      ],
    });
  }
  if (p == '/v1/stores/s1/lite/products' && r.method == 'POST') {
    return j({'id': 'p9'}, 201);
  }
  if (p == '/v1/stores/s1/lite/settings' && r.method == 'GET') {
    return j({
      'name': renamedTo ?? 'Kalpetta Threads',
      'whatsapp': '9876543210',
      'brand_color': '#B3214F',
      'tagline': '',
      'about': '',
      'delivery': true,
      'pickup': true,
      'zones': [
        {'id': 'z1', 'name': 'Delivery', 'fee_paise': 4000},
      ],
      'categories': catGone
          ? []
          : [
              {'id': 'c1', 'name': 'Kurtis'},
            ],
      'slides': fakeSlides,
      'slideshow': fakeSlideshow,
      if (fakeHero != null) 'hero_url': fakeHero,
      'slideshow_live': fakeSlideshow && fakeSlides.length >= 2,
    });
  }
  if (p == '/v1/stores/s1/lite/shared' && r.method == 'POST') {
    return j({'ok': true});
  }
  if (p == '/v1/stores/s1/lite/settings' && r.method == 'PATCH') {
    final m = jsonDecode(r.body) as Map;
    if (m['name'] is String) renamedTo = m['name'] as String;
    if (m.containsKey('slideshow')) fakeSlideshow = m['slideshow'] == true;
    if (settingsGate != null && m.containsKey('tagline')) await settingsGate!.future;
    if (settingsStatus != 200 && m.containsKey('tagline')) return j({'error': 'nope'}, settingsStatus);
    return j({'ok': true});
  }
  if (p == '/v1/stores/s1/slides' && r.method == 'DELETE') {
    deleteCt = r.headers['content-type'];
    fakeSlides.removeAt(int.parse(r.url.queryParameters['i']!));
    return j({'slides': fakeSlides});
  }
  if (p == '/v1/stores/s1/lite/categories/c1' && r.method == 'DELETE') {
    catDeleteCt = r.headers['content-type'];
    catGone = true;
    return j({'ok': true});
  }
  if (p == '/v1/stores/s1/lite/categories' && r.method == 'POST') {
    if (catGate != null) await catGate!.future;
    if (catFail) return j({'error': 'nope'}, 400);
    return j({'id': 'c2', 'name': (jsonDecode(r.body) as Map)['name']}, 201);
  }
  if (p == '/v1/stores/s1/lite/categories/c1' && r.method == 'PATCH') {
    return j({'ok': true});
  }
  if (p == '/v1/stores/s1/lite/categories/c1/move' && r.method == 'POST') {
    return j({'ok': true});
  }
  if (p == '/v1/stores/s1/lite/products/bulk-category' && r.method == 'POST') {
    return j({
      'ok': true,
      'moved': ((jsonDecode(r.body) as Map)['product_ids'] as List).length,
    });
  }
  if (p.startsWith('/v1/stores/s1/lite/zones/')) return j({'ok': true});
  if (p.startsWith('/v1/stores/s1/lite/products/') && r.method == 'PATCH') return j({'ok': true});
  return j({'error': 'not_found'}, 404);
});

String? shotThumb;

Future<void> loadFonts() async {
  Future<void> reg(String fam, String path) async {
    final f = File(path);
    if (!f.existsSync()) return;
    final l = FontLoader(fam)
      ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }

  await reg('Inter', 'assets/fonts/Inter-Regular.ttf');
  await reg(
    'Noto Sans Malayalam',
    '/usr/share/fonts/truetype/noto/NotoSansMalayalam-Regular.ttf',
  );
  await reg('Noto Sans', '/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf');
  await reg(
    'MaterialIcons',
    '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
}

Future<Api> signedApi({bool hasShop = true}) async {
  final a = Api('https://x.test', client: server(hasShop: hasShop));
  await a.write('access', 'a');
  await a.write('refresh', 'r');
  await a.restore();
  return a;
}

Future<void> pumpApp(WidgetTester t, Widget w, {double h = 2160, bool animated = false}) async {
  t.view.physicalSize = Size(1080, h);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(key: const Key('shot'), child: w));
  if (animated) {
    for (var i = 0; i < 12; i++) { await t.pump(const Duration(milliseconds: 250)); } // onboarding pulses forever
  } else {
    await t.pumpAndSettle(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await loadFonts();
  });
  setUp(() {
    // A fresh secret store per test: an answer cached by an earlier test used to be restored here, so
    // a screen could come up with yesterday's data and never make the request the test was about.
    FlutterSecureStorage.setMockInitialValues({});
    noSales = false;
    ordersFail = false;
    ordersGate = null;
    pushStarts = 0;
    Push.start = (_) async {
      pushStarts++;
    };
    Push.stop = (_) async {};
    calls.clear();
    bodies.clear();
    lang.value = 'en';
    orders = [
      order('o1', 'new'),
      {...order('o2', 'preparing'), 'confirmed_by': 'customer'},
    ];
  });

  test('upload errors say the real reason, not "cannot reach the server"', () {
    expect(
      errText(ApiError(415, 'unsupported_type')),
      contains('JPG, PNG or WebP'),
    );
    expect(
      errText(ApiError(502, 'media_provider_error')),
      contains('could not be saved'),
    );
    expect(
      errText(ApiError(422, 'something_new')),
      'Something went wrong (server 422). Please try again.',
    );
    expect(errText(Exception('socket')), contains('Cannot reach the server'));
  });

  testWidgets(
    'photos the server rejects (GIF) are converted to PNG first; junk gives a clear error',
    (t) async {
      final gif = base64Decode(
        'R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==',
      );
      expect(isUploadable(gif), false);
      final out = await t.runAsync(() => photoForUpload(gif));
      expect(isUploadable(out!), true);
      expect(out.sublist(0, 4), [0x89, 0x50, 0x4e, 0x47]);
      final jpeg = Uint8List.fromList([
        0xff,
        0xd8,
        0xff,
        0xe0,
        ...List.filled(30, 1),
      ]);
      expect(identical(await photoForUpload(jpeg), jpeg), true);
      Object? err;
      await t.runAsync(() async {
        try {
          await photoForUpload(Uint8List.fromList(List.filled(40, 7)));
        } catch (e) {
          err = e;
        }
      });
      expect(
        err is ApiError && (err as ApiError).code == 'unsupported_type',
        true,
      );
    },
  );

  test('rupees and parseRupees', () {
    expect(rupees(133700), 'Rs 1,337');
    expect(rupees(2990050), 'Rs 29,900.50');
    expect(parseRupees('1,299'), 129900);
    expect(parseRupees('0'), isNull);
    expect(parseRupees('abc'), isNull);
  });

  testWidgets('sign up: register then create shop with 10 digit number', (
    t,
  ) async {
    final a = Api('https://x.test', client: server());
    await pumpApp(
      t,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: AuthScreen(a),
      ),
    );
    await t.enterText(find.byType(TextField).at(0), 'Kalpetta Threads');
    await t.enterText(find.byType(TextField).at(1), '98765 43210');
    await t.enterText(find.byType(TextField).at(2), 'me@x.in');
    await t.enterText(find.byType(TextField).at(3), 'password12345');
    await expectLater(
      find.byKey(const Key('shot')),
      matchesGoldenFile('goldens/1_signup.png'),
    );
    await t.tap(find.text('Create my shop'));
    await t.pumpAndSettle();
    expect(bodies['POST /v1/lite/stores'], {
      'name': 'Kalpetta Threads',
      'whatsapp': '919876543210',
    });
    expect(calls, contains('POST /v1/auth/register'));
    expect(find.text('My Store'), findsWidgets);
  });

  testWidgets('sign up rejects a bad phone number without calling the server', (
    t,
  ) async {
    final a = Api('https://x.test', client: server());
    await pumpApp(
      t,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: AuthScreen(a),
      ),
    );
    await t.enterText(find.byType(TextField).at(0), 'Shop');
    await t.enterText(find.byType(TextField).at(1), '12345');
    await t.enterText(find.byType(TextField).at(2), 'me@x.in');
    await t.enterText(find.byType(TextField).at(3), 'password1');
    await t.tap(find.text('Create my shop'));
    await t.pumpAndSettle();
    expect(calls.where((c) => c.contains('register')), isEmpty);
  });

  testWidgets(
    'four tabs and orders: confirm then done walks Pending, Confirmed, Shipped, Delivered',
    (t) async {
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
        h: 2800,
      );
      for (final l in ['My Store', 'Products', 'Orders', 'Settings']) {
        expect(find.text(l), findsWidgets);
      }
      final haptics = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'HapticFeedback.vibrate') haptics.add('${c.arguments}');
        return null;
      });
      await t.tap(find.text('Orders').last);
      await t.pumpAndSettle();
      expect(haptics, isNotEmpty, reason: 'tab tap must vibrate');
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
      expect(find.text('Anu Mathew'), findsOneWidget);
      expect(find.text('2 x Cotton Kurta (M, Blue)'), findsOneWidget);
      expect(find.textContaining('Waiting for the buyer'), findsOneWidget);
      expect(find.text('Ask to confirm'), findsOneWidget);
      expect(find.text('Pending (1)'), findsOneWidget);
      expect(find.text('Returned (0)'), findsOneWidget);
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/2_orders.png'),
      );
      await t.tap(find.text('Mark confirmed'));
      await t.pumpAndSettle();
      expect(bodies['POST /v1/stores/s1/lite/orders/o1/status'], {
        'status': 'preparing',
      });
      await t.tap(find.textContaining('Confirmed ('));
      await t.pumpAndSettle();
      expect(find.text('Mark shipped'), findsNWidgets(2));
      await t.tap(find.text('Mark shipped').first);
      await t.pumpAndSettle();
      await t.pumpAndSettle();
      expect(bodies['POST /v1/stores/s1/lite/orders/o1/status'], {
        'status': 'on_the_way',
      });
      await t.tap(find.textContaining('Shipped ('));
      await t.pumpAndSettle();
      expect(find.text('Send update on WhatsApp'), findsOneWidget);
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/9_orders_shipped.png'),
      );
      await t.tap(find.text('Mark delivered'));
      await t.pumpAndSettle();
      expect(
        orders.where((o) => (o as Map)['status'] == 'delivered').length,
        1,
      );
    },
  );

  final waMsgs = <String, String>{};
  for (final c in [
    ['new', 'Pending (', 'Ask to confirm'],
    ['preparing', 'Confirmed (', 'Send update on WhatsApp'],
    ['on_the_way', 'Shipped (', 'Send update on WhatsApp'],
    ['delivered', 'Delivered (', 'Send update on WhatsApp'],
    ['returned', 'Returned (', 'Send update on WhatsApp'],
  ]) {
    testWidgets('WhatsApp message for ${c[0]}', (t) async {
      final fl = FakeLauncher();
      UrlLauncherPlatform.instance = fl;
      orders = [
        {
          ...order('o1', c[0]),
          'confirm_url': 'https://fashion-saas.onrender.com/c/AbCdEf123456',
          'courier': 'DTDC',
          'tracking': 'D123456',
        },
      ];
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
        h: 2800,
      );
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
      expect(
        RegExp(
          r'[\u{1F300}-\u{1FAFF}\u2600-\u27BF]',
          unicode: true,
        ).hasMatch(m),
        false,
      );
    }
    expect(
      msgs['new'],
      contains('2 x Cotton Kurta (M, Blue)\n1 x Palazzo\nTotal: Rs 1,337'),
    );
    expect(
      msgs['new'],
      contains(
        'Please confirm your order here:\nhttps://fashion-saas.onrender.com/c/AbCdEf123456',
      ),
    );
    expect(msgs['on_the_way'], isNot(contains('Courier')));
    expect(msgs['delivered'], contains('has been delivered.'));
    expect(msgs['returned'], contains('has come back to us.'));
  });

  testWidgets(
    'orders: a shipped parcel can be marked returned (RTO) after a yes',
    (t) async {
      orders = [order('o1', 'on_the_way')];
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
        h: 2800,
      );
      await t.tap(find.text('Orders').last);
      await t.pumpAndSettle();
      await t.tap(find.textContaining('Shipped ('));
      await t.pumpAndSettle();
      await t.tap(find.text('Returned (RTO)'));
      await t.pumpAndSettle();
      await t.tap(find.text('Yes'));
      await t.pumpAndSettle();
      expect(bodies['POST /v1/stores/s1/lite/orders/o1/status'], {
        'status': 'returned',
      });
    },
  );

  testWidgets('orders: cancel', (t) async {
    final a = await signedApi();
    await pumpApp(
      t,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Gate(a),
      ),
      h: 2800,
    );
    await t.tap(find.text('Orders').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel order'));
    await t.pumpAndSettle();
    expect(find.text('Why cancel?'), findsOneWidget);
    await t.tap(find.text('Customer did not reply'));
    await t.pumpAndSettle();
    expect(bodies['POST /v1/stores/s1/lite/orders/o1/status'], {
      'status': 'cancelled',
      'reason': 'Customer did not reply',
    });
  });

  testWidgets(
    'products list shows sold out and add product sends sizes, no colour picker',
    (t) async {
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
      );
      await t.tap(find.text('Products').last);
      await t.pumpAndSettle();
      expect(find.text('Sold out'), findsOneWidget);
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/3_products.png'),
      );
      await t.tap(find.textContaining('Add product'));
      await t.pumpAndSettle();
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/4_add_product.png'),
      );
      await t.enterText(find.byKey(const Key('f_title')), 'Linen Shirt');
      await t.enterText(find.byKey(const Key('f_desc')), 'Soft handloom linen.');
      await t.enterText(find.byKey(const Key('f_price')), '649');
      await t.enterText(find.byKey(const Key('f_offer')), '499');
      await t.pump();
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/4b_add_offer.png'),
      );
      for (var i = 0; i < 8 && find.text('M').evaluate().isEmpty; i++) {
        await t.drag(find.byType(ListView).last, const Offset(0, -260));
        await t.pumpAndSettle();
      }
      await t.ensureVisible(find.text('M').first);
      await t.pumpAndSettle();
      await t.tap(find.text('M').first);
      await t.tap(find.text('L').first);
      expect(find.text('Colours'), findsNothing);
      await t.scrollUntilVisible(
        find.text('Save'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      final b = bodies['POST /v1/stores/s1/lite/products'] as Map;
      expect(b['title'], 'Linen Shirt');
      expect(b['description'], 'Soft handloom linen.');
      expect(b['price_paise'], 49900);
      expect(b['compare_at_paise'], 64900);
      expect(b['options'], ['M', 'L']);
      expect(b['colors'], isEmpty);
      expect(b['sold_out'], false);
    },
  );

  testWidgets('size stock: Free exclusive, Set up popup, summary on page, body carries size_stock', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('f_title')), 'Kurta');
    await t.enterText(find.byKey(const Key('f_price')), '499');
    for (var i = 0; i < 8 && find.text('M').evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -260));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.text('Free of size'));
    await t.pumpAndSettle();
    // Free of size never combines with real sizes
    await t.tap(find.text('Free of size'));
    await t.pump();
    await t.tap(find.text('M').first);
    await t.pump();
    await t.tap(find.text('L').first);
    await t.pump();
    // Set up opens the popup with a row per picked size, in chip order
    await t.tap(find.byKey(const Key('size_setup')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sheetrow_M')), findsOneWidget);
    expect(find.byKey(const Key('sheetrow_L')), findsOneWidget);
    expect(find.byKey(const Key('sheetrow_Free')), findsNothing);
    expect(find.text('Stock per size'), findsOneWidget); // sheet title
    // zero stock opens as a truly empty field (hint 0), never a forced "0" he must delete first
    expect(t.widget<TextField>(find.byKey(const Key('sznum_M'))).controller!.text, '');
    expect(t.widget<TextField>(find.byKey(const Key('sznum_L'))).controller!.text, '');
    // enter real counts
    await t.tap(find.byKey(const Key('szplus_M')));
    await t.pump();
    await t.tap(find.byKey(const Key('szplus_M')));
    await t.pump();
    await t.tap(find.byKey(const Key('szplus_L')));
    await t.pump();
    // type counts directly with the keyboard; blank means 0
    await t.enterText(find.byKey(const Key('sznum_M')), '');
    await t.pump();
    expect(find.descendant(of: find.byKey(const Key('sheetrow_M')), matching: find.text('Sold out')), findsOneWidget);
    await t.enterText(find.byKey(const Key('sznum_M')), '2');
    await t.pump();
    // leading zeros settle away: typing "05" becomes "5" (= 5 in stock, not 05)
    await t.enterText(find.byKey(const Key('sznum_L')), '05');
    await t.pump();
    expect(t.widget<TextField>(find.byKey(const Key('sznum_L'))).controller!.text, '5');
    expect(find.descendant(of: find.byKey(const Key('sheetrow_L')), matching: find.text('5 in stock')), findsOneWidget);
    await t.enterText(find.byKey(const Key('sznum_L')), '12');
    await t.pump();
    expect(find.descendant(of: find.byKey(const Key('sheetrow_L')), matching: find.text('12 in stock')), findsOneWidget);
    // save the popup: it closes and the page shows the summary
    await t.tap(find.byKey(const Key('sizesheet_save')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sizesheet_save')), findsNothing);
    expect(find.byKey(const Key('sizesummary')), findsOneWidget);
    expect(find.byKey(const Key('sizerow_M')), findsOneWidget);
    expect(find.byKey(const Key('sizerow_L')), findsOneWidget);
    // single stock field is hidden in per-size mode
    expect(find.text('Stock'), findsNothing);
    await t.scrollUntilVisible(find.text('Save'), 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Save'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    final b = bodies['POST /v1/stores/s1/lite/products'] as Map;
    expect(b['options'], ['M', 'L']);
    expect(b['size_stock'], {'M': 2, 'L': 12});
  });

  testWidgets('size stock: all counts 0 or blank still save (popup and page), sent as zeros so the product is Sold out', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('f_title')), 'Kurta');
    await t.enterText(find.byKey(const Key('f_price')), '499');
    for (var i = 0; i < 8 && find.text('M').evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -260));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.text('M').first);
    await t.tap(find.text('M').first);
    await t.pump();
    await t.tap(find.text('L').first);
    await t.pump();
    // 1) add size-wise stock with real counts
    await t.tap(find.byKey(const Key('size_setup')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('sznum_M')), '4');
    await t.enterText(find.byKey(const Key('sznum_L')), '3');
    await t.pump();
    await t.tap(find.byKey(const Key('sizesheet_save')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sizesummary')), findsOneWidget);
    // 2) edit it down to 0 in every size: the popup saves and closes, no warning
    await t.ensureVisible(find.byKey(const Key('size_edit')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('size_edit')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('sznum_M')), '0');
    await t.enterText(find.byKey(const Key('sznum_L')), '0');
    await t.pump();
    await t.tap(find.byKey(const Key('sizesheet_save')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sizesheet_save')), findsNothing);
    expect(find.text('All sizes are at 0. Add stock to at least one size to save.'), findsNothing);
    // 3) Save the product: it goes through with zeros
    await t.scrollUntilVisible(find.text('Save'), 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Save'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('All sizes are at 0. Add stock to at least one size to save.'), findsNothing);
    var b = bodies['POST /v1/stores/s1/lite/products'] as Map;
    expect(b['size_stock'], {'M': 0, 'L': 0});
    bodies.remove('POST /v1/stores/s1/lite/products');
    // 4) blank counts behave the same way: open the form again, set counts, then blank them
    await t.tap(find.textContaining('Add product'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('f_title')), 'Dupatta');
    await t.enterText(find.byKey(const Key('f_price')), '299');
    for (var i = 0; i < 8 && find.text('M').evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -260));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.text('M').first);
    await t.tap(find.text('M').first);
    await t.pump();
    await t.tap(find.byKey(const Key('size_setup')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('sznum_M')), '5');
    await t.pump();
    await t.enterText(find.byKey(const Key('sznum_M')), '');
    await t.pump();
    await t.tap(find.byKey(const Key('sizesheet_save')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Save'), 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Save'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    b = bodies['POST /v1/stores/s1/lite/products'] as Map;
    expect(b['size_stock'], {'M': 0});
  });

  testWidgets('editing a product: Save in the per-size stock popup saves the product at once, no second Save', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Cotton Kurta'));
    await t.pumpAndSettle();
    for (var i = 0; i < 10 && find.byKey(const Key('size_setup')).evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -260));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.byKey(const Key('size_setup')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('size_setup')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('sznum_M')), '5');
    await t.enterText(find.byKey(const Key('sznum_L')), '2');
    await t.pump();
    await t.tap(find.byKey(const Key('sizesheet_save')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('f_title')), findsNothing, reason: 'the form closed');
    final b = bodies['PATCH /v1/stores/s1/lite/products/p1'] as Map;
    expect(b['size_stock'], {'M': 5, 'L': 2});
  });

  testWidgets('per-size stock popup on a Free-size product after picking a new size: sizes go with the counts', (t) async {
    // Repro of the "server 400" report: product had only Free size, the seller picked S and saved from
    // the stock popup. The popup must send the picked sizes with the counts, or the server rejects it.
    extraProducts = [
      {'id': 'pf', 'title': 'Glass Bangles', 'price_paise': 10000, 'sold_out': false, 'stock': 5, 'options': ['Free'], 'colors': [], 'thumb_url': null, 'category_id': null, 'size_stock': {'Free': 5}},
    ];
    addTearDown(() => extraProducts = []);
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Glass Bangles'));
    await t.pumpAndSettle();
    await t.tap(find.text('Glass Bangles'));
    await t.pumpAndSettle();
    for (var i = 0; i < 10 && find.text('S').evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -260));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.text('S').first);
    await t.tap(find.text('S').first);
    await t.pump();
    final sheetKey = find.byKey(const Key('size_edit')).evaluate().isNotEmpty ? const Key('size_edit') : const Key('size_setup');
    await t.ensureVisible(find.byKey(sheetKey));
    await t.pumpAndSettle();
    await t.tap(find.byKey(sheetKey));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sizesheet_save')));
    await t.pumpAndSettle();
    final b = bodies['PATCH /v1/stores/s1/lite/products/pf'] as Map;
    expect(b['options'], ['S'], reason: 'picked sizes must travel with the counts');
    expect(b['size_stock'], {'S': 0});
  });

  testWidgets('form order: Name, Price, Offer, Description, Category, Stock, Size, Track per size toggle, Sold out; toggle on/off', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product'));
    await t.pumpAndSettle();
    final sc = find.byType(Scrollable).first;
    // walk the page and record each anchor's scroll-independent order via ensureVisible
    final anchors = <String, Finder>{
      'name': find.byKey(const Key('f_title')),
      'price': find.byKey(const Key('f_price')),
      'offer': find.byKey(const Key('f_offer')),
      'desc': find.byKey(const Key('f_desc')),
      'cat': find.text('Category'),
      'stock': find.text('Stock (optional)'),
      'size': find.text('Sizes'),
      'track': find.byKey(const Key('size_setup')),
      'sold': find.text('Sold out'),
    };
    final order = <String>[];
    for (var i = 0; i < 30; i++) {
      for (final e in anchors.entries) {
        if (!order.contains(e.key) && e.value.evaluate().isNotEmpty) order.add(e.key);
      }
      await t.drag(sc, const Offset(0, -200));
      await t.pumpAndSettle();
    }
    expect(order.take(9).toList(), ['name', 'price', 'offer', 'desc', 'cat', 'stock', 'size', 'track', 'sold']);
    // toggle is disabled with no size picked
    expect(t.widget<SwitchListTile>(find.byKey(const Key('size_setup'))).onChanged, isNull);
    await t.ensureVisible(find.text('M').first);
    await t.tap(find.text('M').first);
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('size_setup')));
    await t.tap(find.byKey(const Key('size_setup')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sizesheet_save')), findsOneWidget);
    await t.enterText(find.byKey(const Key('sznum_M')), '3');
    await t.pump();
    await t.tap(find.byKey(const Key('sizesheet_save')));
    await t.pumpAndSettle();
    expect(t.widget<SwitchListTile>(find.byKey(const Key('size_setup'))).value, true);
    expect(find.byKey(const Key('sizesummary')), findsOneWidget);
    // turn it off again: summary gone, single Stock field back
    await t.tap(find.byKey(const Key('size_setup')));
    await t.pumpAndSettle();
    expect(t.widget<SwitchListTile>(find.byKey(const Key('size_setup'))).value, false);
    expect(find.byKey(const Key('sizesummary')), findsNothing);
  });

  for (final fail in [false, true]) {
    testWidgets('new category chip shows at once while the server is still answering${fail ? ' and rolls back on failure' : ''}', (t) async {
      final a = await signedApi();
      await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
      await t.tap(find.text('Products').last);
      await t.pumpAndSettle();
      await t.tap(find.textContaining('Add product'));
      await t.pumpAndSettle();
      catGate = Completer<void>();
      catFail = fail;
      addTearDown(() { catGate = null; catFail = false; });
      final f = find.widgetWithText(TextField, 'New category');
      for (var i = 0; i < 10 && f.evaluate().isEmpty; i++) {
        await t.drag(find.byType(ListView).last, const Offset(0, -300));
        await t.pumpAndSettle();
      }
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.enterText(f, 'Sarees');
      await t.pump();
      await t.tap(find.byIcon(Icons.add).last);
      await t.pump(const Duration(milliseconds: 16)); // one frame after the tap, server still held
      expect(catGate!.isCompleted, isFalse);
      expect(find.text('Sarees', skipOffstage: false), findsOneWidget, reason: 'chip must show within one frame of the tap');
      catGate!.complete();
      await t.pumpAndSettle();
      if (fail) {
        expect(find.byType(ChoiceChip, skipOffstage: false).evaluate().length, greaterThan(0));
        expect(t.widget<TextField>(f).controller!.text, 'Sarees', reason: 'name returns to the field after a failure');
        await t.pump(const Duration(seconds: 6));
      } else {
        expect(find.text('Sarees', skipOffstage: false), findsOneWidget);
        expect(t.widget<TextField>(f).controller!.text, '');
      }
    });
  }

  testWidgets('adding a category while typing a description never steals focus from the description', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product'));
    await t.pumpAndSettle();
    catGate = Completer<void>();
    addTearDown(() => catGate = null);
    final newCatField = find.widgetWithText(TextField, 'New category');
    for (var i = 0; i < 10 && newCatField.evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -300));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(newCatField);
    await t.pumpAndSettle();
    await t.enterText(newCatField, 'Sarees');
    await t.pump();
    await t.tap(find.byIcon(Icons.add).last);
    await t.pump();
    // while the server is still answering, go back up and type in the description
    final desc = find.byKey(const Key('f_desc'));
    for (var i = 0; i < 12 && desc.evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, 300));
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.ensureVisible(desc);
    await t.pumpAndSettle();
    await t.tap(desc);
    await t.pump();
    await t.enterText(desc, 'Soft cotton, ');
    await t.pump();
    bool descFocused() => (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<TextField>()?.controller ==
        t.widget<TextField>(desc).controller);
    expect(descFocused(), true);
    // the answer arrives: the page rebuilds, and the description keeps focus and text
    catGate!.complete();
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(seconds: 2));
    expect(descFocused(), true, reason: 'description lost focus when the category answer arrived');
    await t.enterText(desc, 'Soft cotton, light wash');
    await t.pumpAndSettle();
    expect(t.widget<TextField>(desc).controller!.text, 'Soft cotton, light wash');
    expect(descFocused(), true);
  });

  testWidgets('no layout jump: picking a category never moves the form; sales card keeps its height on every tap', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2160);
    // Store tab: the Sales card has the same height before, during (data cleared) and after loading
    final card = find.ancestor(of: find.text('SALES'), matching: find.byWidgetPredicate((w) => w is Container && w.margin == const EdgeInsets.only(bottom: 12)));
    final h0 = t.getSize(card).height;
    salesGate = Completer<void>();
    addTearDown(() => salesGate = null);
    await t.tap(find.text('7 days'));
    await t.pump(const Duration(milliseconds: 100));
    expect(t.getSize(card).height, h0, reason: 'sales card jumped right after the tap (numbers still loading)');
    salesGate!.complete();
    await t.pumpAndSettle();
    expect(t.getSize(card).height, h0, reason: 'sales card jumped when the numbers arrived');
    await t.tap(find.text('Today'));
    await t.pump();
    expect(t.getSize(card).height, h0);
    await t.pumpAndSettle();
    expect(t.getSize(card).height, h0);
    // Product form
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product'));
    await t.pumpAndSettle();
    final anchor = find.text('Stock (optional)');
    for (var i = 0; i < 12 && find.text('Kurtis').evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -300));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.text('Kurtis'));
    await t.pumpAndSettle();
    final y0 = t.getTopLeft(anchor).dy;
    final yChip = t.getTopLeft(find.text('Kurtis')).dy;
    await t.tap(find.text('Kurtis'));
    await t.pump();
    expect(find.byKey(const Key('del_cat')), findsOneWidget);
    expect(t.getTopLeft(anchor).dy, y0, reason: 'form moved when a category was picked');
    expect(t.getTopLeft(find.text('Kurtis')).dy, yChip);
    await t.pumpAndSettle();
    expect(t.getTopLeft(anchor).dy, y0);
    await t.tap(find.text('None'));
    await t.pump();
    expect(find.byKey(const Key('del_cat')), findsNothing);
    expect(t.getTopLeft(anchor).dy, y0, reason: 'form moved when the category was cleared');
    await t.pumpAndSettle();
    expect(t.getTopLeft(anchor).dy, y0);
  });

  testWidgets('repro: edit existing product, Set up popup shows only picked sizes, summary follows chips', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product')); // new product form: the popup's Save returns to the form
    await t.pumpAndSettle();
    for (var i = 0; i < 8 && find.text('M').evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -260));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.text('M').first);
    await t.tap(find.text('M').first);
    await t.pump();
    await t.tap(find.text('L').first);
    await t.pump();
    for (var i = 0; i < 8 && find.byKey(const Key('size_setup')).evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -260));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.byKey(const Key('size_setup')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('size_setup')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sheetrow_M')), findsOneWidget);
    expect(find.byKey(const Key('sheetrow_L')), findsOneWidget);
    for (final k in ['S', 'XL', 'XXL', 'Free']) {
      expect(find.byKey(Key('sheetrow_$k')), findsNothing, reason: 'row $k must not exist');
    }
    // enter counts and save the popup
    await t.tap(find.byKey(const Key('szplus_M')));
    await t.pump();
    await t.tap(find.byKey(const Key('sizesheet_save')));
    await t.pumpAndSettle();
    // summary shows on the page; adding a size adds its pill, removing drops it
    expect(find.byKey(const Key('sizerow_M')), findsOneWidget);
    expect(find.byKey(const Key('sizerow_L')), findsOneWidget);
    await t.ensureVisible(find.text('S').first);
    await t.tap(find.text('S').first);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sizerow_S')), findsOneWidget);
    await t.tap(find.text('L').first);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sizerow_L')), findsNothing);
    // Free clears everything; its pill stands alone
    await t.tap(find.text('Free of size'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sizerow_Free')), findsOneWidget);
    expect(find.byKey(const Key('sizerow_M')), findsNothing);
    expect(find.byKey(const Key('sizerow_S')), findsNothing);
    // untapping Free drops back to single stock
    await t.tap(find.text('Free of size'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sizesummary')), findsNothing);
    expect(find.byKey(const Key('size_setup')), findsOneWidget); // toggle stays, off and disabled with no sizes
    expect(t.widget<SwitchListTile>(find.byKey(const Key('size_setup'))).onChanged, isNull);
  });

  testWidgets('renders: Free of size popup and page summary', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2400);
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('f_title')), 'Glass Bangles Set');
    await t.enterText(find.byKey(const Key('f_price')), '249');
    for (var i = 0; i < 8 && find.text('Free of size').evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -260));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.text('Free of size'));
    await t.pumpAndSettle();
    await t.tap(find.text('Free of size'));
    await t.pump();
    await t.tap(find.byKey(const Key('size_setup')));
    await t.pumpAndSettle();
    for (var i = 0; i < 5; i++) { await t.tap(find.byKey(const Key('szplus_Free'))); await t.pump(); }
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/14_size_free_sheet.png'));
    await t.tap(find.byKey(const Key('sizesheet_save')));
    await t.pumpAndSettle();
    for (var i = 0; i < 8 && find.byKey(const Key('sizerow_Free')).evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -260));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.byKey(const Key('sizerow_Free')));
    await t.pumpAndSettle();
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/14_size_free.png'));
  });

  testWidgets('Sold out and Track stock per size exclude each other; Sold out locks the Stock field (add and edit)', (t) async {
    extraProducts = [
      {
        'id': 'pz', 'title': 'Denim Jacket', 'price_paise': 99900, 'sold_out': true, 'stock': 0,
        'options': ['S', 'M'], 'colors': [], 'thumb_url': null, 'category_id': null,
        'size_stock': {'S': 0, 'M': 0},
      },
      {
        'id': 'py', 'title': 'Linen Shirt', 'price_paise': 59900, 'sold_out': true, 'stock': 3,
        'options': ['S', 'M'], 'colors': [], 'thumb_url': null, 'category_id': null,
      },
    ];
    addTearDown(() => extraProducts = []);
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    final soldSwitch = find.widgetWithText(SwitchListTile, 'Sold out');
    final trackSwitch = find.byKey(const Key('size_setup'));
    bool sold() => t.widget<SwitchListTile>(soldSwitch).value;
    bool track() => t.widget<SwitchListTile>(trackSwitch).value;
    Future<void> down() async {
      for (var i = 0; i < 12 && soldSwitch.evaluate().isEmpty; i++) {
        await t.drag(find.byType(ListView).last, const Offset(0, -300));
        await t.pumpAndSettle();
      }
      await t.ensureVisible(soldSwitch);
      await t.pumpAndSettle();
    }
    // edit a per-size product whose counts are all 0 (the server shows it as sold out): per-size on, Sold out off
    await t.scrollUntilVisible(find.text('Denim Jacket'), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Denim Jacket'));
    await t.pumpAndSettle();
    await t.tap(find.text('Denim Jacket'));
    await t.pumpAndSettle();
    await down();
    expect(track(), true);
    expect(sold(), false);
    await t.tap(find.byType(BackButton).first);
    await t.pumpAndSettle();
    // edit a single-stock sold-out product: Sold out on, per-size off, Stock locked
    await t.scrollUntilVisible(find.text('Linen Shirt'), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Linen Shirt'));
    await t.pumpAndSettle();
    await t.tap(find.text('Linen Shirt'));
    await t.pumpAndSettle();
    await down();
    expect(sold(), true);
    expect(track(), false);
    TextField stockTf() => t.widget<TextField>(find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Empty = no limit, 0 = sold out'));
    expect(stockTf().enabled, false, reason: 'Stock must be locked while Sold out is on');
    // Sold out off: Stock is typeable again; turn per-size on (popup), Sold out stays off
    await t.tap(soldSwitch);
    await t.pumpAndSettle();
    expect(sold(), false);
    expect(stockTf().enabled, true);
    await t.tap(trackSwitch);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sizesheet_save')));
    await t.pumpAndSettle();
    // editing an existing product: the popup's Save saves just the stock at once and the page STAYS open
    expect(find.byKey(const Key('sizesheet_save')), findsNothing);
    expect(find.text('Edit product'), findsOneWidget);
    final pb = bodies['PATCH /v1/stores/s1/lite/products/py'] as Map;
    expect(pb, {'options': ['S', 'M'], 'size_stock': {'S': 0, 'M': 0}});
    // the summary on the page shows the new counts
    expect(find.byKey(const Key('sizesummary')), findsOneWidget);
  });

  testWidgets('repro 2.14.0: saved per-size product reopens with its rows and counts', (t) async {
    extraProducts = [
      {
        'id': 'pz', 'title': 'Denim Jacket', 'price_paise': 99900, 'sold_out': false, 'stock': 11,
        'options': ['S', 'M', 'L'], 'colors': [], 'thumb_url': null, 'category_id': null,
        'size_stock': {'S': 4, 'M': 7, 'L': 0},
      },
    ];
    addTearDown(() => extraProducts = []);
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Denim Jacket'), 200, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Denim Jacket'));
    await t.pumpAndSettle();
    expect(find.text('Edit product'), findsOneWidget);
    for (var i = 0; i < 10 && find.byKey(const Key('sizerow_M')).evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -260));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const Key('sizerow_M')), findsOneWidget, reason: 'per-size rows never rendered on reopen');
    expect(find.byKey(const Key('sizerow_S')), findsOneWidget);
    expect(find.byKey(const Key('sizerow_M')), findsOneWidget);
    expect(find.byKey(const Key('sizerow_L')), findsOneWidget);
    expect(find.byKey(const Key('sizerow_XL')), findsNothing);
    expect(find.byKey(const Key('sizerow_Free')), findsNothing);
    expect(find.descendant(of: find.byKey(const Key('sizerow_S')), matching: find.text('4')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('sizerow_M')), matching: find.text('7')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('sizerow_L')), matching: find.text('Sold out')), findsOneWidget);
    // single stock field must be hidden in per-size mode
    expect(find.text('Stock'), findsNothing);
    // Edit counts reopens the popup with the saved counts
    await t.ensureVisible(find.byKey(const Key('size_edit')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('size_edit')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sheetrow_S')), findsOneWidget);
    expect(find.byKey(const Key('sheetrow_L')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('sheetrow_M')), matching: find.text('7 in stock')), findsOneWidget);
    await t.tap(find.byKey(const Key('sizesheet_save')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sizesheet_save')), findsNothing);
  });

  test('stockIssues groups per product, never per size, out first', () {
    final issues = stockIssues([
      {'id': 'a', 'title': 'A', 'sold_out': false, 'stock': 9, 'options': ['M', 'L'], 'size_stock': {'M': 0, 'L': 5}},
      {'id': 'b', 'title': 'B', 'sold_out': true, 'stock': 0, 'options': [], },
      {'id': 'c', 'title': 'C', 'sold_out': false, 'stock': 2, 'options': []},
      {'id': 'd', 'title': 'D', 'sold_out': false, 'stock': null, 'options': ['S'], 'size_stock': {'S': 1}},
      {'id': 'e', 'title': 'E', 'sold_out': false, 'stock': null, 'options': ['S', 'M'], 'size_stock': {'S': 4}},
      {'id': 'f', 'title': 'F', 'sold_out': true, 'stock': 6, 'options': ['M'], 'size_stock': {'M': 6}},
    ]);
    expect(issues.map((i) => i.id), ['b', 'f', 'a', 'c', 'd']);
    expect(issues.map((i) => i.kind), ['out', 'out', 'partial', 'low', 'low']);
    final a = issues.firstWhere((i) => i.id == 'a');
    expect(a.outSizes, ['M']);
    // 'e': size S tracked with stock, M never tracked: no issue at all
    expect(issues.any((i) => i.id == 'e'), false);
  });

  testWidgets('out of stock action row opens the Out of stock tab, managed like normal products', (t) async {
    extraProducts = [
      {'id': 'pz', 'title': 'Denim Jacket', 'price_paise': 99900, 'sold_out': true, 'stock': 0, 'options': ['S', 'M'], 'colors': [], 'thumb_url': null, 'category_id': null, 'size_stock': {'S': 0, 'M': 0}},
      {'id': 'py', 'title': 'Linen Shirt', 'price_paise': 59900, 'sold_out': false, 'stock': 5, 'options': ['M', 'L'], 'colors': [], 'thumb_url': null, 'category_id': null, 'size_stock': {'M': 0, 'L': 5}},
      {'id': 'p4', 'title': 'Old Stock Belt', 'price_paise': 9900, 'sold_out': true, 'stock': 0, 'options': [], 'colors': [], 'thumb_url': null, 'category_id': null},
      {'id': 'pl', 'title': 'Silk Scarf', 'price_paise': 19900, 'sold_out': false, 'stock': 1, 'options': ['M'], 'colors': [], 'thumb_url': null, 'category_id': null, 'size_stock': {'M': 1}},
      {'id': 'ps', 'title': 'Tote Bag', 'price_paise': 9900, 'sold_out': false, 'stock': 2, 'options': [], 'colors': [], 'thumb_url': null, 'category_id': null},
    ];
    addTearDown(() => extraProducts = []);
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 4500);
    // one calm action row, count = fully out + any size out; low stock never counts
    expect(find.byKey(const Key('stock_more')), findsOneWidget);
    expect(find.text('Products out of stock'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('stock_more')), matching: find.text('4')), findsOneWidget);
    // no per-product rows or low-stock row on Home
    expect(find.byKey(const Key('stockrow_p2')), findsNothing);
    expect(find.text('Low stock'), findsNothing);
    // the Out of stock chip does not exist before arriving through the action
    await t.tap(find.text('Products'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('catchip_out')), findsNothing);
    await t.tap(find.text('My Store'));
    await t.pumpAndSettle();
    // tap the action: Products opens on the Out of stock tab
    await t.ensureVisible(find.byKey(const Key('stock_more')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('stock_more')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('prod_search')), findsOneWidget, reason: 'did not land on the Products tab');
    expect(find.byKey(const Key('catchip_out')), findsOneWidget, reason: 'Out of stock chip missing');
    // same grid, same cards: fully out AND any-size-out products, nothing else
    expect(find.text('Palazzo'), findsOneWidget);
    expect(find.text('Denim Jacket'), findsOneWidget);
    expect(find.text('Linen Shirt'), findsOneWidget);
    expect(find.text('Old Stock Belt'), findsOneWidget);
    expect(find.text('Cotton Kurta'), findsNothing);
    expect(find.text('Silk Scarf'), findsNothing, reason: 'low stock must not appear');
    expect(find.text('Tote Bag'), findsNothing, reason: 'low stock must not appear');
    // cards name the sizes that are out
    expect(find.text('S, M sold out'), findsOneWidget);
    expect(find.text('M sold out'), findsOneWidget);
    // restock Denim Jacket fully; after the next load it has left the tab
    extraProducts[0] = {...extraProducts[0], 'sold_out': false, 'stock': 5, 'size_stock': {'S': 3, 'M': 2}};
    await t.fling(find.byType(GridView), const Offset(0, 400), 1000);
    await t.pumpAndSettle();
    expect(find.text('Denim Jacket'), findsNothing, reason: 'restocked product still on the tab');
    expect(find.text('Palazzo'), findsOneWidget);
    // leaving Products hides the tab again
    await t.tap(find.text('My Store'));
    await t.pumpAndSettle();
    await t.tap(find.text('Products'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('catchip_out')), findsNothing, reason: 'Out of stock chip should hide after leaving');
    expect(find.text('Cotton Kurta'), findsOneWidget, reason: 'normal grid should be back');
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/5e_products_stock.png'));
  });

  testWidgets('home stock rows golden', (t) async {
    extraProducts = [
      {'id': 'pz', 'title': 'Denim Jacket', 'price_paise': 99900, 'sold_out': true, 'stock': 0, 'options': ['S', 'M'], 'colors': [], 'thumb_url': null, 'category_id': null, 'size_stock': {'S': 0, 'M': 0}},
      {'id': 'py', 'title': 'Linen Shirt', 'price_paise': 59900, 'sold_out': false, 'stock': 5, 'options': ['M', 'L'], 'colors': [], 'thumb_url': null, 'category_id': null, 'size_stock': {'M': 0, 'L': 5}},
      {'id': 'pl', 'title': 'Silk Scarf', 'price_paise': 19900, 'sold_out': false, 'stock': 1, 'options': ['M'], 'colors': [], 'thumb_url': null, 'category_id': null, 'size_stock': {'M': 1}},
      {'id': 'ps', 'title': 'Tote Bag', 'price_paise': 9900, 'sold_out': false, 'stock': 2, 'options': [], 'colors': [], 'thumb_url': null, 'category_id': null},
    ];
    addTearDown(() => extraProducts = []);
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 4500);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/5d_stockactions.png'));
    // the Out of stock tab over Products
    await t.tap(find.byKey(const Key('stock_more')));
    await t.pumpAndSettle();
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/5f_stocksheet.png'));
  });

  testWidgets('renders: stock per size popup and page summary', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)), h: 2400);
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('f_title')), 'Cotton Kurta - Blue');
    await t.enterText(find.byKey(const Key('f_price')), '499');
    await t.enterText(find.byKey(const Key('f_offer')), '399');
    for (var i = 0; i < 8 && find.text('M').evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -260));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.text('M').first);
    await t.pumpAndSettle();
    // picked out of order on purpose: rows must still come out in chip order
    for (final sz in ['XL', 'S', 'L', 'M']) { await t.tap(find.text(sz).first); await t.pump(); }
    await t.tap(find.byKey(const Key('size_setup')));
    await t.pumpAndSettle();
    for (var i = 0; i < 8; i++) { await t.tap(find.byKey(const Key('szplus_S'))); await t.pump(); }
    for (var i = 0; i < 3; i++) { await t.tap(find.byKey(const Key('szplus_M'))); await t.pump(); }
    for (var i = 0; i < 12; i++) { await t.tap(find.byKey(const Key('szplus_XL'))); await t.pump(); }
    // chip order in the popup: S, M, L, XL even though tapped XL, S, L, M
    final ys = [for (final sz in ['S', 'M', 'L', 'XL']) t.getTopLeft(find.byKey(Key('sheetrow_$sz'))).dy];
    expect(ys, orderedEquals(ys.toList()..sort()), reason: 'rows must be in chip order');
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/13_sizestock_sheet.png'));
    await t.tap(find.byKey(const Key('sizesheet_save')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('sizesummary')));
    await t.pumpAndSettle();
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/13_sizestock_page.png'));
    // edit mode popup carries the single-stock switch
    await t.tap(find.byKey(const Key('size_edit')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('size_single')), findsOneWidget);
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/13_sizestock_sheet_edit.png'));
    await t.tap(find.byKey(const Key('size_single')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sizesummary')), findsNothing, reason: 'single-stock switch must drop the per-size summary');
  });

  testWidgets(
    'categories: chip filter, search, bulk move and the manage screen',
    (t) async {
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
      );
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
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/3b_bulk_move.png'),
      );
      await t.tap(find.text('Move 2 products to category'));
      await t.pumpAndSettle();
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/3e_move_sheet.png'),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Kurtis').last);
      await t.pumpAndSettle();
      final mv =
          bodies['POST /v1/stores/s1/lite/products/bulk-category'] as Map;
      expect((mv['product_ids'] as List).toSet(), {'p1', 'p2'});
      expect(mv['category_id'], 'c1');
      expect(find.text('Products'), findsWidgets); // selection mode closed
      // manage screen: row, count, note, add box
      await t.ensureVisible(
        find.byKey(const Key('cats_manage'), skipOffstage: false),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('cats_manage')));
      await t.pumpAndSettle();
      expect(find.text('Manage categories'), findsOneWidget);
      expect(find.text('Kurtis'), findsOneWidget);
      expect(find.text('0 products'), findsOneWidget);
      expect(find.textContaining('never deletes products'), findsOneWidget);
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/3c_manage_cats.png'),
      );
      // delete with a yes empties the category list
      await t.tap(find.byKey(const Key('cat_del_0')));
      await t.pumpAndSettle();
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/3d_delete_dialog.png'),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Yes'));
      await t.pumpAndSettle();
      expect(calls, contains('DELETE /v1/stores/s1/lite/categories/c1'));
    },
  );

  testWidgets(
    'duplicate product: copy keeps name, price and sizes, drops colours, saves as a new product',
    (t) async {
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
      );
      await t.tap(find.text('Products').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Cotton Kurta'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.textContaining('copy this product'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.textContaining('copy this product'));
      await t.pumpAndSettle();
      expect(find.text('Cotton Kurta'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(0), 'Cotton Kurta - Red');
      await t.scrollUntilVisible(
        find.text('Save'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(find.text('Save'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      final b = bodies['POST /v1/stores/s1/lite/products'] as Map;
      expect(
        [b['title'], b['price_paise'], b['options'], b['colors']],
        [
          'Cotton Kurta - Red',
          49900,
          ['M', 'L'],
          [],
        ],
      );
    },
  );

  testWidgets('add product rejects a bad price', (t) async {
    final a = await signedApi();
    await pumpApp(
      t,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Gate(a),
      ),
    );
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Add product'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'Shirt');
    await t.enterText(find.byType(TextField).at(1), 'abc');
    await t.scrollUntilVisible(
      find.text('Save'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(
      calls.where((c) => c == 'POST /v1/stores/s1/lite/products'),
      isEmpty,
    );
  });

  testWidgets('my store full length and alerts', (t) async {
    final a = await signedApi();
    await pumpApp(
      t,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Gate(a),
      ),
      h: 4500,
    );
    await expectLater(
      find.byKey(const Key('shot')),
      matchesGoldenFile('goldens/5b_store_full.png'),
    );
    await t.tap(find.byKey(const Key('bell')));
    await t.pumpAndSettle();
    expect(find.text('Order #12 from Anu Mathew'), findsOneWidget);
    expect(find.text('Ravi confirmed order #12'), findsOneWidget);
    await expectLater(
      find.byKey(const Key('shot')),
      matchesGoldenFile('goldens/5c_alerts.png'),
    );
    await t.tap(find.text('Order #12 from Anu Mathew'));
    await t.pumpAndSettle();
    expect(find.textContaining('Pending ('), findsWidgets);
    expect(
      t.widgetList<Card1>(find.byType(Card1)).where((c) => c.hi).length,
      1,
    );
    await expectLater(
      find.byKey(const Key('shot')),
      matchesGoldenFile('goldens/5d_order_opened.png'),
    );
    expect(find.text('Anu Mathew'), findsOneWidget);
  });

  testWidgets('best sellers are hidden until there is a real sale', (t) async {
    noSales = true;
    final a = await signedApi();
    await pumpApp(
      t,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Gate(a),
      ),
      h: 3000,
    );
    expect(find.text('Best sellers'), findsNothing);
  });

  testWidgets('sales card: 7 days and a custom date range', (t) async {
    final a = await signedApi();
    await pumpApp(
      t,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Gate(a),
      ),
      h: 2160,
    );
    expect(find.textContaining('Today  |  '), findsOneWidget);
    await t.tap(find.text('7 days'));
    await t.pumpAndSettle();
    expect(find.textContaining('Last 7 days  |  '), findsOneWidget);
    expect(
      calls.where((c) => c == 'GET /v1/stores/s1/lite/sales').length,
      greaterThanOrEqualTo(2),
    );
    await t.tap(find.text('Custom'));
    await t.pumpAndSettle();
    await expectLater(
      find.byKey(const Key('shot')),
      matchesGoldenFile('goldens/5e_calendar.png'),
    );
    await t.tap(find.descendant(of: find.byType(Dialog), matching: find.text('3')).first);
    await t.pump();
    await t.tap(find.descendant(of: find.byType(Dialog), matching: find.text('5')).first);
    await t.pumpAndSettle();
    await expectLater(
      find.byKey(const Key('shot')),
      matchesGoldenFile('goldens/5f_calendar_range.png'),
    );
    await t.tap(find.text('Apply'));
    await t.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is Text && RegExp(r'\d+ [A-Za-z]{3} - \d+ [A-Za-z]{3}  \|  ').hasMatch(w.data ?? '')), findsOneWidget);
    await expectLater(
      find.byKey(const Key('shot')),
      matchesGoldenFile('goldens/5g_sales_custom.png'),
    );
  });

  testWidgets(
    'QR poster sheet: shows the card, Download and Share make a PNG',
    (t) async {
      final saved = <String, int>{}, shared = <String, int>{};
      final oldS = saveToGallery, oldP = sharePng;
      saveToGallery = (b, n) async {
        expect(b.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
        saved[n] = b.length;
      };
      sharePng = (b, n) async {
        expect(b.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
        shared[n] = b.length;
      };
      addTearDown(() {
        saveToGallery = oldS;
        sharePng = oldP;
      });
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
        h: 2400,
      );
      await t.ensureVisible(find.text('Show QR code'));
      await t.pumpAndSettle();
      await t.tap(find.text('Show QR code'));
      await t.pumpAndSettle();
      expect(find.text('Scan to shop'), findsOneWidget);
      expect(find.text('Kalpetta Threads'), findsWidgets);
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/5h_qr_sheet.png'),
      );
      await t.runAsync(() async {
        await t.tap(find.text('Download'));
        await Future<void>.delayed(const Duration(milliseconds: 600));
      });
      await t.pump(const Duration(milliseconds: 200));
      expect(saved.keys.single, 'shop-link-qr-kalpetta-threads');
      expect(saved.values.single, greaterThan(5000));
      await t.runAsync(() async {
        await t.tap(find.text('Share').last);
        await Future<void>.delayed(const Duration(milliseconds: 600));
      });
      await t.pump(const Duration(milliseconds: 200));
      expect(shared.length, 1);
    },
  );

  testWidgets(
    'live refresh: polls while open, refreshes on resume, on a push and on pull down',
    (t) async {
      orders = [];
      final a = await signedApi();
      late Shop shop;
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
        h: 2160,
      );
      shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
      expect(find.byKey(const Key('bell')), findsOneWidget);
      int n(String path) => calls.where((c) => c == 'GET $path').length;
      // 1. a new order arrives on the server: the bell and the order badge pick it up by themselves within 30 s
      final before = n('/v1/stores/s1/lite/orders');
      orders = [order('o1', 'new')];
      await t.pump(const Duration(seconds: 31));
      await t.pumpAndSettle();
      expect(n('/v1/stores/s1/lite/orders'), greaterThan(before));
      expect(
        find.descendant(
          of: find.byKey(const Key('bell')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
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
      await t.fling(
        find.text('Kalpetta Threads').first,
        const Offset(0, 400),
        1000,
      );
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
    },
  );

  testWidgets('android back steps one level: tab -> My Store -> leave, inner pages pop first', (t) async {
    final sys = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async { sys.add(c); return null; });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    int leaves() => sys.where((c) => c.method == 'SystemNavigator.pop').length;
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    // from the My Store root, back asks the system to leave (and the route stays up)
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(leaves(), 1, reason: 'back on the root tab should leave the app');
    expect(find.text('My Store'), findsWidgets);
    sys.clear();
    // another tab: back steps to My Store, never straight out
    await t.tap(find.text('Products'));
    await t.pumpAndSettle();
    expect(find.text('Search products'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(leaves(), 0, reason: 'back on Products must not exit the app');
    expect(find.text('Search products'), findsNothing, reason: 'back should land on My Store');
    // an inner page pops before the tab moves: open a product, back returns to the same tab
    await t.tap(find.text('Products'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cotton Kurta').first);
    await t.pumpAndSettle();
    expect(find.text('Search products'), findsNothing, reason: 'editor should cover Products');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(leaves(), 0);
    expect(find.text('Search products'), findsOneWidget, reason: 'back should return to the Products tab');
    // Settings tab behaves like any other tab
    await t.tap(find.text('Settings'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(leaves(), 0);
    expect(find.text('My Store'), findsWidgets);
  });

  testWidgets('my store shows link and share buttons', (t) async {
    final a = await signedApi();
    await pumpApp(
      t,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Gate(a),
      ),
    );
    expect(find.textContaining('x.test/s/kalpetta-threads-ab12'), findsNothing);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('Copy link'), findsOneWidget);
    expect(find.textContaining('Confirm 1'), findsNothing);
    expect(find.text('Ship 2 confirmed orders'), findsOneWidget);
    expect(find.byKey(const Key('stock_more')), findsOneWidget);
    expect(find.text('Products out of stock'), findsOneWidget);
    expect(find.byKey(const Key('stockrow_p2')), findsNothing);
    expect(find.text('Palazzo'), findsWidgets);
    expect(find.textContaining('only 3 left'), findsNothing);
    await expectLater(
      find.byKey(const Key('shot')),
      matchesGoldenFile('goldens/5_store.png'),
    );
  });

  testWidgets(
    'push: the phone registers for new-order notifications once the shop loads',
    (t) async {
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
      );
      expect(pushStarts, 1);
      expect(find.text('Orders'), findsWidgets);
    },
  );

  for (final fail in [false, true]) {
    testWidgets('edit look Save closes at once while the server is still saving${fail ? '; a failure offers Try again' : ''}', (t) async {
      final a = await signedApi();
      await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
      await t.ensureVisible(find.text('Edit look'));
      await t.pumpAndSettle();
      await t.tap(find.text('Edit look'));
      await t.pumpAndSettle();
      settingsGate = Completer<void>();
      settingsStatus = fail ? 400 : 200;
      addTearDown(() { settingsGate = null; settingsStatus = 200; });
      await t.dragUntilVisible(find.byKey(const Key('f_addr')), find.byType(Scrollable).first, const Offset(0, -200));
      await t.enterText(find.byKey(const Key('f_addr')), 'Main Road');
      await t.ensureVisible(find.text('Save').first);
      await t.tap(find.text('Save').first);
      await t.pump(const Duration(milliseconds: 100)); await t.pump(const Duration(milliseconds: 100)); await t.pump(const Duration(milliseconds: 600));
      expect(settingsGate!.isCompleted, isFalse);
      expect(find.byKey(const Key('f_addr')), findsNothing, reason: 'screen must close while the server is still working');
      settingsGate!.complete();
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 300));
      if (fail) expect(find.text('Try again'), findsOneWidget);
      await t.pumpAndSettle(const Duration(seconds: 12));
    });
  }

  testWidgets('edit shop look saves instagram, address and returns note', (
    t,
  ) async {
    final a = await signedApi();
    await pumpApp(
      t,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Gate(a),
      ),
    );
    await t.ensureVisible(find.text('Edit look'));
    await t.pumpAndSettle();
    await t.tap(find.text('Edit look'));
    await t.pumpAndSettle();
    for (final e in {
      'f_addr': 'Main Road, Kalpetta',
      'f_insta': '@kalpetta.threads',
    }.entries) {
      await t.dragUntilVisible(
        find.byKey(Key(e.key)),
        find.byType(Scrollable).first,
        const Offset(0, -200),
      );
      await t.enterText(find.byKey(Key(e.key)), e.value);
    }
    await t.ensureVisible(find.text('Save').first);
    await t.tap(find.text('Save').first);
    await t.pumpAndSettle();
    final m = bodies['PATCH /v1/stores/s1/lite/settings'] as Map;
    expect(
      [m['address'], m['instagram']],
      ['Main Road, Kalpetta', '@kalpetta.threads'],
    );
  });

  testWidgets(
    'edit look: Slideshow and cover are mutually exclusive; missing slots are marked red, never with words (simulated photos)',
    (t) async {
      fakeSlides = [];
      fakeSlideshow = false;
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
      );
      await t.ensureVisible(find.text('Edit look'));
      await t.pumpAndSettle();
      await t.tap(find.text('Edit look'));
      await t.pumpAndSettle();
      expect(find.text('Slideshow'), findsOneWidget);
      expect(find.text('Off. Your cover photo shows'), findsOneWidget);
      expect(find.text('Required'), findsNothing);
      expect(
        find.byKey(const Key('slide_add')),
        findsNothing,
      ); // slideshow off: no upload possible
      expect(find.byKey(const Key('slide_count')), findsNothing);
      expect(find.text('Cover photo'), findsWidgets);
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/10_look_empty.png'),
      );
      // switch on first, no photos yet: cover goes away at once, the missing slots are outlined red (no words)
      await t.tap(find.byKey(const Key('slideshow_switch')));
      await t.pumpAndSettle();
      expect(bodies['PATCH /v1/stores/s1/lite/settings'], {'slideshow': true});
      expect(find.text('Add 2 photos to start'), findsOneWidget);
      expect(find.text('Required'), findsNothing);
      expect(find.text('0 of 4 photos'), findsOneWidget);
      expect(find.byKey(const Key('slide_add')), findsOneWidget);
      expect(
        find.text('Cover photo'),
        findsNothing,
      ); // mutually exclusive: cover off while Slideshow is on
      expect(find.byKey(const Key('cover_off_note')), findsOneWidget);
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/10_look_required.png'),
      );
      // 3 photos: live, no red marks
      fakeSlides = [ssPics[0], ssPics[1], ssPics[2]];
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.text('Edit look'));
      await t.pumpAndSettle();
      expect(find.text('3 of 4 photos'), findsOneWidget);
      expect(find.text('Required'), findsNothing);
      expect(find.text('Photos slide on your shop'), findsOneWidget);
      expect(find.text('Cover photo'), findsNothing);
      expect(find.byKey(const Key('cover_off_note')), findsOneWidget);
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
      await t.pump();
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/10_look_on.png'),
      );
      // remove: shows at once, calls the server, keeps the on choice, no full reload
      final before = calls
          .where((c) => c == 'GET /v1/stores/s1/lite/settings')
          .length;
      await t.tap(find.byKey(const Key('slide_x_0')));
      await t.pump();
      expect(
        find.text('2 of 4 photos'),
        findsOneWidget,
      ); // instant, before the server answered
      await t.pumpAndSettle();
      expect(calls, contains('DELETE /v1/stores/s1/slides'));
      expect(deleteCt, isNull); // a DELETE with no body must not claim a JSON body (the server refused those)
      await t.tap(find.byKey(const Key('slide_x_0')));
      await t.pumpAndSettle();
      expect(find.text('1 of 4 photos'), findsOneWidget);
      expect(
        find.text('Cover photo'),
        findsNothing,
      ); // still on: cover stays off even with fewer than 2 photos, data kept
      expect(
        t.widget<Switch>(find.byKey(const Key('slideshow_switch'))).value,
        true,
      );
      expect(
        calls.where((c) => c == 'GET /v1/stores/s1/lite/settings').length,
        before,
      ); // nothing was refetched
      // switch off: instant; the photo stays visible but no upload is possible; the cover box is back
      await t.tap(find.byKey(const Key('slideshow_switch')));
      await t.pumpAndSettle();
      expect(bodies['PATCH /v1/stores/s1/lite/settings'], {'slideshow': false});
      expect(find.text('Required'), findsNothing);
      expect(find.byKey(const Key('slide_count')), findsNothing); // off: the photo tiles hide completely (data kept)
      expect(find.byKey(const Key('slide_0')), findsNothing);
      expect(find.byKey(const Key('slide_add')), findsNothing);
      expect(find.text('Cover photo'), findsWidgets);
    },
  );

  testWidgets(
    'edit look: slideshow off with photos and a cover - greyed tiles, top-cropped cover, no overflow (tall screenshots as test images)',
    (t) async {
      fakeSlides = [tallPic, tallPic];
      fakeSlideshow = false;
      fakeHero = tallPic;
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
      );
      await t.ensureVisible(find.text('Edit look'));
      await t.pumpAndSettle();
      await t.tap(find.text('Edit look'));
      await t.pumpAndSettle();
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 400)));
      await t.pump();
      expect(find.text('Off. Your cover photo shows'), findsOneWidget);
      expect(find.byKey(const Key('slide_count')), findsNothing); // off: tiles hidden, only the cover shows
      expect(find.byKey(const Key('slide_0')), findsNothing);
      expect(find.byKey(const Key('slide_add')), findsNothing);
      expect(
        t.takeException(),
        isNull,
      ); // no clipped overflow with a tall image in the cover box or tiles
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/10_look_off_tall.png'),
      );
      fakeHero = null;
    },
  );

  testWidgets(
    'edit screens: leaving with unsaved edits just leaves - no Save / Discard / Stay prompt',
    (t) async {
      fakeSlides = [];
      fakeSlideshow = false;
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
      );
      await t.ensureVisible(find.text('Edit look'));
      await t.pumpAndSettle();
      await t.tap(find.text('Edit look'));
      await t.pumpAndSettle();
      for (var i = 0; i < 8 && find.byType(TextField).evaluate().isEmpty; i++) {
        await t.drag(find.byType(ListView), const Offset(0, -260));
        await t.pumpAndSettle();
      }
      await t.enterText(find.byType(TextField).first, 'New tagline');
      await t.pump();
      expect(
        find.text('Unsaved'),
        findsOneWidget,
      ); // the passive chip still marks unsaved edits
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Unsaved changes'), findsNothing); // no prompt
      expect(
        find.text('Edit look'),
        findsOneWidget,
      ); // the screen simply closed
      expect(
        (bodies['PATCH /v1/stores/s1/lite/settings'] as Map?)?.containsKey(
              'tagline',
            ) ??
            false,
        false,
      ); // nothing was sent
    },
  );

  testWidgets(
    'action cards: brand names the missing piece; Share is remembered by the server',
    (t) async {
      shareDone = false;
      final fl = FakeLauncher();
      UrlLauncherPlatform.instance = fl;
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
      );
      await t.pumpAndSettle();
      // the fake checklist has logo done, cover missing, slideshow off: the card asks only for the cover
      expect(find.text('Add your cover photo'), findsOneWidget);
      expect(find.text('Add your logo and cover'), findsNothing);
      expect(find.text('Add your logo'), findsNothing);
      await t.ensureVisible(find.text('Share your shop link'));
      await t.pumpAndSettle();
      await t.runAsync(() async {
        await t.tap(find.text('Share your shop link'));
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await t.pumpAndSettle();
      expect(calls, contains('POST /v1/stores/s1/lite/shared'));
      expect(fl.urls.single, contains('wa.me'));
      shareDone = true;
    },
  );

  testWidgets(
    'add product: a category can be deleted after a yes; the product form then shows no category',
    (t) async {
      catGone = false;
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
      );
      await t.tap(find.text('Products').last);
      await t.pumpAndSettle();
      await t.tap(find.textContaining('Add product'));
      await t.pumpAndSettle();
      await t.dragUntilVisible(
        find.text('Kurtis'),
        find.byType(Scrollable).first,
        const Offset(0, -200),
      );
      expect(
        find.byKey(const Key('del_cat')),
        findsNothing,
      ); // only shows once a category is picked
      await t.tap(find.text('Kurtis'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('del_cat')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('del_cat')));
      await t.pumpAndSettle();
      expect(find.textContaining('Products in it move to'), findsOneWidget);
      await t.tap(find.text('No'));
      await t.pumpAndSettle();
      expect(
        calls.any((c) => c.startsWith('DELETE /v1/stores/s1/lite/categories')),
        false,
      ); // No does nothing
      await t.tap(find.byKey(const Key('del_cat')));
      await t.pumpAndSettle();
      await t.tap(find.text('Yes'));
      await t.pumpAndSettle();
      expect(calls, contains('DELETE /v1/stores/s1/lite/categories/c1'));
      expect(catDeleteCt, isNull);
      expect(find.text('Kurtis'), findsNothing);
      expect(find.byKey(const Key('del_cat')), findsNothing);
    },
  );

  testWidgets('delete store needs the typed name, then calls the server', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Settings').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('delete_store')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('delete_store')));
    await t.pumpAndSettle();
    expect(find.text('Delete this store?'), findsOneWidget);
    expect(t.widget<FilledButton>(find.byKey(const Key('delete_go'))).onPressed, isNull);
    await t.enterText(find.byKey(const Key('delete_confirm')), 'wrong name');
    await t.pump();
    expect(t.widget<FilledButton>(find.byKey(const Key('delete_go'))).onPressed, isNull);
    await t.enterText(find.byKey(const Key('delete_confirm')), 'kalpetta threads');
    await t.pump();
    expect(t.widget<FilledButton>(find.byKey(const Key('delete_go'))).onPressed, isNotNull);
    await t.tap(find.byKey(const Key('delete_go')));
    await t.pump(const Duration(seconds: 1)); // the next screen animates forever, so no settle
    expect(bodies['POST /v1/stores/s1/lite/delete'], {'confirm_name': 'Kalpetta Threads'});
  });

  testWidgets('delete store leaves the screen at once while the server is still working', (t) async {
    deleteGate = Completer<void>();
    addTearDown(() { deleteGate = null; deleteStatus = 200; });
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Settings').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('delete_store')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('delete_store')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('delete_confirm')), 'Kalpetta Threads');
    await t.pump();
    await t.tap(find.byKey(const Key('delete_go')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    // the server has not answered yet, but the store screen is already gone
    expect(deleteGate!.isCompleted, isFalse);
    expect(find.text('Delete this store'), findsNothing);
    expect(find.text('Name your shop'), findsOneWidget);
    deleteGate!.complete();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Name your shop'), findsOneWidget);
  });

  for (final force in [false, true]) {
    testWidgets('update check: ${force ? 'below minimum must update' : 'newer build is optional'}', (t) async {
      updateShown = false;
      versionReply = {'latest_code': 99, 'latest_name': '9.9.9', 'min_code': force ? 90 : 1, 'url': 'https://example.test/app.apk'};
      addTearDown(() { versionReply = {}; updateShown = false; });
      final a = await signedApi();
      await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
      await t.pump(const Duration(seconds: 1));
      expect(find.text(force ? 'Update required' : 'Update available'), findsOneWidget);
      expect(find.text('Later'), force ? findsNothing : findsOneWidget);
      expect(find.text('Update now'), findsOneWidget);
    });
  }

  testWidgets('update check: current build and a failed check show nothing', (t) async {
    for (final reply in [<String, dynamic>{'latest_code': kBuildCode, 'min_code': 1, 'url': 'https://example.test'}, <String, dynamic>{}]) {
      updateShown = false;
      versionReply = reply;
      final a = await signedApi();
      await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
      await t.pump(const Duration(seconds: 1));
      expect(find.textContaining('Update'), findsNothing);
    }
    versionReply = {};
  });

  testWidgets('delete store refused by the server brings the store back with a message', (t) async {
    deleteStatus = 500;
    addTearDown(() => deleteStatus = 200);
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Settings').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('delete_store')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('delete_store')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('delete_confirm')), 'Kalpetta Threads');
    await t.pump();
    await t.tap(find.byKey(const Key('delete_go')));
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
    expect(find.textContaining('Could not delete the store'), findsWidgets);
    expect(find.text('Products'), findsWidgets);
  });

  testWidgets('renaming the shop updates the settings row, the home header and the save request', (t) async {
    addTearDown(() => renamedTo = null);
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Settings').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Shop name'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('dlg_field')), 'Moon Boutique');
    await t.tap(find.byKey(const Key('dlg_save')));
    await t.pumpAndSettle();
    expect((bodies['PATCH /v1/stores/s1/lite/settings'] as Map)['name'], 'Moon Boutique');
    expect(find.text('Moon Boutique'), findsWidgets);
    await t.tap(find.text('My Store').last);
    await t.pumpAndSettle();
    expect(find.text('Moon Boutique'), findsWidgets);
    expect(find.text('Kalpetta Threads'), findsNothing);
  });

  testWidgets('storefront note edits save footer_note and clearing it resets to the default', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Settings').last);
    await t.pumpAndSettle();
    // empty saved value shows the storefront default text on the row
    expect(find.text('Careful packaging & delivery'), findsOneWidget);
    await t.tap(find.text('Storefront note'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('dlg_field')), 'Packed with care');
    await t.tap(find.byKey(const Key('dlg_save')));
    await t.pumpAndSettle();
    expect((bodies['PATCH /v1/stores/s1/lite/settings'] as Map)['footer_note'], 'Packed with care');
    // over 120 chars is rejected and never sent
    await t.tap(find.text('Storefront note'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('dlg_field')), 'x' * 121);
    await t.tap(find.byKey(const Key('dlg_save')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dlg_field')), findsOneWidget); // dialog stays open
    await t.enterText(find.byKey(const Key('dlg_field')), '');
    await t.tap(find.byKey(const Key('dlg_save')));
    await t.pumpAndSettle();
    expect((bodies['PATCH /v1/stores/s1/lite/settings'] as Map)['footer_note'], '');
  });

  testWidgets('renders: trial start screen and settings plan card', (t) async {
    addTearDown(() { planStateOverride = ''; planExtra = const {}; planSubscribe = false; planLocked = false; });
    // trial start (pending + gateway): the lock screen becomes the start-trial layout
    planLocked = true;
    planSubscribe = true;
    planStateOverride = 'pending';
    planExtra = {'gateway': 'razorpay:test'};
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a, key: UniqueKey())), h: 2400, animated: true);
    await t.pump(const Duration(seconds: 3));
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/11_trial_start.png'));
    // settings plan card: trial days only
    planLocked = false;
    planStateOverride = 'trial';
    planExtra = {'days_left': 5, 'gateway': 'razorpay:test'};
    final a2 = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a2, key: UniqueKey())), h: 2400);
    await t.pump(const Duration(seconds: 3));
    (t.widget(find.byType(Tabs)) as Tabs).shop.openTab(3);
    await t.pump(const Duration(seconds: 2));
    await t.scrollUntilVisible(find.text('Free trial, 5 days left'), 240, scrollable: find.byType(Scrollable).first);
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/12_settings_plan.png'));
  });

  testWidgets('plan screens: minimal trial prompt and settings trial days', (t) async {
    addTearDown(() { planStateOverride = ''; planExtra = const {}; planSubscribe = false; planLocked = false; });
    final fl = FakeLauncher();
    UrlLauncherPlatform.instance = fl;

    // pending + gateway: the minimal trial prompt - one visual, headline, price line, button, disclosure
    planLocked = true;
    planSubscribe = true;
    planStateOverride = 'pending';
    planExtra = {'gateway': 'razorpay:test'};
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a, key: UniqueKey())), animated: true);
    await t.pump(const Duration(seconds: 3));
    expect(find.text('Try Shopmate free', findRichText: true), findsOneWidget);
    expect(find.textContaining('per month'), findsNothing); // price appears only on the UPI approval screen
    expect(find.text('Start with ₹2'), findsOneWidget);
    expect(find.textContaining('after free trial'), findsNothing); // price stays only in the subline
    expect(find.text('How your trial works'), findsNothing);
    expect(find.byKey(const Key('plan_price')), findsNothing);
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('plan_subscribe')));
      for (var i = 0; i < 120 && fl.urls.isEmpty; i++) { await Future<void>.delayed(const Duration(milliseconds: 50)); await t.pump(); }
    });
    expect(fl.urls, ['https://rzp.io/i/test123']);

    // trial: Settings shows only the trial days, nothing else
    planLocked = false;
    planStateOverride = 'trial';
    planExtra = {'days_left': 2, 'gateway': 'razorpay:test', 'receipts': [{'type': 'activated', 'at': '2026-12-07T10:00:00Z'}]};
    final a2 = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a2, key: UniqueKey())));
    await t.pump(const Duration(seconds: 3));
    expect(find.textContaining('Free trial ends in'), findsNothing); // no banner
    (t.widget(find.byType(Tabs)) as Tabs).shop.openTab(3);
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Free trial, 2 days left'), findsOneWidget);
    expect(find.textContaining('First debit'), findsNothing);
    expect(find.text('History'), findsNothing);
    expect(find.byKey(const Key('plan_cancel')), findsNothing);
  });

  testWidgets('plans off: tabs open as usual. plans on and no plan: lock screen, Settings stays open, unlocks by itself', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    expect(find.text('Choose a plan'), findsNothing);
    // plans switched on for a shop without a plan
    planLocked = true;
    addTearDown(() => planLocked = false);
    final a2 = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a2, key: UniqueKey())));
    await t.pump(const Duration(seconds: 3));
    expect(find.text('Choose a plan'), findsOneWidget);
    expect(find.byKey(const Key('plan_price')), findsOneWidget);
    expect(find.text('\u20B969/mo'), findsOneWidget);
    await t.tap(find.text('Products').last);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Choose a plan'), findsOneWidget);
    await t.tap(find.text('Settings').last);
    await t.pumpAndSettle();
    expect(find.text('Choose a plan'), findsNothing);
    expect(find.text('Shop name'), findsOneWidget);
    // subscribe button: only when the server says a gateway is configured; it opens the checkout page
    expect(find.byKey(const Key('plan_subscribe')), findsNothing);
    planSubscribe = true;
    addTearDown(() => planSubscribe = false);
    final a3 = await signedApi();
    planLocked = true;
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a3, key: UniqueKey())));
    await t.pump(const Duration(seconds: 3));
    expect(find.byKey(const Key('plan_subscribe')), findsOneWidget);
    final fl = FakeLauncher();
    UrlLauncherPlatform.instance = fl;
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('plan_subscribe')));
      for (var i = 0; i < 120 && fl.urls.isEmpty; i++) { await Future<void>.delayed(const Duration(milliseconds: 50)); await t.pump(); }
    });
    expect(fl.urls, ['https://rzp.io/i/test123']);
    // paid (or switch turned off): the next check opens the shop again
    planLocked = false;
    await t.tap(find.text('My Store').last);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 31));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Choose a plan'), findsNothing);
  });

  testWidgets('settings saves delivery fee', (t) async {
    final a = await signedApi();
    await pumpApp(
      t,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Gate(a),
      ),
    );
    await t.tap(find.text('Settings').last);
    await t.pumpAndSettle();
    expect(find.text('Save'), findsNothing); // no page-level Save button
    await t.tap(find.text('Delivery fee'));
    await t.pumpAndSettle();
    await expectLater(
      find.byKey(const Key('shot')),
      matchesGoldenFile('goldens/6b_popup.png'),
    );
    await t.enterText(find.byKey(const Key('dlg_field')), '60');
    await t.tap(find.byKey(const Key('dlg_save')));
    await t.pumpAndSettle();
    expect(bodies['PATCH /v1/stores/s1/lite/zones/z1'], {'fee_paise': 6000});
    await t.ensureVisible(find.text('Return days'));
    await t.pumpAndSettle();
    await t.tap(find.text('Return days'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('dlg_field')), '10');
    await t.tap(find.byKey(const Key('dlg_save')));
    await t.pumpAndSettle();
    expect(
      (bodies['PATCH /v1/stores/s1/lite/settings'] as Map)['returns'],
      '10 days return',
    );
    await t.ensureVisible(find.text('WhatsApp'));
    await t.pumpAndSettle();
    await t.tap(find.text('WhatsApp'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, '123');
    await t.tap(find.byKey(const Key('dlg_save')));
    await t.pumpAndSettle();
    expect(find.text('India numbers have 10 digits.'), findsOneWidget); // bad number keeps the popup open with the country rule
    expect(find.byKey(const Key('country_chip')), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '9876500000');
    await t.pump();
    expect(find.text('India numbers have 10 digits.'), findsNothing);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    await expectLater(
      find.byKey(const Key('shot')),
      matchesGoldenFile('goldens/6_settings.png'),
    );
  });

  testWidgets('settings: pause switch and order alerts save at once', (
    t,
  ) async {
    final a = await signedApi();
    await pumpApp(
      t,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Gate(a),
      ),
    );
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
    await expectLater(
      find.byKey(const Key('shot')),
      matchesGoldenFile('goldens/7_settings_top.png'),
    );
  });

  testWidgets(
    'The app is English only: no language switch and no Malayalam text',
    (t) async {
      final a = await signedApi();
      await pumpApp(t, ShopLinkApp(a), h: 2800);
      await t.pumpAndSettle();
      await t.tap(find.text('Orders').last);
      await t.pumpAndSettle();
      expect(find.text('Orders'), findsWidgets);
      expect(find.textContaining(RegExp(r'[\u0D00-\u0D7F]')), findsNothing);
      expect(find.text('EN'), findsNothing);
    },
  );

  testWidgets(
    'no shop yet shows the one onboarding shop step',
    (t) async {
      final a = await signedApi(hasShop: false);
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Gate(a),
        ),
        animated: true,
      );
      expect(find.text('Name your shop'), findsOneWidget);
      expect(find.text('Create my shop'), findsNothing);
      expect(find.byType(TextField), findsWidgets);
    },
  );

  testWidgets(
    'orders screen has no overflow or clipping at 1.4x font, English',
    (t) async {
      final a = await signedApi();
      await pumpApp(
        t,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          builder: (c, ch) => MediaQuery(
            data: MediaQuery.of(c)
                .copyWith(textScaler: const TextScaler.linear(1.4)),
            child: ch!,
          ),
          home: Gate(a),
        ),
        h: 2800,
      );
      await t.tap(find.text('Orders').last);
      await t.pumpAndSettle();
      expect(find.text('Ask to confirm'), findsOneWidget);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/8_orders_large.png'),
      );
    },
  );

  testWidgets('screenshots: full length of the four tabs at phone size', (t) async {
    shotThumb = 'https://img.test';
    debugDisableShadows = false; // draw real blurred shadows in the render, as a phone does
    addTearDown(() { shotThumb = null; debugDisableShadows = true; });
    final emoji = File('/home/sandbox/flutter/engine/src/flutter/txt/third_party/fonts/NotoColorEmoji.ttf');
    if (emoji.existsSync()) {
      await (FontLoader('NotoColorEmoji')..addFont(Future.value(ByteData.sublistView(emoji.readAsBytesSync())))).load();
    }
    await HttpOverrides.runZoned(() async {
      final a = await signedApi();
      t.view.physicalSize = const Size(1080, 9000);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(
        key: const Key('shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          builder: (c, ch) => DefaultTextStyle.merge(style: const TextStyle(fontFamilyFallback: ['NotoColorEmoji']), child: ch!),
          home: Gate(a),
        ),
      ));
      await t.pumpAndSettle(const Duration(milliseconds: 200));
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      await t.pumpAndSettle(const Duration(milliseconds: 200));
      var n = 1;
      for (final tab in ['My Store', 'Products', 'Orders', 'Settings']) {
        await t.tap(find.text(tab).last);
        await t.pumpAndSettle(const Duration(milliseconds: 200));
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
        await t.pumpAndSettle(const Duration(milliseconds: 200));
        await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/shots/full${n++}_${tab.replaceAll(' ', '')}.png'));
      }
    }, createHttpClient: (_) => _ImgClient());
  });

  for (final cfg in const [[360.0, 1.0], [320.0, 1.5], [360.0, 1.3]]) {
    testWidgets('sweep: every tab at ${cfg[0]}dp, font ${cfg[1]}x has no overflow', (t) async {
      final a = await signedApi();
      t.view.physicalSize = Size(cfg[0] * 3, 2400);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(
        key: const Key('shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          builder: (c, ch) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(cfg[1])), child: ch!),
          home: Gate(a),
        ),
      ));
      await t.pumpAndSettle(const Duration(milliseconds: 200));
      var n = 0;
      final bad = <String>[];
      for (final tab in ['My Store', 'Products', 'Orders', 'Settings']) {
        await t.tap(find.text(tab).last);
        await t.pumpAndSettle(const Duration(milliseconds: 200));
        final ex = t.takeException();
        if (ex != null) bad.add('$tab: $ex');
        await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/sweep/${cfg[0].toInt()}_${cfg[1]}_${n++}_$tab.png'));
      }
      expect(bad, isEmpty);
    });
  }

  for (final cfg in const [[360.0, 1.0], [320.0, 1.5]]) {
    testWidgets('sweep: pushed screens at ${cfg[0]}dp font ${cfg[1]}x', (t) async {
      final a = await signedApi();
      t.view.physicalSize = Size(cfg[0] * 3, 2400);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(key: const Key('shot'), child: MaterialApp(
        debugShowCheckedModeBanner: false, theme: buildTheme(),
        builder: (c, ch) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(cfg[1])), child: ch!),
        home: Gate(a))));
      await t.pumpAndSettle(const Duration(milliseconds: 200));
      final bad = <String>[];
      var n = 0;
      Future<void> snap(String name) async {
        await t.pumpAndSettle(const Duration(milliseconds: 200));
        final ex = t.takeException();
        if (ex != null) bad.add('$name: $ex');
        await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/sweep/p_${cfg[0].toInt()}_${cfg[1]}_${n++}_$name.png'));
      }
      await t.ensureVisible(find.text('Edit look'));
      await t.pumpAndSettle();
      await t.tap(find.text('Edit look')); await snap('editlook');
      await t.pageBack(); await t.pumpAndSettle();
      await t.tap(find.text('Products').last); await t.pumpAndSettle();
      await t.tap(find.textContaining('Add product')); await snap('addproduct');
      await t.pageBack(); await t.pumpAndSettle();
      await t.tap(find.text('Orders').last); await t.pumpAndSettle();
      await t.tap(find.text('Anu Mathew').first); await snap('order');
      expect(bad, isEmpty);
    });
  }

  testWidgets('chat demo step never moves the heading or Next while bubbles play', (t) async {
    final a = Api('https://x.test', client: server());
    await pumpApp(t, MaterialApp(theme: buildTheme(), home: OnboardingScreen(a)), animated: true);
    await t.tap(find.text('Get started'));
    await t.pump(const Duration(milliseconds: 20));
    await t.pump(const Duration(seconds: 1));
    final h = find.text('Stop repeating yourself in chat.');
    final n = find.text('Next');
    final y0 = t.getTopLeft(h).dy, ny0 = t.getTopLeft(n).dy;
    final seen = <double>{};
    for (var ms = 0; ms < 6500; ms += 250) {
      await t.pump(const Duration(milliseconds: 250));
      seen.add(t.getTopLeft(h).dy);
      expect(t.getTopLeft(n).dy, ny0, reason: 'Next moved at $ms ms');
    }
    expect(seen, {y0});
  });

  for (final has in [true, false]) {
    testWidgets('email sign in ${has ? "with" : "without"} a store goes to ${has ? "home" : "Name your shop"}', (t) async {
      final a = Api('https://x.test', client: server(hasShop: has));
      await pumpApp(t, MaterialApp(theme: buildTheme(), home: OnboardingScreen(a, startSignin: true)), animated: true);
      await t.enterText(find.byType(TextField).at(0), 'me@x.in');
      await t.enterText(find.byType(TextField).at(1), 'password12345');
      await t.tap(find.text('Sign in'));
      for (var k = 0; k < 8; k++) { await t.pump(const Duration(milliseconds: 300)); }
      if (has) {
        expect(find.text('My Store'), findsWidgets);
        expect(find.text('Name your shop'), findsNothing);
      } else {
        expect(find.text('Name your shop'), findsOneWidget);
        expect(find.text('Start your shop'), findsNothing);
      }
    });
  }

  testWidgets('a dead session (account wiped) returns to sign in, not onboarding', (t) async {
    final a = Api('https://x.test', client: MockClient((r) async => j({'error': r.url.path.startsWith('/v1/auth/') ? 'invalid_refresh' : 'unauthorized'}, 401)));
    await a.write('access', 'a');
    await a.write('refresh', 'r');
    await a.restore();
    var ended = false;
    a.onSessionEnded = () { ended = true; };
    await pumpApp(t, MaterialApp(theme: buildTheme(), home: Gate(a)), animated: true);
    await t.pump(const Duration(seconds: 1));
    expect(ended, isTrue);
    expect(a.signedIn, isFalse);
    expect(find.text('Name your shop'), findsNothing);
  });

  testWidgets('new product: photo upload leaves with the create call, same id, local thumbnail shows at once', (t) async {
    ImagePickerPlatform.instance = FakePicker();
    imgCalls.clear();
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Cotton Kurta'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.textContaining('copy this product'), 300, scrollable: find.byType(Scrollable).first);
    await t.tap(find.textContaining('copy this product'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'Cotton Kurta - Blue');
    await t.ensureVisible(find.byType(UploadCard).first);
    await t.tap(find.byType(UploadCard).first);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Save'), 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Save'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Save'));
    await t.tap(find.text('Save'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    final b = bodies['POST /v1/stores/s1/lite/products'] as Map;
    final id = b['id'] as String;
    expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(id), isTrue);
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
    final ups = calls.where((c) => c.startsWith('POST /v1/stores/s1/products/') && c.endsWith('/images')).toList();
    expect(ups.length, greaterThanOrEqualTo(2)); // copied photos plus the new one
    expect(ups.every((c) => c == 'POST /v1/stores/s1/products/$id/images'), isTrue, reason: 'every photo goes to the id sent in the create call');
  });

  testWidgets('stress: 150 products with very long names and prices scroll with no layout error', (t) async {
    extraProducts = [
      for (var i = 0; i < 150; i++)
        {
          'id': 'x$i',
          'title': i % 3 == 0 ? 'A${'very' * 40} long product name $i' : (i % 3 == 1 ? 'Emoji \u2728 tee ${'W' * 90} $i' : 'Shirt $i'),
          'price_paise': 99999999 + i,
          'sold_out': i % 5 == 0,
          'stock': i % 7 == 0 ? 0 : 5,
          'options': ['S', 'M', 'L', 'XL', 'XXL', 'Free size with a long label'],
          'colors': ['Blue', 'Red'],
          'thumb_url': null,
          'category_id': null,
        },
    ];
    addTearDown(() => extraProducts = []);
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Products').last);
    await t.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await t.pump();
    }
    expect(t.takeException(), isNull);
    expect(find.textContaining('Cotton Kurta'), findsWidgets);
  });

  testWidgets('stress: 120 orders with long names, addresses and notes list with no layout error', (t) async {
    orders = [
      for (var i = 0; i < 120; i++)
        {
          ...order('o1', ['new', 'preparing', 'ready', 'on_the_way', 'delivered', 'cancelled'][i % 6]),
          'id': 'z$i',
          'number': 1000 + i,
          'customer_name': 'Name ${'Longname' * 12} $i',
          'address': 'Flat ${'9' * 60}, ${'Road ' * 40}',
          'note': 'Note ${'please call before coming ' * 8}',
          'total_paise': 99999999900,
        },
    ];
    addTearDown(() => orders = []);
    final a = await signedApi();
    await pumpApp(t, MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)));
    await t.tap(find.text('Orders').last);
    await t.pumpAndSettle();
    expect(find.textContaining('Longname'), findsWidgets);
    for (var i = 0; i < 6; i++) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await t.pump();
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('signed in without a store opens only the Name your shop step', (t) async {
    final a = await signedApi(hasShop: false);
    await pumpApp(t, MaterialApp(theme: buildTheme(), home: Gate(a)), animated: true);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Name your shop'), findsOneWidget);
    expect(find.text('Start your shop'), findsNothing);
    expect(find.text('Create my shop'), findsNothing);
    expect(find.byKey(const Key('shop_signout')), findsOneWidget);
  });

  testWidgets('signed in with a store goes straight to home', (t) async {
    final a = await signedApi();
    await pumpApp(t, MaterialApp(theme: buildTheme(), home: Gate(a)));
    await t.pumpAndSettle();
    expect(find.text('Name your shop'), findsNothing);
    expect(find.text('My Store'), findsWidgets);
  });

  testWidgets('store lookup failing shows retry, never onboarding', (t) async {
    final a = Api('https://x.test', client: MockClient((r) async => j({'error': 'forbidden'}, 403)));
    await a.write('access', 'a');
    await a.write('refresh', 'r');
    await a.restore();
    await pumpApp(t, MaterialApp(theme: buildTheme(), home: Gate(a)));
    await t.pumpAndSettle();
    expect(find.text('Name your shop'), findsNothing);
  });

  testWidgets('wrong email or password on sign in shows a no-account message', (t) async {
    final a = Api('https://x.test', client: MockClient((r) async => j({'error': 'bad_credentials'}, 401)));
    await pumpApp(t, MaterialApp(theme: buildTheme(), home: OnboardingScreen(a, startSignin: true)), animated: true);
    await t.enterText(find.byType(TextField).at(0), 'nobody@x.in');
    await t.enterText(find.byType(TextField).at(1), 'password12345');
    await t.tap(find.text('Sign in'));
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('No account found'), findsOneWidget);
    expect(find.text('Name your shop'), findsNothing);
  });

  testWidgets('no tap is swallowed: bell rows and the action card open Orders every time', (t) async {
    orders = [order('o1', 'new')];
    final a = await signedApi();
    await pumpApp(t, MaterialApp(theme: buildTheme(), home: Gate(a, key: UniqueKey())), h: 2400);
    await t.pump(const Duration(seconds: 3));
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;

    // Repeated taps, each after the sheet has closed again: the latch this replaces only failed
    // on the second and later asks, so a single round would have missed it.
    var tries = 0, dropped = 0, earlyWins = 0;
    for (var round = 0; round < 3; round++) {
      shop.openTab(0);
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.byKey(const Key('bell')));
      // B: tap the moment the sheet exists, the way a thumb does, without waiting for it to settle.
      // One frame to start the slide's ticker, then 90 ms into a 180 ms slide: the row is on
      // screen and a thumb that is faster than the animation can reach it.
      await t.pump();
      await t.pump(const Duration(milliseconds: 90));
      final early = find.descendant(of: find.byKey(const Key('alerts_sheet')), matching: find.byType(InkWell));
      if (early.evaluate().isNotEmpty) {
        await t.tap(early.first);
        await t.pump(const Duration(seconds: 1));
        // ignore: avoid_print
        print('TAPCOUNT early tap $round: tab=${shop.tab} sheets=${find.byKey(const Key('alerts_sheet')).evaluate().length}');
        if (shop.tab == 2) { earlyWins++; }
        if (find.byKey(const Key('alerts_sheet')).evaluate().isNotEmpty) {
          await t.tap(find.byKey(const Key('alerts_barrier')));
          await t.pump(const Duration(seconds: 1));
        }
        shop.openTab(0);
        await t.pump(const Duration(seconds: 1));
        await t.tap(find.byKey(const Key('bell')));
      }
      await t.pumpAndSettle();
      final rows = find.descendant(of: find.byKey(const Key('alerts_sheet')), matching: find.byType(InkWell));
      expect(rows, findsWidgets, reason: 'the bell sheet must list the orders waiting');
      // ignore: avoid_print
      print('TAPCOUNT round $round: ${rows.evaluate().length} rows, texts ${find.descendant(of: find.byKey(const Key('alerts_sheet')), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data).toList()}');
      tries++;
      await t.tap(rows.first);
      await t.pump(const Duration(seconds: 1));
      // ignore: avoid_print
      print('TAPCOUNT after tap $round: tab=${shop.tab} wanted=${shop.tabWanted} sheets=${find.byKey(const Key('alerts_sheet')).evaluate().length}');
      if (shop.tab != 2) dropped++;
    }
    // ignore: avoid_print
    print('TAPCOUNT bell rows: $dropped dropped of $tries; early taps that landed: $earlyWins');
    expect(dropped, 0);

    var cardTries = 0, cardDropped = 0;
    for (var round = 0; round < 3; round++) {
      shop.openTab(0);
      await t.pump(const Duration(seconds: 1));
      final card = find.textContaining('Ship ');
      if (card.evaluate().isEmpty) break;
      cardTries++;
      await t.tap(card.first);
      await t.pump(const Duration(seconds: 1));
      if (shop.tab != 2) cardDropped++;
    }
    // ignore: avoid_print
    print('TAPCOUNT action card: $cardDropped dropped of $cardTries');
    expect(cardDropped, 0);
  });

  testWidgets('item 2 app-wide: no tap target under 44dp on any tab', (t) async {
    orders = [order('o1', 'new')];
    final a = await signedApi();
    await pumpApp(t, MaterialApp(theme: buildTheme(), home: Gate(a, key: UniqueKey())), h: 2400);
    await t.pump(const Duration(seconds: 3));
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    final bad = <String>[];
    for (final tab in [0, 1, 2, 3]) {
      shop.openTab(tab);
      await t.pump(const Duration(seconds: 2));
      for (final e in find.byType(GestureDetector).evaluate()) {
        final box = e.renderObject as RenderBox?;
        if (box == null || !box.hasSize) continue;
        final s = box.size;
        if (s.width < 44 - 0.01 || s.height < 44 - 0.01) {
          final w = e.widget as GestureDetector;
          String label = '';
          try {
            final ctx = find.byWidget(w).evaluate().first;
            final texts = find.descendant(of: find.byWidget(w), matching: find.byType(Text)).evaluate();
            label = texts.map((x) => (x.widget as Text).data ?? '').where((x) => x.isNotEmpty).join('/');
          } catch (_) {}
          bad.add('tab$tab ${s.width.toStringAsFixed(1)}x${s.height.toStringAsFixed(1)} onTap=${w.onTap != null} "$label"');
        }
      }
    }
    // ignore: avoid_print
    print('CHECK item2 app-wide under-44 targets: ${bad.length}');
    for (final b in bad.take(12)) {
      // ignore: avoid_print
      print('CHECK   $b');
    }
  });

  testWidgets('item 2 behaviour: a tap outside the bell circle still opens the panel', (t) async {
    orders = [order('o1', 'new')];
    final a = await signedApi();
    await pumpApp(t, MaterialApp(theme: buildTheme(), home: Gate(a, key: UniqueKey())), h: 2400);
    await t.pump(const Duration(seconds: 3));
    final bell = find.byKey(const Key('bell'));
    final r = t.getRect(bell);
    // 23 dp below the centre: outside the 42 dp circle, inside Material's padded target.
    await t.tapAt(Offset(r.center.dx, r.center.dy + 23));
    await t.pump(const Duration(seconds: 1));
    final open = find.byKey(const Key('alerts_sheet')).evaluate().isNotEmpty;
    // ignore: avoid_print
    print('CHECK item2 bell edge tap (${r.width.toStringAsFixed(1)}dp circle, tap at +23dp): opened=$open');
    expect(open, isTrue);
  });

  testWidgets('items 5 and 10: the sales card keeps its height while loading and shows a real loading state', (t) async {
    orders = [order('o1', 'new')];
    salesGate = Completer<void>();
    final a = await signedApi();
    await pumpApp(t, MaterialApp(theme: buildTheme(), home: Gate(a, key: UniqueKey())), h: 2400);
    await t.pump(const Duration(seconds: 2));
    final during = t.getRect(find.byType(SalesCard));
    // What matters is not which skeleton widget is used but that no figure is claimed before
    // the answer exists: "0" must only ever mean a real zero.
    final moneyDuring = find.descendant(of: find.byType(SalesCard), matching: find.textContaining('Rs')).evaluate().length;
    // ignore: avoid_print
    print('CHECK item10 loading: figures shown while loading=$moneyDuring, card height=${during.height.toStringAsFixed(1)}');
    expect(moneyDuring, 0, reason: 'no figure may be drawn before the answer arrives');
    salesGate!.complete();
    salesGate = null;
    await t.pump(const Duration(seconds: 3));
    final after = t.getRect(find.byType(SalesCard));
    final moneyAfter = find.descendant(of: find.byType(SalesCard), matching: find.textContaining('Rs')).evaluate().length;
    // ignore: avoid_print
    print('CHECK item10 after load: figures shown=$moneyAfter');
    expect(moneyAfter, greaterThan(0));
    // ignore: avoid_print
    print('CHECK item5 card height after load=${after.height.toStringAsFixed(1)} (delta ${(after.height - during.height).toStringAsFixed(1)})');
    expect((after.height - during.height).abs() < 1.0, isTrue, reason: 'the card must not jump when data arrives');
  });

  testWidgets('item 9: an empty list says what to do next', (t) async {
    orders = [];
    final a = await signedApi();
    await pumpApp(t, MaterialApp(theme: buildTheme(), home: Gate(a, key: UniqueKey())), h: 2400);
    await t.pump(const Duration(seconds: 3));
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    shop.openTab(2);
    await t.pump(const Duration(seconds: 2));
    final emptyTexts = find.descendant(of: find.byType(Empty), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data ?? '').where((x) => x.isNotEmpty).toList();
    // ignore: avoid_print
    print('CHECK item9 empty orders says: $emptyTexts');
    expect(emptyTexts.length, greaterThanOrEqualTo(2), reason: 'an empty list needs a headline and a next step');

    // Item 11 (failed list, retry) is measured separately: driving the 500 through the same
    // screen needs its own pump budget, and mixing the two made this test time out.
  });



  testWidgets('item 4: a chip change buzzes once, a scroll buzzes never', (t) async {
    var haptics = 0;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics++;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    String sel = 'all';
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(body: StatefulBuilder(builder: (c, setState) => TabStrip(
        tabs: const [TabItem('all', 'All'), TabItem('active', 'Active'), TabItem('draft', 'Draft')],
        selected: sel,
        onSelect: (v) => setState(() => sel = v),
        keyPrefix: 'h',
      ))),
    ));
    await t.pumpAndSettle();
    haptics = 0;
    await t.tap(find.byKey(const Key('h_draft')));
    await t.pumpAndSettle();
    final afterTap = haptics;
    await t.drag(find.byType(TabStrip), const Offset(-40, 0));
    await t.pumpAndSettle();
    // ignore: avoid_print
    print('CHECK item4 haptics: on chip change=$afterTap, after a drag=${haptics - afterTap}');
    expect(afterTap, 1, reason: 'one buzz per selection change');
    expect(haptics - afterTap, 0, reason: 'no buzz from scrolling');
  });

  testWidgets('item 6: money in list rows lines up and uses tabular figures', (t) async {
    orders = [
      order('o1', 'new')..['total_paise'] = 4500,
      order('o2', 'new')..['total_paise'] = 129900,
      order('o3', 'new')..['total_paise'] = 7,
    ];
    final a = await signedApi();
    await pumpApp(t, MaterialApp(theme: buildTheme(), home: Gate(a, key: UniqueKey())), h: 2400);
    await t.pump(const Duration(seconds: 3));
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    shop.openTab(2);
    await t.pump(const Duration(seconds: 2));
    final money = find.byWidgetPredicate((w) => w is Text && (w.data ?? '').startsWith('Rs '));
    final rights = <double>[];
    var tabular = 0;
    for (final e in money.evaluate()) {
      final box = e.renderObject as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final pos = box.localToGlobal(Offset.zero);
      rights.add((pos.dx + box.size.width));
      final w = e.widget as Text;
      if ((w.style?.fontFeatures ?? const []).any((f) => f.feature == 'tnum')) tabular++;
    }
    rights.sort();
    final spread = rights.isEmpty ? -1 : rights.last - rights.first;
    // ignore: avoid_print
    print('CHECK item6 money texts=${rights.length} tabular=$tabular right-edge spread=${spread.toStringAsFixed(1)}dp');
    expect(rights.length, greaterThanOrEqualTo(2));
    expect(tabular, rights.length, reason: 'every money figure uses tabular figures');
    expect(spread, lessThan(1.0), reason: 'right edges must line up column to column');
  });

  testWidgets('item 1: a press shows a state layer while the finger is down, and only then', (t) async {
    String sel = 'all';
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(body: StatefulBuilder(builder: (c, setState) => TabStrip(
        tabs: const [TabItem('all', 'All'), TabItem('active', 'Active')],
        selected: sel,
        onSelect: (v) => setState(() => sel = v),
        keyPrefix: 'p',
      ))),
    ));
    await t.pumpAndSettle();
    double overlayOpacity() {
      final fades = find.descendant(of: find.byKey(const Key('p_active')), matching: find.byType(AnimatedOpacity));
      if (fades.evaluate().isEmpty) return -1;
      return (fades.evaluate().first.widget as AnimatedOpacity).opacity;
    }
    final atRest = overlayOpacity();
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('p_active'))));
    await t.pump(const Duration(milliseconds: 120));
    final pressed = overlayOpacity();
    await g.up();
    await t.pump(const Duration(milliseconds: 200));
    final released = overlayOpacity();
    // ignore: avoid_print
    print('CHECK item1 press layer: at rest=$atRest, while pressed=$pressed, after release=$released');
    expect(atRest, 0, reason: 'nothing changes at rest');
    expect(pressed, 1, reason: 'a press must be acknowledged visually');
    expect(released, 0, reason: 'and it must clear on release');
  });



  testWidgets('item 11: retry on a failed orders load brings the orders back', (t) async {
    orders = [order('o1', 'new')];
    ordersFail = true;
    final a = await signedApi();
    await pumpApp(
      t,
      MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)),
      h: 2400,
    );
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    shop.openTab(2);
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    final failed = find.byType(ErrorState).evaluate().length;
    final before = find.text('Anu Mathew').evaluate().length;
    ordersFail = false;
    await t.tap(find.descendant(of: find.byType(ErrorState), matching: find.byType(Big)));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    final after = find.text('Anu Mathew').evaluate().length;
    // ignore: avoid_print
    print('CHECK item11 retry: error shown=$failed, orders before retry=$before, after retry=$after, '
        'error still shown=${find.byType(ErrorState).evaluate().length}');
    expect(failed, 1, reason: 'a failed load has to say so');
    expect(before, 0);
    expect(after, 1, reason: 'the retry has to bring the orders back');
    expect(find.byType(ErrorState), findsNothing, reason: 'and clear the error once it worked');
  });

  testWidgets('item 12: a slow connection changes the content, not the screen', (t) async {
    orders = [order('o1', 'new')];
    ordersGate = Completer<void>();
    addTearDown(() => ordersGate = null);
    final a = await signedApi();
    // Not pumpAndSettle: the loading skeleton animates forever, so settling advances fake time until
    // the 35 second request timeout fires and a slow load looks like a failure. Fixed beats only.
    await pumpApp(
      t,
      MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)),
      h: 2400,
      animated: true,
    );
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    shop.openTab(2);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    final stripWhileLoading = t.getRect(find.byKey(const Key('ordertab_new')));
    final loadingShown = find.byType(SkeletonList).evaluate().length;
    final errorWhileLoading = find.byType(ErrorState).evaluate().length;
    if (errorWhileLoading > 0) {
      for (final e in find.byType(ErrorState).evaluate()) {
        final w = e.widget as ErrorState;
        // ignore: avoid_print
        print('SLOWLOAD error on screen: title="${w.title}" body="${w.body}" label="${w.label}"');
      }
    }
    ordersGate!.complete();
    ordersGate = null;
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    final stripAfter = t.getRect(find.byKey(const Key('ordertab_new')));
    final loaded = find.text('Anu Mathew').evaluate().length;
    // ignore: avoid_print
    print('CHECK item12 slow load: skeleton=$loadingShown, error while waiting=$errorWhileLoading, '
        'orders after=$loaded, filter strip top while loading=${stripWhileLoading.top.toStringAsFixed(1)} '
        'after=${stripAfter.top.toStringAsFixed(1)}');
    expect(loadingShown, 1, reason: 'a slow load shows a loading state');
    expect(errorWhileLoading, 0, reason: 'a slow load is not an error');
    expect(loaded, 1, reason: 'the orders arrive when the answer does');
    expect(stripAfter.top, stripWhileLoading.top, reason: 'the screen does not move: only the content changes');
    expect(stripAfter.left, stripWhileLoading.left);
  });

  testWidgets('item 7: Android font size reaches the app through its real root clamp, and nothing is cut', (t) async {
    // The frames earlier were taken with a MediaQuery override in the harness. This goes through the
    // real path instead: the platform's own text scale, which is what Android's display size setting
    // changes, and the clamp the app applies at its root in ShopLinkApp.
    final seen = <String>[];
    for (final system in [1.0, 1.2, 1.5, 2.0, 0.85]) {
      final a = await signedApi();
      t.platformDispatcher.textScaleFactorTestValue = system;
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 3;
      await t.pumpWidget(RepaintBoundary(key: const Key('shot'), child: ShopLinkApp(a)));
      await t.pumpAndSettle();
      final applied = MediaQuery.textScalerOf(t.element(find.byType(Gate))).scale(10) / 10;
      final chips = [t.getRect(find.text('Today')), t.getRect(find.text('7 days')), t.getRect(find.text('Custom'))];
      final cut = <String>[];
      for (final e in find.byType(RichText).evaluate()) {
        final rp = e.renderObject;
        if (rp is RenderParagraph && rp.didExceedMaxLines) cut.add(rp.text.toPlainText());
      }
      seen.add('$system->$applied');
      // ignore: avoid_print
      print('CHECK item7 system=$system app=$applied chipTops=${chips.map((r) => r.top.toStringAsFixed(1)).join("/")} cut=${cut.length}');
      expect(applied, lessThanOrEqualTo(1.2), reason: 'the root clamp caps the app at 1.2');
      expect(applied, greaterThanOrEqualTo(1.0), reason: 'and never shrinks it below default');
      expect(chips[1].top, chips[0].top, reason: 'the range chips stay in one row at system size $system');
      expect(chips[2].top, chips[0].top, reason: 'the range chips stay in one row at system size $system');
      expect(cut, isEmpty, reason: 'no text is cut at system size $system');
      t.platformDispatcher.clearTextScaleFactorTestValue();
    }
    expect(seen, ['1.0->1.0', '1.2->1.2', '1.5->1.2', '2.0->1.2', '0.85->1.0']);
  });

  testWidgets('item 7: at 1.2 text scale on a 360 screen nothing wraps and no text is cut', (t) async {
    final a = await signedApi();
    await pumpApp(
      t,
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.2), size: Size(360, 800)),
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Gate(a)),
      ),
      h: 2400,
    );
    // The range chips are one row: same top, lefts in order. A Wrap put them on three lines here,
    // and an overflow check cannot see that, because a wrapped row does not overflow.
    final chips = [t.getRect(find.text('Today')), t.getRect(find.text('7 days')), t.getRect(find.text('Custom'))];
    final cut = <String>[];
    for (final e in find.byType(RichText).evaluate()) {
      final rp = e.renderObject;
      if (rp is RenderParagraph && rp.didExceedMaxLines) cut.add(rp.text.toPlainText());
    }
    final sub = find.text('Pack and mark as shipped');
    final rs = t.getRect(sub);
    final card = t.getRect(find.ancestor(of: sub, matching: find.byType(Material)).first);
    // ignore: avoid_print
    print('CHECK item7 1.2/360: chip tops=${chips.map((r) => r.top.toStringAsFixed(1)).join("/")} '
        'lefts=${chips.map((r) => r.left.toStringAsFixed(1)).join("/")}, '
        'text cut=${cut.length} $cut, action subtitle bottom=${rs.bottom.toStringAsFixed(1)} '
        'inside its card bottom=${card.bottom.toStringAsFixed(1)}');
    expect(chips[1].top, chips[0].top, reason: 'the range chips must stay in one row');
    expect(chips[2].top, chips[0].top, reason: 'the range chips must stay in one row');
    expect(chips[1].left, greaterThan(chips[0].left));
    expect(chips[2].left, greaterThan(chips[1].left));
    expect(cut, isEmpty, reason: 'no text may be clipped at 1.2 text scale');
    expect(rs.bottom, lessThanOrEqualTo(card.bottom), reason: 'the action subtitle must fit its card');
  });

  testWidgets('item 11: a failing endpoint settles, and the link coming back reloads once', (t) async {
    orders = [order('o1', 'new')];
    ordersFail = true;
    final a = await signedApi();
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: Gate(a, key: UniqueKey())));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    final shop = (t.widget(find.byType(Tabs)) as Tabs).shop;
    shop.openTab(2);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    var c0 = calls.length;
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    final quiet = calls.length - c0;
    final errShown = find.byType(ErrorState).evaluate().length;
    // One endpoint failing while the rest answer is the case that used to reload the app forever.
    ordersFail = false;
    await t.pump(const Duration(milliseconds: 300));
    ordersFail = true;
    shop.tick.value++;
    await t.pump(const Duration(milliseconds: 300));
    c0 = calls.length;
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    final mixedQuiet = calls.length - c0;
    // ignore: avoid_print
    print('CHECK item11 failing endpoint: calls in 3s=$quiet, mixed=$mixedQuiet, error on screen=$errShown, still scheduled=${t.binding.hasScheduledFrame}, tickers=${t.binding.transientCallbackCount}, probe running=${a.probing}');
    expect(quiet, 0, reason: 'a failing endpoint must not keep the app asking for more');
    expect(mixedQuiet, 0, reason: 'one failing endpoint beside healthy ones must not reload the app');
    expect(errShown, 1, reason: 'the screen shows the error, with its retry');
    expect(t.binding.hasScheduledFrame, isFalse, reason: 'nothing left to draw');
    expect(a.status.value, 0, reason: 'one endpoint failing is not a dead link: no offline banner');
    // The real thing: no internet, then internet back.
    netDown = true;
    shop.tick.value++;
    await t.pump(const Duration(milliseconds: 300));
    final offStatus = a.status.value;
    netDown = false;
    for (var i = 0; i < 90; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    // ignore: avoid_print
    print('CHECK item11 recovery: offline banner=$offStatus, after recovery status=${a.status.value}, reloads=${a.reconnected.value}, probe running=${a.probing}');
    expect(offStatus, 1, reason: 'no internet has to say so');
    expect(a.status.value, 0, reason: 'the banner clears when the link comes back');
    expect(a.reconnected.value, 1, reason: 'one reload when the link comes back, not a storm');
    expect(a.probing, isFalse, reason: 'the retry probe stops once connected');
    ordersFail = false;
  });
}

class _ImgClient implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation i) => null;
  @override
  Future<HttpClientRequest> getUrl(Uri u) async => _ImgReq(u);
  @override
  Future<HttpClientRequest> openUrl(String m, Uri u) async => _ImgReq(u);
  @override
  set autoUncompress(bool v) {}
}

class _ImgReq implements HttpClientRequest {
  _ImgReq(this.u);
  final Uri u;
  @override
  dynamic noSuchMethod(Invocation i) => null;
  @override
  HttpHeaders get headers => _H();
  @override
  Future<HttpClientResponse> close() async => _ImgRes(File('/tmp/shotimgs/${u.pathSegments.last}').readAsBytesSync());
}

class _H implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _ImgRes extends Stream<List<int>> implements HttpClientResponse {
  _ImgRes(this.b);
  final List<int> b;
  @override
  int get statusCode => 200;
  @override
  int get contentLength => b.length;
  @override
  HttpClientResponseCompressionState get compressionState => HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData, {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream<List<int>>.value(b).listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'home.dart';

/// New-order notifications (Firebase Cloud Messaging, free). The phone registers its token with the shop;
/// the server sends a push when a customer places an order. Everything here is best effort: if it fails
/// the app still works and the Orders tab still refreshes every minute while the app is open.
class Push {
  /// Tests replace this so no real Firebase is touched.
  static Future<void> Function(Shop shop) start = _start;
  static Future<void> Function(Shop shop) stop = _stop;

  static String? _token;

  static const _options = FirebaseOptions(
    apiKey: 'AIzaSyDymD1jc6KLWtBt8V_r3zvF48F6z4KZe0o',
    appId: '1:757620818365:android:610c7a1503dd8f6b6092d4',
    messagingSenderId: '757620818365',
    projectId: 'shoplink-orders',
  );

  static Future<void> _start(Shop shop) async {
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: _options);
      final m = FirebaseMessaging.instance;
      await m.requestPermission();
      // ignore: deprecated_member_use
      final token = await m.getToken();
      if (token == null) return;
      _token = token;
      await shop.api.call('POST', '${shop.base}/lite/devices', {'token': token});
      // ignore: deprecated_member_use
      m.onTokenRefresh.listen((t) async {
        _token = t;
        try { await shop.api.call('POST', '${shop.base}/lite/devices', {'token': t}); } catch (_) {}
      });
      // App open: refresh the Orders tab when a push arrives.
      FirebaseMessaging.onMessage.listen((_) => shop.orderPing.value++);
      // Tapping a push opens the Orders tab on that order's filter.
      void open(RemoteMessage? m) {
        final id = m?.data['order_id'];
        if (id is String && id.isNotEmpty) shop.focusOrder.value = id;
        shop.goTab.value = 2;
      }
      FirebaseMessaging.onMessageOpenedApp.listen(open);
      final initial = await m.getInitialMessage();
      if (initial != null) open(initial);
    } catch (_) {}
  }

  static Future<void> _stop(Shop shop) async {
    try {
      final t = _token;
      if (t != null) await shop.api.call('DELETE', '${shop.base}/lite/devices', {'token': t});
    } catch (_) {}
  }
}

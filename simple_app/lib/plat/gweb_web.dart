import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

/// Browser/desktop: Google sign-in in a popup. Returns the ID token, or null when the user closes the popup.
Future<String?> webGoogleIdToken(String clientId) async {
  final origin = web.window.location.origin;
  final nonce = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final url = 'https://accounts.google.com/o/oauth2/v2/auth?response_type=id_token&client_id=$clientId'
      '&redirect_uri=${Uri.encodeComponent('$origin/g.html')}&scope=${Uri.encodeComponent('openid email profile')}'
      '&nonce=$nonce&prompt=select_account';
  final pop = web.window.open(url, 'shopmate_google', 'width=500,height=640,left=200,top=80');
  if (pop == null) throw StateError('popup blocked');
  final done = Completer<String?>();
  late final JSFunction handler;
  Timer? poll;
  void finish(String? v) {
    poll?.cancel();
    web.window.removeEventListener('message', handler);
    if (!done.isCompleted) done.complete(v);
  }
  handler = ((web.MessageEvent e) {
    if (e.origin != origin) return;
    final d = e.data;
    if (d.isA<JSString>()) {
      final s = (d as JSString).toDart;
      if (s.startsWith('shopmate-google:')) {
        final p = Uri.splitQueryString(s.substring(16));
        finish(p['id_token']);
      }
    }
  }).toJS;
  web.window.addEventListener('message', handler);
  poll = Timer.periodic(const Duration(milliseconds: 600), (_) { if (pop.closed) finish(null); });
  return done.future;
}

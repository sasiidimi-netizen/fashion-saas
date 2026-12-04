import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api.dart';
import 'screens/auth.dart';
import 'screens/shell.dart';
import 'theme.dart';

const liveBase = 'https://fashion-saas.onrender.com';

// Release builds default to the live server. --dart-define=API_BASE=... is
// still available for local development, but nothing shipped may fall back
// to an emulator or LAN address.
const defaultBase = String.fromEnvironment('API_BASE', defaultValue: liveBase);

// True for loopback, emulator-host and private-LAN addresses. A stored base
// like http://10.0.2.2:3000 can never work on a real phone, so it is replaced
// with the live default on startup.
bool isDevAddress(String url) {
  final u = Uri.tryParse(url.trim());
  if (u == null) return false;
  final h = u.host;
  return h == 'localhost' ||
      h == '127.0.0.1' ||
      h == '10.0.2.2' ||
      h == '10.0.3.2' ||
      h.startsWith('192.168.') ||
      h.startsWith('10.') ||
      h.startsWith('172.16.') ||
      h.startsWith('172.17.') ||
      h.startsWith('172.18.') ||
      h.startsWith('172.19.') ||
      RegExp(r'^172\.(2\d|3[01])\.').hasMatch(h);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Edge-to-edge: the canvas runs behind the system bars; bars stay transparent.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  const s = FlutterSecureStorage();
  var base = await s.read(key: 'base') ?? defaultBase;
  if (isDevAddress(base)) {
    base = defaultBase;
    try { await s.write(key: 'base', value: base); } catch (_) {}
  }
  final api = Api(base);
  await api.restore();
  runApp(SellerApp(api));
}

class SellerApp extends StatelessWidget {
  const SellerApp(this.api, {super.key});
  final Api api;
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Seller',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.dark,
          ),
          child: api.signedIn ? AppShell(api) : LoginScreen(api),
        ),
      );
}

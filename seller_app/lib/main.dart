import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api.dart';
import 'screens/auth.dart';
import 'screens/shell.dart';
import 'theme.dart';

const defaultBase = String.fromEnvironment('API_BASE', defaultValue: 'http://10.0.2.2:3000');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const s = FlutterSecureStorage();
  final base = await s.read(key: 'base') ?? defaultBase;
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
        home: api.signedIn ? AppShell(api) : LoginScreen(api),
      );
}

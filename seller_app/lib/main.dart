import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api.dart';
import 'screens.dart';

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
  Widget build(BuildContext context) {
    const ink = Color(0xFF1C1C1A), acc = Color(0xFF1F4D3A);
    return MaterialApp(
      title: 'Seller',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: acc, surface: const Color(0xFFFAFAF7)),
        scaffoldBackgroundColor: const Color(0xFFFAFAF7),
        appBarTheme: const AppBarTheme(backgroundColor: Color(0xFFFAFAF7), foregroundColor: ink, elevation: 0, scrolledUnderElevation: 0),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), isDense: false),
        filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(48, 48), backgroundColor: acc)),
      ),
      home: api.signedIn ? HomeScreen(api) : LoginScreen(api),
    );
  }
}

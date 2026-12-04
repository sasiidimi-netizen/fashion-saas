import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'auth.dart';
import 'home.dart';
import 'i18n.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = Api(const String.fromEnvironment('API_BASE', defaultValue: liveBase));
  await api.restore();
  lang.value = await api.read('lang') ?? 'en';
  runApp(ShopLinkApp(api));
}

class ShopLinkApp extends StatelessWidget {
  const ShopLinkApp(this.api, {super.key});
  final Api api;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
        valueListenable: lang,
        builder: (_, _, _) => MaterialApp(
          title: 'Shop Link',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: api.signedIn ? Gate(api) : AuthScreen(api),
        ),
      );
}

import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'home.dart';
import 'i18n.dart';
import 'onboarding.dart';
import 'theme.dart';

final navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = Api(const String.fromEnvironment('API_BASE', defaultValue: liveBase));
  await api.restore();
  lang.value = 'en';
  api.onSessionEnded = () {
    final n = navKey.currentState;
    if (n == null) return;
    n.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => OnboardingScreen(api, startSignin: true)), (_) => false);
    final c = navKey.currentContext;
    if (c != null) toast(c, errText('unauthorized'));
  };
  runApp(ShopLinkApp(api));
}

class ShopLinkApp extends StatelessWidget {
  const ShopLinkApp(this.api, {super.key});
  final Api api;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
        valueListenable: lang,
        builder: (_, _, _) => MaterialApp(
          navigatorKey: navKey,
          title: 'Shopmate',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          scrollBehavior: const ShopScroll(),
          home: api.signedIn ? Gate(api) : OnboardingScreen(api),
        ),
      );
}

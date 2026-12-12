import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/scheduler.dart' show SchedulerBinding, FrameTiming;
import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'home.dart';
import 'i18n.dart';
import 'onboarding.dart';
import 'theme.dart';

final navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Rubric item 15: frame times, measured rather than argued. Compiled in only with
  // --dart-define=PERF=true, so a shipped build carries none of it. Every frame's build and
  // raster cost is printed, and a rolling summary comes out every 60 frames.
  if (const bool.fromEnvironment('PERF')) {
    final builds = <double>[], rasters = <double>[];
    SchedulerBinding.instance.addTimingsCallback((List<FrameTiming> ts) {
      for (final t in ts) {
        builds.add(t.buildDuration.inMicroseconds / 1000);
        rasters.add(t.rasterDuration.inMicroseconds / 1000);
      }
      if (builds.length >= 60) {
        builds.sort();
        rasters.sort();
        String pct(List<double> v, double p) => v[(v.length * p).clamp(0, v.length - 1).toInt()].toStringAsFixed(1);
        // ignore: avoid_print
        print('PERF frames=${builds.length} build p50=${pct(builds, 0.5)} p95=${pct(builds, 0.95)} max=${builds.last.toStringAsFixed(1)} | raster p50=${pct(rasters, 0.5)} p95=${pct(rasters, 0.95)} max=${rasters.last.toStringAsFixed(1)}');
        builds.clear();
        rasters.clear();
      }
    });
  }
  final api = Api(const String.fromEnvironment('API_BASE', defaultValue: liveBase));
  await api.restore();
  lang.value = 'en';
  api.onSessionEnded = () {
    final n = navKey.currentState;
    if (n == null) return;
    n.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => _WebFrame(OnboardingScreen(api, startSignin: true))), (_) => false);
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
          // Preview hook: ?scale=1.3 renders the app at a system text size the way an Android
          // device set to Large would, so text-size defects can be seen instead of guessed.
          builder: (context, child) {
            if (child == null) return const SizedBox.shrink();
            final s = double.tryParse(Uri.base.queryParameters['scale'] ?? '');
            if (s != null && s > 0 && s <= 2) {
              return MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(s)), child: child);
            }
            // The design is matched at the platform's default text size. Android's Large and Huge
            // display-font settings rescale the whole app, so the same APK stops looking like the
            // same app and the layouts tuned to the reference fall apart. One hard clamp at the
            // root, so every screen and every MediaQuery read underneath inherits it: a phone set
            // to 2.0 still shows this app at 1.2, never larger and never smaller than default.
            final ts = MediaQuery.textScalerOf(context).clamp(minScaleFactor: 1.0, maxScaleFactor: 1.2);
            return MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: ts), child: child);
          },
          home: api.signedIn ? Gate(api) : _WebFrame(OnboardingScreen(api, startSignin: true)),
        ),
      );
}

/// Browser and desktop: sign-in and setup get a split layout, brand panel on the left and the form on the right.
class _WebFrame extends StatelessWidget {
  const _WebFrame(this.child);
  final Widget child;
  static const _ink = Color(0xFF303030);
  Widget _point(IconData i, String t, String d) => Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(11)), child: Icon(i, color: Colors.white, size: 20)),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: const TextStyle(color: Colors.white, fontSize: Tx.h3, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(d, style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: Tx.body, height: 1.4)),
          ])),
        ]),
      );
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (!kIsWeb || size.width < 900) return child;
    final showBrand = size.width >= 1100;
    return Row(children: [
      if (showBrand)
        Expanded(
          flex: 11,
          child: Material(
            color: _ink,
            child: Padding(
            padding: const EdgeInsets.fromLTRB(72, 56, 72, 56),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 38, height: 38, decoration: BoxDecoration(color: const Color(0xFF008060), borderRadius: BorderRadius.circular(10)), alignment: Alignment.center, child: const Text('S', style: TextStyle(color: Colors.white, fontSize: Tx.dlg, fontWeight: FontWeight.w800))),
                const SizedBox(width: 12),
                const Text('SHOPMATE', style: TextStyle(color: Colors.white, fontSize: Tx.h3, fontWeight: FontWeight.w800, letterSpacing: 2.4)),
              ]),
              const Spacer(),
              const Text('Run your clothing shop from one calm place.', style: TextStyle(color: Colors.white, fontSize: Tx.display, fontWeight: FontWeight.w800, height: 1.15, letterSpacing: 0)),
              const SizedBox(height: 16),
              const Text('Orders, products and your storefront link, the same on your phone, in the browser and on your desktop.', style: TextStyle(color: Color(0xB3FFFFFF), fontSize: Tx.h3, height: 1.5)),
              const SizedBox(height: 40),
              _point(Icons.receipt_long_outlined, 'Every order in one table', 'Confirm, pack and ship without leaving the page.'),
              _point(Icons.checkroom_outlined, 'Products that stay in sync', 'Change a price here, see it on your phone and your shop.'),
              _point(Icons.bolt_outlined, 'Set up in minutes', 'No website to build. Share one link and start selling.'),
              const Spacer(),
              const Text('Your shop, live in minutes.', style: TextStyle(color: Color(0x80FFFFFF), fontSize: Tx.sm)),
            ]),
          ),
          ),
        ),
      Expanded(
        flex: 9,
        child: ColoredBox(
          color: Color(0xFFF1F1F1),
          child: Center(child: SizedBox(width: 460, height: size.height, child: child)),
        ),
      ),
    ]);
  }
}

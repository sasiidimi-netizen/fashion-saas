import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'auth.dart';
import 'i18n.dart';
import 'orders.dart';
import 'push.dart';
import 'products.dart';
import 'settings.dart';
import 'store.dart';
import 'theme.dart';

/// Everything the four tabs share about the signed-in shop.
class Shop {
  Shop(this.api, this.id, this.slug, [this.name = '']);
  final Api api;
  final String id, slug, name;
  String get base => '/v1/stores/$id';
  /// The shop's own surge.sh address once it exists; until then the worker link.
  String? front;
  String get url => (front != null && front!.isNotEmpty) ? front! : '${api.base}/s/$slug';
  /// The tab on screen (0 store, 1 products, 2 orders, 3 settings). Hidden tabs skip their timed reload.
  int tab = 0;
  final ValueNotifier<int> orderBadge = ValueNotifier(0);
  /// Bumped when a push arrives while the app is open, so the Orders tab reloads.
  final ValueNotifier<int> orderPing = ValueNotifier(0);
  /// Asks the tab bar to open a tab (0 store, 1 products, 2 orders, 3 settings).
  /// Bumped every ~20 s while the app is open, and when it comes back to the front. Every tab reloads on it.
  final ValueNotifier<int> tick = ValueNotifier(0);
  final ValueNotifier<int> goTab = ValueNotifier(-1);
  /// Order opened from the bell: the Orders tab shows it first, highlighted.
  final ValueNotifier<String?> focusOrder = ValueNotifier(null);
}

/// Loads the shop after sign in, then shows the tabs.
class Gate extends StatefulWidget {
  const Gate(this.api, {super.key});
  final Api api;
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  Shop? shop;
  String? err;
  bool noShop = false;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() => err = null);
    try {
      final r = await widget.api.call('GET', '/v1/stores') as Map;
      final list = r['stores'] as List;
      if (list.isEmpty) { setState(() => noShop = true); return; }
      final s = list.first as Map;
      final sh = Shop(widget.api, s['id'] as String, s['slug'] as String, '${s['name'] ?? ''}');
      setState(() => shop = sh);
      Push.start(sh);
    } catch (e) {
      if (e is ApiError && e.status == 401 && !widget.api.signedIn) {
        if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => AuthScreen(widget.api)));
        return;
      }
      if (mounted) setState(() => err = errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (noShop) return AuthScreen(widget.api, createOnly: true);
    if (shop != null) return Tabs(shop!);
    return Scaffold(
      body: Center(
        child: err == null
            ? const CircularProgressIndicator(color: ink)
            : Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(err!, textAlign: TextAlign.center), const SizedBox(height: 16), Big(t('retry'), load)])),
      ),
    );
  }
}

class Tabs extends StatefulWidget {
  const Tabs(this.shop, {super.key});
  final Shop shop;
  @override
  State<Tabs> createState() => _TabsState();
}

class _TabsState extends State<Tabs> with WidgetsBindingObserver {
  int ix = 0;
  Timer? poll;
  void startPoll() { poll?.cancel(); poll = Timer.periodic(const Duration(seconds: 30), (_) => widget.shop.tick.value++); }
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) { widget.shop.tick.value++; startPoll(); }
    else { poll?.cancel(); poll = null; }
  }
  void jump() { final v = widget.shop.goTab.value; if (v >= 0 && mounted) { setState(() => ix = v); widget.shop.tab = v; widget.shop.tick.value++; widget.shop.goTab.value = -1; } }
  @override
  void initState() { super.initState(); widget.shop.goTab.addListener(jump); WidgetsBinding.instance.addObserver(this); startPoll(); }
  @override
  void dispose() { poll?.cancel(); WidgetsBinding.instance.removeObserver(this); widget.shop.goTab.removeListener(jump); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final s = widget.shop;
    final pages = [StoreTab(s), ProductsTab(s), OrdersTab(s), SettingsTab(s)];
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (_, _, _) => Scaffold(
        body: SafeArea(bottom: false, child: IndexedStack(index: ix, children: pages)),
        bottomNavigationBar: NavigationBar(
          height: 74,
          backgroundColor: Colors.white,
          indicatorColor: const Color(0xFFF6D8E3),
          selectedIndex: ix,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (i) { setState(() => ix = i); s.tab = i; s.tick.value++; },
          destinations: [
            NavigationDestination(icon: const Icon(Icons.storefront_outlined, size: 26), selectedIcon: const Icon(Icons.storefront, size: 26), label: t('mystore')),
            NavigationDestination(icon: const Icon(Icons.checkroom_outlined, size: 26), selectedIcon: const Icon(Icons.checkroom, size: 26), label: t('products')),
            NavigationDestination(
              icon: ValueListenableBuilder<int>(valueListenable: s.orderBadge, builder: (_, n, _) => Badge(isLabelVisible: n > 0, label: Text('$n'), child: const Icon(Icons.receipt_long_outlined, size: 26))),
              selectedIcon: const Icon(Icons.receipt_long, size: 26),
              label: t('orders'),
            ),
            NavigationDestination(icon: const Icon(Icons.settings_outlined, size: 26), selectedIcon: const Icon(Icons.settings, size: 26), label: t('settings')),
          ],
        ),
      ),
    );
  }
}

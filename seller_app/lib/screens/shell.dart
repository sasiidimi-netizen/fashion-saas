import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'auth.dart';
import 'home.dart';
import 'orders.dart';
import 'products.dart';
import 'store_tab.dart';
import 'more.dart';
import 'create_store.dart';

/// What every tab needs: the API, the active store and ways to switch tabs or refresh.
class Ctx {
  Ctx(this.api, this.store, this.reload, this.goTab, this.logout);
  final Api api;
  final Map store;
  final Future<void> Function() reload;
  final void Function(int tab, {String? ordersFilter}) goTab;
  final Future<void> Function() logout;
  String get base => '/v1/stores/${store['id']}';
  bool get published => store['status'] == 'published';
  bool get paused => store['status'] == 'paused';
  String get publicUrl => '${api.baseUrl}/s/${store['slug']}';
}

class AppShell extends StatefulWidget {
  const AppShell(this.api, {super.key});
  final Api api;
  @override
  State<AppShell> createState() => _ShellState();
}

class _ShellState extends State<AppShell> {
  Map? store;
  bool loading = true, creating = false;
  String? loadErr;
  int tab = 0;
  String? ordersFilter;
  int ordersKey = 0;
  Api get api => widget.api;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    if (store == null) setState(() { loading = true; loadErr = null; });
    try {
      final r = await api.call('GET', '/v1/stores');
      final list = r['stores'] as List;
      creating = list.isEmpty;
      if (list.isNotEmpty) {
        final first = list.first as Map;
        final detail = await api.call('GET', '/v1/stores/${first['id']}') as Map;
        store = {...first, ...detail};
        // a draft store with an unfinished wizard resumes setup (save and continue later)
        if (store!['status'] == 'draft' && (store!['wizard_progress'] as num? ?? 0) < 8) creating = true;
      }
      loadErr = null;
    } catch (e) {
      if (!api.signedIn && mounted) { toLogin(); return; }
      if (store == null) loadErr = friendly(e);
    }
    if (mounted) setState(() => loading = false);
  }

  void toLogin() => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => LoginScreen(api)));
  Future<void> logout() async { await api.logout(); if (mounted) toLogin(); }

  void goTab(int t, {String? ordersFilter}) => setState(() {
        tab = t;
        if (ordersFilter != null) { this.ordersFilter = ordersFilter; ordersKey++; }
      });

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator(color: T.primary)));
    if (loadErr != null) return Scaffold(body: SafeArea(child: ErrorState(loadErr!, onRetry: load)));
    if (creating) return CreateStoreScreen(api, onDone: load, onLogout: logout, existing: store);
    final ctx = Ctx(api, store!, load, goTab, logout);
    final pages = <Widget>[
      HomeTab(ctx),
      OrdersTab(ctx, key: ValueKey('o$ordersKey'), initialFilter: ordersFilter ?? 'all'),
      ProductsTab(ctx),
      StoreTab(ctx),
      MoreTab(ctx),
    ];
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: T.border))),
        child: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long_rounded), label: 'Orders'),
            NavigationDestination(icon: Icon(Icons.checkroom_outlined), selectedIcon: Icon(Icons.checkroom_rounded), label: 'Products'),
            NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront_rounded), label: 'Store'),
            NavigationDestination(icon: Icon(Icons.menu_rounded), selectedIcon: Icon(Icons.menu_rounded), label: 'More'),
          ],
        ),
      ),
    );
  }
}

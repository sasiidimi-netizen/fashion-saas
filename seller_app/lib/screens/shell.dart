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
import 'lite.dart';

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
    if (creating && store == null) return ChooseModeScreen(api, onDone: load, onLogout: logout);
    if (creating) return CreateStoreScreen(api, onDone: load, onLogout: logout, existing: store);
    if (store!['lite'] == true) return LiteShell(api, store!, logout: logout, reload: load);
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
      bottomNavigationBar: _NavBar(tab: tab, onSelect: (i) => setState(() => tab = i)),
    );
  }
}

/// Five-destination bar: hairline top border, ink icons, a short lime marker
/// above the selected item (the Studio Signal signature), 11 px labels.
class _NavBar extends StatelessWidget {
  const _NavBar({required this.tab, required this.onSelect});
  final int tab;
  final ValueChanged<int> onSelect;

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Orders'),
    (Icons.checkroom_outlined, Icons.checkroom_rounded, 'Products'),
    (Icons.storefront_outlined, Icons.storefront_rounded, 'Store'),
    (Icons.menu_rounded, Icons.menu_rounded, 'More'),
  ];

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: T.surface, border: Border(top: BorderSide(color: T.line))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(child: _NavItem(
                  icon: _items[i].$1, selectedIcon: _items[i].$2, label: _items[i].$3,
                  selected: tab == i, onTap: () => onSelect(i),
                )),
            ]),
          ),
        ),
      );
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.selectedIcon, required this.label, required this.selected, required this.onTap});
  final IconData icon, selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? T.ink : T.muted;
    return InkWell(
      onTap: onTap,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 22, height: 3,
          decoration: BoxDecoration(color: selected ? T.signal : Colors.transparent, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(height: 5),
        Icon(selected ? selectedIcon : icon, size: 24, color: color),
        const SizedBox(height: 3),
        Text(label, style: TextStyle(fontFamily: T.family, fontSize: 11, height: 1.2,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: color)),
      ]),
    );
  }
}

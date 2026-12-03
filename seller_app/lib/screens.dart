import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api.dart';

void toast(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

/// Runs an API action, shows a friendly error, returns null on failure.
Future<T?> guard<T>(BuildContext c, Future<T> Function() f) async {
  try {
    return await f();
  } catch (e) {
    if (c.mounted) toast(c, friendly(e));
    return null;
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen(this.api, {super.key});
  final Api api;
  @override
  State<LoginScreen> createState() => _LoginState();
}

class _LoginState extends State<LoginScreen> {
  final em = TextEditingController(), pw = TextEditingController();
  late final server = TextEditingController(text: widget.api.baseUrl);
  bool busy = false;
  String? err;

  Future<void> go(bool register) async {
    final email = em.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) return setState(() => err = 'Enter a valid email.');
    if (pw.text.length < 10) return setState(() => err = 'Password needs at least 10 characters.');
    setState(() { busy = true; err = null; });
    widget.api.baseUrl = server.text.trim().replaceAll(RegExp(r'/+$'), '');
    try { await const FlutterSecureStorage().write(key: 'base', value: widget.api.baseUrl); } catch (_) {}
    try {
      register ? await widget.api.register(email, pw.text) : await widget.api.login(email, pw.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => HomeScreen(widget.api)));
    } catch (e) {
      if (mounted) setState(() { busy = false; err = friendly(e); });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Seller')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Sign in or create an account', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          TextField(controller: em, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
          const SizedBox(height: 12),
          TextField(controller: pw, obscureText: true, decoration: const InputDecoration(labelText: 'Password (10+ characters)')),
          const SizedBox(height: 12),
          ExpansionTile(title: const Text('Server address'), children: [TextField(controller: server, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'API address'))]),
          ValueListenableBuilder<String?>(valueListenable: widget.api.status, builder: (_, v, __) => v == null ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(v))),
          if (err != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(err!, style: const TextStyle(color: Colors.red))),
          const SizedBox(height: 8),
          FilledButton(onPressed: busy ? null : () => go(false), child: busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Sign in')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: busy ? null : () => go(true), child: const Text('Create account')),
        ]),
      );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen(this.api, {super.key});
  final Api api;
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  Map? store;
  bool loading = true, creating = false;
  String? loadErr;
  Api get api => widget.api;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; loadErr = null; });
    try {
      final r = await api.call('GET', '/v1/stores');
      final list = r['stores'] as List;
      store = list.isEmpty ? null : list.first as Map;
      creating = list.isEmpty;
      if (store != null) store = {...store!, ...(await api.call('GET', '/v1/stores/${store!['id']}') as Map)};
    } catch (e) {
      if (!api.signedIn && mounted) { Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => LoginScreen(api))); return; }
      loadErr = friendly(e);
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> logout() async {
    await api.logout();
    if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => LoginScreen(api)));
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (loadErr != null) return Scaffold(appBar: AppBar(title: const Text('Seller')), body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(loadErr!), const SizedBox(height: 12), FilledButton(onPressed: load, child: const Text('Retry'))])));
    if (creating) return CreateStoreScreen(api, onDone: load, onLogout: logout);
    final s = store!, base = '/v1/stores/${s['id']}';
    final published = s['status'] == 'published';
    return Scaffold(
      appBar: AppBar(title: Text(s['name']), actions: [IconButton(tooltip: 'Log out', onPressed: logout, icon: const Icon(Icons.logout))]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(published ? 'Store is live' : 'Store is a draft', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('${api.baseUrl}/s/${s['slug']}', style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 10),
          FilledButton(onPressed: () async {
            final r = await guard(context, () => api.call('PATCH', '$base/settings', {'status': published ? 'draft' : 'published'}));
            if (r != null) load();
          }, child: Text(published ? 'Unpublish' : 'Publish store')),
        ]))),
        ListTile(leading: const Icon(Icons.receipt_long), title: const Text('Orders'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => OrdersScreen(api, base)))),
        ListTile(leading: const Icon(Icons.checkroom), title: const Text('Products and stock'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductsScreen(api, base)))),
        ListTile(leading: const Icon(Icons.local_shipping), title: const Text('Shipping and cash on delivery'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(api, base)))),
      ]),
    );
  }
}

class CreateStoreScreen extends StatefulWidget {
  const CreateStoreScreen(this.api, {super.key, required this.onDone, required this.onLogout});
  final Api api;
  final VoidCallback onDone, onLogout;
  @override
  State<CreateStoreScreen> createState() => _CreateState();
}

class _CreateState extends State<CreateStoreScreen> {
  final n = TextEditingController(), s = TextEditingController();
  String? err;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Create your store'), actions: [IconButton(onPressed: widget.onLogout, icon: const Icon(Icons.logout))]),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: n, decoration: const InputDecoration(labelText: 'Store name')),
          const SizedBox(height: 12),
          TextField(controller: s, decoration: const InputDecoration(labelText: 'Web address (a-z, 0-9, dashes)', helperText: 'Customers will visit /s/your-address')),
          if (err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err!, style: const TextStyle(color: Colors.red))),
          const SizedBox(height: 16),
          FilledButton(onPressed: () async {
            final slug = s.text.trim().toLowerCase();
            if (n.text.trim().length < 2 || !RegExp(r'^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$').hasMatch(slug)) return setState(() => err = 'Use a name and a 3-40 character address of a-z, 0-9 and dashes.');
            try { await widget.api.call('POST', '/v1/stores', {'name': n.text.trim(), 'slug': slug}); widget.onDone(); } catch (e) { setState(() => err = friendly(e)); }
          }, child: const Text('Create store')),
        ]),
      );
}

const next = {'new': ['confirmed', 'cancelled'], 'confirmed': ['packed', 'cancelled'], 'packed': ['shipped', 'cancelled'], 'shipped': ['delivered'], 'delivered': <String>[], 'cancelled': <String>[]};

class OrdersScreen extends StatefulWidget {
  const OrdersScreen(this.api, this.base, {super.key});
  final Api api;
  final String base;
  @override
  State<OrdersScreen> createState() => _OrdersState();
}

class _OrdersState extends State<OrdersScreen> {
  List orders = [];
  bool loading = true;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    final r = await guard(context, () => widget.api.call('GET', '${widget.base}/orders'));
    if (mounted) setState(() { orders = r?['orders'] ?? orders; loading = false; });
  }
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Orders')),
        body: loading ? const Center(child: CircularProgressIndicator()) : RefreshIndicator(onRefresh: load, child: orders.isEmpty
            ? ListView(children: const [Padding(padding: EdgeInsets.all(32), child: Text('No orders yet. Publish your store and share the link.'))])
            : ListView(children: [for (final o in orders) ListTile(
                title: Text('#${o['number']} ${o['customer_name']}'),
                subtitle: Text('${o['status']} · ${(o['payment_method'] as String).toUpperCase()} ${o['payment_status']}'),
                trailing: Text(rupees(int.parse('${o['total_paise']}'))),
                onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderScreen(widget.api, widget.base, o['id']))); load(); })])),
      );
}

class OrderScreen extends StatefulWidget {
  const OrderScreen(this.api, this.base, this.id, {super.key});
  final Api api;
  final String base, id;
  @override
  State<OrderScreen> createState() => _OrderState();
}

class _OrderState extends State<OrderScreen> {
  Map? o;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    final r = await guard(context, () => widget.api.call('GET', '${widget.base}/orders/${widget.id}'));
    if (mounted) setState(() => o = r ?? o);
  }
  Future<void> move(String to) async {
    if (to == 'cancelled') {
      final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: const Text('Cancel this order?'), content: const Text('Reserved stock goes back on sale.'), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Cancel order'))]));
      if (ok != true) return;
    }
    final r = await guard(context, () => widget.api.call('POST', '${widget.base}/orders/${widget.id}/transition', {'to': to}));
    if (r != null) load();
  }
  @override
  Widget build(BuildContext context) {
    final d = o;
    if (d == null) return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    final a = d['address'] as Map;
    return Scaffold(
      appBar: AppBar(title: Text('Order #${d['number']}')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(d['status'].toString().toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        Text('${(d['payment_method'] as String).toUpperCase()} · payment ${d['payment_status']}'),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(12), child: Text('${d['customer_name']}\n${d['customer_phone']}\n${a['line1']}, ${a['city']}, ${a['state']} ${a['pincode']}'))),
        for (final i in d['items'] as List) ListTile(dense: true, title: Text('${i['title']} ${i['size']} ${i['colour']} × ${i['qty']}'), trailing: Text(rupees(int.parse('${i['unit_price_paise']}') * (i['qty'] as int)))),
        ListTile(dense: true, title: const Text('Shipping + COD fee'), trailing: Text(rupees(int.parse('${d['shipping_paise']}') + int.parse('${d['fee_paise']}')))),
        ListTile(title: const Text('Total', style: TextStyle(fontWeight: FontWeight.w700)), trailing: Text(rupees(int.parse('${d['total_paise']}')), style: const TextStyle(fontWeight: FontWeight.w700))),
        const SizedBox(height: 8),
        for (final t in next[d['status']]!) Padding(padding: const EdgeInsets.only(bottom: 8), child: t == 'cancelled' ? OutlinedButton(onPressed: () => move(t), child: const Text('Cancel order')) : FilledButton(onPressed: () => move(t), child: Text('Mark $t'))),
      ]),
    );
  }
}

class ProductsScreen extends StatefulWidget {
  const ProductsScreen(this.api, this.base, {super.key});
  final Api api;
  final String base;
  @override
  State<ProductsScreen> createState() => _ProductsState();
}

class _ProductsState extends State<ProductsScreen> {
  List items = [];
  bool loading = true;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    final r = await guard(context, () => widget.api.call('GET', '${widget.base}/products'));
    if (mounted) setState(() { items = r?['products'] ?? items; loading = false; });
  }
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Products')),
        floatingActionButton: FloatingActionButton.extended(onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => NewProductScreen(widget.api, widget.base))); load(); }, icon: const Icon(Icons.add), label: const Text('Add product')),
        body: loading ? const Center(child: CircularProgressIndicator()) : RefreshIndicator(onRefresh: load, child: items.isEmpty
            ? ListView(children: const [Padding(padding: EdgeInsets.all(32), child: Text('No products yet. Tap Add product.'))])
            : ListView(children: [for (final p in items) ListTile(title: Text(p['title']), subtitle: Text('${p['status']} · ${p['available']} in stock'), trailing: Text(rupees(int.parse('${p['price_paise']}'))),
                onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => ProductScreen(widget.api, widget.base, p['id']))); load(); })])),
      );
}

class NewProductScreen extends StatefulWidget {
  const NewProductScreen(this.api, this.base, {super.key});
  final Api api;
  final String base;
  @override
  State<NewProductScreen> createState() => _NewProductState();
}

class _NewProductState extends State<NewProductScreen> {
  final t = TextEditingController(), d = TextEditingController(), p = TextEditingController();
  bool active = true;
  String? err;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('New product')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: t, decoration: const InputDecoration(labelText: 'Title')),
          const SizedBox(height: 12),
          TextField(controller: d, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 12),
          TextField(controller: p, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price (₹)')),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Visible in store'), value: active, onChanged: (v) => setState(() => active = v)),
          if (err != null) Text(err!, style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 8),
          FilledButton(onPressed: () async {
            final paise = parseRupees(p.text);
            if (t.text.trim().isEmpty || paise == null) return setState(() => err = 'Enter a title and a valid price.');
            try {
              final r = await widget.api.call('POST', '${widget.base}/products', {'title': t.text.trim(), 'description': d.text.trim(), 'price_paise': paise, 'status': active ? 'active' : 'draft'});
              if (!context.mounted) return;
              Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ProductScreen(widget.api, widget.base, r['id'])));
            } catch (e) { setState(() => err = friendly(e)); }
          }, child: const Text('Save and add sizes')),
        ]),
      );
}

class ProductScreen extends StatefulWidget {
  const ProductScreen(this.api, this.base, this.id, {super.key});
  final Api api;
  final String base, id;
  @override
  State<ProductScreen> createState() => _ProductState();
}

class _ProductState extends State<ProductScreen> {
  Map? p;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    final r = await guard(context, () => widget.api.call('GET', '${widget.base}/products/${widget.id}'));
    if (mounted) setState(() => p = r ?? p);
  }
  Future<int?> askQty(String title) async {
    final c = TextEditingController(text: '1');
    final v = await showDialog<int>(context: context, builder: (x) => AlertDialog(title: Text(title), content: TextField(controller: c, keyboardType: TextInputType.number, autofocus: true), actions: [TextButton(onPressed: () => Navigator.pop(x), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(x, int.tryParse(c.text)), child: const Text('OK'))]));
    return (v == null || v < 1 || v > 100000) ? null : v;
  }
  Future<void> adjust(Map v, int sign) async {
    final n = await askQty(sign > 0 ? 'How many to add?' : 'How many to remove?');
    if (n == null) return;
    final r = await guard(context, () => widget.api.call('POST', '${widget.base}/variants/${v['id']}/stock', {'delta': sign * n, 'reason': sign > 0 ? 'restock' : 'correction'}));
    if (r != null) load();
  }
  Future<void> addVariant() async {
    final sku = TextEditingController(), size = TextEditingController(), col = TextEditingController(), q = TextEditingController(text: '0');
    final ok = await showDialog<bool>(context: context, builder: (x) => AlertDialog(title: const Text('Add size / colour'), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextField(controller: sku, decoration: const InputDecoration(labelText: 'SKU')), TextField(controller: size, decoration: const InputDecoration(labelText: 'Size (M)')),
      TextField(controller: col, decoration: const InputDecoration(labelText: 'Colour')), TextField(controller: q, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Starting stock'))])),
      actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('Add'))]));
    if (ok != true) return;
    if (sku.text.trim().isEmpty) { toast(context, 'SKU is required.'); return; }
    final r = await guard(context, () => widget.api.call('POST', '${widget.base}/products/${widget.id}/variants', {'sku': sku.text.trim(), 'size': size.text.trim(), 'colour': col.text.trim(), 'initial_stock': int.tryParse(q.text) ?? 0}));
    if (r != null) load();
  }
  Future<void> toggle() async {
    final d = p!;
    final r = await guard(context, () => widget.api.call('PATCH', '${widget.base}/products/${widget.id}', {'version': d['version'], 'status': d['status'] == 'active' ? 'draft' : 'active'}));
    if (r != null) load();
  }
  @override
  Widget build(BuildContext context) {
    final d = p;
    if (d == null) return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: Text(d['title'])),
      floatingActionButton: FloatingActionButton.extended(onPressed: addVariant, icon: const Icon(Icons.add), label: const Text('Add size')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(rupees(int.parse('${d['price_paise']}')), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Visible in store'), value: d['status'] == 'active', onChanged: (_) => toggle()),
        const Divider(),
        if ((d['variants'] as List).isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No sizes yet. Add a size so customers can order.')),
        for (final v in d['variants'] as List) ListTile(
          title: Text('${v['sku']}  ${v['size']} ${v['colour']}'),
          subtitle: Text('${v['on_hand']} on hand, ${v['reserved']} reserved'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [IconButton(tooltip: 'Remove stock', onPressed: () => adjust(v, -1), icon: const Icon(Icons.remove_circle_outline)), IconButton(tooltip: 'Add stock', onPressed: () => adjust(v, 1), icon: const Icon(Icons.add_circle_outline))]),
          onLongPress: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LedgerScreen(widget.api, widget.base, v['id'], '${v['sku']}'))),
        ),
        const Padding(padding: EdgeInsets.only(top: 8), child: Text('Long-press a size to see its stock history.', style: TextStyle(color: Colors.black54))),
        const SizedBox(height: 80),
      ]),
    );
  }
}

class LedgerScreen extends StatelessWidget {
  const LedgerScreen(this.api, this.base, this.vid, this.sku, {super.key});
  final Api api;
  final String base, vid, sku;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Stock history $sku')),
        body: FutureBuilder(future: api.call('GET', '$base/variants/$vid/ledger'), builder: (c, s) {
          if (s.hasError) return Center(child: Text(friendly(s.error!)));
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final e = (s.data as Map)['entries'] as List;
          return ListView(children: [for (final x in e) ListTile(dense: true, title: Text('${x['delta'] > 0 ? '+' : ''}${x['delta']}  ${x['reason']}'), subtitle: Text('${x['at']}'), trailing: Text('= ${x['balance_after']}'))]);
        }),
      );
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen(this.api, this.base, {super.key});
  final Api api;
  final String base;
  @override
  State<SettingsScreen> createState() => _SettingsState();
}

class _SettingsState extends State<SettingsScreen> {
  final ship = TextEditingController(text: '0'), fee = TextEditingController(text: '0');
  bool cod = true;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Shipping and COD')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: ship, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Flat shipping (₹)')),
          const SizedBox(height: 12),
          TextField(controller: fee, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Cash on delivery fee (₹)')),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Allow cash on delivery'), value: cod, onChanged: (v) => setState(() => cod = v)),
          const Text('Online payments and courier booking need provider accounts and are not active yet.', style: TextStyle(color: Colors.black54)),
          const SizedBox(height: 16),
          FilledButton(onPressed: () async {
            final s = parseRupees(ship.text), f = parseRupees(fee.text);
            if (s == null || f == null) return toast(context, 'Enter valid amounts.');
            final r = await guard(context, () => widget.api.call('PATCH', '${widget.base}/settings', {'shipping_flat_paise': s, 'cod_fee_paise': f, 'cod_enabled': cod}));
            if (r != null && context.mounted) toast(context, 'Saved');
          }, child: const Text('Save')),
        ]),
      );
}

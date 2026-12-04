import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';

String rs(num paise) => 'Rs ${(paise / 100).toStringAsFixed(paise % 100 == 0 ? 0 : 2)}';
const swatchesAll = [0xFF1B6B4F, 0xFFC62828, 0xFFAD1457, 0xFF6A1B9A, 0xFF4527A0, 0xFF1565C0, 0xFF00796B, 0xFF2E7D32, 0xFF827717, 0xFFE65100, 0xFF5D4037, 0xFF263238];
String hexOf(int v) => '#${(v & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Home: week sales, today numbers, top products, 7 day trend, recent orders, start-selling checklist.
class LiteHome extends StatefulWidget {
  const LiteHome(this.api, this.base, this.ov, this.go, {super.key, this.newOrders = 0, this.logout});
  final int newOrders;
  final Future<void> Function()? logout;
  final Api api;
  final String base;
  final Map ov;
  final void Function(int tab, [String? sub]) go;
  @override
  State<LiteHome> createState() => _LiteHomeState();
}

class _LiteHomeState extends State<LiteHome> {
  Map? d;
  String? err;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final j = await widget.api.call('GET', '${widget.base}/lite/dashboard') as Map; if (mounted) setState(() { d = j; err = null; }); }
    catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  static const _labels = {
    'products': ['Add your products', 'Photos, price and sizes', 2],
    'brand': ['Add your logo and cover', 'Makes your store look real', 6],
    'payments': ['Say how customers pay', 'A short payment note', 7],
    'zones': ['Set delivery areas', 'Name and fee per area', 7],
    'share': ['Share your store link', 'Send it on WhatsApp', 3],
    'hours': ['Opening hours', 'Optional', 7],
  };

  @override
  Widget build(BuildContext context) {
    if (err != null && d == null) return ErrorState(err!, onRetry: load);
    if (d == null) return const Center(child: CircularProgressIndicator(color: T.primary));
    final x = d!;
    final trend = (x['trend'] as List).map((e) => (e['n'] as num).toInt()).toList();
    final mx = trend.fold<int>(1, (a, b) => b > a ? b : a);
    final list = (x['checklist'] as List);
    final left = list.where((c) => c['done'] != true).toList();
    final st = widget.ov['store'] as Map;
    final h = DateTime.now().hour;
    final greet = h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
    final published = '${st['status']}' == 'published';
    final nm = '${st['name']}';
    return Scaffold(body: SafeArea(child: RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s12, T.inset, T.s24), children: [
      Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(nm, style: T.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis), const SizedBox(height: 2),
          Pill(published ? 'Live' : 'Paused', tone: published ? Tone.success : Tone.warning, icon: published ? Icons.circle : Icons.pause_circle_outline_rounded),
        ])),
        IconButton(tooltip: 'New orders', onPressed: () => widget.go(1), icon: Badge(isLabelVisible: widget.newOrders > 0, label: Text('${widget.newOrders}'), child: const Icon(Icons.notifications_outlined))),
        PopupMenuButton<String>(tooltip: 'Account', offset: const Offset(0, 48), color: T.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rInput)),
          onSelected: (v) { if (v == 'out') widget.logout?.call(); },
          itemBuilder: (_) => const [PopupMenuItem(value: 'out', child: Text('Log out'))],
          child: Container(width: 40, height: 40, alignment: Alignment.center, decoration: const BoxDecoration(color: T.tint, shape: BoxShape.circle),
            child: Text(nm.isEmpty ? 'S' : nm[0].toUpperCase(), style: const TextStyle(fontFamily: T.family, fontSize: 16, fontWeight: FontWeight.w700, color: T.ink)))),
      ]),
      const SizedBox(height: T.s16),
      Text(greet, style: T.title),
      const SizedBox(height: T.s16),
      _planBanner(widget.ov),
      Container(padding: const EdgeInsets.all(T.s20), decoration: BoxDecoration(color: T.ink, borderRadius: BorderRadius.circular(T.rHero)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('SALES THIS WEEK', style: T.heroOverline), const SizedBox(height: 4),
          Text(rs(x['week']['total_paise'] as num), style: T.heroMetric),
          Text('${x['week']['orders']} orders in the last 7 days', style: T.heroBody),
        ])),
      const SizedBox(height: T.s12),
      Row(children: [
        Expanded(child: MetricTile(label: 'Sales today', value: rs(x['today']['total_paise'] as num))),
        const SizedBox(width: T.s12),
        Expanded(child: MetricTile(label: 'Orders today', value: '${x['today']['orders']}')),
      ]),
      const SizedBox(height: T.s12),
      MetricTile(label: 'All orders', value: '${x['total_orders']}'),
      if (left.isNotEmpty) ...[
        const SizedBox(height: T.s20),
        Text('Start selling (${list.length - left.length} of ${list.length} done)', style: T.section), const SizedBox(height: T.s8),
        AppCard(child: Column(children: [for (final c in list) _check(c as Map)])),
      ],
      const SizedBox(height: T.s20), const Text('Orders, last 7 days', style: T.section), const SizedBox(height: T.s8),
      AppCard(child: SizedBox(height: 90, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final n in trend) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            Text('$n', style: T.caption), const SizedBox(height: 2),
            Container(height: 6 + 54.0 * n / mx, decoration: BoxDecoration(color: n == 0 ? T.surfaceSoft : T.ink, borderRadius: BorderRadius.circular(5))),
          ]))),
      ]))),
      const SizedBox(height: T.s20), const Text('Best sellers', style: T.section), const SizedBox(height: T.s8),
      if ((x['top_products'] as List).isEmpty) const Text('Your best sellers appear after the first orders.', style: T.bodySmall)
      else AppCard(child: Column(children: [for (final p in x['top_products'] as List) ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text('${p['title']}'), trailing: Text('${p['qty']} sold', style: T.bodySmall))])),
      const SizedBox(height: T.s20),
      Row(children: [const Expanded(child: Text('Recent orders', style: T.section)), TextButton(onPressed: () => widget.go(1), child: const Text('See all'))]),
      if ((x['recent'] as List).isEmpty) const Text('No orders yet. Share your link to get the first one.', style: T.bodySmall)
      else for (final o in x['recent'] as List) _orderRow(o as Map, () => widget.go(1)),
    ]))));
  }

  Widget _check(Map c) {
    final m = _labels[c['key']]!;
    final done = c['done'] == true;
    return ListTile(dense: true, contentPadding: EdgeInsets.zero,
      leading: Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked, color: done ? T.success : T.mutedLight),
      title: Text('${m[0]}', style: TextStyle(decoration: done ? TextDecoration.lineThrough : null, fontWeight: FontWeight.w600)),
      subtitle: Text('${m[1]}${c['optional'] == true ? ' (optional)' : ''}', style: T.bodySmall),
      trailing: done ? null : const Icon(Icons.chevron_right), onTap: done ? null : () => widget.go(m[2] as int, c['key'] as String));
  }
}

Widget _planBanner(Map o) {
  final p = o['plan'] as Map;
  final st = '${p['state']}';
  if (st == 'active' && (p['days_left'] as num) > 5) return const SizedBox.shrink();
  final expired = st == 'expired';
  final text = expired ? 'Your store is paused. Pay Rs 59 in More > Plan to turn it back on.'
      : st == 'trial' ? 'Free trial: ${p['days_left']} day${p['days_left'] == 1 ? '' : 's'} left.' : 'Renews in ${p['days_left']} days.';
  return Container(width: double.infinity, margin: const EdgeInsets.only(bottom: T.s12), padding: const EdgeInsets.all(T.s12),
      decoration: BoxDecoration(color: expired ? T.errorSoft : T.warningSoft, borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: TextStyle(color: expired ? T.error : T.warning, fontWeight: FontWeight.w600)));
}

Widget _statusPill(String s) => switch (s) {
      'new' => const Pill('New', tone: Tone.info, icon: Icons.fiber_new_rounded),
      'preparing' => const Pill('Preparing', tone: Tone.warning, icon: Icons.autorenew_rounded),
      'ready' => const Pill('Ready', tone: Tone.primary, icon: Icons.inventory_2_outlined),
      'on_the_way' => const Pill('On the way', tone: Tone.primary, icon: Icons.local_shipping_outlined),
      'delivered' => const Pill('Delivered', tone: Tone.success, icon: Icons.check_circle_outline_rounded),
      'cancelled' => const Pill('Cancelled', tone: Tone.error, icon: Icons.cancel_outlined),
      _ => Pill(s),
    };

String _stLabel(String s) => const {'new': 'New', 'preparing': 'Preparing', 'ready': 'Ready', 'on_the_way': 'On the way', 'delivered': 'Delivered', 'cancelled': 'Cancelled'}[s] ?? s;

Widget _orderRow(Map o, VoidCallback tap) {
  final n = ((o['items'] as List?)?.length ?? 0);
  final m = '${o['method'] ?? ''}';
  return InkWell(onTap: tap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: T.s16, vertical: T.s12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const PhotoThumb(null, size: 48, icon: Icons.receipt_long_outlined),
    const SizedBox(width: T.s12),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Text('#${o['number']}', style: T.bodyStrong), const SizedBox(width: 8), Expanded(child: Text('${o['customer_name']}', style: T.body, maxLines: 1, overflow: TextOverflow.ellipsis))]),
      const SizedBox(height: 2),
      Text('${shortDate('${o['created_at']}')}${n > 0 ? '  ·  $n ${n == 1 ? 'item' : 'items'}' : ''}', style: T.caption),
      const SizedBox(height: T.s8),
      Wrap(spacing: 6, runSpacing: 4, children: [
        if (m == 'delivery') const Pill('Delivery', tone: Tone.neutral, icon: Icons.local_shipping_outlined) else if (m == 'pickup') const Pill('Pickup', tone: Tone.neutral, icon: Icons.storefront_outlined) else if (m == 'pos') const Pill('Counter', tone: Tone.neutral, icon: Icons.point_of_sale_outlined),
        _statusPill('${o['status']}'),
      ]),
    ])),
    const SizedBox(width: T.s8),
    Text(rs(o['total_paise'] as num), style: T.bodyStrong),
  ])));
}

/// Orders board: tabs by status, detail sheet with call, WhatsApp and status buttons. Refreshes itself every 30 seconds.
class LiteOrders extends StatefulWidget {
  const LiteOrders(this.api, this.base, {super.key, this.onCount});
  final Api api;
  final String base;
  final void Function(int newCount)? onCount;
  @override
  State<LiteOrders> createState() => _LiteOrdersState();
}

class _LiteOrdersState extends State<LiteOrders> {
  List? orders;
  Map counts = {};
  String st = 'all', q = '';
  bool searching = false;
  String? err;
  Timer? tm;
  @override
  void initState() { super.initState(); load(); tm = Timer.periodic(const Duration(seconds: 30), (_) => load()); }
  @override
  void dispose() { tm?.cancel(); super.dispose(); }
  Future<void> load() async {
    try {
      final j = await widget.api.call('GET', '${widget.base}/lite/orders') as Map;
      if (!mounted) return;
      setState(() { orders = j['orders'] as List; counts = j['counts'] as Map; err = null; });
      widget.onCount?.call((counts['new'] as num? ?? 0).toInt());
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Future<void> open(Map o) async {
    final changed = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => _OrderSheet(widget.api, widget.base, o));
    if (changed == true) load();
  }

  @override
  Widget build(BuildContext context) {
    if (err != null && orders == null) return Scaffold(appBar: AppBar(title: Text('Orders', style: T.title), toolbarHeight: 60), body: ErrorState(err!, onRetry: load));
    if (orders == null) return Scaffold(appBar: AppBar(title: Text('Orders', style: T.title), toolbarHeight: 60), body: const ListSkeleton());
    final ql = q.trim().toLowerCase();
    bool match(Map o) => '#${o['number']} ${o['customer_name']} ${o['customer_phone']}'.toLowerCase().contains(ql);
    final shown = orders!.where((o) => ql.isEmpty ? (st == 'all' || o['status'] == st) : match(o as Map)).toList();
    final total = counts.values.fold<num>(0, (a, b) => a + (b as num));
    return Scaffold(
      appBar: AppBar(title: Text('Orders', style: T.title), toolbarHeight: 60, actions: [IconButton(tooltip: 'Search', icon: Icon(searching ? Icons.close_rounded : Icons.search_rounded), onPressed: () => setState(() { searching = !searching; if (!searching) q = ''; }))]),
      floatingActionButton: FloatingActionButton.extended(heroTag: null, onPressed: newOrder, icon: const Icon(Icons.add_rounded), label: const Text('New order')),
      body: Column(children: [
        if (searching) Padding(padding: const EdgeInsets.fromLTRB(T.inset, 0, T.inset, T.s8), child: TextField(autofocus: true, onChanged: (v) => setState(() => q = v), decoration: const InputDecoration(hintText: 'Search orders', prefixIcon: Icon(Icons.search_rounded, color: T.text2), contentPadding: EdgeInsets.symmetric(vertical: 12)))),
        SizedBox(height: 48, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: T.inset, vertical: T.s4), children: [
          for (final s in ['all', 'new', 'preparing', 'ready', 'delivered', 'cancelled']) Padding(padding: const EdgeInsets.only(right: T.s8),
            child: ChoiceChip(label: Text(s == 'all' ? 'All ($total)' : '${_stLabel(s)} (${counts[s] ?? 0})'), selected: st == s, onSelected: (_) => setState(() => st = s))),
        ])),
        Expanded(child: RefreshIndicator(onRefresh: load, child: shown.isEmpty
          ? ListView(children: [Padding(padding: const EdgeInsets.all(T.s40), child: Center(child: Text(ql.isNotEmpty ? 'No orders match.' : st == 'new' || st == 'all' ? 'No orders yet. Share your link to get orders.' : 'Nothing here.', style: T.bodySmall, textAlign: TextAlign.center)))])
          : ListView.separated(padding: const EdgeInsets.fromLTRB(0, T.s4, 0, 96), itemCount: shown.length, separatorBuilder: (_, __) => const Divider(height: 1, indent: T.s16, endIndent: T.s16), itemBuilder: (_, i) => _orderRow(shown[i] as Map, () => open(shown[i] as Map)))))
      ]));
  }

  Future<void> newOrder() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => LiteNewOrder(widget.api, widget.base)));
    if (ok == true) load();
  }
}

/// Manual order from the seller: counter sale or phone order. Pick products, then create it or just record it.
class LiteNewOrder extends StatefulWidget {
  const LiteNewOrder(this.api, this.base, {super.key});
  final Api api;
  final String base;
  @override
  State<LiteNewOrder> createState() => _LiteNewOrderState();
}

class _LiteNewOrderState extends State<LiteNewOrder> {
  List? prods;
  final qty = <String, int>{}, opt = <String, String>{};
  final name = TextEditingController(), phone = TextEditingController(), note = TextEditingController();
  String method = 'pos';
  bool busy = false;
  @override
  void initState() { super.initState(); widget.api.call('GET', '${widget.base}/lite/products').then((j) { if (mounted) setState(() => prods = (j as Map)['products'] as List); }).catchError((e) { if (mounted) toast(context, friendly(e)); }); }
  num get total => (prods ?? []).fold<num>(0, (a, p) => a + (qty[p['id']] ?? 0) * (p['price_paise'] as num));
  Future<void> submit(bool complete) async {
    final items = <Map>[];
    for (final p in prods!) {
      final n = qty[p['id']] ?? 0;
      if (n == 0) continue;
      final opts = (p['options'] as List?) ?? [];
      if (opts.isNotEmpty && opt[p['id']] == null) { toast(context, 'Choose a size for ${p['title']}'); return; }
      items.add({'product_id': p['id'], 'qty': n, if (opts.isNotEmpty) 'option': opt[p['id']]});
    }
    if (items.isEmpty) { toast(context, 'Add at least one item'); return; }
    setState(() => busy = true);
    try {
      await widget.api.call('POST', '${widget.base}/lite/orders', {'items': items, 'method': method, 'complete': complete, 'customer': {'name': name.text.trim(), 'phone': phone.text.trim()}, 'note': note.text.trim()});
      if (mounted) Navigator.pop(context, true);
    } catch (e) { if (mounted) { setState(() => busy = false); toast(context, friendly(e)); } }
  }
  @override
  Widget build(BuildContext context) {
    if (prods == null) return Scaffold(appBar: AppBar(title: const Text('New order')), body: const Center(child: CircularProgressIndicator(color: T.primary)));
    return Scaffold(appBar: AppBar(title: const Text('New order')),
      bottomNavigationBar: SafeArea(child: Padding(padding: const EdgeInsets.all(T.inset), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [const Expanded(child: Text('Total', style: T.bodyStrong)), Text(rs(total), style: T.bodyStrong)]), const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : () => submit(true), child: const Text('Create and complete'))),
        TextButton(onPressed: busy ? null : () => submit(false), child: const Text('Just record (stays pending)')),
      ]))),
      body: ListView(padding: const EdgeInsets.all(T.inset), children: [
        const Text('Items', style: T.label), const SizedBox(height: 8),
        if (prods!.isEmpty) const Text('Add a product first.', style: T.bodySmall),
        for (final p in prods!) Padding(padding: const EdgeInsets.only(bottom: 8), child: AppCard(child: Column(children: [
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${p['title']}', style: T.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis), Text(rs(p['price_paise'] as num), style: T.caption)])),
            IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: (qty[p['id']] ?? 0) == 0 ? null : () => setState(() => qty[p['id']] = qty[p['id']]! - 1)),
            Text('${qty[p['id']] ?? 0}', style: T.bodyStrong),
            IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: () => setState(() => qty[p['id']] = (qty[p['id']] ?? 0) + 1)),
          ]),
          if (((p['options'] as List?) ?? []).isNotEmpty && (qty[p['id']] ?? 0) > 0) Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 8, children: [for (final o in p['options'] as List) ChoiceChip(label: Text('$o'), selected: opt[p['id']] == o, onSelected: (_) => setState(() => opt[p['id']] = '$o'))])),
        ]))),
        const SizedBox(height: T.s12), const Text('Order type', style: T.label), const SizedBox(height: 8),
        Wrap(spacing: 8, children: [for (final m in [['pos', 'Counter sale'], ['pickup', 'Pickup'], ['delivery', 'Delivery']]) ChoiceChip(label: Text(m[1]), selected: method == m[0], onSelected: (_) => setState(() => method = m[0]))]),
        const SizedBox(height: T.s12),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Customer name (optional)')), const SizedBox(height: 8),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone (optional)')), const SizedBox(height: 8),
        TextField(controller: note, decoration: const InputDecoration(labelText: 'Note (optional)')),
      ]));
  }
}

class _OrderSheet extends StatefulWidget {
  const _OrderSheet(this.api, this.base, this.o);
  final Api api;
  final String base;
  final Map o;
  @override
  State<_OrderSheet> createState() => _OrderSheetState();
}

class _OrderSheetState extends State<_OrderSheet> {
  bool busy = false;
  Future<void> setStatus(String s) async {
    setState(() => busy = true);
    try { await widget.api.call('POST', '${widget.base}/lite/orders/${widget.o['id']}/status', {'status': s}); if (mounted) Navigator.pop(context, true); }
    catch (e) { if (mounted) { setState(() => busy = false); toast(context, friendly(e)); } }
  }
  @override
  Widget build(BuildContext context) {
    final o = widget.o, st = '${o['status']}', phone = '${o['customer_phone']}';
    final isDel = o['method'] == 'delivery';
    final next = {'new': ['preparing'], 'preparing': ['ready'], 'ready': isDel ? ['on_the_way'] : ['delivered'], 'on_the_way': ['delivered']}[st] ?? [];
    return SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(T.inset, 0, T.inset, T.s20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Text('Order #${o['number']}', style: T.section)), _statusPill(st)]),
      const SizedBox(height: T.s12),
      for (final i in o['items'] as List) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [
        Expanded(child: Text('${i['qty']} x ${i['title']}${i['option'] != null ? ' (${i['option']})' : ''}')), Text(rs((i['unit_price_paise'] as num) * (i['qty'] as num)))])),
      if ((o['delivery_fee_paise'] as num) > 0) Row(children: [Expanded(child: Text('Delivery (${o['zone_name']})')), Text(rs(o['delivery_fee_paise'] as num))]),
      const Divider(), Row(children: [const Expanded(child: Text('Total, cash', style: T.bodyStrong)), Text(rs(o['total_paise'] as num), style: T.bodyStrong)]),
      const SizedBox(height: T.s12),
      Text('${o['customer_name']}  +91 $phone', style: T.bodyStrong),
      Text(o['method'] == 'delivery' ? 'Delivery: ${o['address']}' : o['method'] == 'pos' ? 'Counter sale' : 'Pickup from the store', style: T.bodySmall),
      if ('${o['note']}'.isNotEmpty) Text('Note: ${o['note']}', style: T.bodySmall),
      const SizedBox(height: T.s16),
      Row(children: [
        Expanded(child: OutlinedButton.icon(onPressed: () => launchUrl(Uri.parse('tel:+91$phone')), icon: const Icon(Icons.call_outlined), label: const Text('Call'))),
        const SizedBox(width: 8),
        Expanded(child: OutlinedButton.icon(onPressed: () => launchUrl(Uri.parse('https://wa.me/91$phone?text=${Uri.encodeComponent('Hi ${o['customer_name']}, about your order #${o['number']}')}'), mode: LaunchMode.externalApplication), icon: const Icon(Icons.chat_outlined), label: const Text('WhatsApp'))),
      ]),
      const SizedBox(height: T.s12),
      for (final s in next) FilledButton(onPressed: busy ? null : () => setStatus(s), child: Text(const {'preparing': 'Start preparing', 'ready': 'Mark ready', 'on_the_way': 'Out for delivery', 'delivered': 'Mark delivered'}[s] ?? s)),
      if (st != 'delivered' && st != 'cancelled') TextButton(onPressed: busy ? null : () async {
        if (await confirmSheet(context, title: 'Cancel this order?', body: 'The customer will not be told automatically. Message them on WhatsApp.', confirm: 'Cancel order', destructive: true)) setStatus('cancelled');
      }, child: const Text('Cancel order', style: TextStyle(color: T.error))),
    ])));
  }
}

/// More: same layout as the Pro More page, with a shorter list.
class LiteMoreTab extends StatelessWidget {
  const LiteMoreTab(this.ov, this.url, this.open, this.logout, {super.key});
  final Map ov;
  final String url;
  final void Function(String) open;
  final Future<void> Function() logout;
  Widget _item(IconData icon, String title, String sub, VoidCallback onTap) => InkWell(onTap: onTap, child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: T.s16, vertical: T.s12),
        child: Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: T.surfaceSoft, borderRadius: BorderRadius.circular(T.rChip)), child: Icon(icon, size: 20, color: T.ink)),
          const SizedBox(width: T.s12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: T.bodyStrong), Text(sub, style: T.caption)])),
          const Icon(Icons.chevron_right_rounded, color: T.muted),
        ])));
  Widget _group(String title, List<Widget> items) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: T.s24, bottom: T.s8), child: Text(title.toUpperCase(), style: T.overline)),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [for (var i = 0; i < items.length; i++) ...[if (i > 0) const Divider(), items[i]]])),
      ]);
  @override
  Widget build(BuildContext context) {
    final st = ov['store'] as Map;
    final nm = '${st['name']}'.trim();
    final live = '${st['status']}' == 'published';
    return Scaffold(
      appBar: AppBar(title: Text('More', style: T.title), toolbarHeight: 60),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
        AppCard(child: Row(children: [
          Container(width: 48, height: 48, alignment: Alignment.center, decoration: const BoxDecoration(color: T.ink, shape: BoxShape.circle),
            child: Text((nm.isEmpty ? 'S' : nm[0]).toUpperCase(), style: const TextStyle(fontFamily: T.family, fontSize: 18, fontWeight: FontWeight.w700, color: T.surface))),
          const SizedBox(width: T.s12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nm, style: T.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis), const SizedBox(height: 2),
            Text(url.replaceFirst('https://', '').replaceFirst('http://', ''), style: T.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
          ])),
          Pill(live ? 'Live' : 'Paused', tone: live ? Tone.success : Tone.warning),
        ])),
        _group('Store', [
          _item(Icons.palette_outlined, 'Store design', 'Logo, cover photo, colour and font', () => open('design')),
          _item(Icons.tune_rounded, 'Settings', 'Order types, delivery areas, hours, categories', () => open('settings')),
          _item(Icons.people_outline_rounded, 'Customers', 'People who ordered', () => open('customers')),
        ]),
        const SectionTitle('Account'),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          _item(Icons.workspace_premium_outlined, 'Plan and payment', 'Trial, Rs 59 a month, UPI', () => open('account')),
          const Divider(),
          _item(Icons.logout_rounded, 'Log out', 'Sign out of this device', () async {
            if (await confirmSheet(context, title: 'Log out?', body: 'You will need to sign in again to manage your store.', confirm: 'Log out', cancel: 'Stay signed in')) logout();
          }),
        ])),
        const SizedBox(height: T.s24),
        const Center(child: Text('Seller app 1.7.0  ·  Light plan', style: T.caption)),
      ]),
    );
  }
}

class LiteCustomers extends StatelessWidget {
  const LiteCustomers(this.api, this.base, {super.key});
  final Api api;
  final String base;
  @override
  Widget build(BuildContext context) => FutureBuilder(future: api.call('GET', '$base/lite/customers'), builder: (c, s) {
    if (s.hasError) return Scaffold(appBar: AppBar(title: const Text('Customers')), body: ErrorState(friendly(s.error!), onRetry: () {}));
    final list = s.hasData ? (s.data as Map)['customers'] as List : [];
    return Scaffold(appBar: AppBar(title: const Text('Customers')), body: !s.hasData ? const Center(child: CircularProgressIndicator(color: T.primary))
      : list.isEmpty ? const Center(child: Text('Customers appear after the first order.', style: T.bodySmall))
      : ListView(padding: const EdgeInsets.all(T.inset), children: [for (final x in list) Padding(padding: const EdgeInsets.only(bottom: T.s8), child: AppCard(child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${x['name']}', style: T.bodyStrong), Text('+91 ${x['phone']}  ·  ${x['orders']} order${x['orders'] == 1 ? '' : 's'}', style: T.bodySmall)])),
        Text(rs(x['total_paise'] as num), style: T.bodyStrong),
        IconButton(icon: const Icon(Icons.chat_outlined), tooltip: 'WhatsApp', onPressed: () => launchUrl(Uri.parse('https://wa.me/91${x['phone']}'), mode: LaunchMode.externalApplication)),
      ])))]));
  });
}

/// Store design: brand colour (12 swatches), logo, cover, tagline.
class LiteDesign extends StatefulWidget {
  const LiteDesign(this.api, this.base, {super.key});
  final Api api;
  final String base;
  @override
  State<LiteDesign> createState() => _LiteDesignState();
}

class _LiteDesignState extends State<LiteDesign> {
  Map? s;
  String color = '#1B6B4F', font = 'modern';
  static const List<List<String?>> _fonts = [['modern', 'Modern', null], ['classic', 'Classic', 'serif'], ['friendly', 'Friendly', 'sans-serif-medium'], ['elegant', 'Elegant', 'serif'], ['bold', 'Bold', null]];
  final tag = TextEditingController(), name = TextEditingController();
  bool busy = false;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final j = await widget.api.call('GET', '${widget.base}/lite/settings') as Map;
      if (mounted) setState(() { s = j; color = '${j['brand_color'] ?? '#1B6B4F'}'.toUpperCase(); tag.text = '${j['tagline'] ?? ''}'; font = '${j['font'] ?? 'modern'}'; name.text = '${j['name']}'; });
    } catch (e) { if (mounted) toast(context, friendly(e)); }
  }
  Future<void> pick(String kind) async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: kind == 'hero' ? 1600 : 600, imageQuality: 85);
      if (f == null) return;
      setState(() => busy = true);
      await widget.api.upload('${widget.base}/brand-image?kind=$kind', await f.readAsBytes(), 'image/jpeg');
      await load();
    } catch (e) { if (mounted) toast(context, friendly(e)); }
    if (mounted) setState(() => busy = false);
  }
  Future<void> save() async {
    setState(() => busy = true);
    try { await widget.api.call('PATCH', '${widget.base}/lite/settings', {'name': name.text.trim(), 'brand_color': color, 'tagline': tag.text.trim(), 'font': font}); if (mounted) { toast(context, 'Saved'); Navigator.pop(context, true); } }
    catch (e) { if (mounted) { setState(() => busy = false); toast(context, friendly(e)); } }
  }
  @override
  Widget build(BuildContext context) {
    if (s == null) return Scaffold(appBar: AppBar(title: const Text('Store design')), body: const Center(child: CircularProgressIndicator(color: T.primary)));
    return FormPage(title: 'Store design', action: FilledButton(onPressed: busy ? null : save, child: const Text('Save')), children: [
      TextField(controller: name, decoration: const InputDecoration(labelText: 'Store name')), const SizedBox(height: T.s12),
      TextField(controller: tag, maxLength: 120, decoration: const InputDecoration(labelText: 'Tagline (optional)')),
      const SizedBox(height: T.s12), const Text('Brand colour', style: T.label), const SizedBox(height: T.s8),
      Wrap(spacing: 10, runSpacing: 10, children: [for (final v in swatchesAll) GestureDetector(onTap: () => setState(() => color = hexOf(v)),
        child: Container(width: 40, height: 40, decoration: BoxDecoration(color: Color(v), shape: BoxShape.circle, border: Border.all(color: color == hexOf(v) ? T.ink : Colors.transparent, width: 3)),
          child: color == hexOf(v) ? const Icon(Icons.check, color: Colors.white, size: 20) : null))]),
      const SizedBox(height: T.s20), const Text('Font', style: T.label), const SizedBox(height: T.s8),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final f in _fonts) ChoiceChip(label: Text(f[1]!), selected: font == f[0], onSelected: (_) => setState(() => font = f[0]!))]),
      const SizedBox(height: T.s20), const Text('Logo and cover', style: T.label), const SizedBox(height: T.s8),
      Row(children: [
        _imgBox(s!['logo_url'], 72, 72, 40), const SizedBox(width: 12),
        OutlinedButton(onPressed: busy ? null : () => pick('logo'), child: Text(s!['logo_url'] == null ? 'Add logo' : 'Change logo')),
      ]),
      const SizedBox(height: T.s12),
      _imgBox(s!['hero_url'], double.infinity, 120, 16), const SizedBox(height: 8),
      OutlinedButton(onPressed: busy ? null : () => pick('hero'), child: Text(s!['hero_url'] == null ? 'Add cover photo' : 'Change cover photo')),
    ]);
  }
  Widget _imgBox(dynamic url, double w, double h, double r) => ClipRRect(borderRadius: BorderRadius.circular(r), child: Container(width: w, height: h, color: T.surfaceSoft,
      child: url == null ? const Icon(Icons.image_outlined, color: T.muted) : Image.network('$url', fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined, color: T.muted))));
}

/// Settings: WhatsApp number, order types, payment note, delivery areas, opening hours, categories.
class LiteSettings extends StatefulWidget {
  const LiteSettings(this.api, this.base, {super.key, this.focus, this.section});
  final Api api;
  final String base;
  final String? focus;
  final String? section; // general, payments, zones, types, hours, categories; null shows all
  @override
  State<LiteSettings> createState() => _LiteSettingsState();
}

const _days = [['mon', 'Monday'], ['tue', 'Tuesday'], ['wed', 'Wednesday'], ['thu', 'Thursday'], ['fri', 'Friday'], ['sat', 'Saturday'], ['sun', 'Sunday']];

class _LiteSettingsState extends State<LiteSettings> {
  Map? s;
  final wa = TextEditingController(), pay = TextEditingController();
  bool pickup = true, delivery = true, useHours = false, busy = false;
  Map<String, Map> hours = {for (final d in _days) d[0]: {'closed': d[0] == 'sun', 'open': '09:00', 'close': '21:00'}};
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final j = await widget.api.call('GET', '${widget.base}/lite/settings') as Map;
      if (!mounted) return;
      setState(() {
        s = j; wa.text = '${j['whatsapp'] ?? ''}'; pay.text = '${j['pay_note'] ?? ''}'; pickup = j['pickup'] == true; delivery = j['delivery'] == true;
        if (j['hours'] != null) { useHours = true; hours = {for (final d in _days) d[0]: Map.from((j['hours'] as Map)[d[0]] as Map)}; }
      });
    } catch (e) { if (mounted) toast(context, friendly(e)); }
  }
  Future<void> save() async {
    final p = wa.text.replaceAll(RegExp(r'\D'), '');
    final ten = p.length > 10 ? p.substring(p.length - 10) : p;
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(ten)) return toast(context, 'Enter a 10-digit WhatsApp number.');
    if (!pickup && !delivery) return toast(context, 'Keep at least one: delivery or pickup.');
    setState(() => busy = true);
    try {
      await widget.api.call('PATCH', '${widget.base}/lite/settings', {'whatsapp': ten, 'pay_note': pay.text.trim(), 'pickup': pickup, 'delivery': delivery, 'hours': useHours ? hours : null});
      if (mounted) { toast(context, 'Saved'); Navigator.pop(context, true); }
    } catch (e) { if (mounted) { setState(() => busy = false); toast(context, friendly(e)); } }
  }
  Future<String?> ask(String title, {String initial = '', bool number = false}) async {
    final c = TextEditingController(text: initial);
    return showDialog<String>(context: context, builder: (_) => AlertDialog(title: Text(title), content: TextField(controller: c, autofocus: true, keyboardType: number ? TextInputType.number : TextInputType.text),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(context, c.text.trim()), child: const Text('Save'))]));
  }
  Future<void> addCat() async { final n = await ask('Category name'); if (n == null || n.isEmpty) return; await _do(() => widget.api.call('POST', '${widget.base}/lite/categories', {'name': n})); }
  Future<void> addZone() async {
    final n = await ask('Area name, like Kalpetta town'); if (n == null || n.isEmpty) return;
    final f = await ask('Delivery fee in rupees (0 for free)', number: true); if (f == null) return;
    await _do(() => widget.api.call('POST', '${widget.base}/lite/zones', {'name': n, 'fee_paise': (int.tryParse(f) ?? 0) * 100}));
  }
  Future<void> _do(Future Function() f) async { try { await f(); await load(); } catch (e) { if (mounted) toast(context, friendly(e)); } }
  Future<void> time(String d, String k) async {
    final cur = '${hours[d]![k]}'.split(':');
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(cur[0]), minute: int.parse(cur[1])));
    if (t != null) setState(() => hours[d]![k] = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
  }
  @override
  Widget build(BuildContext context) {
    if (s == null) return Scaffold(appBar: AppBar(title: const Text('Settings')), body: const Center(child: CircularProgressIndicator(color: T.primary)));
    final sec = widget.section;
    bool on(String k) => sec == null || sec == k;
    const titles = {'general': 'General', 'payments': 'Payment methods', 'zones': 'Delivery areas', 'types': 'Service types', 'hours': 'Opening hours', 'categories': 'Categories'};
    return FormPage(title: titles[sec] ?? 'Settings', action: FilledButton(onPressed: busy ? null : save, child: const Text('Save')), children: [
      if (on('general')) TextField(controller: wa, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'WhatsApp number', prefixText: '+91 ', helperText: 'Orders open in this WhatsApp chat.')),
      if (on('types')) ...[
        const SizedBox(height: T.s16), const Text('How customers can get orders', style: T.label),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Home delivery'), value: delivery, onChanged: (v) => setState(() => delivery = v)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Pickup from your shop'), value: pickup, onChanged: (v) => setState(() => pickup = v)),
      ],
      if (on('payments')) ...[const SizedBox(height: T.s8),
        TextField(controller: pay, maxLength: 200, decoration: const InputDecoration(labelText: 'Payment note', helperText: 'Customers pay cash. Add a line like "UPI also accepted, ask on WhatsApp".'))],
      if (on('zones')) ...[
        const SizedBox(height: T.s12), Row(children: [const Expanded(child: Text('Delivery areas', style: T.label)), TextButton(onPressed: addZone, child: const Text('Add'))]),
        if ((s!['zones'] as List).isEmpty) const Text('No areas. Delivery is free everywhere. Add areas to charge a fee.', style: T.bodySmall),
        for (final z in s!['zones'] as List) ListTile(contentPadding: EdgeInsets.zero, title: Text('${z['name']}'), subtitle: Text((z['fee_paise'] as num) > 0 ? rs(z['fee_paise'] as num) : 'Free'),
          trailing: IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Remove', onPressed: () => _do(() => widget.api.call('DELETE', '${widget.base}/lite/zones/${z['id']}')))),
      ],
      if (on('categories')) ...[
        const SizedBox(height: T.s12), Row(children: [const Expanded(child: Text('Categories', style: T.label)), TextButton(onPressed: addCat, child: const Text('Add'))]),
        if ((s!['categories'] as List).isEmpty) const Text('No categories. Add some to group your products.', style: T.bodySmall),
        for (final c in s!['categories'] as List) ListTile(contentPadding: EdgeInsets.zero, title: Text('${c['name']}'),
          trailing: IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Remove', onPressed: () => _do(() => widget.api.call('DELETE', '${widget.base}/lite/categories/${c['id']}')))),
      ],
      if (on('hours')) ...[
        const SizedBox(height: T.s12),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Show opening hours', style: T.label), value: useHours, onChanged: (v) => setState(() => useHours = v)),
        if (useHours) for (final d in _days) Row(children: [
          SizedBox(width: 64, child: Text(d[1], maxLines: 1, overflow: TextOverflow.ellipsis)),
          Switch(value: hours[d[0]]!['closed'] != true, onChanged: (v) => setState(() => hours[d[0]]!['closed'] = !v)),
          if (hours[d[0]]!['closed'] == true) const Text('Closed', style: T.bodySmall)
          else ...[TextButton(onPressed: () => time(d[0], 'open'), child: Text('${hours[d[0]]!['open']}')), const Text('to'), TextButton(onPressed: () => time(d[0], 'close'), child: Text('${hours[d[0]]!['close']}'))],
        ]),
      ],
    ]);
  }
}

/// Settings hub: one grouped list, like a phone settings page. Each row opens one focused screen.
class LiteSettingsHub extends StatelessWidget {
  const LiteSettingsHub(this.api, this.base, {super.key, required this.account, required this.logout});
  final Api api;
  final String base;
  final VoidCallback account;
  final Future<void> Function() logout;
  @override
  Widget build(BuildContext context) {
    Widget row(IconData i, String t, String sub, VoidCallback tap, {Color? color}) => ListTile(
      leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: T.surfaceSoft, borderRadius: BorderRadius.circular(12)), child: Icon(i, color: color ?? T.ink, size: 22)),
      title: Text(t, style: T.bodyStrong.copyWith(color: color)), subtitle: sub.isEmpty ? null : Text(sub, style: T.bodySmall), trailing: color == null ? const Icon(Icons.chevron_right) : null, onTap: tap);
    void open(String k) => Navigator.push(context, MaterialPageRoute(builder: (_) => LiteSettings(api, base, section: k)));
    Widget group(String h, List<Widget> c) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(4, T.s16, 0, T.s8), child: Text(h, style: T.overline)), AppCard(padding: EdgeInsets.zero, child: Column(children: [for (var i = 0; i < c.length; i++) ...[if (i > 0) const Divider(height: 1), c[i]]]))]);
    return Scaffold(appBar: AppBar(title: const Text('Settings')), body: ListView(padding: const EdgeInsets.all(T.inset), children: [
      group('STORE', [
        row(Icons.storefront_outlined, 'General', 'WhatsApp number', () => open('general')),
        row(Icons.payments_outlined, 'Payment methods', 'Note shown at checkout', () => open('payments')),
        row(Icons.pedal_bike_outlined, 'Delivery areas', 'Fee per area', () => open('zones')),
        row(Icons.receipt_long_outlined, 'Service types', 'Delivery and pickup', () => open('types')),
        row(Icons.schedule_outlined, 'Opening hours', 'When you take orders', () => open('hours')),
        row(Icons.category_outlined, 'Categories', 'Group your products', () => open('categories')),
      ]),
      group('ACCOUNT', [
        row(Icons.workspace_premium_outlined, 'Plan and payment', 'Trial, Rs 59 a month, UPI', account),
        row(Icons.logout_rounded, 'Log out', '', () async { if (await confirmSheet(context, title: 'Log out?', body: 'You will need to sign in again to manage your store.', confirm: 'Log out', cancel: 'Stay signed in')) await logout(); }, color: T.error),
      ]),
    ]));
  }
}

/// Setup steps 2 to 4 after the store is created: first product, order types, payment note, then "store is ready".
class LiteWizard extends StatefulWidget {
  const LiteWizard(this.api, this.storeId, this.slug, {super.key, required this.finish});
  final Api api;
  final String storeId, slug;
  final VoidCallback finish;
  @override
  State<LiteWizard> createState() => _LiteWizardState();
}

class _LiteWizardState extends State<LiteWizard> {
  int step = 0;
  bool busy = false, pickup = true, delivery = true;
  String? err;
  final pn = TextEditingController(), pp = TextEditingController(), pay = TextEditingController();
  String get base => '/v1/stores/${widget.storeId}';
  static const names = ['Your first product', 'How customers get orders', 'Payment', 'Ready'];

  Future<void> next({bool skip = false}) async {
    setState(() { busy = true; err = null; });
    try {
      if (step == 0 && !skip && (pn.text.trim().isNotEmpty || pp.text.trim().isNotEmpty)) {
        final pr = parseRupees(pp.text);
        if (pn.text.trim().isEmpty || pr == null || pr < 100) { setState(() { busy = false; err = 'Enter a name and a price like 499, or skip this step.'; }); return; }
        await widget.api.call('POST', '$base/lite/products', {'title': pn.text.trim(), 'price_paise': pr, 'description': '', 'options': <String>[], 'sold_out': false});
      }
      if (step == 1 && !skip) {
        if (!pickup && !delivery) { setState(() { busy = false; err = 'Keep at least one option on.'; }); return; }
        await widget.api.call('PATCH', '$base/lite/settings', {'pickup': pickup, 'delivery': delivery});
      }
      if (step == 2 && !skip && pay.text.trim().isNotEmpty) await widget.api.call('PATCH', '$base/lite/settings', {'pay_note': pay.text.trim()});
      setState(() { busy = false; step++; });
    } catch (e) { setState(() { busy = false; err = friendly(e); }); }
  }

  @override
  Widget build(BuildContext context) {
    final url = '${widget.api.baseUrl}/s/${widget.slug}';
    Widget body;
    if (step == 0) {
      body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Add one product now. You can add photos and sizes later in Products.', style: T.bodySmall), const SizedBox(height: T.s16),
        TextField(controller: pn, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Product name')), const SizedBox(height: T.s12),
        TextField(controller: pp, onChanged: (_) => setState(() {}), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price', prefixText: '₹ ')),
        const SizedBox(height: T.s16), const Text('PREVIEW', style: T.overline), const SizedBox(height: 6),
        AppCard(child: Row(children: [Container(width: 56, height: 56, decoration: BoxDecoration(color: T.surfaceSoft, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.checkroom_outlined, color: T.muted)), const SizedBox(width: 12),
          Expanded(child: Text(pn.text.trim().isEmpty ? 'Type the name to see it here' : pn.text.trim(), style: T.bodyStrong)), Text(parseRupees(pp.text) == null ? '' : rs(parseRupees(pp.text)!), style: T.bodyStrong)])),
      ]);
    } else if (step == 1) {
      body = Column(children: [
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Home delivery'), subtitle: const Text('The product comes to the customer'), value: delivery, onChanged: (v) => setState(() => delivery = v)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Pickup'), subtitle: const Text('The customer collects at your shop'), value: pickup, onChanged: (v) => setState(() => pickup = v)),
      ]);
    } else if (step == 2) {
      body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Customers pay cash on delivery or pickup. Add a short note if you like.', style: T.bodySmall), const SizedBox(height: T.s12),
        TextField(controller: pay, maxLength: 200, decoration: const InputDecoration(labelText: 'Payment note (optional)', hintText: 'UPI also accepted, ask on WhatsApp')),
      ]);
    } else {
      body = Column(children: [
        const SizedBox(height: T.s24), const Icon(Icons.celebration_outlined, size: 56), const SizedBox(height: T.s12),
        const Text('Your store is ready', style: T.title), const SizedBox(height: T.s8),
        Text(url, style: T.bodyStrong, textAlign: TextAlign.center), const SizedBox(height: T.s20),
        FilledButton.icon(onPressed: () => launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent('Shop with us: $url')}'), mode: LaunchMode.externalApplication), icon: const Icon(Icons.chat_outlined), label: const Text('Share on WhatsApp')),
        const SizedBox(height: T.s8),
        OutlinedButton(onPressed: widget.finish, child: const Text('Go to my dashboard')),
      ]);
    }
    return Scaffold(appBar: AppBar(title: Text('Step ${step + 2} of 5: ${names[step]}'), automaticallyImplyLeading: false), body: SafeArea(child: ListView(padding: const EdgeInsets.all(T.inset), children: [
      LinearProgressIndicator(value: (step + 2) / 5, color: T.ink, backgroundColor: T.surfaceSoft), const SizedBox(height: T.s20),
      body,
      if (err != null) Padding(padding: const EdgeInsets.only(top: T.s12), child: Text(err!, style: const TextStyle(color: T.error))),
      if (step < 3) ...[const SizedBox(height: T.s20), FilledButton(onPressed: busy ? null : () => next(), child: Text(step == 2 ? 'Finish' : 'Continue')), TextButton(onPressed: busy ? null : () => next(skip: true), child: const Text('Skip for now'))],
    ])));
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

const _next = {
  'new': ['confirmed', 'cancelled'], 'confirmed': ['packed', 'cancelled'], 'packed': ['shipped', 'cancelled'],
  'shipped': ['delivered'], 'delivered': <String>[], 'cancelled': <String>[],
};
const _verb = {'confirmed': 'Confirm order', 'packed': 'Mark as packed', 'shipped': 'Mark as shipped', 'delivered': 'Mark as delivered', 'cancelled': 'Cancel order'};

class OrderRow extends StatelessWidget {
  const OrderRow(this.o, {super.key, required this.onTap});
  final Map o;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final n = (o['item_count'] ?? 0) as int;
    return InkWell(onTap: onTap, child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: T.s16, vertical: T.s12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        PhotoThumb(o['image_url'] as String?, size: 48, icon: Icons.receipt_long_outlined),
        const SizedBox(width: T.s12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('#${o['number']}', style: T.bodyStrong), const SizedBox(width: 8),
            Expanded(child: Text('${o['customer_name']}', style: T.body, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
          const SizedBox(height: 2),
          Text('${shortDate('${o['created_at']}')}${n > 0 ? '  ·  $n ${n == 1 ? 'item' : 'items'}' : ''}', style: T.caption),
          const SizedBox(height: T.s8),
          Wrap(spacing: 6, runSpacing: 4, children: [paymentPill('${o['payment_method']}', '${o['payment_status']}'), fulfilmentPill('${o['status']}')]),
        ])),
        const SizedBox(width: T.s8),
        Text(rupees(int.parse('${o['total_paise']}')), style: T.bodyStrong),
      ]),
    ));
  }
}

class OrdersTab extends StatefulWidget {
  const OrdersTab(this.ctx, {super.key, this.initialFilter = 'all'});
  final Ctx ctx;
  final String initialFilter;
  @override
  State<OrdersTab> createState() => _OrdersState();
}

class _OrdersState extends State<OrdersTab> {
  late String filter = widget.initialFilter;
  final search = TextEditingController();
  bool searching = false, loading = true;
  List orders = [];
  String? err;
  Ctx get c => widget.ctx;

  static const chips = [['all', 'All'], ['new', 'New'], ['confirmed', 'To process'], ['packed', 'Packed'], ['shipped', 'Shipped'], ['delivered', 'Delivered'], ['cancelled', 'Cancelled']];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    final qs = <String>[if (filter != 'all') 'status=$filter', if (search.text.trim().isNotEmpty) 'q=${Uri.encodeQueryComponent(search.text.trim())}'];
    try {
      final r = await c.api.call('GET', '${c.base}/orders${qs.isEmpty ? '' : '?${qs.join('&')}'}');
      if (mounted) setState(() { orders = r['orders'] as List; err = null; loading = false; });
    } catch (e) {
      if (mounted) setState(() { err = friendly(e); loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: searching
              ? TextField(controller: search, autofocus: true, textInputAction: TextInputAction.search, onSubmitted: (_) { setState(() => loading = true); load(); },
                  decoration: const InputDecoration(hintText: 'Order number, name or phone', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false, contentPadding: EdgeInsets.zero))
              : const Text('Orders', style: T.title),
          actions: [IconButton(tooltip: searching ? 'Close search' : 'Search orders', icon: Icon(searching ? Icons.close_rounded : Icons.search_rounded),
              onPressed: () { setState(() { searching = !searching; if (!searching && search.text.isNotEmpty) { search.clear(); loading = true; load(); } }); })],
          bottom: PreferredSize(preferredSize: const Size.fromHeight(56), child: SizedBox(height: 56, child: ListView(
            scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: T.inset, vertical: T.s8),
            children: [for (final x in chips) Padding(padding: const EdgeInsets.only(right: T.s8), child: ChoiceChip(
              label: Text(x[1]), selected: filter == x[0], onSelected: (_) { setState(() { filter = x[0]; loading = true; }); load(); }))],
          ))),
        ),
        body: loading ? const ListSkeleton()
            : err != null ? ErrorState(err!, onRetry: () { setState(() => loading = true); load(); })
            : RefreshIndicator(color: T.primary, onRefresh: load, child: orders.isEmpty
                ? ListView(children: [SizedBox(height: 420, child: search.text.trim().isNotEmpty
                    ? const EmptyState(icon: Icons.search_off_rounded, title: 'No matching orders', body: 'Try a different order number, name or phone.')
                    : filter != 'all' ? const EmptyState(icon: Icons.inbox_outlined, title: 'Nothing here', body: 'No orders with this status right now.')
                    : EmptyState(icon: Icons.receipt_long_outlined, title: 'No orders yet', body: 'Publish your store and share the link in your Instagram bio. Orders will show up here.',
                        cta: c.published ? 'Copy store link' : 'Open Store tab', onCta: () async {
                          if (c.published) { await Clipboard.setData(ClipboardData(text: c.publicUrl)); if (context.mounted) toast(context, 'Store link copied'); } else { c.goTab(3); }
                        }))])
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), itemCount: orders.length,
                    separatorBuilder: (_, __) => const SizedBox(height: T.s8),
                    itemBuilder: (_, i) => AppCard(padding: EdgeInsets.zero, child: OrderRow(orders[i] as Map, onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderScreen(c, orders[i]['id'])));
                      load();
                    })))),
      );
}

class OrderScreen extends StatefulWidget {
  const OrderScreen(this.ctx, this.id, {super.key});
  final Ctx ctx;
  final String id;
  @override
  State<OrderScreen> createState() => _OrderState();
}

class _OrderState extends State<OrderScreen> {
  Map? o;
  String? err;
  bool busy = false;
  Ctx get c => widget.ctx;
  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final r = await c.api.call('GET', '${c.base}/orders/${widget.id}');
      if (mounted) setState(() { o = r; err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Future<void> move(String to) async {
    if (to == 'cancelled') {
      final ok = await confirmSheet(context, title: 'Cancel this order?', body: 'The customer will not receive it and the reserved stock goes back on sale. This cannot be undone.', confirm: 'Cancel order', cancel: 'Keep order', destructive: true);
      if (!ok) return;
    }
    setState(() => busy = true);
    final r = await guard(context, () => c.api.call('POST', '${c.base}/orders/${widget.id}/transition', {'to': to}));
    if (mounted) setState(() => busy = false);
    if (r != null) load();
  }

  Future<void> refund() async {
    final d = o!;
    final ok = await confirmSheet(context, title: 'Refund ${rupees(int.parse('${d['total_paise']}'))}?', body: 'The full amount paid online is refunded to the customer. This cannot be undone.', confirm: 'Refund in full', cancel: 'Go back', destructive: true);
    if (!ok) return;
    final r = await guard(context, () => c.api.call('POST', '${c.base}/orders/${widget.id}/refund', {'reason': 'Refunded by seller'}));
    if (r != null) { if (mounted) toast(context, 'Refund recorded'); load(); }
  }

  Widget _kv(String k, String v, {bool strong = false}) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [
        Expanded(child: Text(k, style: strong ? T.bodyStrong : T.bodySmall)), Text(v, style: strong ? T.bodyStrong : T.body)]));

  @override
  Widget build(BuildContext context) {
    final d = o;
    if (d == null) return Scaffold(appBar: AppBar(), body: err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton(rows: 4));
    final a = d['address'] as Map;
    final items = d['items'] as List, events = (d['events'] as List?) ?? const [];
    final status = '${d['status']}';
    final actions = _next[status] ?? const <String>[];
    final canRefund = d['payment_status'] == 'paid' && d['payment_method'] == 'online' && c.store['role'] != 'staff';
    final primary = actions.where((x) => x != 'cancelled').toList(), canCancel = actions.contains('cancelled');
    final subtotal = items.fold<int>(0, (t, i) => t + int.parse('${i['unit_price_paise']}') * (i['qty'] as int));
    final addr = '${a['line1']}${(a['line2'] ?? '').toString().isEmpty ? '' : ', ${a['line2']}'}\n${a['city']}, ${a['state']} ${a['pincode']}';
    return Scaffold(
      appBar: AppBar(title: Text('Order #${d['number']}')),
      body: SafeArea(child: Column(children: [
        Expanded(child: RefreshIndicator(color: T.primary, onRefresh: load, child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s4, T.inset, T.s24), children: [
          Row(children: [fulfilmentPill(status), const SizedBox(width: 6), paymentPill('${d['payment_method']}', '${d['payment_status']}')]),
          const SizedBox(height: T.s8),
          Text(shortDate('${d['created_at']}'), style: T.bodySmall),
          const SectionTitle('Customer'),
          AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${d['customer_name']}', style: T.bodyStrong),
            const SizedBox(height: 4),
            Row(children: [Expanded(child: Text('${d['customer_phone']}', style: T.body)),
              IconButton(tooltip: 'Copy phone number', visualDensity: VisualDensity.compact, icon: const Icon(Icons.copy_rounded, size: 20, color: T.text2),
                  onPressed: () async { await Clipboard.setData(ClipboardData(text: '${d['customer_phone']}')); if (context.mounted) toast(context, 'Phone number copied'); })]),
            const Divider(height: T.s20),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.location_on_outlined, size: 20, color: T.text2), const SizedBox(width: 8), Expanded(child: Text(addr, style: T.body)),
              IconButton(tooltip: 'Copy address', visualDensity: VisualDensity.compact, icon: const Icon(Icons.copy_rounded, size: 20, color: T.text2),
                  onPressed: () async { await Clipboard.setData(ClipboardData(text: addr)); if (context.mounted) toast(context, 'Address copied'); })]),
          ])),
          const SectionTitle('Items'),
          AppCard(padding: EdgeInsets.zero, child: Column(children: [
            for (var i = 0; i < items.length; i++) ...[if (i > 0) const Divider(), Padding(padding: const EdgeInsets.all(T.s12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              PhotoThumb(items[i]['image_url'] as String?, size: 52),
              const SizedBox(width: T.s12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${items[i]['title']}', style: T.bodyStrong),
                Text([items[i]['size'], items[i]['colour']].where((x) => '$x'.isNotEmpty).join(' · '), style: T.caption),
                Text('SKU ${items[i]['sku']}  ·  Qty ${items[i]['qty']}', style: T.caption)])),
              Text(rupees(int.parse('${items[i]['unit_price_paise']}') * (items[i]['qty'] as int)), style: T.bodyStrong),
            ]))]])),
          const SectionTitle('Payment summary'),
          AppCard(child: Column(children: [
            _kv('Subtotal', rupees(subtotal)),
            if ((int.tryParse('${o!['discount_paise']}') ?? 0) > 0) _kv('Discount (${o!['coupon_code']})', '-${rupees(int.parse('${o!['discount_paise']}'))}'),
            _kv('Shipping', rupees(int.parse('${d['shipping_paise']}'))),
            if (int.parse('${d['fee_paise']}') > 0) _kv('Cash on delivery fee', rupees(int.parse('${d['fee_paise']}'))),
            const Divider(height: T.s20),
            _kv(d['payment_method'] == 'cod' && d['payment_status'] != 'paid' ? 'To collect' : 'Total', rupees(int.parse('${d['total_paise']}')), strong: true),
          ])),
          if (events.isNotEmpty) ...[const SectionTitle('Activity'), AppCard(child: Column(children: [
            for (var i = 0; i < events.length; i++) Padding(padding: EdgeInsets.only(bottom: i == events.length - 1 ? 0 : T.s12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(margin: const EdgeInsets.only(top: 6), width: 8, height: 8, decoration: BoxDecoration(color: i == events.length - 1 ? T.primary : T.border, shape: BoxShape.circle)),
              const SizedBox(width: T.s12),
              Expanded(child: Text(events[i]['from_status'] == null ? 'Order placed' : 'Marked ${events[i]['to_status']}', style: T.body)),
              Text(shortDate('${events[i]['at']}'), style: T.caption)]))]))],
          if (canRefund) ...[const SizedBox(height: T.s16), OutlinedButton.icon(onPressed: refund, icon: const Icon(Icons.undo_rounded, size: 20), label: const Text('Refund payment'))],
        ]))),
        if (primary.isNotEmpty || canCancel) Container(
          decoration: const BoxDecoration(color: T.surface, border: Border(top: BorderSide(color: T.border))),
          padding: const EdgeInsets.fromLTRB(T.inset, T.s12, T.inset, T.s12),
          child: Row(children: [
            if (canCancel) Padding(padding: const EdgeInsets.only(right: T.s12), child: OutlinedButton(onPressed: busy ? null : () => move('cancelled'),
                style: OutlinedButton.styleFrom(foregroundColor: T.error), child: const Text('Cancel'))),
            for (final t in primary) Expanded(child: FilledButton(onPressed: busy ? null : () => move(t),
                child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : Text(_verb[t] ?? t))),
          ]),
        ),
      ])),
    );
  }
}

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
  const OrderRow(this.o, {super.key, required this.onTap, this.pad = true});
  final Map o;
  final VoidCallback onTap;
  final bool pad;
  @override
  Widget build(BuildContext context) {
    final n = (o['item_count'] ?? 0) as int;
    return InkWell(onTap: onTap, child: Padding(
      padding: EdgeInsets.symmetric(horizontal: pad ? T.s16 : 0, vertical: T.s12),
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
          Wrap(spacing: 6, runSpacing: 4, children: [paymentPill('${o['payment_method']}', '${o['payment_status']}'), fulfilmentPill('${o['status']}'), if (o['has_open_return'] == true) const Pill('Return open', tone: Tone.warning, icon: Icons.assignment_return_outlined)]),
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
  // 5.3 advanced filters
  DateTime? fromDate, toDate;
  String? payMethod, payStatus;
  final minTotal = TextEditingController();
  Ctx get c => widget.ctx;

  static const chips = [['all', 'All'], ['new', 'New'], ['confirmed', 'To process'], ['packed', 'Packed'], ['shipped', 'Shipped'], ['delivered', 'Delivered'], ['cancelled', 'Cancelled'], ['returns', 'Returns']];

  int get activeFilters => (fromDate != null ? 1 : 0) + (toDate != null ? 1 : 0) + (payMethod != null ? 1 : 0) + (payStatus != null ? 1 : 0) + (minTotal.text.trim().isNotEmpty ? 1 : 0);

  @override
  void initState() { super.initState(); load(); }

  String iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> load() async {
    final qs = <String>[
      if (filter == 'returns') 'returns=1' else if (filter != 'all') 'status=$filter',
      if (search.text.trim().isNotEmpty) 'q=${Uri.encodeQueryComponent(search.text.trim())}',
      if (fromDate != null) 'from=${iso(fromDate!)}',
      if (toDate != null) 'to=${iso(toDate!)}',
      if (payMethod != null) 'payment_method=$payMethod',
      if (payStatus != null) 'payment_status=$payStatus',
      if (minTotal.text.trim().isNotEmpty && parseRupees(minTotal.text) != null) 'min_total_paise=${parseRupees(minTotal.text)}',
    ];
    try {
      final r = await c.api.call('GET', '${c.base}/orders${qs.isEmpty ? '' : '?${qs.join('&')}'}');
      if (mounted) setState(() { orders = r['orders'] as List; err = null; loading = false; });
    } catch (e) {
      if (mounted) setState(() { err = friendly(e); loading = false; });
    }
  }

  // 5.3: advanced filters bottom sheet with applied-count and clear-all.
  Future<void> filterSheet() async {
    await showModalBottomSheet(context: context, isScrollControlled: true, showDragHandle: true, builder: (x) => StatefulBuilder(builder: (x, ss) {
      Future<void> pickDate(bool isFrom) async {
        final d = await showDatePicker(context: x, initialDate: (isFrom ? fromDate : toDate) ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
        if (d != null) ss(() => isFrom ? fromDate = d : toDate = d);
      }
      Widget dt(String label, DateTime? v, bool isFrom) => Expanded(child: OutlinedButton.icon(
        onPressed: () => pickDate(isFrom),
        icon: const Icon(Icons.event_rounded, size: 18),
        label: Text(v == null ? label : '${v.day}/${v.month}/${v.year}', overflow: TextOverflow.ellipsis)));
      Widget opts(String label, List<List<String?>> vals, String? cur, void Function(String?) set) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: T.bodyStrong), const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [for (final v in vals) ChoiceChip(label: Text(v[1]!), selected: cur == v[0], onSelected: (_) => ss(() => set(v[0])))]),
      ]);
      return SafeArea(child: Padding(
        padding: EdgeInsets.fromLTRB(T.inset, 0, T.inset, MediaQuery.of(x).viewInsets.bottom + T.s20),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('Filter orders', style: T.section)),
            if (activeFilters > 0) TextButton(onPressed: () { setState(() { fromDate = null; toDate = null; payMethod = null; payStatus = null; minTotal.clear(); loading = true; }); load(); Navigator.pop(x); }, child: const Text('Clear all')),
          ]),
          const SizedBox(height: T.s8),
          Row(children: [dt('From', fromDate, true), const SizedBox(width: T.s12), dt('To', toDate, false)]),
          const SizedBox(height: T.s16),
          opts('Payment', [[null, 'Any'], ['cod', 'COD'], ['online', 'Prepaid']], payMethod, (v) => payMethod = v),
          const SizedBox(height: T.s12),
          opts('Payment status', [[null, 'Any'], ['pending', 'Pending'], ['paid', 'Paid'], ['failed', 'Failed'], ['refunded', 'Refunded']], payStatus, (v) => payStatus = v),
          const SizedBox(height: T.s12),
          TextField(controller: minTotal, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'High value: minimum order total', prefixText: '₹ '), onChanged: (_) => ss(() {})),
          const SizedBox(height: T.s20),
          FilledButton(onPressed: () { setState(() => loading = true); load(); Navigator.pop(x); }, child: const Text('Apply filters')),
        ]))));
    }));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: searching
              ? TextField(controller: search, autofocus: true, textInputAction: TextInputAction.search, onSubmitted: (_) { setState(() => loading = true); load(); },
                  decoration: const InputDecoration(hintText: 'Order number, name or phone', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false, contentPadding: EdgeInsets.zero))
              : const Text('Orders', style: T.title),
          actions: [
            IconButton(tooltip: searching ? 'Close search' : 'Search orders', icon: Icon(searching ? Icons.close_rounded : Icons.search_rounded),
              onPressed: () { setState(() { searching = !searching; if (!searching && search.text.isNotEmpty) { search.clear(); loading = true; load(); } }); }),
            IconButton(tooltip: 'Filter orders', onPressed: filterSheet,
              icon: Badge(isLabelVisible: activeFilters > 0, label: Text('$activeFilters'), child: const Icon(Icons.tune_rounded))),
          ],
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
                    padding: const EdgeInsets.fromLTRB(T.inset, 0, T.inset, T.s24), itemCount: orders.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (_, i) => OrderRow(orders[i] as Map, pad: false, onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderScreen(c, orders[i]['id'])));
                      load();
                    }))),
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
          AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [fulfilmentPill(status), const SizedBox(width: 6), paymentPill('${d['payment_method']}', '${d['payment_status']}')]),
            const SizedBox(height: T.s12),
            Text(rupees(int.parse('${d['total_paise']}')), style: T.metric.copyWith(fontSize: 28)),
            const SizedBox(height: 2),
            Text(shortDate('${d['created_at']}'), style: T.bodySmall),
          ])),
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
                child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: T.signalInk)) : Text(_verb[t] ?? t))),
          ]),
        ),
      ])),
    );
  }
}

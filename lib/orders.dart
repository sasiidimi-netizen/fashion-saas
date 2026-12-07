import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'auth.dart';
import 'home.dart';
import 'i18n.dart';
import 'theme.dart';

String groupOf(String status) => switch (status) { 'new' => 'new', 'preparing' || 'ready' => 'confirmed', 'on_the_way' => 'shipped', 'delivered' => 'done', 'cancelled' => 'cancelled', 'returned' => 'returned', _ => 'confirmed' };


String itemLine(Map i) {
  final extra = [i['option'], i['color']].where((x) => x != null && '$x'.isNotEmpty).join(', ');
  return '${i['qty']} x ${i['title']}${extra.isEmpty ? '' : ' ($extra)'}';
}

class OrdersTab extends StatefulWidget {
  const OrdersTab(this.shop, {super.key});
  final Shop shop;
  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  List orders = [];
  List older = [];
  bool more = false, loadingOlder = false;
  bool loading = true;
  String? err, filter = 'new';
  String? busyId;
  Timer? timer;
  Map<String, String> thumbs = {};

  void _readThumbs(dynamic pj) {
    if (pj is! Map || pj['products'] is! List) return;
    final m = <String, String>{};
    for (final p in (pj['products'] as List)) {
      final u = (p as Map)['thumb_url'];
      if (u is String && u.isNotEmpty) { m['${p['id']}'] = u; m['t:${p['title']}'] = u; }
    }
    thumbs = m;
  }

  Future<void> loadThumbs() async {
    try {
      final pj = await widget.shop.api.call('GET', '${widget.shop.base}/lite/products');
      if (mounted) setState(() => _readThumbs(pj));
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    final oj = widget.shop.api.peek('${widget.shop.base}/lite/orders');
    if (oj is Map) { orders = oj['orders'] as List; more = oj['more'] == true; loading = false; }
    _readThumbs(widget.shop.api.peek('${widget.shop.base}/lite/products'));
    load();
    loadThumbs();
    widget.shop.orderPing.addListener(_ping);
    widget.shop.tick.addListener(_ping);
    widget.shop.focusOrder.addListener(_focus);
  }

  void _ping() => load(quiet: true);
  void _focus() {
    final id = widget.shop.focusOrder.value;
    if (id == null) return;
    final o = orders.where((x) => x['id'] == id);
    if (o.isNotEmpty) setState(() => filter = groupOf('${o.first['status']}'));
    load(quiet: true);
  }

  @override
  void dispose() { widget.shop.orderPing.removeListener(_ping); widget.shop.tick.removeListener(_ping); widget.shop.focusOrder.removeListener(_focus); timer?.cancel(); super.dispose(); }

  List get all => [...orders, ...older];

  Future<void> loadOlder() async {
    if (loadingOlder || all.isEmpty) return;
    setState(() => loadingOlder = true);
    try {
      final before = Uri.encodeQueryComponent('${(all.last as Map)['created_at']}');
      final j = await widget.shop.api.call('GET', '${widget.shop.base}/lite/orders?before=$before') as Map;
      if (!mounted) return;
      final got = j['orders'] as List;
      final ids = {for (final o in all) (o as Map)['id']};
      setState(() { older = [...older, for (final o in got) if (!ids.contains((o as Map)['id'])) o]; more = j['more'] == true; });
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) setState(() => loadingOlder = false);
  }

  Future<void> load({bool quiet = false}) async {
    try {
      final j = await widget.shop.api.call('GET', '${widget.shop.base}/lite/orders') as Map;
      if (!mounted) return;
      final ids = {for (final o in (j['orders'] as List)) (o as Map)['id']};
      setState(() {
        orders = j['orders'] as List; loading = false; err = null;
        older = [for (final o in older) if (!ids.contains((o as Map)['id'])) o];
        if (older.isEmpty) more = j['more'] == true;
      });
      widget.shop.orderBadge.value = ((j['counts'] as Map?)?['new'] as num?)?.toInt() ?? orders.where((o) => o['status'] == 'new').length;
    } catch (e) {
      if (mounted && !quiet) setState(() { loading = false; err = errText(e); });
    }
  }

  Future<String?> askReason() => showDialog<String>(
        context: context,
        builder: (c) => SimpleDialog(title: Text(t('cwhy')), children: [
          for (final k in ['r1', 'r2', 'r3', 'r4', 'r5']) SimpleDialogOption(onPressed: () => Navigator.pop(c, t(k)), child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(t(k), style: const TextStyle(fontSize: 17)))),
        ]),
      );

  Future<bool> askYes(String title) async => (await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(title: Text(title), actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('back'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('yes'))),
        ]),
      )) == true;

  Future<void> step(Map o, String kind) async {
    String? reason;
    if (kind == 'cancel') {
      reason = await askReason();
      if (reason == null || !mounted) return;
    } else if (kind == 'return') {
      if (!await askYes(t('retq')) || !mounted) return;
    }
    final status = switch (kind) { 'confirm' => 'preparing', 'ship' => 'on_the_way', 'return' => 'returned', 'cancel' => 'cancelled', _ => 'delivered' };
    final before = List.of(orders), beforeOlder = List.of(older);
    // Show the new status at once; a refusal puts the old one back.
    setState(() {
      busyId = o['id'] as String;
      orders = [for (final x in orders) (x as Map)['id'] == o['id'] ? {...x, 'status': status} : x];
      older = [for (final x in older) (x as Map)['id'] == o['id'] ? {...x, 'status': status} : x];
    });
    try {
      await widget.shop.api.call('POST', '${widget.shop.base}/lite/orders/${o['id']}/status', {
        'status': status,
        'reason': ?reason,
      });
      await load(quiet: true);
    } catch (e) {
      if (mounted) { setState(() { orders = before; older = beforeOlder; }); toast(context, errText(e)); if (e is ApiError && e.status == 409) await load(quiet: true); }
    }
    if (mounted) setState(() => busyId = null);
  }

  String tenOf(Map o) {
    final p = '${o['customer_phone']}'.replaceAll(RegExp(r'\D'), '');
    return p.length > 10 ? p.substring(p.length - 10) : p;
  }

  /// Opens WhatsApp to the buyer with the right update for the order's current step. The seller taps send.
  Future<void> sendUpdate(Map o) async {
    final link = '${o['confirm_url'] ?? ''}';
    final n = '${o['customer_name']}', no = '${o['number']}';
    final shop = widget.shop.name.isEmpty ? '' : widget.shop.name;
    final items = [for (final i in (o['items'] as List)) itemLine(i as Map)].join('\n');
    final total = o['total_paise'] is num ? '\nTotal: ${rupees(o['total_paise'] as num)}' : '';
    final track = link.isEmpty ? '' : '\n\nTrack your order:\n$link';
    final sign = shop.isEmpty ? '' : '\n\n$shop';
    final String msg;
    switch ('${o['status']}') {
      case 'on_the_way':
        msg = 'Hello $n,\n\nYour order #$no has been shipped.$track$sign';
      case 'delivered':
        msg = 'Hello $n,\n\nYour order #$no has been delivered.\n\nThank you for shopping with ${shop.isEmpty ? 'us' : shop}.';
      case 'returned':
        msg = 'Hello $n,\n\nYour order #$no has come back to us.\n\nIf you still want it, please message us and we will help.$sign';
      default:
        msg = 'Hello $n,\n\nYour order #$no is confirmed.\n\n$items$total$track$sign';
    }
    await openExternal(context, Uri.parse('https://wa.me/91${tenOf(o)}?text=${Uri.encodeComponent(msg)}'));
  }

  /// Asks the customer to reply, so the owner has a real signal before verifying.
  Future<void> askConfirm(Map o) async {
    final p = '${o['customer_phone']}'.replaceAll(RegExp(r'\D'), '');
    final ten = p.length > 10 ? p.substring(p.length - 10) : p;
    final lines = [for (final i in (o['items'] as List)) itemLine(i as Map)].join('\n');
    final link = '${o['confirm_url'] ?? ''}';
    final total = o['total_paise'] is num ? '\nTotal: ${rupees(o['total_paise'] as num)}' : '';
    final shop = widget.shop.name.isEmpty ? '' : ' from ${widget.shop.name}';
    final msg = 'Hello ${o['customer_name']},\n\nWe received your order #${o['number']}$shop.\n\n$lines$total\n\nPlease confirm your order here:\n$link\n\nThank you.';
    await openExternal(context, Uri.parse('https://wa.me/91$ten?text=${Uri.encodeComponent(msg)}'));
  }

  static const _soft = {'new': Color(0xFFFFF6E0), 'confirmed': Color(0xFFE8F6EF), 'shipped': Color(0xFFE6F1F9), 'done': Color(0xFFE8F6EF), 'cancelled': Color(0xFFFDECEE), 'returned': Color(0xFFFFF6E0)};
  static const _ico = {'new': Icons.hourglass_top_rounded, 'confirmed': Icons.check_circle_rounded, 'shipped': Icons.local_shipping_rounded, 'done': Icons.inventory_2_rounded, 'cancelled': Icons.cancel_rounded, 'returned': Icons.undo_rounded};
  static const _acc = {'new': Color(0xFFB7791F), 'confirmed': Color(0xFF29845A), 'shipped': Color(0xFF1B7BB8), 'done': Color(0xFF29845A), 'cancelled': Color(0xFFC0392B), 'returned': Color(0xFFB7791F)};

  Widget itemChip(Map i) {
    final u = thumbs['${i['product_id']}'] ?? thumbs['t:${i['title']}'];
    final extra = [i['option'], i['color']].where((x) => x != null && '$x'.isNotEmpty).join(', ');
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
      decoration: BoxDecoration(color: const Color(0xFFF7F5F6), borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(width: 38, height: 38, child: u == null ? Container(color: accSoft, child: const Icon(Icons.checkroom_outlined, size: 20, color: accDeep)) : Image.network(u, cacheWidth: 120, fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: accSoft))),
        ),
        const SizedBox(width: 8),
        Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('${i['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          if (extra.isNotEmpty) Text(extra, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: mut)),
        ])),
        const SizedBox(width: 8),
        Text('x${i['qty']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: accDeep)),
      ]),
    );
  }

  Widget infoLine(IconData ic, String text, {Color color = mut}) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          Icon(ic, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: color))),
        ]),
      );

  Widget iconBtn(IconData ic, String tip, VoidCallback onTap, {Key? key}) => Tooltip(
        message: tip,
        child: InkWell(
          key: key,
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(width: 46, height: 46, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: line)), child: Icon(ic, size: 21, color: ink)),
        ),
      );

  Widget progress(Map o, Color col) {
    final st = '${o['status']}';
    final pickup = o['method'] != 'delivery';
    final reached = switch (st) { 'new' => 0, 'preparing' || 'ready' => 1, 'on_the_way' => 2, 'delivered' => 3, _ => -1 };
    if (reached < 0) return const SizedBox.shrink();
    final labels = [t('tl1'), t('tl2'), pickup ? t('tl3p') : t('tl3'), t('tl4')];
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(children: [
        for (var k = 0; k < 4; k++) Expanded(child: Column(children: [
          Row(children: [
            Expanded(child: Container(height: 3, color: k == 0 ? Colors.transparent : (k <= reached ? col : line))),
            Container(width: 18, height: 18, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: k <= reached ? col : Colors.white, border: Border.all(color: k <= reached ? col : line, width: 2)), child: k <= reached ? const Icon(Icons.check, size: 11, color: Colors.white) : null),
            Expanded(child: Container(height: 3, color: k == 3 ? Colors.transparent : (k < reached ? col : line))),
          ]),
          const SizedBox(height: 4),
          Text(labels[k], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: k <= reached ? ink : mut, fontWeight: k == reached ? FontWeight.w800 : FontWeight.w500)),
        ])),
      ]),
    );
  }

  Widget waBtn(String label, VoidCallback onTap) => Expanded(
        child: SizedBox(
          height: 46,
          child: TextButton.icon(
            onPressed: onTap,
            style: TextButton.styleFrom(backgroundColor: const Color(0xFFE8F6EF), foregroundColor: const Color(0xFF1E6B47), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(23)), padding: const EdgeInsets.symmetric(horizontal: 8)),
            icon: const Icon(Icons.chat_rounded, size: 17),
            label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ),
      );

  Widget card(Map o) {
    final st = '${o['status']}';
    final g = groupOf(st);
    final busy = busyId == o['id'];
    final items = (o['items'] as List).cast<Map>();
    final isDel = o['method'] == 'delivery';
    final col = _acc[g]!;
    final label = switch (g) { 'new' => t('newo'), 'confirmed' => t('confirmed'), 'shipped' => t('shipped'), 'done' => t('done'), 'cancelled' => t('cancelled'), _ => t('returned') };
    final nm = '${o['customer_name']}'.trim();
    final addr = isDel ? [if ('${o['zone_name'] ?? ''}'.isNotEmpty) '${o['zone_name']}', if ('${o['address'] ?? ''}'.isNotEmpty) '${o['address']}'].join(', ') : '';
    final call = iconBtn(Icons.call_rounded, t('call'), () => openExternal(context, Uri.parse('tel:${o['customer_phone']}')), key: const Key('call_btn'));
    Widget wa(String l, VoidCallback f) => Row(children: [call, const SizedBox(width: 10), waBtn(l, f)]);
    final reason = '${o['cancel_reason'] ?? ''}';
    return Card1(
      hi: widget.shop.focusOrder.value == o['id'],
      strip: col,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 44, height: 44, alignment: Alignment.center,
            decoration: BoxDecoration(gradient: LinearGradient(colors: [col.withValues(alpha: 0.25), col.withValues(alpha: 0.10)]), shape: BoxShape.circle),
            child: Text((nm.isEmpty ? '?' : nm.characters.first).toUpperCase(), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: col)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nm, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
            const SizedBox(height: 2),
            Row(children: [
              Icon(isDel ? Icons.two_wheeler_rounded : Icons.storefront_outlined, size: 14, color: mut),
              const SizedBox(width: 4),
              Flexible(child: Text('#${o['number']}  ${isDel ? t('delivery') : t('pickup')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: mut))),
            ]),
          ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(rupees(o['total_paise'] as num), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.fromLTRB(7, 3, 10, 3),
              decoration: BoxDecoration(color: _soft[g], borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(_ico[g], size: 14, color: col), const SizedBox(width: 4), Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: col))]),
            ),
          ]),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final i in items) itemChip(i)]),
        if (addr.isNotEmpty) infoLine(Icons.location_on_outlined, addr),
        if ('${o['note'] ?? ''}'.isNotEmpty) infoLine(Icons.sticky_note_2_outlined, '${o['note']}'),
        if (o['confirmed_by'] == 'customer' && g != 'new') infoLine(Icons.verified_rounded, t('confby'), color: const Color(0xFF29845A)),
        if ((g == 'cancelled' || g == 'returned') && reason.isNotEmpty) infoLine(Icons.info_outline_rounded, '${o['cancelled_by'] == 'customer' ? '${t('cby_c')}: ' : ''}$reason', color: const Color(0xFFC0392B)),
        progress(o, col),
        if (g == 'new') Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(color: const Color(0xFFFFF6E0), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            const Icon(Icons.hourglass_top_rounded, size: 16, color: Color(0xFFB7791F)),
            const SizedBox(width: 8),
            Expanded(child: Text(t('unconf'), style: const TextStyle(fontSize: 13, color: Color(0xFF8A5A12), fontWeight: FontWeight.w600))),
          ]),
        ),
        const SizedBox(height: 14),
        if (g == 'new') ...[
          wa(t('askconf'), () => askConfirm(o)),
          const SizedBox(height: 10),
          Big(t('confirm'), () => step(o, 'confirm'), busy: busy),
        ] else if (g == 'confirmed') ...[
          wa(t('sendupd'), () => sendUpdate(o)),
          const SizedBox(height: 10),
          Big(isDel ? t('markship') : t('markdone'), () => step(o, isDel ? 'ship' : 'deliver'), busy: busy),
        ] else if (g == 'shipped') ...[
          wa(t('sendupd'), () => sendUpdate(o)),
          const SizedBox(height: 10),
          Big(t('markdone'), () => step(o, 'deliver'), busy: busy),
          Center(child: TextButton(onPressed: busy ? null : () => step(o, 'return'), child: Text(t('markret'), style: const TextStyle(color: Color(0xFFB7791F), fontSize: 14)))),
        ] else if (g == 'done' || g == 'returned') ...[
          wa(t('sendupd'), () => sendUpdate(o)),
        ] else
          Row(children: [call]),
        if (g == 'new' || g == 'confirmed' || g == 'shipped')
          Center(child: TextButton(onPressed: busy ? null : () => step(o, 'cancel'), child: Text(t('cancel'), style: const TextStyle(color: Color(0xFFC0392B), fontSize: 14)))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    int n(String g) => all.where((o) => groupOf('${o['status']}') == g).length;
    final shown = all.where((o) => groupOf('${o['status']}') == filter).toList();
    final fo = widget.shop.focusOrder.value;
    shown.sort((a, b) => (b['id'] == fo ? 1 : 0).compareTo(a['id'] == fo ? 1 : 0));
    Widget stat(String g, String label) {
      final c = _acc[g]!;
      final on = filter == g;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => filter = g),
          child: Container(
            margin: const EdgeInsets.only(right: 10),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            decoration: BoxDecoration(color: on ? c : Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: softShadow),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 30, height: 30, decoration: BoxDecoration(color: on ? Colors.white24 : _soft[g], shape: BoxShape.circle), child: Icon(_ico[g], size: 17, color: on ? Colors.white : c)),
              const SizedBox(height: 8),
              Text('${n(g)}', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1, letterSpacing: -0.6, color: on ? Colors.white : ink)),
              const SizedBox(height: 3),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: on ? Colors.white70 : mut)),
            ]),
          ),
        ),
      );
    }
    Widget chip(String g, String label) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text('$label (${n(g)})', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: filter == g ? Colors.white : ink)),
            selected: filter == g,
            showCheckmark: false,
            selectedColor: _acc[g],
            backgroundColor: Colors.white,
            side: const BorderSide(color: line),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            onSelected: (_) => setState(() => filter = g),
          ),
        );
    return Column(children: [
      ValueListenableBuilder<String>(valueListenable: lang, builder: (_, v, _) => TabHead(t('orders'), lang: v, onLang: (c) => setLang(widget.shop.api, c))),
      Padding(padding: const EdgeInsets.fromLTRB(20, 0, 10, 12), child: Row(children: [stat('new', t('newo')), stat('confirmed', t('confirmed')), stat('shipped', t('shipped'))])),
      SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 20), child: Row(children: [chip('new', t('newo')), chip('confirmed', t('confirmed')), chip('shipped', t('shipped')), chip('done', t('done')), chip('cancelled', t('cancelled')), chip('returned', t('returned'))])),
      const SizedBox(height: 10),
      Expanded(
        child: loading
            ? const Center(child: CircularProgressIndicator(color: ink))
            : err != null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(err!), const SizedBox(height: 12), Big(t('retry'), load)])))
                : RefreshIndicator(
                    color: ink,
                    onRefresh: load,
                    child: shown.isEmpty
                        ? ListView(children: [Padding(padding: const EdgeInsets.only(top: 60), child: Empty(Icons.receipt_long_outlined, t('noorders_t'), t('noorders'))),
                            if (more) Padding(padding: const EdgeInsets.all(20), child: OutlinedButton(onPressed: loadingOlder ? null : loadOlder, child: Text(loadingOlder ? 'Loading...' : 'Show older orders'))),
                          ])
                        : ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
                            for (final o in shown) card(o as Map),
                            if (more) Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton(onPressed: loadingOlder ? null : loadOlder, child: Text(loadingOlder ? 'Loading...' : 'Show older orders'))),
                          ]),
                  ),
      ),
    ]);
  }
}
